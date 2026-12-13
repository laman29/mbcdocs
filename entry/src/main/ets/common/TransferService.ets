import { socket } from '@kit.NetworkKit';
import { wifiManager } from '@kit.ConnectivityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { AppLog } from './AppLog';

const UPLOAD_PAGE: string = `<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>mbcdocs 传输</title>
<style>
body{background:#fff;color:#000;font-family:system-ui,sans-serif;margin:0;padding:16px}
h3{margin:0 0 12px;font-size:17px}
.card{border:1px solid #000;border-radius:12px;padding:12px;margin-bottom:12px}
button{width:100%;padding:10px;border-radius:10px;border:1px solid #000;background:#fff;color:#000;font-size:15px}
button.go{background:#000;color:#fff}
ul{margin:8px 0 0;padding-left:18px;font-size:14px;word-break:break-all}
#tip{font-size:13px;margin-top:8px;min-height:18px}
</style>
</head>
<body>
<h3>mbcdocs 文件传输</h3>
<div class="card">
  <input id="f" type="file" multiple style="width:100%">
  <ul id="list"></ul>
</div>
<div class="card">
  <button id="go" class="go">commit</button>
  <div id="tip"></div>
</div>
<script>
var f=document.getElementById('f'),ul=document.getElementById('list'),tip=document.getElementById('tip'),go=document.getElementById('go');
function render(){ul.innerHTML='';for(var i=0;i<f.files.length;i++){var li=document.createElement('li');li.textContent=f.files[i].name+' ('+f.files[i].size+' B)';ul.appendChild(li);}}
f.onchange=render;
go.onclick=function(){
  if(f.files.length===0){tip.textContent='请先选择文件';return;}
  var fd=new FormData();
  for(var i=0;i<f.files.length;i++){fd.append('files',f.files[i],f.files[i].name);}
  tip.textContent='上传中…';
  go.disabled=true;
  fetch('/upload',{method:'POST',body:fd}).then(function(r){return r.text()}).then(function(t){
    tip.textContent='完成：'+t;go.disabled=false;render();
  }).catch(function(e){tip.textContent='失败：'+e;go.disabled=false;});
};
</script>
</body>
</html>`;

class ConnCtx {
  conn: socket.TCPSocketConnection;
  pending: Uint8Array = new Uint8Array(0);
  method: string = '';
  path: string = '';
  boundary: string = '';
  contentLength: number = 0;
  headerEnd: number = -1;
  constructor(conn: socket.TCPSocketConnection) {
    this.conn = conn;
  }
}

export class TransferService {
  private static inst: TransferService = new TransferService();

  static instance(): TransferService {
    return TransferService.inst;
  }

  running: boolean = false;
  ip: string = '';
  port: number = 0;
  status: string = '未启动';
  doneCount: number = 0;

  private server: socket.TCPSocketServer | null = null;
  private rootDir: string = '';
  private conns: ConnCtx[] = [];
  private totalBytes: number = 0;
  private gotBytes: number = 0;
  private t0: number = 0;

  setRoot(root: string): void {
    this.rootDir = root;
  }

  wlanIp(): string {
    try {
      const info = wifiManager.getIpInfo();
      const v: number = info.ipAddress;
      if (v === 0) {
        return '';
      }
      const a = (v >>> 24) & 255;
      const b = (v >>> 16) & 255;
      const c = (v >>> 8) & 255;
      const d = v & 255;
      return `${a}.${b}.${c}.${d}`;
    } catch (e) {
      return '';
    }
  }

  refreshIp(): void {
    const ip = this.wlanIp();
    if (ip !== '') {
      this.ip = ip;
    }
  }

  async start(): Promise<boolean> {
    if (this.running) {
      return true;
    }
    const ip = this.wlanIp();
    if (ip === '') {
      return false;
    }
    this.ip = ip;
    this.doneCount = 0;
    for (let p = 55555; p <= 55559; p++) {
      const srv = socket.constructTCPSocketServerInstance();
      try {
        srv.on('connect', (conn: socket.TCPSocketConnection) => {
          this.accept(conn);
        });
        srv.on('error', () => {
        });
        await srv.listen({ address: '0.0.0.0', port: p });
        this.server = srv;
        this.port = p;
        this.running = true;
        this.status = '暂无任务';
        AppLog.instance().add('XFER', `start http://${ip}:${p}/`);
        return true;
      } catch (e) {
        try {
          await srv.close();
        } catch (e2) {
        }
      }
    }
    return false;
  }

