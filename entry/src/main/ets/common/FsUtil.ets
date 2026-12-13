import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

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

export function seedDemo(root: string): void {
  const marker = root + '/.demo2';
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
  try {
    fs.unlinkSync(root + '/.seeded');
  } catch (e) {
  }
  try {
    writeText(root + '/笔记.md',
      '# 今日笔记\n\n- 早上 7:00 起床，跑了 3 公里\n- 复习了记忆B细胞的知识点\n- 晚上把周末计划写下来\n\n## 待办\n\n1. 整理照片\n2. 回复邮件\n3. 买牛奶\n');
    writeText(root + '/读书笔记.txt',
      '《免疫学概论》第 3 章\n\nB 细胞受两个信号的刺激后分裂、分化：大部分分化为浆细胞，小部分分化为记忆B细胞。\n记忆细胞可以在抗原消失后存活几年甚至几十年。\n');
    writeText(root + '/训练计划.json',
      '{\n  "week": 50,\n  "plan": ["周一 慢跑 3km", "周三 力量训练", "周六 长距离 8km"],\n  "note": "记得拉伸"\n}\n');
    writeText(marker, 'demo2');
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
