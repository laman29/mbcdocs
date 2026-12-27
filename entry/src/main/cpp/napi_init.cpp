#include "napi/native_api.h"
#include <multimedia/player_framework/native_avsource.h>
#include <multimedia/player_framework/native_avdemuxer.h>
#include <multimedia/player_framework/native_avcodec_audiocodec.h>
#include <multimedia/player_framework/native_avbuffer.h>
#include <multimedia/player_framework/native_avformat.h>
#include <multimedia/player_framework/native_avcodec_base.h>
#include <multimedia/player_framework/native_avcapability.h>
#include <multimedia/player_framework/native_averrors.h>
#include <multimedia/player_framework/native_avbuffer_info.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
#include <dirent.h>
#include <time.h>
#include <algorithm>
#include <mutex>
#include <condition_variable>
#include <vector>
#include <string>
#include <cstring>
#include <cmath>
#include "libde265/de265.h"

struct DecodeCtx {
    OH_AVCodec *codec = nullptr;
    OH_AVDemuxer *demuxer = nullptr;
    OH_AVSource *source = nullptr;
    OH_AVBuffer *sampleBuf = nullptr;
    uint32_t track = 0;
    bool inputDone = false;
    bool eosSent = false;
    bool outputEos = false;
    bool failed = false;
    std::mutex mtx;
    std::condition_variable cv;
    std::vector<int16_t> pcm;
};

static std::mutex g_cacheMutex;
static std::vector<int16_t> g_pcm;
static int32_t g_sampleRate = 0;
static int32_t g_channels = 0;

static napi_value MakeString(napi_env env, const std::string &s);
static std::string GetStringArg(napi_env env, napi_value v);

static void OnError(OH_AVCodec *codec, int32_t errorCode, void *userData) {
    auto *ctx = static_cast<DecodeCtx *>(userData);
    if (ctx == nullptr) {
        return;
    }
    std::lock_guard<std::mutex> lock(ctx->mtx);
    ctx->failed = true;
    ctx->cv.notify_all();
}

static void OnStreamChanged(OH_AVCodec *codec, OH_AVFormat *format, void *userData) {
    (void)codec;
    (void)format;
    (void)userData;
}

static void OnNeedInput(OH_AVCodec *codec, uint32_t index, OH_AVBuffer *buffer, void *userData) {
    auto *ctx = static_cast<DecodeCtx *>(userData);
    if (ctx == nullptr || buffer == nullptr) {
        return;
    }
    if (ctx->failed) {
        return;
    }
    if (ctx->inputDone) {
        if (!ctx->eosSent) {
            OH_AVCodecBufferAttr attr;
            memset(&attr, 0, sizeof(attr));
            attr.flags = AVCODEC_BUFFER_FLAGS_EOS;
            OH_AVBuffer_SetBufferAttr(buffer, &attr);
            OH_AudioCodec_PushInputBuffer(codec, index);
            ctx->eosSent = true;
        }
        return;
    }
    OH_AVErrCode ret = OH_AVDemuxer_ReadSampleBuffer(ctx->demuxer, ctx->track, ctx->sampleBuf);
    if (ret != AV_ERR_OK) {
        ctx->inputDone = true;
        OH_AVCodecBufferAttr attr;
        memset(&attr, 0, sizeof(attr));
        attr.flags = AVCODEC_BUFFER_FLAGS_EOS;
        OH_AVBuffer_SetBufferAttr(buffer, &attr);
        OH_AudioCodec_PushInputBuffer(codec, index);
        ctx->eosSent = true;
        return;
    }
    OH_AVCodecBufferAttr sattr;
    memset(&sattr, 0, sizeof(sattr));
    OH_AVBuffer_GetBufferAttr(ctx->sampleBuf, &sattr);
    uint8_t *src = OH_AVBuffer_GetAddr(ctx->sampleBuf);
    uint8_t *dst = OH_AVBuffer_GetAddr(buffer);
    int32_t cap = OH_AVBuffer_GetCapacity(buffer);
    int32_t n = sattr.size;
    if (src != nullptr && dst != nullptr && n > 0) {
        if (n > cap) {
            n = cap;
        }
        memcpy(dst, src + sattr.offset, static_cast<size_t>(n));
    }
    OH_AVCodecBufferAttr attr;
    memset(&attr, 0, sizeof(attr));
    attr.pts = sattr.pts;
    attr.size = n;
    attr.offset = 0;
    attr.flags = sattr.flags;
    OH_AVBuffer_SetBufferAttr(buffer, &attr);
    OH_AudioCodec_PushInputBuffer(codec, index);
    if ((sattr.flags & AVCODEC_BUFFER_FLAGS_EOS) != 0) {
        ctx->inputDone = true;
    }
}

static void OnNewOutput(OH_AVCodec *codec, uint32_t index, OH_AVBuffer *buffer, void *userData) {
    auto *ctx = static_cast<DecodeCtx *>(userData);
    if (ctx == nullptr || buffer == nullptr) {
        return;
    }
    OH_AVCodecBufferAttr attr;
    memset(&attr, 0, sizeof(attr));
    OH_AVBuffer_GetBufferAttr(buffer, &attr);
    if ((attr.flags & AVCODEC_BUFFER_FLAGS_EOS) != 0) {
        std::lock_guard<std::mutex> lock(ctx->mtx);
        ctx->outputEos = true;
        ctx->cv.notify_all();
    } else if (attr.size > 1) {
        uint8_t *addr = OH_AVBuffer_GetAddr(buffer);
        if (addr != nullptr) {
            int32_t bytes = attr.size;
            if ((bytes & 1) != 0) {
                bytes -= 1;
            }
            const uint8_t *src = addr + attr.offset;
            std::lock_guard<std::mutex> lock(ctx->mtx);
            size_t oldSize = ctx->pcm.size();
            ctx->pcm.resize(oldSize + static_cast<size_t>(bytes / 2));
            memcpy(ctx->pcm.data() + oldSize, src, static_cast<size_t>(bytes));
        }
    }
    OH_AudioCodec_FreeOutputBuffer(codec, index);
}

