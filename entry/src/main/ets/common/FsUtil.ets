import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

export interface FileEntry {
  name: string;
  size: number;
}

export function joinPath(root: string, segments: string[]): string {
  let p = root;
  for (const s of segments) {
    p = p + '/' + s;
  }
  return p;
}

export function relPath(segments: string[]): string {
  if (segments.length === 0) {
    return '主文件夹/';
  }
  return '主文件夹/' + segments.join('/') + '/';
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

export function fileUrl(full: string): string {
  return 'file://' + full;
}

export function listFiles(dir: string): FileEntry[] {
  const out: FileEntry[] = [];
  const names = fs.listFileSync(dir);
  for (const n of names) {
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