  async stop(): Promise<void> {
    AppLog.instance().add('XFER', `stop (was port ${this.port})`);
    this.running = false;
    this.port = 0;
    this.status = '未启动';
    for (const ctx of this.conns) {
      try {
        await ctx.conn.close();
      } catch (e) {
      }
    }
    this.conns = [];
    if (this.server !== null) {
      try {
        await this.server.close();
      } catch (e) {
      }
      this.server = null;
    }
  }

  private accept(conn: socket.TCPSocketConnection): void {
    AppLog.instance().add('XFER', 'client connected');
    const ctx = new ConnCtx(conn);
    this.conns.push(ctx);
    conn.on('message', (info: socket.SocketMessageInfo) => {
      this.onData(ctx, info.message);
    });
    conn.on('close', () => {
      this.dropConn(ctx);
    });
  }

  private dropConn(ctx: ConnCtx): void {
    const idx = this.conns.indexOf(ctx);
    if (idx >= 0) {
      this.conns.splice(idx, 1);
    }
  }

  private onData(ctx: ConnCtx, chunk: ArrayBuffer): void {
    const add = new Uint8Array(chunk);
    const merged = new Uint8Array(ctx.pending.length + add.length);
    merged.set(ctx.pending, 0);
    merged.set(add, ctx.pending.length);
    ctx.pending = merged;

    if (ctx.headerEnd < 0) {
      const he = TransferService.findBytes(ctx.pending, TransferService.asciiBytes('\r\n\r\n'), 0);
      if (he < 0) {
        return;
      }
      ctx.headerEnd = he + 4;
      const head = util.TextDecoder.create('utf-8', { fatal: false }).decodeToString(ctx.pending.subarray(0, he));
      const lines = head.split('\r\n');
      const first = lines[0].split(' ');
      ctx.method = first[0] ?? '';
      ctx.path = first.length > 1 ? first[1] : '/';
      for (let i = 1; i < lines.length; i++) {
        const line = lines[i];
        const c = line.indexOf(':');
        if (c <= 0) {
          continue;
        }
        const key = line.substring(0, c).trim().toLowerCase();
        const val = line.substring(c + 1).trim();
        if (key === 'content-length') {
          ctx.contentLength = Number(val);
        } else if (key === 'content-type') {
          const bi = val.indexOf('boundary=');
          if (bi >= 0) {
            ctx.boundary = val.substring(bi + 9).trim();
          }
        }
      }
      if (ctx.method === 'POST') {
        this.totalBytes = ctx.contentLength;
        this.gotBytes = 0;
        this.t0 = Date.now();
      }
    }

    if (ctx.method === 'POST') {
      const bodyLen = ctx.pending.length - ctx.headerEnd;
      this.gotBytes = bodyLen;
      this.updateProgress();
      if (bodyLen < ctx.contentLength) {
        return;
      }
    } else if (ctx.pending.length < ctx.headerEnd) {
      return;
    }

    this.handleRequest(ctx);
  }

  private updateProgress(): void {
    if (this.totalBytes <= 0) {
      return;
    }
    const done = Math.min(this.gotBytes, this.totalBytes);
    const remain = this.totalBytes - done;
    const remainMiB = (remain / 1024 / 1024).toFixed(2);
    let eta = 0;
    const dt = (Date.now() - this.t0) / 1000;
    if (dt > 0.3 && done > 0) {
      const rate = done / dt;
      eta = rate > 0 ? Math.ceil(remain / rate) : 0;
    }
    this.status = `剩余${remainMiB}MiB，还需${eta}秒`;
  }

  private async handleRequest(ctx: ConnCtx): Promise<void> {
    try {
      AppLog.instance().add('HTTP', `${ctx.method} ${ctx.path}`);
      if (ctx.method === 'GET' || ctx.method === 'HEAD') {
        const p = ctx.path.split('?')[0];
        if (p === '/' || p === '/index.html') {
          this.sendText(ctx, 200, 'text/html; charset=utf-8', UPLOAD_PAGE);
        } else if (p === '/favicon.ico') {
          this.sendText(ctx, 204, 'text/plain', '');
        } else {
          this.sendText(ctx, 404, 'text/plain; charset=utf-8', 'not found');
        }
        return;
      }
      if (ctx.method === 'POST' && ctx.path.split('?')[0] === '/upload') {
        const body = ctx.pending.slice(ctx.headerEnd);
        const names = this.saveMultipart(body, ctx.boundary);
        this.sendText(ctx, 200, 'text/plain; charset=utf-8', `已保存 ${names.length} 个文件：${names.join(', ')}`);
        this.onUploadDone(names.length);
        return;
      }
      this.sendText(ctx, 404, 'text/plain; charset=utf-8', 'not found');
    } catch (e) {
      try {
        this.sendText(ctx, 500, 'text/plain; charset=utf-8', `error: ${String(e)}`);
      } catch (e2) {
      }
      this.status = '暂无任务';
    } finally {
      setTimeout(() => {
        this.dropConn(ctx);
        try {
          ctx.conn.close();
        } catch (e) {
        }
      }, 200);
    }
  }