static std::string decodeFile(const std::string &path) {
    int fd = open(path.c_str(), O_RDONLY);
    if (fd < 0) {
        return "{\"ok\":false,\"error\":\"open failed\"}";
    }
    off_t fileSize = lseek(fd, 0, SEEK_END);
    lseek(fd, 0, SEEK_SET);
    if (fileSize <= 0) {
        close(fd);
        return "{\"ok\":false,\"error\":\"empty file\"}";
    }
    OH_AVSource *source = OH_AVSource_CreateWithFD(fd, 0, static_cast<int64_t>(fileSize));
    if (source == nullptr) {
        close(fd);
        return "{\"ok\":false,\"error\":\"source failed\"}";
    }
    OH_AVFormat *sourceFmt = OH_AVSource_GetSourceFormat(source);
    int32_t trackCount = 0;
    if (sourceFmt != nullptr) {
        OH_AVFormat_GetIntValue(sourceFmt, OH_MD_KEY_TRACK_COUNT, &trackCount);
        OH_AVFormat_Destroy(sourceFmt);
    }
    int32_t audioTrack = -1;
    std::string mime;
    int32_t sampleRate = 0;
    int32_t channels = 0;
    int64_t layout = 0;
    OH_AVFormat *trackFmt = nullptr;
    for (int32_t i = 0; i < trackCount; i++) {
        OH_AVFormat *tf = OH_AVSource_GetTrackFormat(source, static_cast<uint32_t>(i));
        if (tf == nullptr) {
            continue;
        }
        int32_t type = 0;
        bool hasType = OH_AVFormat_GetIntValue(tf, OH_MD_KEY_TRACK_TYPE, &type);
        const char *m = nullptr;
        bool hasMime = OH_AVFormat_GetStringValue(tf, OH_MD_KEY_CODEC_MIME, &m);
        bool audioType = !hasType || type == MEDIA_TYPE_AUD;
        if (audioType && hasMime && m != nullptr && strncmp(m, "audio/", 6) == 0) {
            mime = m;
            OH_AVFormat_GetIntValue(tf, OH_MD_KEY_AUD_SAMPLE_RATE, &sampleRate);
            OH_AVFormat_GetIntValue(tf, OH_MD_KEY_AUD_CHANNEL_COUNT, &channels);
            OH_AVFormat_GetLongValue(tf, OH_MD_KEY_CHANNEL_LAYOUT, &layout);
            audioTrack = i;
            trackFmt = tf;
            break;
        }
        OH_AVFormat_Destroy(tf);
    }
    if (audioTrack < 0 || trackFmt == nullptr || sampleRate <= 0 || channels <= 0) {
        if (trackFmt != nullptr) {
            OH_AVFormat_Destroy(trackFmt);
        }
        OH_AVSource_Destroy(source);
        close(fd);
        return "{\"ok\":false,\"error\":\"no audio track\"}";
    }
    OH_AVCodec *codec = OH_AudioCodec_CreateByMime(mime.c_str(), false);
    if (codec == nullptr) {
        OH_AVFormat_Destroy(trackFmt);
        OH_AVSource_Destroy(source);
        close(fd);
        return "{\"ok\":false,\"error\":\"codec create failed\"}";
    }
    OH_AVDemuxer *demuxer = OH_AVDemuxer_CreateWithSource(source);
    if (demuxer == nullptr) {
        OH_AudioCodec_Destroy(codec);
        OH_AVFormat_Destroy(trackFmt);
        OH_AVSource_Destroy(source);
        close(fd);
        return "{\"ok\":false,\"error\":\"demuxer failed\"}";
    }
    OH_AVDemuxer_SelectTrackByID(demuxer, static_cast<uint32_t>(audioTrack));
    OH_AVFormat *cfg = OH_AVFormat_Create();
    OH_AVFormat_SetIntValue(cfg, OH_MD_KEY_AUDIO_SAMPLE_FORMAT, SAMPLE_S16LE);
    OH_AVFormat_SetIntValue(cfg, OH_MD_KEY_AUD_SAMPLE_RATE, sampleRate);
    OH_AVFormat_SetIntValue(cfg, OH_MD_KEY_AUD_CHANNEL_COUNT, channels);
    if (layout != 0) {
        OH_AVFormat_SetLongValue(cfg, OH_MD_KEY_CHANNEL_LAYOUT, layout);
    }
    uint8_t *cfgAddr = nullptr;
    size_t cfgSize = 0;
    if (OH_AVFormat_GetBuffer(trackFmt, OH_MD_KEY_CODEC_CONFIG, &cfgAddr, &cfgSize) && cfgAddr != nullptr && cfgSize > 0) {
        OH_AVFormat_SetBuffer(cfg, OH_MD_KEY_CODEC_CONFIG, cfgAddr, cfgSize);
    }
    OH_AVFormat_Destroy(trackFmt);

    DecodeCtx ctx;
    ctx.codec = codec;
    ctx.demuxer = demuxer;
    ctx.source = source;
    ctx.track = static_cast<uint32_t>(audioTrack);
    ctx.sampleBuf = OH_AVBuffer_Create(2 * 1024 * 1024);
    OH_AVCodecCallback callback;
    callback.onError = OnError;
    callback.onStreamChanged = OnStreamChanged;
    callback.onNeedInputBuffer = OnNeedInput;
    callback.onNewOutputBuffer = OnNewOutput;
    OH_AudioCodec_RegisterCallback(codec, callback, &ctx);
    OH_AVErrCode ret = OH_AudioCodec_Configure(codec, cfg);
    OH_AVFormat_Destroy(cfg);
    if (ret == AV_ERR_OK) {
        ret = OH_AudioCodec_Prepare(codec);
    }
    if (ret == AV_ERR_OK) {
        ret = OH_AudioCodec_Start(codec);
    }
    bool ok = ret == AV_ERR_OK;
    if (ok) {
        std::unique_lock<std::mutex> lock(ctx.mtx);
        ctx.cv.wait_for(lock, std::chrono::seconds(120), [&ctx]() {
            return ctx.outputEos || ctx.failed;
        });
        ok = ctx.outputEos && !ctx.failed;
    }
    if (codec != nullptr) {
        OH_AudioCodec_Stop(codec);
        OH_AudioCodec_Destroy(codec);
    }
    if (demuxer != nullptr) {
        OH_AVDemuxer_Destroy(demuxer);
    }
    if (ctx.sampleBuf != nullptr) {
        OH_AVBuffer_Destroy(ctx.sampleBuf);
    }
    if (source != nullptr) {
        OH_AVSource_Destroy(source);
    }
    close(fd);

    if (!ok) {
        return "{\"ok\":false,\"error\":\"decode failed\"}";
    }
    uint32_t frames = channels > 0 ? static_cast<uint32_t>(ctx.pcm.size() / static_cast<size_t>(channels)) : 0;
    {
        std::lock_guard<std::mutex> lock(g_cacheMutex);
        g_pcm.swap(ctx.pcm);
        g_sampleRate = sampleRate;
        g_channels = channels;
    }
    std::string result = "{\"ok\":true,\"sampleRate\":" + std::to_string(sampleRate) +
        ",\"channels\":" + std::to_string(channels) +
        ",\"frames\":" + std::to_string(frames) + "}";
    return result;
}

