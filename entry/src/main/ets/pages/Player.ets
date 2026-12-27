import { router } from '@kit.ArkUI';
import { media } from '@kit.MediaKit';
import { common, wantAgent, WantAgent } from '@kit.AbilityKit';
import { avSession } from '@kit.AVSessionKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { audio } from '@kit.AudioKit';
import { image } from '@kit.ImageKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { AppLog } from '../common/AppLog';
import { isAudio, isVideo, listFiles } from '../common/FsUtil';
import { errText } from '../common/Errors';
import { tr } from '../common/I18n';
import { CrownScroller } from '../common/CrownScroller';
import { designBiquad, EqBiquadCoeffs, EqProcessor } from '../common/BiquadEq';
import { getDspBufferSize, getPlayMode, setPlayMode } from '../common/Prefs';
import { markTrackPlayed, modeLabelKey, pickShuffle, PLAY_MODE_LIST, PLAY_MODE_OFF, PLAY_MODE_SHUFFLE, PLAY_MODE_SINGLE, PLAY_MODES } from '../common/PlayMode';
import { isDspStarted, setDspStarted } from '../common/DspState';
import { EQ_FILTER_TYPES, EqConfig, EqFilter, eqTypeLabelKey, loadEqConfig, saveEqConfig } from '../common/EqModel';
import dsp from 'libmbcdsp.so';

interface HevcOpenResult {
  ok: boolean;
  width?: number;
  height?: number;
  track?: number;
  error?: string;
}

interface HevcInfoResult {
  width: number;
  height: number;
  pts: number;
}

interface PlayerParams {
  path: string;
  name: string;
  size: number;
}

interface DspInfo {
  ok: boolean;
  sampleRate?: number;
  channels?: number;
  frames?: number;
  error?: string;
  cached?: boolean;
  stored?: boolean;
}

function makeRange(n: number): string[] {
  const out: string[] = [];
  for (let i = 0; i < n; i++) {
    out.push(`${i}`);
  }
  return out;
}

const TIMER_HOURS: string[] = makeRange(24);
const TIMER_MINUTES: string[] = makeRange(60);

const KEYPAD_KEYS: string[] = [
  '1', '2', '3', 'del',
  '4', '5', '6', 'ac',
  '7', '8', '9', '.',
  '-', '0', 'cancel', 'ok'
];