  private onUploadDone(count: number): void {
    this.doneCount += count;
    this.status = `暂无任务`;
    if (count > 0) {
      this.status = `${this.doneCount}个文件完成`;
    }
    AppLog.instance().add('XFER', `uploaded ${count} file(s), total ${this.doneCount}`);
  }

  private sendText(ctx: ConnCtx, code: number, mime: string, body: string): void {
    const payload = TransferService.utf8Bytes(body);
    const head = `HTTP/1.1 ${code} OK\r\nContent-Type: ${mime}\r\nContent-Length: ${payload.length}\r\nConnection: close\r\nAccess-Control-Allow-Origin: *\r\n\r\n`;
    const headBytes = TransferService.asciiBytes(head);
    const all = new Uint8Array(headBytes.length + payload.length);
    all.set(headBytes, 0);
    all.set(payload, headBytes.length);
    ctx.conn.send({ data: all.buffer }).catch(() => {
    });
  }

  private static utf8Bytes(s: string): Uint8Array {
    return new util.TextEncoder().encodeInto(s);
  }

  private saveMultipart(body: Uint8Array, boundary: string): string[] {
    const saved: string[] = [];
    if (boundary === '') {
      return saved;
    }
    const delim = TransferService.asciiBytes('--' + boundary);
    const sep = TransferService.asciiBytes('\r\n\r\n');
    let pos = TransferService.findBytes(body, delim, 0);
    while (pos >= 0) {
      const start = pos + delim.length;
      if (start + 2 > body.length) {
        break;
      }
      if (body[start] === 45 && body[start + 1] === 45) {
        break;
      }
      let headerStart = start + 2;
      if (body[headerStart] === 13 && body[headerStart + 1] === 10) {
        headerStart += 2;
      }
      const next = TransferService.findBytes(body, delim, headerStart);
      if (next < 0) {
        break;
      }
      const headerEnd = TransferService.findBytes(body, sep, headerStart);
      if (headerEnd < 0 || headerEnd > next) {
        break;
      }
      const headerText = util.TextDecoder.create('utf-8', { fatal: false })
        .decodeToString(body.subarray(headerStart, headerEnd));
      let contentEnd = next;
      if (contentEnd >= 2 && body[contentEnd - 2] === 13 && body[contentEnd - 1] === 10) {
        contentEnd -= 2;
      }
      const fileCtxStart = headerEnd + 4;
      const name = TransferService.pickFileName(headerText);
      if (name !== '') {
        const content = body.subarray(fileCtxStart, contentEnd);
        this.writeFile(name, content);
        saved.push(name);
      }
      pos = next;
    }
    return saved;
  }

  private static pickFileName(headerText: string): string {
    const lower = headerText.toLowerCase();
    const idx = lower.indexOf('filename="');
    if (idx < 0) {
      return '';
    }
    const from = idx + 10;
    const to = headerText.indexOf('"', from);
    if (to < 0) {
      return '';
    }
    const raw = headerText.substring(from, to);
    const parts = raw.split(/[\\/]/);
    const base = parts[parts.length - 1];
    return base.trim();
  }

  private writeFile(name: string, content: Uint8Array): void {
    const target = this.rootDir + '/' + name;
    const buffer = content.buffer.slice(content.byteOffset, content.byteOffset + content.byteLength);
    const file = fs.openSync(target,
      fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      fs.writeSync(file.fd, buffer);
    } finally {
      fs.closeSync(file);
    }
  }

  private static asciiBytes(s: string): Uint8Array {
    const out = new Uint8Array(s.length);
    for (let i = 0; i < s.length; i++) {
      out[i] = s.charCodeAt(i) & 255;
    }
    return out;
  }

  private static findBytes(hay: Uint8Array, needle: Uint8Array, from: number): number {
    if (needle.length === 0 || hay.length < needle.length) {
      return -1;
    }
    const last = hay.length - needle.length;
    for (let i = from; i <= last; i++) {
      let ok = true;
      for (let j = 0; j < needle.length; j++) {
        if (hay[i + j] !== needle[j]) {
          ok = false;
          break;
        }
      }
      if (ok) {
        return i;
      }
    }
    return -1;
  }
}