static uint32_t readU32(const uint8_t *p) {
    return static_cast<uint32_t>(p[0]) | (static_cast<uint32_t>(p[1]) << 8) |
        (static_cast<uint32_t>(p[2]) << 16) | (static_cast<uint32_t>(p[3]) << 24);
}

static void putU32(uint8_t *p, uint32_t v) {
    p[0] = static_cast<uint8_t>(v & 0xff);
    p[1] = static_cast<uint8_t>((v >> 8) & 0xff);
    p[2] = static_cast<uint8_t>((v >> 16) & 0xff);
    p[3] = static_cast<uint8_t>((v >> 24) & 0xff);
}

static bool writeAll(int fd, const uint8_t *data, size_t size) {
    size_t off = 0;
    while (off < size) {
        size_t chunk = size - off;
        if (chunk > 1024 * 1024) {
            chunk = 1024 * 1024;
        }
        ssize_t n = write(fd, data + off, chunk);
        if (n <= 0) {
            return false;
        }
        off += static_cast<size_t>(n);
    }
    return true;
}

static bool writeWavFile(const std::vector<int16_t> &pcm, int32_t sampleRate, int32_t channels, const std::string &outPath) {
    if (sampleRate <= 0 || channels <= 0) {
        return false;
    }
    uint32_t dataSize = static_cast<uint32_t>(pcm.size() * 2);
    uint8_t header[44];
    memcpy(header, "RIFF", 4);
    putU32(header + 4, 36 + dataSize);
    memcpy(header + 8, "WAVEfmt ", 8);
    putU32(header + 16, 16);
    header[20] = 1;
    header[21] = 0;
    header[22] = static_cast<uint8_t>(channels & 0xff);
    header[23] = static_cast<uint8_t>((channels >> 8) & 0xff);
    putU32(header + 24, static_cast<uint32_t>(sampleRate));
    putU32(header + 28, static_cast<uint32_t>(sampleRate * channels * 2));
    header[32] = static_cast<uint8_t>((channels * 2) & 0xff);
    header[33] = static_cast<uint8_t>(((channels * 2) >> 8) & 0xff);
    header[34] = 16;
    header[35] = 0;
    memcpy(header + 36, "data", 4);
    putU32(header + 40, dataSize);
    int fd = open(outPath.c_str(), O_RDWR | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) {
        return false;
    }
    bool ok = writeAll(fd, header, 44);
    if (ok && dataSize > 0) {
        ok = writeAll(fd, reinterpret_cast<const uint8_t *>(pcm.data()), dataSize);
    }
    close(fd);
    if (!ok) {
        unlink(outPath.c_str());
    }
    return ok;
}

static bool loadWavFile(const std::string &path, std::vector<int16_t> &out, int32_t &sampleRate, int32_t &channels) {
    int fd = open(path.c_str(), O_RDONLY);
    if (fd < 0) {
        return false;
    }
    uint8_t header[44];
    size_t got = 0;
    while (got < 44) {
        ssize_t n = read(fd, header + got, 44 - got);
        if (n <= 0) {
            close(fd);
            return false;
        }
        got += static_cast<size_t>(n);
    }
    if (memcmp(header, "RIFF", 4) != 0 || memcmp(header + 8, "WAVEfmt ", 8) != 0 ||
        memcmp(header + 36, "data", 4) != 0 || header[20] != 1 || header[34] != 16) {
        close(fd);
        return false;
    }
    int32_t ch = static_cast<int32_t>(header[22]) | (static_cast<int32_t>(header[23]) << 8);
    int32_t sr = static_cast<int32_t>(readU32(header + 24));
    uint32_t dataSize = readU32(header + 40);
    if (ch <= 0 || sr <= 0 || (dataSize & 1) != 0) {
        close(fd);
        return false;
    }
    std::vector<int16_t> tmp(dataSize / 2);
    size_t off = 0;
    while (off < dataSize) {
        ssize_t n = read(fd, reinterpret_cast<uint8_t *>(tmp.data()) + off, dataSize - off);
        if (n <= 0) {
            close(fd);
            return false;
        }
        off += static_cast<size_t>(n);
    }
    close(fd);
    out.swap(tmp);
    sampleRate = sr;
    channels = ch;
    return true;
}

