import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { resourceManager } from '@kit.LocalizationKit';
import { tr } from './I18n';

export interface FileEntry {
  name: string;
  size: number;
}

function writeText(path: string, text: string): void {
  const data = new util.TextEncoder().encodeInto(text);
  const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
  try {
    fs.writeSync(file.fd, data.buffer);
  } finally {
    fs.closeSync(file);
  }
}

function writeBytes(path: string, data: Uint8Array): void {
  const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
  try {
    fs.writeSync(file.fd, data.buffer);
  } finally {
    fs.closeSync(file);
  }
}

export function seedDemo(root: string, rm: resourceManager.ResourceManager): void {
  const marker = root + '/.demo3';
  let seeded = false;
  try {
    seeded = fs.accessSync(marker);
  } catch (e) {
    seeded = false;
  }
  if (seeded) {
    return;
  }
  deleteDir(root, '笔记');
  deleteDir(root, '数据');
  deleteDir(root, '其他');
  const oldFiles: string[] = ['笔记.md', '读书笔记.txt', '训练计划.json'];
  for (const f of oldFiles) {
    try {
      fs.unlinkSync(root + '/' + f);
    } catch (e) {
    }
  }
  try {
    fs.unlinkSync(root + '/.seeded');
  } catch (e) {
  }
  try {
    fs.unlinkSync(root + '/.demo2');
  } catch (e) {
  }
  try {
    fs.mkdirSync(root + '/示例文档集');
  } catch (e) {
  }
  const files: string[] = [
    '欢迎使用.txt',
    '示例文档集/今日.md',
    '示例文档集/社团信息.json',
    '示例文档集/读书笔记.txt'
  ];
  try {
    for (const rel of files) {
      try {
        const data = rm.getRawFileContentSync('main_dir/' + rel);
        writeBytes(root + '/' + rel, data);
      } catch (e) {
      }
    }
    writeText(marker, 'demo3');
  } catch (e) {
  }
}

function deleteDir(root: string, name: string): void {
  const dir = root + '/' + name;
  try {
    const names = fs.listFileSync(dir);
    for (const n of names) {
      try {
        fs.unlinkSync(dir + '/' + n);
      } catch (e) {
      }
    }
  } catch (e) {
  }
  try {
    fs.rmdirSync(dir);
  } catch (e) {
  }
}
export function joinPath(root: string, segments: string[]): string {
  let p = root;
  for (const s of segments) {
    p = p + '/' + s;
  }
  return p;
}

export function relPath(segments: string[], lang: string = 'zh'): string {
  const root = tr(lang, 'home_root');
  if (segments.length === 0) {
    return root;
  }
  return root + segments.join('/') + '/';
}

export function isImage(name: string): boolean {
  const n = name.toLowerCase();
  return n.endsWith('.png') || n.endsWith('.jpg') || n.endsWith('.jpeg') ||
    n.endsWith('.gif') || n.endsWith('.bmp') || n.endsWith('.webp') ||
    n.endsWith('.heic') || n.endsWith('.svg');
}

export function isText(name: string): boolean {
  const n = name.toLowerCase();
  return n.endsWith('.txt') || n.endsWith('.md') || n.endsWith('.json') ||
    n.endsWith('.log') || n.endsWith('.csv') || n.endsWith('.xml') ||
    n.endsWith('.ini') || n.endsWith('.yml') || n.endsWith('.yaml') ||
    n.endsWith('.ets') || n.endsWith('.ts') || n.endsWith('.js');
}

export function isAudio(name: string): boolean {
  const n = name.toLowerCase();
  return n.endsWith('.m4a') || n.endsWith('.aac') || n.endsWith('.mp3') ||
    n.endsWith('.ogg') || n.endsWith('.wav') || n.endsWith('.flac') ||
    n.endsWith('.amr') || n.endsWith('.ape');
}

export function isVideo(name: string): boolean {
  const n = name.toLowerCase();
  return n.endsWith('.mp4') || n.endsWith('.mkv') || n.endsWith('.ts');
}

export function isMedia(name: string): boolean {
  return isAudio(name) || isVideo(name);
}

export function isMediaFile(fullPath: string, name: string): boolean {
  if (isAudio(name)) {
    return true;
  }
  if (!isVideo(name)) {
    return false;
  }
  if (!name.toLowerCase().endsWith('.ts')) {
    return true;
  }
  try {
    const buf = readHead(fullPath, 376);
    if (buf.byteLength < 376) {
      return false;
    }
    const u8 = new Uint8Array(buf);
    return u8[0] === 0x47 && u8[188] === 0x47;
  } catch (e) {
    return false;
  }
}

export function fileUrl(full: string): string {
  return 'file://' + full;
}

export function listFiles(dir: string): FileEntry[] {
  const out: FileEntry[] = [];
  const names = fs.listFileSync(dir);
  for (const n of names) {
    if (n.startsWith('.')) {
      continue;
    }
    const st = fs.statSync(dir + '/' + n);
    if (st.isFile()) {
      out.push({ name: n, size: st.size });
    }
  }
  out.sort((a: FileEntry, b: FileEntry) => a.name.localeCompare(b.name));
  return out;
}

export function listDirs(dir: string): string[] {
  const out: string[] = [];
  const names = fs.listFileSync(dir);
  for (const n of names) {
    if (n.startsWith('.')) {
      continue;
    }
    const st = fs.statSync(dir + '/' + n);
    if (st.isDirectory()) {
      out.push(n);
    }
  }
  out.sort((a: string, b: string) => a.localeCompare(b));
  return out;
}

export function readHead(full: string, maxBytes: number): ArrayBuffer {
  const st = fs.statSync(full);
  const want = st.size < maxBytes ? st.size : maxBytes;
  const buf = new ArrayBuffer(want);
  if (want === 0) {
    return buf;
  }
  const file = fs.openSync(full, fs.OpenMode.READ_ONLY);
  try {
    fs.readSync(file.fd, buf, { offset: 0, length: want });
  } finally {
    fs.closeSync(file);
  }
  return buf;
}

export function decodeUtf8(buf: ArrayBuffer): string | null {
  try {
    const decoder = util.TextDecoder.create('utf-8', { fatal: true, ignoreBOM: false });
    return decoder.decodeToString(new Uint8Array(buf));
  } catch (e) {
    return null;
  }
}

export function hexDump(buf: ArrayBuffer): string {
  const u8 = new Uint8Array(buf);
  const rows: string[] = [];
  for (let i = 0; i < u8.length; i += 16) {
    let hex = '';
    let ascii = '';
    for (let j = 0; j < 16; j++) {
      if (i + j < u8.length) {
        const b = u8[i + j];
        hex += b.toString(16).padStart(2, '0') + ' ';
        ascii += b >= 32 && b < 127 ? String.fromCharCode(b) : '.';
      } else {
        hex += '   ';
        ascii += ' ';
      }
    }
    rows.push(hex + ' ' + ascii);
  }
  return rows.join('\n');
}

export function humanSize(bytes: number): string {
  if (bytes < 1024) {
    return `${bytes}B`;
  }
  if (bytes < 1024 * 1024) {
    return `${(bytes / 1024).toFixed(1)}KiB`;
  }
  return `${(bytes / 1024 / 1024).toFixed(2)}MiB`;
}