@Entry
@Component
struct Player {
  @StorageLink('mbcdocsLang') lang: string = 'zh';
  @State fileName: string = '';
  @State mediaKind: string = 'audio';
  @State playerPhase: string = 'loading';
  @State currentMs: number = 0;
  @State totalMs: number = 0;
  @State errorMsg: string = '';
  @State eqVisible: boolean = false;
  @State eqEnabled: boolean = true;
  @State eqFilters: EqFilter[] = [];
  @State eqEditId: number = -1;
  @State editType: string = 'peaking';
  @State editFreq: string = '1000';
  @State editGain: string = '0';
  @State editQ: string = '1';
  @State editEnabled: boolean = true;
  @State dspState: string = 'none';
  @State dspDelay: number = 256;
  @State paramVisible: boolean = false;
  @State paramKind: string = 'freq';
  @State paramNumber: string = '1000';
  @State paramSliderValue: number = 1000;
  @State keypadVisible: boolean = false;
  @State keypadText: string = '';
  @State typeVisible: boolean = false;
  @State loopVisible: boolean = false;
  @State playMode: string = 'off';
  @State timerVisible: boolean = false;
  @State timerHour: number = 0;
  @State timerMinute: number = 30;
  @State timerActive: boolean = false;
  @State hevcFrame: image.PixelMap | null = null;
  private hevcMode: boolean = false;
  private hevcTrack: number = -1;
  private hevcTimer: number = -1;
  private hevcLastPts: number = 0;
  private hevcLastRenderAt: number = 0;
  private timerHandle: number = -1;
  private timerEnd: number = 0;
  private playlist: string[] = [];
  private playMarked: boolean = false;
  private eqCanvasSettings: RenderingContextSettings = new RenderingContextSettings(true);
  private eqCanvasCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.eqCanvasSettings);
  private dspSampleRate: number = 0;
  private dspChannels: number = 0;
  private dspFrames: number = 0;
  private fullPath: string = '';
  private avPlayer: media.AVPlayer | null = null;
  private fileFd: number = -1;
  private disposed: boolean = false;
  private surfaceAttempts: number = 0;
  private lastSeekAt: number = 0;
  private nextEqId: number = 1;
  private touchStartX: number = 0;
  private touchStartY: number = 0;
  private eqProc: EqProcessor = new EqProcessor();
  private renderer: audio.AudioRenderer | null = null;
  private rendererRunning: boolean = false;
  private rendererCreating: boolean = false;
  private pendingDspPlay: boolean = false;
  private pcmRing: Int16Array = new Int16Array(0);
  private ringRead: number = 0;
  private ringWrite: number = 0;
  private ringFill: number = 0;
  private pcmEnded: boolean = false;
  private finishTimer: number = -1;
  private delayTimer: number = -1;
  private avSessionObj: avSession.AVSession | null = null;
  private bgRunning: boolean = false;
  private pcmFramePos: number = 0;
  private pcmBufferFrames: number = 256;
  private xcController: XComponentController = new XComponentController();
  private eqScroller: Scroller = new Scroller();
  private eqEditScroller: Scroller = new Scroller();
  private eqCrown: CrownScroller = new CrownScroller(this.eqScroller);

  aboutToAppear(): void {
    try {
      const p = router.getParams() as PlayerParams;
      if (p === undefined || p === null) {
        this.setError(tr(this.lang, 'no_params'));
        return;
      }
      this.fileName = p.name;
      this.fullPath = p.path;
      this.mediaKind = isVideo(p.name) ? 'video' : 'audio';
      this.playerPhase = 'loading';
      if (this.mediaKind === 'video') {
        try {
          const hr = JSON.parse(dsp.hevcOpen(this.fullPath)) as HevcOpenResult;
          this.hevcMode = hr.ok === true;
          if (hr.track !== undefined) {
            this.hevcTrack = hr.track;
          }
          if (this.hevcMode) {
            dsp.hevcClose();
          }
        } catch (e) {
          this.hevcMode = false;
        }
      }
      this.pcmBufferFrames = getDspBufferSize();
      this.dspDelay = this.pcmBufferFrames;
      this.playMode = getPlayMode();
      if (this.mediaKind === 'audio') {
        this.loadPlaylist();
      }
      this.loadEq();
      this.syncEq();
      this.delayTimer = setInterval(() => {
        const d = Math.max(0, this.ringCap() - this.ringFill);
        if (d !== this.dspDelay) {
          this.dspDelay = d;
        }
      }, 100);
      this.openAndCreate();
      setTimeout(() => {
        this.focusSlider();
      }, 400);
    } catch (e) {
      this.setError(errText(e));
    }
  }

  onPageShow(): void {
    setTimeout(() => {
      this.focusSlider();
    }, 300);
  }

  onPageHide(): void {
    if (this.mediaKind !== 'video') {
      return;
    }
    const p = this.avPlayer;
    if (p !== null && this.playerPhase === 'playing') {
      try {
        p.pause().catch((err: Object) => {
        });
      } catch (e) {
      }
    }
  }

  aboutToDisappear(): void {
    this.disposed = true;
    this.eqCrown.stopFling();
    if (this.delayTimer >= 0) {
      clearInterval(this.delayTimer);
      this.delayTimer = -1;
    }
    if (this.timerHandle >= 0) {
      clearInterval(this.timerHandle);
      this.timerHandle = -1;
    }
    if (this.hevcTimer >= 0) {
      clearInterval(this.hevcTimer);
      this.hevcTimer = -1;
    }
    if (this.hevcMode) {
      try {
        dsp.hevcClose();
      } catch (e) {
      }
    }
    this.stopBackgroundAudio();
    const sess = this.avSessionObj;
    this.avSessionObj = null;
    if (sess !== null) {
      try {
        sess.destroy().catch((err: Object) => {
        });
      } catch (e) {
      }
    }
    if (this.finishTimer >= 0) {
      clearTimeout(this.finishTimer);
      this.finishTimer = -1;
    }
    const r = this.renderer;
    this.renderer = null;
    this.rendererRunning = false;
    if (r !== null) {
      try {
        r.release().catch((err: Object) => {
        });
      } catch (e) {
      }
    }
    try {
      dsp.clearCache();
    } catch (e) {
    }
    this.dspState = 'none';
    const p = this.avPlayer;
    this.avPlayer = null;
    if (p !== null) {
      try {
        p.release().then(() => {
          this.closeFile();
        }).catch((err: Object) => {
          this.closeFile();
        });
      } catch (e) {
        this.closeFile();
      }
    } else {
      this.closeFile();
    }
    AppLog.instance().add('MEDIA', `close ${this.fileName}`);
  }

  private focusSlider(): void {
    try {
      this.getUIContext().getFocusController().requestFocus('playerSlider');
    } catch (err) {
    }
  }

  private loadEq(): void {
    const cfg: EqConfig = loadEqConfig();
    this.eqEnabled = cfg.enabled;
    this.eqFilters = cfg.filters;
    this.nextEqId = 1;
    for (const f of this.eqFilters) {
      if (f.id >= this.nextEqId) {
        this.nextEqId = f.id + 1;
      }
    }
    if (this.eqFilters.length > 0) {
      setDspStarted();
    }
  }

  private persistEq(): void {
    const cfg: EqConfig = { enabled: this.eqEnabled, filters: this.eqFilters };
    saveEqConfig(cfg);
  }

  private syncEq(): void {
    this.eqProc.setConfig(this.eqEnabled, this.eqFilters, this.dspSampleRate > 0 ? this.dspSampleRate : 48000);
  }

  private paramLabel(): string {
    if (this.paramKind === 'freq') {
      return tr(this.lang, 'eq_freq');
    }
    if (this.paramKind === 'gain') {
      return tr(this.lang, 'eq_gain');
    }
    return tr(this.lang, 'eq_q');
  }

  private paramMin(): number {
    if (this.paramKind === 'freq' || this.paramKind === 'q') {
      return 0;
    }
    return -18;
  }

  private paramMax(): number {
    if (this.paramKind === 'freq' || this.paramKind === 'q') {
      return 1000;
    }
    return 18;
  }

  private paramStep(): number {
    if (this.paramKind === 'freq' || this.paramKind === 'q') {
      return 1;
    }
    return 0.5;
  }

  private sliderToParamValue(kind: string, value: number): number {
    if (kind === 'freq') {
      return 20 * Math.pow(1000, value / 1000);
    }
    if (kind === 'q') {
      return 0.1 * Math.pow(200, value / 1000);
    }
    return value;
  }

  private paramToSlider(kind: string, value: number): number {
    if (kind === 'freq') {
      let f = value;
      if (f < 20) {
        f = 20;
      }
      if (f > 20000) {
        f = 20000;
      }
      return 1000 * Math.log(f / 20) / Math.log(1000);
    }
    if (kind === 'q') {
      let q = value;
      if (q < 0.1) {
        q = 0.1;
      }
      if (q > 20) {
        q = 20;
      }
      return 1000 * Math.log(q / 0.1) / Math.log(200);
    }
    return value;
  }

  private normalizeParam(kind: string, value: number): number {
    let v = value;
    if (kind === 'freq') {
      if (v !== v) {
        v = 1000;
      }
      if (v < 20) {
        v = 20;
      }
      if (v > 20000) {
        v = 20000;
      }
      return Math.round(v);
    }
    if (kind === 'gain') {
      if (v !== v) {
        v = 0;
      }
      if (v < -18) {
        v = -18;
      }
      if (v > 18) {
        v = 18;
      }
      return Math.round(v * 10) / 10;
    }
    if (v !== v) {
      v = 1;
    }
    if (v < 0.1) {
      v = 0.1;
    }
    if (v > 20) {
      v = 20;
    }
    return Math.round(v * 100) / 100;
  }

  private formatParam(kind: string, value: number): string {
    if (kind === 'freq') {
      return `${Math.round(value)}`;
    }
    if (kind === 'gain') {
      return `${Math.round(value * 10) / 10}`;
    }
    return `${Math.round(value *100) / 100}`;
  }

  private paramDisplay(): string {
    if (this.paramKind === 'freq') {
      return `${this.paramNumber} Hz`;
    }
    if (this.paramKind === 'gain') {
      return `${this.paramNumber} dB`;
    }
    return this.paramNumber;
  }

  private openParamEditor(kind: string): void {
    this.paramKind = kind;
    let v = 1000;
    if (kind === 'freq') {
      v = Number(this.editFreq);
    } else if (kind === 'gain') {
      v = Number(this.editGain);
    } else {
      v = Number(this.editQ);
    }
    v = this.normalizeParam(kind, v);
    this.paramSliderValue = this.paramToSlider(kind, v);
    this.paramNumber = this.formatParam(kind, v);
    this.paramVisible = true;
    this.keypadVisible = false;
  }

  private setParamState(kind: string, value: number): void {
    const v = this.normalizeParam(kind, value);
    const s = this.formatParam(kind, v);
    this.paramSliderValue = this.paramToSlider(kind, v);
    this.paramNumber = s;
    if (kind === 'freq') {
      this.editFreq = s;
    } else if (kind === 'gain') {
      this.editGain = s;
    } else {
      this.editQ = s;
    }
    this.commitEqEdit();
    this.drawEqCurve();
  }

  private closeParamEditor(): void {
    this.paramVisible = false;
    this.keypadVisible = false;
  }

  private openKeypad(): void {
    this.keypadText = this.paramNumber;
    this.keypadVisible = true;
  }

  private keypadPress(key: string): void {
    if (key === 'del') {
      if (this.keypadText.length > 0) {
        this.keypadText = this.keypadText.substring(0, this.keypadText.length - 1);
      }
      return;
    }
    if (key === 'ac') {
      this.keypadText = '';
      return;
    }
    if (key === 'cancel') {
      this.keypadVisible = false;
      return;
    }
    if (key === 'ok') {
      const v = Number(this.keypadText);
      this.keypadVisible = false;
      this.setParamState(this.paramKind, v);
      return;
    }
    if (key === '.') {
      if (this.keypadText.indexOf('.') >= 0) {
        return;
      }
      this.keypadText += '.';
      return;
    }
    if (key === '-') {
      if (this.keypadText.length === 0) {
        this.keypadText = '-';
      }
      return;
    }
    if (this.keypadText.length < 10) {
      this.keypadText += key;
    }
  }

  private keypadLabel(key: string): string {
    if (key === 'del') {
      return tr(this.lang, 'eq_key_delete');
    }
    if (key === 'ac') {
      return tr(this.lang, 'eq_key_ac');
    }
    if (key === 'cancel') {
      return tr(this.lang, 'eq_key_cancel');
    }
    if (key === 'ok') {
      return tr(this.lang, 'eq_key_ok');
    }
    return key;
  }

  private biquadMagnitude(c: EqBiquadCoeffs, f: number, sr: number): number {
    const w = 2 * Math.PI * f / sr;
    const c1 = Math.cos(w);
    const s1 = -Math.sin(w);
    const c2 = Math.cos(2 * w);
    const s2 = -Math.sin(2 * w);
    const nr = c.b0 + c.b1 * c1 + c.b2 * c2;
    const ni = c.b1 * s1 + c.b2 * s2;
    const dr = 1 + c.a1 * c1 + c.a2 * c2;
    const di = c.a1 * s1 + c.a2 * s2;
    const den = dr * dr + di * di;
    if (den <= 1e-18) {
      return 0;
    }
    const mag2 = (nr * nr + ni * ni) / den;
    return 10 * Math.log10(Math.max(mag2, 1e-12));
  }

  private drawEqCurve(): void {
    try {
      const ctx = this.eqCanvasCtx;
      const w = ctx.width;
      const h = ctx.height;
      if (w <= 0 || h <= 0) {
        return;
      }
      ctx.clearRect(0, 0, w, h);
      const filters: EqFilter[] = [];
      for (const f of this.eqFilters) {
        if (f.enabled) {
          filters.push(f);
        }
      }
      const coeffs: EqBiquadCoeffs[] = [];
      for (const f of filters) {
        coeffs.push(designBiquad(f.type, f.freq, f.gain, f.q, 48000));
      }
      ctx.strokeStyle = '#4CD964';
      ctx.lineWidth = 2;
      ctx.beginPath();
      const points = 160;
      for (let i = 0; i < points; i++) {
        const t = i / (points - 1);
        const freq = 20 * Math.pow(8000 / 20, t);
        let db = 0;
        for (const c of coeffs) {
          db += this.biquadMagnitude(c, freq, 48000);
        }
        let y = h / 2 - (db / 18) * (h / 2);
        if (y < 0) {
          y = 0;
        }
        if (y > h) {
          y = h;
        }
        const x = t * w;
        if (i === 0) {
          ctx.moveTo(x, y);
        } else {
          ctx.lineTo(x, y);
        }
      }
      ctx.stroke();
    } catch (e) {
    }
  }

  private loadPlaylist(): void {
    const slash = this.fullPath.lastIndexOf('/');
    if (slash <= 0) {
      this.playlist = [this.fullPath];
      return;
    }
    const dir = this.fullPath.substring(0, slash);
    const list: string[] = [];
    try {
      const files = listFiles(dir);
      for (const f of files) {
        if (isAudio(f.name)) {
          list.push(dir + '/' + f.name);
        }
      }
    } catch (e) {
    }
    if (list.indexOf(this.fullPath) < 0) {
      list.unshift(this.fullPath);
    }
    this.playlist = list;
  }

  private openTimer(): void {
    this.timerHour = 0;
    this.timerMinute = 30;
    this.timerVisible = true;
  }

  private startTimer(): void {
    if (this.timerHandle >= 0) {
      clearInterval(this.timerHandle);
      this.timerHandle = -1;
    }
    const totalMs = (this.timerHour * 60 + this.timerMinute) * 60 * 1000;
    if (totalMs <= 0) {
      this.timerVisible = false;
      return;
    }
    this.timerVisible = false;
    this.timerActive = true;
    this.timerEnd = Date.now() + totalMs;
    this.timerHandle = setInterval(() => {
      if (Date.now() >= this.timerEnd) {
        this.fireTimer();
      }
    }, 1000);
  }

  private stopTimer(): void {
    if (this.timerHandle >= 0) {
      clearInterval(this.timerHandle);
      this.timerHandle = -1;
    }
    this.timerActive = false;
  }

  private fireTimer(): void {
    this.stopTimer();
    const p = this.avPlayer;
    if (p !== null && this.playerPhase === 'playing') {
      try {
        p.pause().catch((err: Object) => {
        });
      } catch (e) {
      }
    }
    this.pauseRenderer();
    this.setAvPlayback(false);
  }

  private selectPlayMode(mode: string): void {
    this.playMode = mode;
    setPlayMode(mode);
    this.loopVisible = false;
  }

  private gotoNext(): void {
    this.pauseRenderer();
    if (this.mediaKind !== 'audio') {
      return;
    }
    let next = '';
    if (this.playMode === PLAY_MODE_SINGLE) {
      next = this.fullPath;
    } else if (this.playMode === PLAY_MODE_LIST) {
      if (this.playlist.length > 0) {
        const i = this.playlist.indexOf(this.fullPath);
        next = this.playlist[(i + 1) % this.playlist.length];
      }
    } else if (this.playMode === PLAY_MODE_SHUFFLE) {
      next = pickShuffle(this.playlist);
    }
    if (next === '') {
      return;
    }
    const slash = next.lastIndexOf('/');
    const name = slash >= 0 ? next.substring(slash + 1) : next;
    try {
      router.replaceUrl({ url: 'pages/Player', params: { path: next, name: name, size: 0 } }).catch((e: Object) => {
      });
    } catch (e) {
    }
  }

  private ringCap(): number {
    return this.pcmBufferFrames > 0 ? this.pcmBufferFrames : 256;
  }

  private updateDelay(): void {
    const d = Math.max(0, this.ringCap() - this.ringFill);
    if (d !== this.dspDelay) {
      this.dspDelay = d;
    }
  }

  private resetRing(): void {
    const cap = this.ringCap();
    const ch = this.dspChannels > 0 ? this.dspChannels : 1;
    if (this.pcmRing.length !== cap * ch) {
      this.pcmRing = new Int16Array(cap * ch);
    }
    this.ringRead = 0;
    this.ringWrite = 0;
    this.ringFill = 0;
    this.pcmEnded = false;
    this.updateDelay();
  }

  private fillRing(): void {
    const ch = this.dspChannels;
    if (ch <= 0) {
      return;
    }
    const cap = this.ringCap();
    while (this.ringFill < cap && !this.pcmEnded) {
      const want = cap - this.ringFill;
      const chunk = dsp.readPcm(this.pcmFramePos, want);
      const frames = Math.floor(chunk.byteLength / (2 * ch));
      if (frames <= 0) {
        this.pcmEnded = true;
        break;
      }
      this.eqProc.processS16(chunk, ch);
      const src = new Int16Array(chunk);
      const first = Math.min(frames, cap - this.ringWrite);
      this.pcmRing.set(src.subarray(0, first * ch), this.ringWrite * ch);
      if (first < frames) {
        this.pcmRing.set(src.subarray(first * ch, frames * ch), 0);
      }
      this.ringWrite = (this.ringWrite + frames) % cap;
      this.ringFill += frames;
      this.pcmFramePos += frames;
      if (frames < want) {
        this.pcmEnded = true;
      }
    }
    this.updateDelay();
  }

  private consumeRing(outFrames: number, out: Uint8Array, baseFrames: number): number {
    const ch = this.dspChannels;
    if (ch <= 0) {
      return 0;
    }
    const cap = this.ringCap();
    let copied = 0;
    const bytes = new Uint8Array(this.pcmRing.buffer);
    while (copied < outFrames && this.ringFill > 0) {
      const n = Math.min(outFrames - copied, this.ringFill, cap - this.ringRead);
      const startByte = this.ringRead * ch * 2;
      out.set(bytes.subarray(startByte, startByte + n * ch * 2), (baseFrames + copied) * ch * 2);
      copied += n;
      this.ringRead = (this.ringRead + n) % cap;
      this.ringFill -= n;
    }
    this.updateDelay();
    return copied;
  }

  private fillPcm(data: ArrayBuffer): void {
    const ch = this.dspChannels;
    if (ch <= 0 || this.disposed) {
      return;
    }
    const out = new Uint8Array(data);
    const frames = Math.floor(out.byteLength / (2 * ch));
    let written = 0;
    while (written < frames) {
      if (this.ringFill === 0) {
        if (this.pcmEnded) {
          break;
        }
        this.fillRing();
        if (this.ringFill === 0) {
          break;
        }
      }
      const n = this.consumeRing(Math.min(frames - written, this.ringFill), out, written);
      if (n <= 0) {
        break;
      }
      written += n;
    }
    if (written < frames) {
      for (let i = written * ch * 2; i < out.byteLength; i++) {
        out[i] = 0;
      }
    }
  }

  private setupRenderer(): void {
    if (this.renderer !== null || this.rendererCreating || this.dspState !== 'ready' || this.disposed) {
      return;
    }
    if (this.dspSampleRate <= 0 || this.dspChannels <= 0) {
      return;
    }
    this.rendererCreating = true;
    const streamInfo: audio.AudioStreamInfo = {
      samplingRate: this.dspSampleRate as audio.AudioSamplingRate,
      channels: this.dspChannels === 1 ? audio.AudioChannel.CHANNEL_1 : audio.AudioChannel.CHANNEL_2,
      sampleFormat: audio.AudioSampleFormat.SAMPLE_FORMAT_S16LE,
      encodingType: audio.AudioEncodingType.ENCODING_TYPE_RAW
    };
    const rendererInfo: audio.AudioRendererInfo = {
      usage: audio.StreamUsage.STREAM_USAGE_MUSIC,
      rendererFlags: 0
    };
    const options: audio.AudioRendererOptions = {
      streamInfo: streamInfo,
      rendererInfo: rendererInfo
    };
    audio.createAudioRenderer(options).then((r: audio.AudioRenderer) => {
      this.rendererCreating = false;
      if (this.disposed) {
        r.release().catch((err: Object) => {
        });
        return;
      }
      this.renderer = r;
      r.on('writeData', (data: ArrayBuffer) => {
        this.fillPcm(data);
        return audio.AudioDataCallbackResult.VALID;
      });
      this.syncEq();
      this.startRenderer();
    }).catch((err: Object) => {
      this.rendererCreating = false;
      this.unmuteAv();
      AppLog.instance().add('DSP', `renderer create failed: ${errText(err)}`);
    });
  }

  private unmuteAv(): void {
    const p = this.avPlayer;
    if (p !== null) {
      try {
        p.setMediaMuted(media.MediaType.MEDIA_TYPE_AUD, false);
      } catch (e) {
      }
    }
  }

  private startRenderer(): void {
    const r = this.renderer;
    if (r === null || this.rendererRunning || this.playerPhase !== 'playing' || this.dspState !== 'ready') {
      return;
    }
    if (this.dspSampleRate > 0) {
      this.pcmFramePos = Math.max(0, Math.floor(this.currentMs * this.dspSampleRate / 1000));
    }
    if (this.finishTimer >= 0) {
      clearTimeout(this.finishTimer);
      this.finishTimer = -1;
    }
    this.eqProc.reset();
    this.resetRing();
    this.fillRing();
    this.rendererRunning = true;
    r.start().then(() => {
      AppLog.instance().add('DSP', `renderer started at ${this.currentMs}ms`);
    }).catch((err: Object) => {
      this.rendererRunning = false;
      this.unmuteAv();
      AppLog.instance().add('DSP', `renderer start failed: ${errText(err)}`);
    });
  }

  private pauseRenderer(): void {
    if (this.finishTimer >= 0) {
      clearTimeout(this.finishTimer);
      this.finishTimer = -1;
    }
    this.resetRing();
    this.stopBackgroundAudio();
    const r = this.renderer;
    if (r === null || !this.rendererRunning) {
      return;
    }
    this.rendererRunning = false;
    r.flush().catch((err: Object) => {
    });
    r.pause().catch((err: Object) => {
    });
  }

  private startBackgroundAudio(): void {
    if (this.mediaKind !== 'audio' || this.bgRunning) {
      return;
    }
    const ctx = getContext(this) as common.UIAbilityContext;
    this.startBgTask(ctx);
    if (this.avSessionObj !== null) {
      return;
    }
    avSession.createAVSession(ctx, 'mbcdocsAudio', 'audio').then((s: avSession.AVSession) => {
      this.avSessionObj = s;
      const md: avSession.AVMetadata = { assetId: 'mbcdocs', title: this.fileName, artist: 'mbcdocs' };
      s.setAVMetadata(md).catch((err: Object) => {
      });
      s.on('play', () => {
        if (this.playerPhase !== 'playing') {
          this.togglePlay();
        }
      });
      s.on('pause', () => {
        if (this.playerPhase === 'playing') {
          this.togglePlay();
        }
      });
      s.activate().then(() => {
        this.setAvPlayback(true);
        this.startBgTask(ctx);
      }).catch((err: Object) => {
        AppLog.instance().add('DSP', `avsession activate failed: ${errText(err)}`);
        this.startBgTask(ctx);
      });
    }).catch((err: Object) => {
      AppLog.instance().add('DSP', `avsession create failed: ${errText(err)}`);
    });
  }

  private setAvPlayback(playing: boolean): void {
    const s = this.avSessionObj;
    if (s === null) {
      return;
    }
    try {
      const st: avSession.AVPlaybackState = {
        state: playing ? avSession.PlaybackState.PLAYBACK_STATE_PLAY : avSession.PlaybackState.PLAYBACK_STATE_PAUSE,
        position: { elapsedTime: this.currentMs, updateTime: Date.now() }
      };
      s.setAVPlaybackState(st).catch((err: Object) => {
      });
    } catch (e) {
    }
  }

  private startBgTask(ctx: common.UIAbilityContext): void {
    if (this.bgRunning) {
      return;
    }
    try {
      const info: wantAgent.WantAgentInfo = {
        wants: [{ bundleName: ctx.abilityInfo.bundleName, abilityName: ctx.abilityInfo.name }],
        actionType: wantAgent.OperationType.START_ABILITY,
        requestCode: 0,
        actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
      };
      wantAgent.getWantAgent(info).then((w: WantAgent) => {
        const modes: string[] = ['audioPlayback'];
        return backgroundTaskManager.startBackgroundRunning(ctx, modes, w);
      }).then((res: backgroundTaskManager.ContinuousTaskNotification) => {
        this.bgRunning = true;
        AppLog.instance().add('DSP', 'background task started');
      }).catch((err: Object) => {
        AppLog.instance().add('DSP', `background task failed: ${errText(err)}`);
      });
    } catch (e) {
      AppLog.instance().add('DSP', `background task error: ${errText(e)}`);
    }
  }

  private stopBackgroundAudio(): void {
    if (!this.bgRunning) {
      return;
    }
    this.bgRunning = false;
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      backgroundTaskManager.stopBackgroundRunning(ctx).catch((err: Object) => {
      });
    } catch (e) {
    }
  }

  private scheduleEndDrain(): void {
    if (this.finishTimer >= 0) {
      clearTimeout(this.finishTimer);
    }
    const rate = this.dspSampleRate > 0 ? this.dspSampleRate : 48000;
    const ms = Math.ceil(this.ringCap() * 1000 / rate) + 80;
    this.finishTimer = setTimeout(() => {
      this.finishTimer = -1;
      if (this.mediaKind === 'audio' && this.playMode !== PLAY_MODE_OFF) {
        this.gotoNext();
      } else {
        this.pauseRenderer();
      }
    }, ms);
  }

  private toggleEqPanel(): void {
    this.eqVisible = !this.eqVisible;
    this.eqEditId = -1;
    if (this.eqVisible) {
      if (this.eqFilters.length > 0) {
        this.triggerDecode();
      }
      setTimeout(() => {
        try {
          this.getUIContext().getFocusController().requestFocus('eqList');
        } catch (err) {
        }
        this.drawEqCurve();
      }, 100);
    } else {
      this.eqCrown.stopFling();
      this.focusSlider();
    }
  }

  private eqTypeName(type: string): string {
    return tr(this.lang, eqTypeLabelKey(type));
  }

  private editFilter(id: number): void {
    for (const f of this.eqFilters) {
      if (f.id === id) {
        this.eqEditId = id;
        this.editType = f.type;
        this.editFreq = `${Math.round(f.freq)}`;
        this.editGain = `${Math.round(f.gain * 10) / 10}`;
        this.editQ = `${Math.round(f.q * 100) / 100}`;
        this.editEnabled = f.enabled;
        setTimeout(() => {
          this.drawEqCurve();
        }, 80);
        return;
      }
    }
  }

  private addEqFilter(): void {
    const first = this.eqFilters.length === 0;
    const id = this.nextEqId;
    this.nextEqId = id + 1;
    const f: EqFilter = { id: id, type: 'peaking', freq: 1000, gain: 0, q: 1, enabled: true };
    this.eqFilters = this.eqFilters.concat([f]);
    this.persistEq();
    this.editFilter(id);
    if (first) {
      this.triggerDecode();
    }
  }

  private cachePath(): string {
    const ctx = getContext(this) as common.UIAbilityContext;
    const s = this.fullPath;
    let h = 5381;
    for (let i = 0; i < s.length; i++) {
      h = ((h * 33) ^ s.charCodeAt(i)) >>> 0;
    }
    return `${ctx.cacheDir}/dsp_${h.toString(16)}.wav`;
  }

  private triggerDecode(): void {
    if (this.dspState === 'ready' || this.dspState === 'loading') {
      return;
    }
    if (this.fullPath === '') {
      return;
    }
    setDspStarted();
    this.dspState = 'loading';
    setTimeout(() => {
      try {
        const raw: string = dsp.decodeAudioCached(this.fullPath, this.cachePath());
        const info = JSON.parse(raw) as DspInfo;
        if (info.ok === true) {
          this.dspSampleRate = info.sampleRate ?? 0;
          this.dspChannels = info.channels ?? 0;
          this.dspFrames = info.frames ?? 0;
          this.dspState = 'ready';
          this.syncEq();
          const p = this.avPlayer;
          if (p !== null) {
            try {
              p.setMediaMuted(media.MediaType.MEDIA_TYPE_AUD, true);
            } catch (e) {
            }
          }
          this.setupRenderer();
          if (this.pendingDspPlay && p !== null) {
            this.pendingDspPlay = false;
            p.play().catch((err: Object) => {
              this.setError(errText(err));
            });
          }
          AppLog.instance().add('DSP', `decoded ${this.fileName} ${this.dspFrames}f ${this.dspSampleRate}Hz ${this.dspChannels}ch cached=${info.cached ?? false} stored=${info.stored ?? false}`);
        } else {
          this.dspState = 'error';
          AppLog.instance().add('DSP', `decode failed ${this.fileName}: ${info.error ?? ''}`);
          if (this.pendingDspPlay) {
            this.pendingDspPlay = false;
            this.unmuteAv();
            const p = this.avPlayer;
            if (p !== null) {
              p.play().catch((err: Object) => {
                this.setError(errText(err));
              });
            }
          }
        }
      } catch (e) {
        this.dspState = 'error';
        AppLog.instance().add('DSP', `decode error ${this.fileName}`);
        if (this.pendingDspPlay) {
          this.pendingDspPlay = false;
          this.unmuteAv();
          const p = this.avPlayer;
          if (p !== null) {
            p.play().catch((err: Object) => {
              this.setError(errText(err));
            });
          }
        }
      }
    }, 50);
  }

  private commitEqEdit(): void {
    const id = this.eqEditId;
    if (id < 0) {
      return;
    }
    const freq = Number(this.editFreq);
    const gain = Number(this.editGain);
    const q = Number(this.editQ);
    if (!(freq >= 20 && freq <= 20000)) {
      return;
    }
    if (!(gain >= -24 && gain <= 24)) {
      return;
    }
    if (!(q >= 0.1 && q <= 20)) {
      return;
    }
    const list: EqFilter[] = [];
    for (const f of this.eqFilters) {
      if (f.id === id) {
        const nf: EqFilter = {
          id: f.id,
          type: this.editType,
          freq: freq,
          gain: gain,
          q: q,
          enabled: this.editEnabled
        };
        list.push(nf);
      } else {
        list.push(f);
      }
    }
    this.eqFilters = list;
    this.persistEq();
    this.syncEq();
    this.drawEqCurve();
  }

  private cycleEqType(): void {
    let idx = EQ_FILTER_TYPES.indexOf(this.editType);
    idx = (idx + 1) % EQ_FILTER_TYPES.length;
    this.editType = EQ_FILTER_TYPES[idx];
    this.commitEqEdit();
  }

  private pickEqType(type: string): void {
    this.editType = type;
    this.typeVisible = false;
    this.commitEqEdit();
    this.drawEqCurve();
  }

  private confirmDeleteEq(): void {
    const id = this.eqEditId;
    if (id < 0) {
      return;
    }
    AlertDialog.show({
      title: tr(this.lang, 'eq_delete'),
      message: tr(this.lang, 'eq_delete_confirm'),
      primaryButton: {
        value: tr(this.lang, 'cancel'),
        action: () => {
        }
      },
      secondaryButton: {
        value: tr(this.lang, 'confirm'),
        fontColor: '#D32F2F',
        action: () => {
          const list: EqFilter[] = [];
          for (const f of this.eqFilters) {
            if (f.id !== id) {
              list.push(f);
            }
          }
          this.eqFilters = list;
          this.persistEq();
          this.syncEq();
          this.eqEditId = -1;
          setTimeout(() => {
            try {
              this.getUIContext().getFocusController().requestFocus('eqList');
            } catch (err) {
            }
            this.drawEqCurve();
          }, 100);
        }
      }
    });
  }

  private eqSummary(f: EqFilter): string {
    const sign = f.gain >= 0 ? '+' : '';
    return `${Math.round(f.freq)}Hz  ${sign}${Math.round(f.gain * 10) / 10}dB  Q${Math.round(f.q * 100) / 100}`;
  }

  private eqSwipeBack(): void {
    if (this.eqEditId >= 0) {
      this.eqEditId = -1;
      setTimeout(() => {
        try {
          this.getUIContext().getFocusController().requestFocus('eqList');
        } catch (err) {
        }
        this.drawEqCurve();
      }, 100);
    } else if (this.eqVisible) {
      this.eqVisible = false;
      this.eqCrown.stopFling();
      this.focusSlider();
    }
  }

  private closeFile(): void {
    if (this.fileFd >= 0) {
      try {
        fs.closeSync(this.fileFd);
      } catch (e) {
      }
      this.fileFd = -1;
    }
  }

  private setError(msg: string): void {
    this.playerPhase = 'error';
    this.errorMsg = msg;
    AppLog.instance().add('MEDIA', `error ${this.fileName}: ${msg}`);
  }

  private async openAndCreate(): Promise<void> {
    try {
      const file = fs.openSync(this.fullPath, fs.OpenMode.READ_ONLY);
      this.fileFd = file.fd;
      const p = await media.createAVPlayer();
      if (this.disposed) {
        try {
          p.release().catch((err: Object) => {
          });
        } catch (e) {
        }
        this.closeFile();
        return;
      }
      this.avPlayer = p;
      this.bindPlayer(p);
      p.fdSrc = { fd: this.fileFd };
      AppLog.instance().add('MEDIA', `open ${this.fileName}`);
    } catch (e) {
      this.closeFile();
      this.setError(errText(e));
    }
  }

  private bindPlayer(p: media.AVPlayer): void {
    p.on('stateChange', (state: media.AVPlayerState, reason: media.StateChangeReason) => {
      this.handleState(state);
    });
    p.on('timeUpdate', (time: number) => {
      this.currentMs = time;
    });
    p.on('durationUpdate', (duration: number) => {
      if (duration > 0) {
        this.totalMs = duration;
      }
    });
    p.on('error', (err: BusinessError) => {
      this.setError(this.playerErrorText(err));
    });
  }

  private prepareHevcAudio(p: media.AVPlayer): void {
    this.preparePlayer();
  }

  private startHevcLoop(): void {
    if (!this.hevcMode || this.hevcTimer >= 0) {
      return;
    }
    this.hevcTimer = setInterval(() => {
      const now = Date.now();
      if (now - this.hevcLastRenderAt < 33) {
        return;
      }
      this.hevcLastRenderAt = now;
      this.stepHevcFrame();
    }, 33);
  }

  private stepHevcFrame(): void {
    if (!this.hevcMode || this.playerPhase !== 'playing') {
      return;
    }
    const target = this.currentMs;
    let guard = 0;
    while (guard++ < 1) {
      const ab = dsp.hevcReadFrame();
      if (ab === null || ab === undefined) {
        return;
      }
      let info: HevcInfoResult = { width: 0, height: 0, pts: 0 };
      try {
        info = JSON.parse(dsp.hevcInfo()) as HevcInfoResult;
      } catch (e) {
        return;
      }
      this.hevcLastPts = info.pts / 1000;
      if (this.hevcLastPts + 35 < target && guard < 8) {
        continue;
      }
      if (info.width > 0 && info.height > 0) {
        try {
          const opts: image.InitializationOptions = {
            size: { width: info.width, height: info.height },
            pixelFormat: image.PixelMapFormat.RGBA_8888,
            editable: false,
            alphaType: image.AlphaType.OPAQUE
          };
          this.hevcFrame = image.createPixelMapSync(ab, opts);
        } catch (e) {
        }
      }
      return;
    }
  }

  private refreshHevcFrame(ms: number): void {
    if (!this.hevcMode) {
      return;
    }
    try {
      dsp.hevcSeek(Math.max(0, Math.round(ms)));
      this.hevcLastPts = 0;
      let guard = 0;
      while (guard++ < 2) {
        const ab = dsp.hevcReadFrame();
        if (ab === null || ab === undefined) {
          return;
        }
        const info = JSON.parse(dsp.hevcInfo()) as HevcInfoResult;
        this.hevcLastPts = info.pts / 1000;
        if (this.hevcLastPts + 35 < ms) {
          continue;
        }
        if (info.width > 0 && info.height > 0) {
          try {
            const opts: image.InitializationOptions = {
              size: { width: info.width, height: info.height },
              pixelFormat: image.PixelMapFormat.RGBA_8888,
              editable: false,
              alphaType: image.AlphaType.OPAQUE
            };
            this.hevcFrame = image.createPixelMapSync(ab, opts);
          } catch (e) {
          }
        }
        return;
      }
    } catch (e) {
    }
  }

  private playerErrorText(err: Object): string {
    const e = err as BusinessError;
    if (e !== undefined && e !== null && e.code === 5400106) {
      return tr(this.lang, 'video_codec_unsupported');
    }
    return errText(err);
  }

  private handleState(state: media.AVPlayerState): void {
    const p = this.avPlayer;
    if (p === null) {
      return;
    }
    if (state === 'initialized') {
      if (this.mediaKind === 'video') {
        if (this.hevcMode) {
          this.prepareHevcAudio(p);
        } else {
          this.attachSurface();
          this.preparePlayer();
        }
      } else {
        this.preparePlayer();
      }
    } else if (state === 'prepared') {
      if (p.duration > 0) {
        this.totalMs = p.duration;
      }
      if (p.currentTime > 0) {
        this.currentMs = p.currentTime;
      }
      if (this.mediaKind === 'video') {
        try {
          p.videoScaleType = media.VideoScaleType.VIDEO_SCALE_TYPE_SCALED_ASPECT;
        } catch (e) {
        }
      }
      if (this.mediaKind === 'video' && this.hevcMode && this.hevcTrack >= 0) {
        try {
          const dp = p.deselectTrack(this.hevcTrack);
          if (dp !== undefined) {
            dp.catch((err: Object) => {
            });
          }
        } catch (e) {
        }
      }
      if (isDspStarted() && this.dspState !== 'ready') {
        this.pendingDspPlay = true;
        this.triggerDecode();
        return;
      }
      if (this.dspState === 'ready') {
        try {
          p.setMediaMuted(media.MediaType.MEDIA_TYPE_AUD, true);
        } catch (e) {
        }
        this.setupRenderer();
      }
      p.play().catch((err: Object) => {
        this.setError(errText(err));
      });
    } else if (state === 'playing') {
      this.playerPhase = 'playing';
      this.startRenderer();
      this.startBackgroundAudio();
      this.setAvPlayback(true);
      if (this.mediaKind === 'audio' && !this.playMarked) {
        this.playMarked = true;
        markTrackPlayed(this.fullPath);
      }
    } else if (state === 'paused') {
      this.playerPhase = 'paused';
      this.pauseRenderer();
      this.setAvPlayback(false);
    } else if (state === 'completed') {
      this.playerPhase = 'completed';
      if (this.totalMs > 0) {
        this.currentMs = this.totalMs;
      }
      this.scheduleEndDrain();
      this.setAvPlayback(false);
    } else if (state === 'stopped') {
      this.playerPhase = 'paused';
      this.pauseRenderer();
      this.setAvPlayback(false);
    } else if (state === 'error') {
      if (this.playerPhase !== 'error') {
        this.setError(tr(this.lang, 'player_error'));
      }
    }
  }

  private attachSurface(): void {
    const p = this.avPlayer;
    if (p === null) {
      return;
    }
    if (this.mediaKind !== 'video') {
      this.preparePlayer();
      return;
    }
    let sid = '';
    try {
      sid = this.xcController.getXComponentSurfaceId();
    } catch (e) {
      sid = '';
    }
    if (sid.length > 0) {
      try {
        p.surfaceId = sid;
        this.preparePlayer();
        return;
      } catch (e) {
        this.setError(errText(e));
        return;
      }
    }
    if (this.surfaceAttempts < 60 && !this.disposed) {
      this.surfaceAttempts++;
      setTimeout(() => {
        this.attachSurface();
      }, 50);
      return;
    }
    this.setError(tr(this.lang, 'player_error'));
  }

  private preparePlayer(): void {
    const p = this.avPlayer;
    if (p === null) {
      return;
    }
    try {
      p.prepare().catch((err: Object) => {
        this.setError(this.playerErrorText(err));
      });
    } catch (e) {
      this.setError(errText(e));
    }
  }

  private canControl(): boolean {
    return this.playerPhase === 'playing' || this.playerPhase === 'paused' || this.playerPhase === 'completed';
  }

  private togglePlay(): void {
    const p = this.avPlayer;
    if (p === null) {
      return;
    }
    try {
      if (this.playerPhase === 'playing') {
        p.pause().catch((err: Object) => {
          this.setError(errText(err));
        });
      } else if (this.playerPhase === 'paused') {
        p.play().catch((err: Object) => {
          this.setError(errText(err));
        });
      } else if (this.playerPhase === 'completed') {
        this.currentMs = 0;
        this.pcmFramePos = 0;
        this.eqProc.reset();
        this.resetRing();
        if (this.finishTimer >= 0) {
          clearTimeout(this.finishTimer);
          this.finishTimer = -1;
        }
        p.seek(0);
        p.play().catch((err: Object) => {
          this.setError(errText(err));
        });
      }
    } catch (e) {
      this.setError(errText(e));
    }
  }

  private seekTo(ms: number): void {
    const p = this.avPlayer;
    if (p === null || this.totalMs <= 0 || !this.canControl()) {
      return;
    }
    let target = ms;
    if (target < 0) {
      target = 0;
    }
    if (target > this.totalMs) {
      target = this.totalMs;
    }
    this.currentMs = target;
    try {
      p.seek(Math.round(target));
    } catch (e) {
    }
    if (this.finishTimer >= 0) {
      clearTimeout(this.finishTimer);
      this.finishTimer = -1;
    }
    if (this.dspState === 'ready' && this.dspSampleRate > 0) {
      this.pcmFramePos = Math.max(0, Math.floor(target * this.dspSampleRate / 1000));
      this.eqProc.reset();
      this.resetRing();
      if (this.rendererRunning) {
        this.fillRing();
        const r = this.renderer;
        if (r !== null) {
          r.flush().catch((err: Object) => {
          });
        }
      }
    }
  }

  private seekBy(delta: number): void {
    this.seekTo(this.currentMs + delta);
  }

  private seekThrottled(ms: number): void {
    const now = Date.now();
    if (now - this.lastSeekAt >= 100) {
      this.lastSeekAt = now;
      this.seekTo(ms);
    }
  }

  private formatMs(ms: number): string {
    let value = ms;
    if (value < 0) {
      value = 0;
    }
    const totalSeconds = Math.floor(value / 1000);
    const minutes = Math.floor(totalSeconds / 60);
    const seconds = totalSeconds % 60;
    return `${minutes}:${seconds < 10 ? '0' + seconds : `${seconds}`}`;
  }

  private playLabel(): string {
    if (this.playerPhase === 'playing') {
      return tr(this.lang, 'player_pause');
    }
    if (this.playerPhase === 'completed') {
      return tr(this.lang, 'player_replay');
    }
    return tr(this.lang, 'player_play');
  }

  @Builder
  EqListPanel() {
    Column() {
      Row() {
        Text('dsp_delay ' + this.dspDelay)
          .fontSize(10)
          .fontColor('#4CD964')
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .padding({ top: 8, bottom: 6 })

      Scroll(this.eqScroller) {
        Column() {
          Row() {
            Text(tr(this.lang, 'eq_master'))
              .fontSize(12)
              .fontColor('#FFFFFF')
            Blank()
            Text(this.eqEnabled ? tr(this.lang, 'eq_enabled') : tr(this.lang, 'eq_disabled'))
              .fontSize(11)
              .fontColor(this.eqEnabled ? '#4CD964' : '#999999')
          }
          .width('100%')
          .height(36)
          .padding({ left: 10, right: 10 })
          .borderRadius(8)
          .backgroundColor('#222222')
          .margin({ bottom: 6 })
          .onClick(() => {
            this.eqEnabled = !this.eqEnabled;
            this.persistEq();
            this.syncEq();
            this.drawEqCurve();
          })

          if (this.eqFilters.length === 0) {
            Text(tr(this.lang, 'eq_empty'))
              .fontSize(10)
              .fontColor('#999999')
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 8, bottom: 8 })
          }

          ForEach(this.eqFilters, (f: EqFilter) => {
            Row() {
              Column() {
                Text(this.eqTypeName(f.type))
                  .fontSize(11)
                  .fontColor('#FFFFFF')
                Text(this.eqSummary(f))
                  .fontSize(9)
                  .fontColor('#AAAAAA')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              if (!f.enabled) {
                Text(tr(this.lang, 'eq_filter_disabled'))
                  .fontSize(9)
                  .fontColor('#FF9F0A')
                  .margin({ left: 6 })
              }
            }
            .width('100%')
            .padding({ top: 6, bottom: 6, left: 10, right: 10 })
            .borderRadius(8)
            .backgroundColor('#222222')
            .margin({ bottom: 6 })
            .onClick(() => {
              this.editFilter(f.id);
            })
          }, (f: EqFilter) => `${f.id}`)

          Row() {
            Text('+ ' + tr(this.lang, 'eq_add'))
              .fontSize(12)
              .fontColor('#FFFFFF')
          }
          .width('100%')
          .height(36)
          .justifyContent(FlexAlign.Center)
          .borderRadius(8)
          .backgroundColor('#1E9E4A')
          .onClick(() => {
            this.addEqFilter();
          })
        }
        .width('100%')
        .padding({ top: 10, left: 40, right: 40, bottom: 40 })
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
      .focusable(true)
      .focusOnTouch(true)
      .id('eqList')
      .onDigitalCrown((event: CrownEvent) => {
        event.stopPropagation();
        this.eqCrown.handle(event);
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F0000000')
    .gesture(PanGesture({ direction: PanDirection.Right, distance: 30 }).onActionEnd((event: GestureEvent) => {
      if (event.offsetX > 40) {
        this.eqSwipeBack();
      }
    }))
  }

  @Builder
  EqEditPanel() {
    Column() {
      Row() {
        Text(tr(this.lang, 'eq_edit_title'))
          .fontSize(13)
          .fontColor('#FFFFFF')
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .padding({ top: 6, bottom: 2 })

      Scroll(this.eqEditScroller) {
        Column() {
          Row({ space: 8 }) {
            Text(tr(this.lang, 'eq_type'))
              .fontSize(11)
              .fontColor('#AAAAAA')
              .width('38%')
            Button(this.eqTypeName(this.editType))
              .fontSize(11)
              .height(22)
              .layoutWeight(1)
              .borderRadius(8)
              .backgroundColor('#333333')
              .fontColor('#FFFFFF')
              .focusable(false)
              .onClick(() => {
                this.typeVisible = true;
              })
          }
          .width('100%')
          .margin({ bottom: 3 })

          Row({ space: 8 }) {
            Text(tr(this.lang, 'eq_freq'))
              .fontSize(11)
              .fontColor('#AAAAAA')
              .width('38%')
            Text(this.editFreq + ' Hz')
              .fontSize(11)
              .height(22)
              .layoutWeight(1)
              .fontColor('#FFFFFF')
              .backgroundColor('#333333')
              .borderRadius(8)
              .textAlign(TextAlign.Center)
              .onClick(() => {
                this.openParamEditor('freq');
              })
          }
          .width('100%')
          .margin({ bottom: 3 })

          Row({ space: 8 }) {
            Text(tr(this.lang, 'eq_gain'))
              .fontSize(11)
              .fontColor('#AAAAAA')
              .width('38%')
            Text(this.editGain + ' dB')
              .fontSize(11)
              .height(22)
              .layoutWeight(1)
              .fontColor('#FFFFFF')
              .backgroundColor('#333333')
              .borderRadius(8)
              .textAlign(TextAlign.Center)
              .onClick(() => {
                this.openParamEditor('gain');
              })
          }
          .width('100%')
          .margin({ bottom: 3 })

          Row({ space: 8 }) {
            Text(tr(this.lang, 'eq_q'))
              .fontSize(11)
              .fontColor('#AAAAAA')
              .width('38%')
            Text(this.editQ)
              .fontSize(11)
              .height(22)
              .layoutWeight(1)
              .fontColor('#FFFFFF')
              .backgroundColor('#333333')
              .borderRadius(8)
              .textAlign(TextAlign.Center)
              .onClick(() => {
                this.openParamEditor('q');
              })
          }
          .width('100%')
          .margin({ bottom: 3 })

          Button(this.editEnabled ? tr(this.lang, 'eq_disable') : tr(this.lang, 'eq_enable_filter'))
            .fontSize(11)
            .height(22)
            .width('100%')
            .borderRadius(8)
            .backgroundColor('#333333')
            .fontColor(this.editEnabled ? '#FF9F0A' : '#4CD964')
            .margin({ bottom: 3 })
            .focusable(false)
            .onClick(() => {
              this.editEnabled = !this.editEnabled;
              this.commitEqEdit();
            })

          Button(tr(this.lang, 'eq_delete'))
            .fontSize(11)
            .height(22)
            .width('100%')
            .borderRadius(8)
            .backgroundColor('#4A1F1F')
            .fontColor('#FF6B6B')
            .margin({ bottom: 3 })
            .focusable(false)
            .onClick(() => {
              this.confirmDeleteEq();
            })

          Button(tr(this.lang, 'eq_back'))
            .fontSize(11)
            .height(22)
            .width('100%')
            .borderRadius(8)
            .backgroundColor('#FFFFFF')
            .fontColor('#000000')
            .focusable(false)
            .onClick(() => {
              this.eqEditId = -1;
              setTimeout(() => {
                try {
                  this.getUIContext().getFocusController().requestFocus('eqList');
                } catch (err) {
                }
              }, 100);
            })
        }
        .width('100%')
        .padding({ top: 8, left: 46, right: 46, bottom: 12 })
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F0000000')
    .gesture(PanGesture({ direction: PanDirection.Right, distance: 30 }).onActionEnd((event: GestureEvent) => {
      if (event.offsetX > 40) {
        this.eqSwipeBack();
      }
    }))
  }

  @Builder
  ParamPanel() {
    Column() {
      Row() {
        Text(this.paramLabel())
          .fontSize(14)
          .fontColor('#FFFFFF')
          .layoutWeight(1)
        Text(tr(this.lang, 'eq_hint'))
          .fontSize(9)
          .fontColor('#999999')
      }
      .width('100%')
      .padding({ top: 10, bottom: 6, left: 16, right: 16 })

      Column() {
        Text(this.paramDisplay())
          .fontSize(26)
          .fontColor('#4CD964')
          .width('100%')
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.openKeypad();
          })
        Text(tr(this.lang, 'eq_param_tip'))
          .fontSize(9)
          .fontColor('#999999')
          .margin({ top: 4, bottom: 12 })
        Slider({
          value: this.paramSliderValue,
          min: this.paramMin(),
          max: this.paramMax(),
          step: this.paramStep(),
          style: SliderStyle.OutSet
        })
          .width('90%')
          .trackThickness(4)
          .blockColor('#FFFFFF')
          .trackColor('#444444')
          .selectedColor('#4CD964')
          .onChange((value: number) => {
            this.setParamState(this.paramKind, this.sliderToParamValue(this.paramKind, value));
          })
        Row({ space: 8 }) {
          Button(tr(this.lang, 'eq_key_cancel'))
            .fontSize(11)
            .height(32)
            .layoutWeight(1)
            .borderRadius(8)
            .backgroundColor('#333333')
            .fontColor('#FFFFFF')
            .focusable(false)
            .onClick(() => {
              this.closeParamEditor();
            })
          Button(tr(this.lang, 'eq_key_ok'))
            .fontSize(11)
            .height(32)
            .layoutWeight(1)
            .borderRadius(8)
            .backgroundColor('#1E9E4A')
            .fontColor('#FFFFFF')
            .focusable(false)
            .onClick(() => {
              this.closeParamEditor();
            })
        }
        .width('62%')
        .margin({ top: 16 })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F0000000')
    .alignItems(HorizontalAlign.Center)
    .gesture(PanGesture({ direction: PanDirection.Right, distance: 30 }).onActionEnd((event: GestureEvent) => {
      if (event.offsetX > 40) {
        this.closeParamEditor();
      }
    }))
  }

  @Builder
  KeypadPanel() {
    Column() {
      Column() {
        Text(this.paramLabel())
          .fontSize(11)
          .fontColor('#FFFFFF')
          .width('100%')
          .textAlign(TextAlign.Center)
        Text(this.keypadText.length > 0 ? this.keypadText : '0')
          .fontSize(20)
          .fontColor('#4CD964')
          .width('100%')
          .textAlign(TextAlign.Center)
          .maxLines(1)
      }
      .width('100%')
      .padding({ top: 10, bottom: 6 })

      Grid() {
        ForEach(KEYPAD_KEYS, (k: string) => {
          GridItem() {
            Button(this.keypadLabel(k))
              .fontSize(10)
              .height('100%')
              .width('100%')
              .padding({ left: 0, right: 0 })
              .borderRadius(8)
              .backgroundColor(k === 'ok' ? '#1E9E4A' : (k === 'cancel' ? '#444444' : '#222222'))
              .fontColor('#FFFFFF')
              .focusable(false)
              .onClick(() => {
                this.keypadPress(k);
              })
          }
        }, (k: string) => k)
      }
      .columnsTemplate('1fr 1fr 1fr 1fr')
      .rowsTemplate('1fr 1fr 1fr 1fr')
      .columnsGap(6)
      .rowsGap(6)
      .width('64%')
      .height(150)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F0000000')
    .alignItems(HorizontalAlign.Center)
    .gesture(PanGesture({ direction: PanDirection.Right, distance: 30 }).onActionEnd((event: GestureEvent) => {
      if (event.offsetX > 40) {
        this.keypadVisible = false;
      }
    }))
  }

  @Builder
  TypeCard() {
    Column() {
      Text(tr(this.lang, 'eq_type'))
        .fontSize(13)
        .fontWeight(FontWeight.Bold)
        .fontColor('#000000')
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        ForEach(EQ_FILTER_TYPES, (t: string) => {
          Button(this.eqTypeName(t))
            .fontSize(10)
            .height(24)
            .width('47%')
            .borderRadius(8)
            .backgroundColor(t === this.editType ? '#000000' : '#F2F2F2')
            .fontColor(t === this.editType ? '#FFFFFF' : '#000000')
            .margin({ top: 3 })
            .onClick(() => {
              this.pickEqType(t);
            })
        }, (t: string) => t)
      }
      .width('100%')
      Button(tr(this.lang, 'cancel'))
        .fontSize(11)
        .height(24)
        .width('100%')
        .borderRadius(8)
        .backgroundColor('#F2F2F2')
        .fontColor('#000000')
        .margin({ top: 4 })
        .onClick(() => {
          this.typeVisible = false;
        })
    }
    .width('58%')
    .padding(10)
    .borderRadius(14)
    .backgroundColor('#FFFFFF')
    .border({ width: 1, color: '#000000' })
  }

  @Builder
  LoopCard() {
    Column() {
      Text(tr(this.lang, 'player_mode_title'))
        .fontSize(13)
        .fontWeight(FontWeight.Bold)
        .fontColor('#000000')
      ForEach(PLAY_MODES, (m: string) => {
        Button(tr(this.lang, modeLabelKey(m)))
          .fontSize(11)
          .height(26)
          .width('100%')
          .borderRadius(8)
          .backgroundColor(m === this.playMode ? '#000000' : '#F2F2F2')
          .fontColor(m === this.playMode ? '#FFFFFF' : '#000000')
          .margin({ top: 4 })
          .onClick(() => {
            this.selectPlayMode(m);
          })
      }, (m: string) => m)
      Button(tr(this.lang, 'cancel'))
        .fontSize(11)
        .height(26)
        .width('100%')
        .borderRadius(8)
        .backgroundColor('#F2F2F2')
        .fontColor('#000000')
        .margin({ top: 4 })
        .onClick(() => {
          this.loopVisible = false;
        })
    }
    .width('56%')
    .padding(10)
    .borderRadius(14)
    .backgroundColor('#FFFFFF')
    .border({ width: 1, color: '#000000' })
  }

  @Builder
  TimerCard() {
    Column() {
      Text(tr(this.lang, 'timer_title'))
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor('#000000')
      Row({ space: 8 }) {
        Column() {
          TextPicker({ range: TIMER_HOURS, selected: this.timerHour })
            .width('100%')
            .height(70)
            .onChange((value: string | string[], index: number | number[]) => {
              this.timerHour = typeof index === 'number' ? index : index[0];
            })
          Text(tr(this.lang, 'timer_hours'))
            .fontSize(10)
            .fontColor('#666666')
        }
        .layoutWeight(1)

        Column() {
          TextPicker({ range: TIMER_MINUTES, selected: this.timerMinute })
            .width('100%')
            .height(70)
            .onChange((value: string | string[], index: number | number[]) => {
              this.timerMinute = typeof index === 'number' ? index : index[0];
            })
          Text(tr(this.lang, 'timer_minutes'))
            .fontSize(10)
            .fontColor('#666666')
        }
        .layoutWeight(1)
      }
      .width('86%')
      Row({ space: 8 }) {
        Button(tr(this.lang, 'timer_start'))
          .fontSize(11)
          .height(28)
          .layoutWeight(1)
          .padding({ left: 0, right: 0 })
          .borderRadius(8)
          .backgroundColor('#1E9E4A')
          .fontColor('#FFFFFF')
          .onClick(() => {
            this.startTimer();
          })
        Button(tr(this.lang, 'cancel'))
          .fontSize(11)
          .height(28)
          .layoutWeight(1)
          .padding({ left: 0, right: 0 })
          .borderRadius(8)
          .backgroundColor('#F2F2F2')
          .fontColor('#000000')
          .onClick(() => {
            this.timerVisible = false;
          })
      }
      .width('86%')
      .margin({ top: 6 })
      if (this.timerActive) {
        Button(tr(this.lang, 'timer_stop'))
          .fontSize(11)
          .height(26)
          .width('86%')
          .borderRadius(8)
          .backgroundColor('#F2F2F2')
          .fontColor('#D32F2F')
          .margin({ top: 6 })
          .onClick(() => {
            this.stopTimer();
            this.timerVisible = false;
          })
      }
    }
    .width('62%')
    .padding(10)
    .borderRadius(14)
    .backgroundColor('#FFFFFF')
    .border({ width: 1, color: '#000000' })
  }

  build() {
    Stack() {
      if (this.mediaKind === 'video') {
        Column() {
          Text(tr(this.lang, 'video_audio_only_note'))
            .fontSize(10)
            .fontColor('#AAAAAA')
            .width('64%')
            .textAlign(TextAlign.Center)
            .lineHeight(14)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding({ bottom: 60 })
      } else {
        Column() {
          Text('♪')
            .fontSize(40)
            .fontColor('#FFFFFF')
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding({ bottom: 60 })
      }

      Column() {
        Column() {
          Text(this.fileName)
            .fontSize(11)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .textAlign(TextAlign.Center)
          if (this.mediaKind === 'audio') {
            Row({ space: 6 }) {
              Button(tr(this.lang, 'player_mode'))
                .fontSize(9)
                .height(24)
                .width(64)
                .padding({ left: 2, right: 2 })
                .borderRadius(6)
                .backgroundColor('#333333')
                .fontColor('#FFFFFF')
                .focusable(false)
                .onClick(() => {
                  this.loopVisible = true;
                })
              Button(this.timerActive ? tr(this.lang, 'timer_active') : tr(this.lang, 'player_timer'))
                .fontSize(9)
                .height(24)
                .width(64)
                .padding({ left: 2, right: 2 })
                .borderRadius(6)
                .backgroundColor(this.timerActive ? '#1E9E4A' : '#333333')
                .fontColor('#FFFFFF')
                .focusable(false)
                .onClick(() => {
                  this.openTimer();
                })
            }
            .margin({ top: 4 })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ top: 8, bottom: 4 })
        .backgroundColor('#66000000')

        Blank()

        Column() {
          if (this.playerPhase === 'loading') {
            Text(tr(this.lang, 'player_loading'))
              .fontSize(10)
              .fontColor('#999999')
          } else if (this.playerPhase === 'error') {
            Text(tr(this.lang, 'player_error'))
              .fontSize(10)
              .fontColor('#FF6B6B')
            Text(this.errorMsg)
              .fontSize(8)
              .fontColor('#999999')
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .textAlign(TextAlign.Center)
              .width('100%')
          } else {
            Text(this.formatMs(this.currentMs) + ' / ' + this.formatMs(this.totalMs))
              .fontSize(10)
              .fontColor('#FFFFFF')
          }

          Slider({
            value: this.currentMs,
            min: 0,
            max: this.totalMs > 0 ? this.totalMs : 1,
            step: 1000,
            style: SliderStyle.OutSet
          })
            .width('100%')
            .blockColor('#FFFFFF')
            .trackColor('#555555')
            .selectedColor('#FFFFFF')
            .trackThickness(4)
            .enabled(this.canControl())
            .focusable(true)
            .focusOnTouch(true)
            .defaultFocus(true)
            .id('playerSlider')
            .onChange((value: number, mode: SliderChangeMode) => {
              this.currentMs = value;
              if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
                this.seekTo(value);
              } else if (mode === SliderChangeMode.Moving) {
                this.seekThrottled(value);
              }
            })

          Row({ space: 8 }) {
            Button(tr(this.lang, 'player_back10'))
              .fontSize(10)
              .height(28)
              .layoutWeight(1)
              .padding({ left: 2, right: 2 })
              .borderRadius(8)
              .backgroundColor('#333333')
              .fontColor('#FFFFFF')
              .focusable(false)
              .enabled(this.canControl())
              .onClick(() => {
                this.seekBy(-10000);
              })
            Button(this.playLabel())
              .fontSize(11)
              .height(30)
              .layoutWeight(1)
              .padding({ left: 2, right: 2 })
              .borderRadius(8)
              .backgroundColor('#FFFFFF')
              .fontColor('#000000')
              .focusable(false)
              .enabled(this.canControl())
              .onClick(() => {
                this.togglePlay();
              })
            Button(tr(this.lang, 'player_forward10'))
              .fontSize(10)
              .height(28)
              .layoutWeight(1)
              .padding({ left: 2, right: 2 })
              .borderRadius(8)
              .backgroundColor('#333333')
              .fontColor('#FFFFFF')
              .focusable(false)
              .enabled(this.canControl())
              .onClick(() => {
                this.seekBy(10000);
              })
          }
          .width('68%')
          .margin({ top: 4 })
        }
        .width('100%')
        .padding({ top: 6, bottom: 34, left: 16, right: 16 })
        .backgroundColor('#99000000')
      }
      .width('100%')
      .height('100%')

      if (this.eqVisible) {
        if (this.eqEditId >= 0) {
          this.EqEditPanel()
        } else {
          this.EqListPanel()
        }
        if (this.paramVisible) {
          this.ParamPanel()
        }
        Canvas(this.eqCanvasCtx)
          .width('100%')
          .height('100%')
          .hitTestBehavior(HitTestMode.None)
          .onReady(() => {
            this.drawEqCurve();
          })
        if (this.keypadVisible) {
          this.KeypadPanel()
        }
        if (this.typeVisible) {
          Column() {
            this.TypeCard()
          }
          .width('100%')
          .height('100%')
          .backgroundColor('#66000000')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .gesture(PanGesture({ direction: PanDirection.Right, distance: 30 }).onActionEnd((event: GestureEvent) => {
            if (event.offsetX > 40) {
              this.typeVisible = false;
            }
          }))
        }
      }
      if (this.loopVisible) {
        Column() {
          this.LoopCard()
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .gesture(PanGesture({ direction: PanDirection.Right, distance: 30 }).onActionEnd((event: GestureEvent) => {
          if (event.offsetX > 40) {
            this.loopVisible = false;
          }
        }))
      }
      if (this.timerVisible) {
        Column() {
          this.TimerCard()
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .gesture(PanGesture({ direction: PanDirection.Right, distance: 30 }).onActionEnd((event: GestureEvent) => {
          if (event.offsetX > 40) {
            this.timerVisible = false;
          }
        }))
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#000000')
    .gesture(LongPressGesture().onAction(() => {
      this.toggleEqPanel();
    }))
  }
}