static void touchFile(const std::string &path) {
    struct timespec now;
    clock_gettime(CLOCK_REALTIME, &now);
    struct timespec times[2];
    times[0] = now;
    times[1] = now;
    utimensat(AT_FDCWD, path.c_str(), times, 0);
}

static bool endsWith(const std::string &s, const std::string &suffix) {
    return s.size() >= suffix.size() && s.compare(s.size() - suffix.size(), suffix.size(), suffix) == 0;
}

static bool startsWith(const std::string &s, const std::string &prefix) {
    return s.size() >= prefix.size() && s.compare(0, prefix.size(), prefix) == 0;
}

static void pruneWavCache(const std::string &cachePath) {
    size_t slash = cachePath.find_last_of('/');
    if (slash == std::string::npos) {
        return;
    }
    std::string dir = cachePath.substr(0, slash);
    DIR *d = opendir(dir.c_str());
    if (d == nullptr) {
        return;
    }
    struct CacheEntry {
        std::string path;
        int64_t size;
        int64_t sec;
        long nsec;
    };
    std::vector<CacheEntry> entries;
    int64_t totalSize = 0;
    struct dirent *ent = nullptr;
    while ((ent = readdir(d)) != nullptr) {
        std::string name = ent->d_name;
        if (!startsWith(name, "dsp_") || !endsWith(name, ".wav")) {
            continue;
        }
        std::string full = dir + "/" + name;
        struct stat st;
        if (stat(full.c_str(), &st) == 0) {
            CacheEntry e;
            e.path = full;
            e.size = static_cast<int64_t>(st.st_size);
            e.sec = static_cast<int64_t>(st.st_mtime);
            e.nsec = st.st_mtim.tv_nsec;
            entries.push_back(e);
            totalSize += e.size;
        }
    }
    closedir(d);
    std::sort(entries.begin(), entries.end(), [](const CacheEntry &a, const CacheEntry &b) {
        if (a.sec != b.sec) {
            return a.sec < b.sec;
        }
        return a.nsec < b.nsec;
    });
    const int64_t limit = 1024LL * 1024LL * 1024LL;
    size_t idx = 0;
    while (totalSize > limit && idx < entries.size()) {
        if (unlink(entries[idx].path.c_str()) == 0) {
            totalSize -= entries[idx].size;
        }
        idx++;
    }
}

static napi_value DecodeAudioCached(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value argv[2];
    napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr);
    if (argc < 2) {
        return MakeString(env, "{\"ok\":false,\"error\":\"missing path\"}");
    }
    std::string path = GetStringArg(env, argv[0]);
    std::string cachePath = GetStringArg(env, argv[1]);
    std::vector<int16_t> cachedPcm;
    int32_t cachedSr = 0;
    int32_t cachedCh = 0;
    if (loadWavFile(cachePath, cachedPcm, cachedSr, cachedCh)) {
        uint64_t frames = cachedCh > 0 ? static_cast<uint64_t>(cachedPcm.size() / static_cast<size_t>(cachedCh)) : 0;
        {
            std::lock_guard<std::mutex> lock(g_cacheMutex);
            g_pcm.swap(cachedPcm);
            g_sampleRate = cachedSr;
            g_channels = cachedCh;
        }
        touchFile(cachePath);
        pruneWavCache(cachePath);
        std::string result = "{\"ok\":true,\"sampleRate\":" + std::to_string(cachedSr) +
            ",\"channels\":" + std::to_string(cachedCh) +
            ",\"frames\":" + std::to_string(frames) +
            ",\"cached\":true,\"stored\":false}";
        return MakeString(env, result);
    }
    unlink(cachePath.c_str());
    std::string result = decodeFile(path);
    if (result.find("\"ok\":true") == std::string::npos) {
        return MakeString(env, result);
    }
    bool stored = false;
    {
        std::lock_guard<std::mutex> lock(g_cacheMutex);
        const uint64_t wavBytes = 44ULL + static_cast<uint64_t>(g_pcm.size()) * 2ULL;
        if (wavBytes <= 200ULL * 1024ULL * 1024ULL) {
            stored = writeWavFile(g_pcm, g_sampleRate, g_channels, cachePath);
        }
    }
    if (stored) {
        touchFile(cachePath);
        pruneWavCache(cachePath);
        result.insert(result.size() - 1, ",\"cached\":false,\"stored\":true");
    } else {
        unlink(cachePath.c_str());
        result.insert(result.size() - 1, ",\"cached\":false,\"stored\":false");
    }
    return MakeString(env, result);
}

static napi_value MakeString(napi_env env, const std::string &s) {
    napi_value v = nullptr;
    napi_create_string_utf8(env, s.c_str(), s.size(), &v);
    return v;
}

static std::string GetStringArg(napi_env env, napi_value v) {
    size_t len = 0;
    napi_get_value_string_utf8(env, v, nullptr, 0, &len);
    if (len == 0) {
        return std::string();
    }
    std::string out(len, '\0');
    napi_get_value_string_utf8(env, v, &out[0], len + 1, &len);
    return out;
}

static napi_value DecodeAudio(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value argv[1];
    napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr);
    if (argc < 1) {
        return MakeString(env, "{\"ok\":false,\"error\":\"missing path\"}");
    }
    std::string path = GetStringArg(env, argv[0]);
    std::string result = decodeFile(path);
    return MakeString(env, result);
}

static napi_value ReadPcm(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value argv[2];
    napi_get_cb_info(env, info, &argc, argv, nullptr, nullptr);
    int64_t offsetFrames = 0;
    int64_t frames = 0;
    if (argc >= 1) {
        napi_get_value_int64(env, argv[0], &offsetFrames);
    }
    if (argc >= 2) {
        napi_get_value_int64(env, argv[1], &frames);
    }
    std::lock_guard<std::mutex> lock(g_cacheMutex);
    int64_t totalFrames = g_channels > 0 ? static_cast<int64_t>(g_pcm.size() / static_cast<size_t>(g_channels)) : 0;
    if (offsetFrames < 0) {
        offsetFrames = 0;
    }
    if (frames < 0) {
        frames = 0;
    }
    if (offsetFrames > totalFrames) {
        offsetFrames = totalFrames;
    }
    if (offsetFrames + frames > totalFrames) {
        frames = totalFrames - offsetFrames;
    }
    size_t bytes = static_cast<size_t>(frames) * static_cast<size_t>(g_channels) * 2;
    napi_value ab = nullptr;
    void *data = nullptr;
    napi_create_arraybuffer(env, bytes, &data, &ab);
    if (data != nullptr && bytes > 0) {
        memcpy(data, g_pcm.data() + offsetFrames * g_channels, bytes);
    }
    return ab;
}

static napi_value GetPcmInfo(napi_env env, napi_callback_info info) {
    std::lock_guard<std::mutex> lock(g_cacheMutex);
    int64_t totalFrames = g_channels > 0 ? static_cast<int64_t>(g_pcm.size() / static_cast<size_t>(g_channels)) : 0;
    std::string result = "{\"sampleRate\":" + std::to_string(g_sampleRate) +
        ",\"channels\":" + std::to_string(g_channels) +
        ",\"frames\":" + std::to_string(totalFrames) + "}";
    return MakeString(env, result);
}

struct HevcState {
    OH_AVSource *source = nullptr;
    OH_AVDemuxer *demuxer = nullptr;
    OH_AVBuffer *sample = nullptr;
    de265_decoder_context *dec = nullptr;
    uint32_t track = 0;
    int fd = -1;
    int width = 0;
    int height = 0;
    bool eof = false;
    bool failed = false;
    std::vector<std::vector<uint8_t>> params;
    int64_t lastPts = 0;
    std::string cfgHex;
    int samples = 0;
    int pics = 0;
    int lastErr = 0;
};

static HevcState g_hevc;
static std::mutex g_hevcMutex;

static void HevcCloseLocked() {
    if (g_hevc.dec != nullptr) {
        de265_free_decoder(g_hevc.dec);
        g_hevc.dec = nullptr;
    }
    if (g_hevc.sample != nullptr) {
        OH_AVBuffer_Destroy(g_hevc.sample);
        g_hevc.sample = nullptr;
    }
    if (g_hevc.demuxer != nullptr) {
        OH_AVDemuxer_Destroy(g_hevc.demuxer);
        g_hevc.demuxer = nullptr;
    }
    if (g_hevc.source != nullptr) {
        OH_AVSource_Destroy(g_hevc.source);
        g_hevc.source = nullptr;
    }
    if (g_hevc.fd >= 0) {
        close(g_hevc.fd);
        g_hevc.fd = -1;
    }
    g_hevc.params.clear();
    g_hevc.track = 0;
    g_hevc.width = 0;
    g_hevc.height = 0;
    g_hevc.eof = false;
    g_hevc.failed = false;
    g_hevc.lastPts = 0;
    g_hevc.cfgHex.clear();
    g_hevc.samples = 0;
    g_hevc.pics = 0;
    g_hevc.lastErr = 0;
}

static size_t tmp_hevc_start_code(const uint8_t *cfg, size_t size, size_t from) {
    for (size_t i = from; i + 3 <= size; i++) {
        if (cfg[i] == 0 && cfg[i + 1] == 0) {
            if (cfg[i + 2] == 1) {
                return i;
            }
            if (i + 4 <= size && cfg[i + 2] == 0 && cfg[i + 3] == 1) {
                return i;
            }
        }
    }
    return static_cast<size_t>(-1);
}

static void HevcPushParamsLocked() {
    for (const auto &nal : g_hevc.params) {
        if (!nal.empty()) {
            de265_push_NAL(g_hevc.dec, nal.data(), static_cast<int>(nal.size()), 0, nullptr);
        }
    }
}

static void HevcPushSampleNalsLocked(uint8_t *data, int32_t total, int64_t pts) {
    if (data == nullptr || total <= 0) {
        return;
    }
    if (total >= 4 && data[0] == 0 && data[1] == 0 && (data[2] == 1 || (data[2] == 0 && data[3] == 1))) {
        size_t pos = 0;
        while (pos + 3 < static_cast<size_t>(total)) {
            size_t sc = tmp_hevc_start_code(data, static_cast<size_t>(total), pos);
            if (sc == static_cast<size_t>(-1)) {
                break;
            }
            size_t nalStart = sc + (data[sc + 2] == 0 ? 4 : 3);
            if (nalStart >= static_cast<size_t>(total)) {
                break;
            }
            size_t next = tmp_hevc_start_code(data, static_cast<size_t>(total), nalStart);
            size_t nalEnd = next == static_cast<size_t>(-1) ? static_cast<size_t>(total) : next;
            while (nalEnd > nalStart && data[nalEnd - 1] == 0) {
                nalEnd--;
            }
            if (nalEnd > nalStart) {
                de265_push_NAL(g_hevc.dec, data + nalStart, static_cast<int>(nalEnd - nalStart), pts, nullptr);
            }
            if (next == static_cast<size_t>(-1)) {
                break;
            }
            pos = next;
        }
        return;
    }
    int pos = 0;
    while (pos + 4 <= total) {
        int len = (static_cast<int>(data[pos]) << 24) | (static_cast<int>(data[pos + 1]) << 16) |
                  (static_cast<int>(data[pos + 2]) << 8) | static_cast<int>(data[pos + 3]);
        pos += 4;
        if (len <= 0 || pos + len > total) {
            break;
        }
        de265_push_NAL(g_hevc.dec, data + pos, len, pts, nullptr);
        pos += len;
    }
}

static bool HevcReadSampleLocked() {
    if (g_hevc.demuxer == nullptr || g_hevc.sample == nullptr || g_hevc.eof || g_hevc.dec == nullptr) {
        return false;
    }
    OH_AVErrCode ret = OH_AVDemuxer_ReadSampleBuffer(g_hevc.demuxer, g_hevc.track, g_hevc.sample);
    if (ret != AV_ERR_OK) {
        g_hevc.eof = true;
        de265_flush_data(g_hevc.dec);
        return false;
    }
    OH_AVCodecBufferAttr attr;
    memset(&attr, 0, sizeof(attr));
    OH_AVBuffer_GetBufferAttr(g_hevc.sample, &attr);
    g_hevc.samples++;
    uint8_t *data = OH_AVBuffer_GetAddr(g_hevc.sample);
    int32_t total = attr.size;
    bool eosFlag = (attr.flags & AVCODEC_BUFFER_FLAGS_EOS) != 0;
    if (data == nullptr || total <= 0 || eosFlag) {
        if (data != nullptr && total > 0 && eosFlag) {
            data += attr.offset;
            HevcPushSampleNalsLocked(data, total, attr.pts);
        }
        g_hevc.eof = true;
        de265_flush_data(g_hevc.dec);
        return false;
    }
    data += attr.offset;
    HevcPushSampleNalsLocked(data, total, attr.pts);
    return true;
}

static int HevcDecodeSampleLocked() {
    if (!HevcReadSampleLocked()) {
        return 0;
    }
    int more = 1;
    int guard = 0;
    while (more && guard++ < 1000) {
        de265_error e = de265_decode(g_hevc.dec, &more);
        if (e != DE265_OK) {
            g_hevc.lastErr = static_cast<int>(e);
        }
        if (e == DE265_ERROR_WAITING_FOR_INPUT_DATA) {
            more = 0;
        }
    }
    return 1;
}

static void HevcConvert(const de265_image *img, int w, int h, std::vector<uint8_t> &out) {
    out.resize(static_cast<size_t>(w) * static_cast<size_t>(h) * 4);
    int sy = 0, scb = 0, scr = 0;
    const uint8_t *yp = de265_get_image_plane(img, 0, &sy);
    const uint8_t *cb = de265_get_image_plane(img, 1, &scb);
    const uint8_t *cr = de265_get_image_plane(img, 2, &scr);
    if (yp == nullptr || cb == nullptr || cr == nullptr) {
        return;
    }
    for (int y = 0; y < h; y++) {
        const uint8_t *yrow = yp + y * sy;
        const uint8_t *cborow = cb + (y >> 1) * scb;
        const uint8_t *crorow = cr + (y >> 1) * scr;
        uint8_t *orow = out.data() + static_cast<size_t>(y) * w * 4;
        for (int x = 0; x < w; x++) {
            int c = static_cast<int>(yrow[x]) - 16;
            int d = static_cast<int>(cborow[x >> 1]) - 128;
            int e = static_cast<int>(crorow[x >> 1]) - 128;
            int r = (298 * c + 409 * e + 128) >> 8;
            int g = (298 * c - 100 * d - 208 * e + 128) >> 8;
            int b = (298 * c + 516 * d + 128) >> 8;
            orow[x * 4] = static_cast<uint8_t>(r < 0 ? 0 : (r > 255 ? 255 : r));
            orow[x * 4 + 1] = static_cast<uint8_t>(g < 0 ? 0 : (g > 255 ? 255 : g));
            orow[x * 4 + 2] = static_cast<uint8_t>(b < 0 ? 0 : (b > 255 ? 255 : b));
            orow[x * 4 + 3] = 255;
        }
    }
}

static napi_value HevcOpen(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value args[1] = {nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    std::string path = argc > 0 ? GetStringArg(env, args[0]) : "";
    std::lock_guard<std::mutex> lock(g_hevcMutex);
    HevcCloseLocked();
    if (path.empty()) {
        return MakeString(env, "{\"ok\":false,\"error\":\"empty path\"}");
    }
    int fd = open(path.c_str(), O_RDONLY);
    if (fd < 0) {
        return MakeString(env, "{\"ok\":false,\"error\":\"open failed\"}");
    }
    off_t size = lseek(fd, 0, SEEK_END);
    lseek(fd, 0, SEEK_SET);
    OH_AVSource *source = OH_AVSource_CreateWithFD(fd, 0, static_cast<int64_t>(size));
    if (source == nullptr) {
        close(fd);
        return MakeString(env, "{\"ok\":false,\"error\":\"source failed\"}");
    }
    g_hevc.source = source;
    g_hevc.fd = fd;
    OH_AVFormat *sf = OH_AVSource_GetSourceFormat(source);
    int32_t count = 0;
    if (sf != nullptr) {
        OH_AVFormat_GetIntValue(sf, OH_MD_KEY_TRACK_COUNT, &count);
        OH_AVFormat_Destroy(sf);
    }
    int videoTrack = -1;
    std::string mime;
    OH_AVFormat *cfgFmt = nullptr;
    int32_t width = 0;
    int32_t height = 0;
    for (int32_t i = 0; i < count; i++) {
        OH_AVFormat *tf = OH_AVSource_GetTrackFormat(source, static_cast<uint32_t>(i));
        if (tf == nullptr) {
            continue;
        }
        int32_t type = 0;
        bool hasType = OH_AVFormat_GetIntValue(tf, OH_MD_KEY_TRACK_TYPE, &type);
        const char *m = nullptr;
        bool hasMime = OH_AVFormat_GetStringValue(tf, OH_MD_KEY_CODEC_MIME, &m);
        if ((!hasType || type == MEDIA_TYPE_VID) && hasMime && m != nullptr && strncmp(m, "video/", 6) == 0) {
            videoTrack = i;
            mime = m;
            OH_AVFormat_GetIntValue(tf, OH_MD_KEY_WIDTH, &width);
            OH_AVFormat_GetIntValue(tf, OH_MD_KEY_HEIGHT, &height);
            cfgFmt = tf;
            break;
        }
        OH_AVFormat_Destroy(tf);
    }
    if (videoTrack < 0 || cfgFmt == nullptr) {
        if (cfgFmt != nullptr) {
            OH_AVFormat_Destroy(cfgFmt);
        }
        HevcCloseLocked();
        return MakeString(env, "{\"ok\":false,\"error\":\"no hevc track\"}");
    }
    g_hevc.track = static_cast<uint32_t>(videoTrack);
    g_hevc.width = width;
    g_hevc.height = height;
    uint8_t *cfg = nullptr;
    size_t cfgSize = 0;
    if (OH_AVFormat_GetBuffer(cfgFmt, OH_MD_KEY_CODEC_CONFIG, &cfg, &cfgSize) && cfg != nullptr && cfgSize > 22) {
        static const char hexchars[] = "0123456789abcdef";
        size_t show = cfgSize < 48 ? cfgSize : 48;
        for (size_t i = 0; i < show; i++) {
            g_hevc.cfgHex.push_back(hexchars[(cfg[i] >> 4) & 0xF]);
            g_hevc.cfgHex.push_back(hexchars[cfg[i] & 0xF]);
        }
        if (cfgSize >= 4 && cfg[0] == 0 && cfg[1] == 0 && (cfg[2] == 1 || (cfg[2] == 0 && cfg[3] == 1))) {
            size_t pos = 0;
            while (pos + 3 < cfgSize) {
                size_t sc = tmp_hevc_start_code(cfg, cfgSize, pos);
                if (sc == static_cast<size_t>(-1)) {
                    break;
                }
                size_t nalStart = sc + (cfg[sc + 2] == 0 ? 4 : 3);
                if (nalStart >= cfgSize) {
                    break;
                }
                size_t next = tmp_hevc_start_code(cfg, cfgSize, nalStart);
                size_t nalEnd = next == static_cast<size_t>(-1) ? cfgSize : next;
                while (nalEnd > nalStart && cfg[nalEnd - 1] == 0) {
                    nalEnd--;
                }
                if (nalEnd > nalStart) {
                    g_hevc.params.emplace_back(cfg + nalStart, cfg + nalEnd);
                }
                if (next == static_cast<size_t>(-1)) {
                    break;
                }
                pos = next;
            }
        } else {
            int arrays = cfg[22];
            size_t pos = 23;
            for (int a = 0; a < arrays && pos + 3 <= cfgSize; a++) {
                int num = (static_cast<int>(cfg[pos + 1]) << 8) | static_cast<int>(cfg[pos + 2]);
                pos += 3;
                for (int n = 0; n < num && pos + 2 <= cfgSize; n++) {
                    int len = (static_cast<int>(cfg[pos]) << 8) | static_cast<int>(cfg[pos + 1]);
                    pos += 2;
                    if (pos + len > cfgSize) {
                        break;
                    }
                    g_hevc.params.emplace_back(cfg + pos, cfg + pos + len);
                    pos += len;
                }
            }
        }
    }
    OH_AVFormat_Destroy(cfgFmt);
    g_hevc.demuxer = OH_AVDemuxer_CreateWithSource(source);
    g_hevc.sample = OH_AVBuffer_Create(2 * 1024 * 1024);
    if (g_hevc.demuxer == nullptr || g_hevc.sample == nullptr) {
        HevcCloseLocked();
        return MakeString(env, "{\"ok\":false,\"error\":\"demuxer failed\"}");
    }
    OH_AVDemuxer_SelectTrackByID(g_hevc.demuxer, g_hevc.track);
    g_hevc.dec = de265_new_decoder();
    if (g_hevc.dec == nullptr) {
        HevcCloseLocked();
        return MakeString(env, "{\"ok\":false,\"error\":\"decoder failed\"}");
    }
    HevcPushParamsLocked();
    g_hevc.eof = false;
    g_hevc.failed = false;
    g_hevc.lastPts = 0;
    return MakeString(env, "{\"ok\":true,\"width\":" + std::to_string(width) +
                           ",\"height\":" + std::to_string(height) +
                           ",\"track\":" + std::to_string(videoTrack) + "}");
}

static napi_value HevcInfo(napi_env env, napi_callback_info info) {
    std::lock_guard<std::mutex> lock(g_hevcMutex);
    return MakeString(env, "{\"width\":" + std::to_string(g_hevc.width) +
                           ",\"height\":" + std::to_string(g_hevc.height) +
                           ",\"pts\":" + std::to_string(g_hevc.lastPts) +
                           ",\"params\":" + std::to_string(g_hevc.params.size()) +
                           ",\"eof\":" + std::string(g_hevc.eof ? "true" : "false") +
                           ",\"samples\":" + std::to_string(g_hevc.samples) +
                           ",\"pics\":" + std::to_string(g_hevc.pics) +
                           ",\"err\":" + std::to_string(g_hevc.lastErr) + "}");
}

static napi_value HevcReadFrame(napi_env env, napi_callback_info info) {
    std::lock_guard<std::mutex> lock(g_hevcMutex);
    napi_value nullv = nullptr;
    napi_get_null(env, &nullv);
    if (g_hevc.dec == nullptr) {
        return nullv;
    }
    int guard = 0;
    while (guard++ < 30) {
        const de265_image *img = de265_get_next_picture(g_hevc.dec);
        if (img != nullptr) {
            int w = de265_get_image_width(img, 0);
            int h = de265_get_image_height(img, 0);
            if (w > 0 && h > 0) {
                g_hevc.width = w;
                g_hevc.height = h;
                g_hevc.pics++;
                g_hevc.lastPts = de265_get_image_PTS(img);
                std::vector<uint8_t> rgba;
                HevcConvert(img, w, h, rgba);
                napi_value ab = nullptr;
                void *data = nullptr;
                napi_create_arraybuffer(env, rgba.size(), &data, &ab);
                if (data != nullptr && !rgba.empty()) {
                    memcpy(data, rgba.data(), rgba.size());
                }
                de265_release_next_picture(g_hevc.dec);
                return ab;
            }
            de265_release_next_picture(g_hevc.dec);
        }
        if (g_hevc.eof) {
            int more = 1;
            int loops = 0;
            while (more && loops++ < 100) {
                de265_error e = de265_decode(g_hevc.dec, &more);
                if (e == DE265_ERROR_WAITING_FOR_INPUT_DATA) {
                    break;
                }
            }
            const de265_image *again = de265_get_next_picture(g_hevc.dec);
            if (again != nullptr) {
                int w = de265_get_image_width(again, 0);
                int h = de265_get_image_height(again, 0);
                g_hevc.lastPts = de265_get_image_PTS(again);
                if (w > 0 && h > 0) {
                    g_hevc.width = w;
                    g_hevc.height = h;
                    std::vector<uint8_t> rgba;
                    HevcConvert(again, w, h, rgba);
                    napi_value ab = nullptr;
                    void *data = nullptr;
                    napi_create_arraybuffer(env, rgba.size(), &data, &ab);
                    if (data != nullptr && !rgba.empty()) {
                        memcpy(data, rgba.data(), rgba.size());
                    }
                    de265_release_next_picture(g_hevc.dec);
                    return ab;
                }
                de265_release_next_picture(g_hevc.dec);
            }
            return nullv;
        }
        if (!HevcDecodeSampleLocked()) {
            int more = 0;
            de265_error e = de265_decode(g_hevc.dec, &more);
            (void)e;
        }
    }
    return nullv;
}

static napi_value HevcSeek(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value args[1] = {nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    int64_t ms = 0;
    if (argc > 0) {
        napi_get_value_int64(env, args[0], &ms);
    }
    std::lock_guard<std::mutex> lock(g_hevcMutex);
    if (g_hevc.dec == nullptr || g_hevc.demuxer == nullptr) {
        return MakeString(env, "{\"ok\":false}");
    }
    de265_reset(g_hevc.dec);
    HevcPushParamsLocked();
    OH_AVDemuxer_SeekToTime(g_hevc.demuxer, static_cast<int64_t>(ms), SEEK_MODE_PREVIOUS_SYNC);
    g_hevc.eof = false;
    return MakeString(env, "{\"ok\":true}");
}

static napi_value HevcClose(napi_env env, napi_callback_info info) {
    std::lock_guard<std::mutex> lock(g_hevcMutex);
    HevcCloseLocked();
    napi_value undefined = nullptr;
    napi_get_undefined(env, &undefined);
    return undefined;
}

static napi_value ProbeVideoCodec(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value args[1] = {nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    std::string mime = argc > 0 ? GetStringArg(env, args[0]) : "video/hevc";
    OH_AVCapability *cap = OH_AVCodec_GetCapability(mime.c_str(), false);
    if (cap == nullptr) {
        return MakeString(env, "none");
    }
    std::string name = OH_AVCapability_GetName(cap);
    return MakeString(env, name + (OH_AVCapability_IsHardware(cap) ? " hw" : " sw"));
}

static napi_value ClearCache(napi_env env, napi_callback_info info) {
    std::lock_guard<std::mutex> lock(g_cacheMutex);
    std::vector<int16_t>().swap(g_pcm);
    g_sampleRate = 0;
    g_channels = 0;
    napi_value undefined = nullptr;
    napi_get_undefined(env, &undefined);
    return undefined;
}

EXTERN_C_START
static napi_value Init(napi_env env, napi_value exports) {
    napi_property_descriptor desc[] = {
        {"decodeAudio", nullptr, DecodeAudio, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"decodeAudioCached", nullptr, DecodeAudioCached, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"readPcm", nullptr, ReadPcm, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"getPcmInfo", nullptr, GetPcmInfo, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"probeVideoCodec", nullptr, ProbeVideoCodec, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"hevcOpen", nullptr, HevcOpen, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"hevcInfo", nullptr, HevcInfo, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"hevcReadFrame", nullptr, HevcReadFrame, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"hevcSeek", nullptr, HevcSeek, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"hevcClose", nullptr, HevcClose, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"clearCache", nullptr, ClearCache, nullptr, nullptr, nullptr, napi_default, nullptr}
    };
    napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
    return exports;
}
EXTERN_C_END

static napi_module demoModule = {
    1,
    0,
    nullptr,
    Init,
    "mbcdsp",
    nullptr,
    {0}
};
extern "C" __attribute__((constructor)) void RegisterModule(void) {
    napi_module_register(&demoModule);
}
