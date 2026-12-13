import { socket } from '@kit.NetworkKit';
import { wifiManager } from '@kit.ConnectivityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { AppLog } from './AppLog';

const PAGE: string = `<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>mbcdocs 文件浏览器</title>
<style>
body{background:#fff;color:#000;font-family:system-ui,sans-serif;margin:0;padding:12px;font-size:14px}
h3{margin:0 0 10px;font-size:16px}
.bar{display:flex;flex-wrap:wrap;gap:6px;align-items:center;margin-bottom:10px}
button{padding:7px 10px;border-radius:9px;border:1px solid #000;background:#fff;color:#000;font-size:13px}
button.go{background:#000;color:#fff}
button:disabled{opacity:.4}
.crumb{font-size:12px;color:#555;border:1px solid #ddd;border-radius:8px;padding:6px 8px;margin-bottom:8px;word-break:break-all}
table{width:100%;border-collapse:collapse}
td,th{padding:6px 4px;border-bottom:1px solid #eee;text-align:left;vertical-align:middle;font-size:13px}
.name{word-break:break-all}
.act button{padding:3px 6px;font-size:11px;margin-right:3px}
#tip{font-size:12px;color:#333;min-height:16px;margin-top:8px}
#mask{display:none;position:fixed;inset:0;background:#0008;align-items:center;justify-content:center}
#dlg{background:#fff;border:1px solid #000;border-radius:12px;padding:12px;width:88%;max-width:520px}
textarea{width:100%;height:200px;font-size:12px;border:1px solid #ccc;border-radius:8px;padding:6px}
input[type=text]{width:100%;padding:6px;border-radius:8px;border:1px solid #ccc;font-size:13px}
</style></head><body>
<h3>mbcdocs 文件浏览器</h3>
<div class="crumb" id="crumb">/</div>
<div class="bar">
<button id="up">上一级</button>
<button id="mkdir">新建文件夹</button>
<button id="pick">选择文件</button>
<button id="merge" class="go" disabled>merge</button>
<button id="refresh">刷新</button>
</div>
<input type="file" id="f" multiple style="display:none">
<table><thead><tr><th>名称</th><th>大小</th><th>修改时间</th><th>操作</th></tr></thead><tbody id="rows"></tbody></table>
<div id="tip"></div>
<div id="mask"><div id="dlg"></div></div>
<script>
var path='/', staged=null, editPath='', editVer='';
function E(id){return document.getElementById(id)}
function tip(t){E('tip').textContent=t||''}
function esc(s){return String(s).replace(/[&<>"]/g,function(c){return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]})}
function fmt(n){if(n<1024)return n+' B';if(n<1048576)return (n/1024).toFixed(1)+' KB';return (n/1048576).toFixed(2)+' MB'}
function tm(t){var d=new Date(t*1000);function p(x){return (x<10?'0':'')+x}return d.getFullYear()+'-'+p(d.getMonth()+1)+'-'+p(d.getDate())+' '+p(d.getHours())+':'+p(d.getMinutes())}
function rpc(method,params){return fetch('/api',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({method:method,params:params||{}})}).then(function(r){return r.json().then(function(j){j.__status=r.status;return j})})}
function download(p){location.href='/api/download?path='+encodeURIComponent(p)}
function renderCrumb(){E('crumb').textContent=path==='/'?'/':'/'+path}
function reload(){tip('加载中…');rpc('list',{path:path}).then(function(j){if(!j.ok){tip(j.reason||'失败');return}render(j.entries);tip('')}).catch(function(e){tip('请求失败: '+e)})}
function render(list){var rows=E('rows');rows.innerHTML='';if(!list.length){rows.innerHTML='<tr><td colspan="4" style="color:#999">空文件夹</td></tr>'}list.forEach(function(it){var tr=document.createElement('tr');var p=path==='/'?it.name:path+it.name;var np=it.type==='dir'?p+'/':p;
var n=document.createElement('td');n.className='name';n.textContent=it.name+(it.type==='dir'?'/':'');if(it.type==='dir'){n.style.cursor='pointer';n.onclick=function(){path=np;renderCrumb();reload()}}
var sz=document.createElement('td');sz.textContent=it.type==='dir'?'-':fmt(it.size);
var mt=document.createElement('td');mt.textContent=tm(it.mtime);
var ac=document.createElement('td');ac.className='act';
ac.appendChild(mk('下载',function(){download(np)}));
if(it.type==='file'){ac.appendChild(mk('编辑',function(){openEdit(p)}))}
ac.appendChild(mk('改名',function(){renameItem(np)}));
ac.appendChild(mk('移动',function(){moveItem(np)}));
ac.appendChild(mk('删除',function(){delItem(np,it.type==='dir')}));
tr.appendChild(n);tr.appendChild(sz);tr.appendChild(mt);tr.appendChild(ac);rows.appendChild(tr)})}
function mk(t,f){var b=document.createElement('button');b.textContent=t;b.onclick=f;return b}
function renameItem(np){var v=prompt('新名称',np.split('/').filter(Boolean).pop());if(!v)return;rpc('rename',{src:np,newName:v}).then(function(j){if(!j.ok)alert(j.reason||'失败');reload()})}
function moveItem(np){var v=prompt('移动到目录（以 / 开头、以 / 结尾）','/');if(!v)return;if(v.charAt(v.length-1)!=='/')v+='/';rpc('move',{src:np,destDir:v}).then(function(j){if(!j.ok)alert(j.reason||'失败');reload()})}
function delItem(np,isDir){if(!confirm('确定删除 '+np+' ？'))return;rpc('delete',{path:np,recursive:isDir}).then(function(j){if(!j.ok)alert(j.reason||'失败');reload()})}
function openEdit(p){rpc('read',{path:p}).then(function(j){if(!j.ok){alert(j.reason||'失败');return}editPath=p;editVer=j.version;showDlg('<div style="margin-bottom:6px">'+esc(p)+'</div><textarea id="ta"></textarea><div class="bar" style="margin-top:8px"><button id="save" class="go">保存</button><button id="close">取消</button></div>');E('ta').value=j.content;E('close').onclick=closeDlg;E('save').onclick=function(){saveText(false)}})}
function saveText(force){rpc('write',{path:editPath,content:E('ta').value,version:force?'':editVer,force:force}).then(function(j){if(j.ok){tip('已保存');closeDlg();return}if(j.__status===409){if(confirm('文件已被修改，是否覆盖？'))saveText(true)}else alert(j.reason||'保存失败')})}
function showDlg(html){E('dlg').innerHTML=html;E('mask').style.display='flex'}
function closeDlg(){E('mask').style.display='none'}
E('mask').onclick=function(e){if(e.target===E('mask'))closeDlg()}
E('up').onclick=function(){if(path==='/')return;var s=path.split('/').filter(Boolean);s.pop();path=s.length?'/'+s.join('/')+'/':'/';renderCrumb();reload()}
E('refresh').onclick=reload
E('mkdir').onclick=function(){var v=prompt('文件夹名称');if(!v)return;rpc('mkdir',{path:path,name:v}).then(function(j){if(!j.ok)alert(j.reason||'失败');reload()})}
E('pick').onclick=function(){E('f').click()}
E('f').onchange=function(){var fs=E('f').files;if(!fs.length)return;var fd=new FormData();for(var i=0;i<fs.length;i++){fd.append('files',fs[i],fs[i].webkitRelativePath||fs[i].name)}tip('上传到暂存…');fetch('/api/upload',{method:'POST',body:fd}).then(function(r){return r.json()}).then(function(j){if(!j.ok){tip(j.reason||'上传失败');return}staged=j.tmpDir;E('merge').disabled=false;tip('已暂存 '+fs.length+' 个文件，点 merge 合并到当前目录');E('f').value=''}).catch(function(e){tip('上传失败: '+e)})}
E('merge').onclick=function(){if(!staged)return;doMerge(false)}
function doMerge(force){rpc('merge',{tmpDir:staged,destDir:path,force:force}).then(function(j){if(j.ok){staged=null;E('merge').disabled=true;tip('合并完成');reload();return}if(j.__status===409){var names=(j.conflicts||[]).join('、');if(confirm('以下文件已存在，是否覆盖？\\n'+names))doMerge(true);return}tip(j.reason||'合并失败')})}
renderCrumb();reload();
</script></body></html>`;

function enc(s: string): Uint8Array {
  return new util.TextEncoder().encodeInto(s);
}

function dec(u: Uint8Array): string {
  return util.TextDecoder.create('utf-8', { fatal: false }).decodeToString(u);
}

function ascii(s: string): Uint8Array {
  const out = new Uint8Array(s.length);
  for (let i = 0; i < s.length; i++) {
    out[i] = s.charCodeAt(i) & 255;
  }
  return out;
}

function findBytes(hay: Uint8Array, needle: Uint8Array, from: number): number {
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

function percentDecode(s: string): string {
  const out: number[] = [];
  let i = 0;
  while (i < s.length) {
    const c = s.charCodeAt(i);
    if (c === 43) {
      out.push(32);
      i++;
    } else if (c === 37 && i + 2 < s.length) {
      const h = parseInt(s.substring(i + 1, i + 3), 16);
      if (!isNaN(h)) {
        out.push(h);
        i += 3;
      } else {
        out.push(c);
        i++;
      }
    } else if (c < 128) {
      out.push(c);
      i++;
    } else {
      const part = s.substring(i, i + 1);
      const bytes = enc(part);
      for (const b of bytes) {
        out.push(b);
      }
      i++;
    }
  }
  return dec(new Uint8Array(out));
}

interface Entry {
  name: string;
  type: string;
  size: number;
  mtime: number;
}

class RpcParams {
  path?: string;
  destDir?: string;
  newName?: string;
  src?: string;
  name?: string;
  content?: string;
  force?: boolean;
  recursive?: boolean;
  version?: string;
  tmpDir?: string;
}

class RpcReq {
  method?: string;
  params?: RpcParams;
}

class ConnCtx {
  conn: socket.TCPSocketConnection;
  pending: Uint8Array = new Uint8Array(0);
  method: string = '';
  url: string = '';
  boundary: string = '';
  contentLength: number = 0;
  headerEnd: number = -1;
  done: boolean = false;
  constructor(conn: socket.TCPSocketConnection) {
    this.conn = conn;
  }
}

const CRC_TABLE: number[] = (() => {
  const t: number[] = [];
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) {
      c = (c & 1) !== 0 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
    }
    t.push(c >>> 0);
  }
  return t;
})();

class Resp {
  ok?: boolean;
  reason?: string;
  entries?: Entry[];
  conflicts?: string[];
  content?: string;
  version?: string;
  tmpDir?: string;
}
class ZipEntry {
  name: string = '';
  data: Uint8Array = new Uint8Array(0);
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
      const he = findBytes(ctx.pending, ascii('\r\n\r\n'), 0);
      if (he < 0) {
        return;
      }
      ctx.headerEnd = he + 4;
      const head = dec(ctx.pending.subarray(0, he));
      const lines = head.split('\r\n');
      const first = lines[0].split(' ');
      ctx.method = first[0] ?? '';
      ctx.url = first.length > 1 ? first[1] : '/';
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
    }
    if (ctx.done) {
      return;
    }
    ctx.done = true;
    this.dispatch(ctx);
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

  private async dispatch(ctx: ConnCtx): Promise<void> {
    try {
      const u = ctx.url;
      const q = u.indexOf('?');
      const route = q >= 0 ? u.substring(0, q) : u;
      const query = q >= 0 ? u.substring(q + 1) : '';
      if (ctx.method === 'GET' || ctx.method === 'HEAD') {
        if (route === '/' || route === '/index.html') {
          this.sendBytes(ctx, 200, 'text/html; charset=utf-8', enc(PAGE));
          this.finish(ctx);
          return;
        }
        if (route === '/api/download') {
          this.handleDownload(ctx, query);
          return;
        }
        if (route === '/favicon.ico') {
          this.sendBytes(ctx, 204, 'text/plain', new Uint8Array(0));
          this.finish(ctx);
          return;
        }
        this.sendText(ctx, 404, 'not found');
        this.finish(ctx);
        return;
      }
      const body = ctx.pending.subarray(ctx.headerEnd);
      if (ctx.method === 'POST' && route === '/api/upload') {
        this.handleUpload(ctx, body, ctx.boundary);
        return;
      }
      if (ctx.method === 'POST' && route === '/api') {
        let reqText = dec(body).trim();
        if (reqText.length > 0 && reqText.charCodeAt(0) === 0xFEFF) {
          reqText = reqText.substring(1);
        }
        let req: RpcReq = new RpcReq();
        try {
          req = JSON.parse(reqText) as RpcReq;
        } catch (e) {
          this.sendJson(ctx, 400, this.respErr('JSON 非法:' + reqText.substring(0, 80) + ' len=' + body.length + ' cl=' + ctx.contentLength));
          this.finish(ctx);
          return;
        }
        this.handleRpc(ctx, req);
        return;
      }
      this.sendText(ctx, 404, 'not found');
      this.finish(ctx);
    } catch (e) {
      try {
        this.sendJson(ctx, 500, this.respErr(String(e)));
      } catch (e2) {
      }
      this.finish(ctx);
    }
  }

  private finish(ctx: ConnCtx): void {
    setTimeout(() => {
      this.dropConn(ctx);
      try {
        ctx.conn.close();
      } catch (e) {
      }
    }, 60);
  }

  private sendBytes(ctx: ConnCtx, code: number, mime: string, body: Uint8Array, extra: string = ''): void {
    const head = `HTTP/1.1 ${code} OK\r\nContent-Type: ${mime}\r\nContent-Length: ${body.length}\r\nConnection: close\r\nAccess-Control-Allow-Origin: *\r\n${extra}\r\n`;
    const hb = ascii(head);
    const all = new Uint8Array(hb.length + body.length);
    all.set(hb, 0);
    all.set(body, hb.length);
    ctx.conn.send({ data: all.buffer }).catch(() => {
    });
  }

  private sendText(ctx: ConnCtx, code: number, text: string): void {
    this.sendBytes(ctx, code, 'text/plain; charset=utf-8', enc(text));
  }

  private sendJson(ctx: ConnCtx, code: number, obj: object): void {
    this.sendBytes(ctx, code, 'application/json; charset=utf-8', enc(JSON.stringify(obj)));
  }

  private respOk(): Resp {
    const r = new Resp();
    r.ok = true;
    return r;
  }

  private respErr(reason: string): Resp {
    const r = new Resp();
    r.reason = reason;
    return r;
  }

  private respEntries(entries: Entry[]): Resp {
    const r = new Resp();
    r.ok = true;
    r.entries = entries;
    return r;
  }

  private respContent(content: string, version: string): Resp {
    const r = new Resp();
    r.ok = true;
    r.content = content;
    r.version = version;
    return r;
  }

  private respVersion(version: string): Resp {
    const r = new Resp();
    r.ok = true;
    r.version = version;
    return r;
  }

  private respTmp(tmpDir: string): Resp {
    const r = new Resp();
    r.ok = true;
    r.tmpDir = tmpDir;
    return r;
  }

  private respConflicts(conflicts: string[]): Resp {
    const r = new Resp();
    r.reason = '目标已存在';
    r.conflicts = conflicts;
    return r;
  }

  private rootReal(): string {
    return this.rootDir;
  }

  private safePath(v: string): string {
    let s = v;
    if (!s.startsWith('/')) {
      s = '/' + s;
    }
    const parts = s.split('/');
    const out: string[] = [];
    for (const p of parts) {
      if (p === '' || p === '.') {
        continue;
      }
      if (p === '..') {
        throw new Error('非法路径');
      }
      out.push(p);
    }
    let real = this.rootReal();
    for (const p of out) {
      real = real + '/' + p;
    }
    return real;
  }

  private isDirPath(v: string): boolean {
    return v.endsWith('/');
  }

  private trimSlash(v: string): string {
    let s = v;
    while (s.length > 1 && s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  private versionOf(real: string): string {
    const st = fs.statSync(real);
    return `${st.size}:${Math.floor(st.mtime)}`;
  }

  private readAll(real: string): Uint8Array {
    const st = fs.statSync(real);
    const buf = new ArrayBuffer(st.size);
    const file = fs.openSync(real, fs.OpenMode.READ_ONLY);
    try {
      let off = 0;
      while (off < st.size) {
        const n = fs.readSync(file.fd, buf, { offset: off, length: st.size - off });
        if (n <= 0) {
          break;
        }
        off += n;
      }
    } finally {
      fs.closeSync(file);
    }
    return new Uint8Array(buf);
  }

  private writeAll(real: string, data: Uint8Array): void {
    const file = fs.openSync(real, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      const buf = data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength);
      fs.writeSync(file.fd, buf);
    } finally {
      fs.closeSync(file);
    }
  }

  private mkdirs(real: string): void {
    if (real.startsWith(this.rootDir)) {
      const rel = real.substring(this.rootDir.length);
      const parts = rel.split('/');
      let cur = this.rootDir;
      for (const p of parts) {
        if (p === '') {
          continue;
        }
        cur = cur + '/' + p;
        try {
          fs.mkdirSync(cur);
        } catch (e) {
        }
      }
      return;
    }
    try {
      fs.mkdirSync(real);
    } catch (e) {
    }
  }

  private rmTree(real: string): void {
    let st: fs.Stat;
    try {
      st = fs.statSync(real);
    } catch (e) {
      return;
    }
    if (st.isDirectory()) {
      const names = fs.listFileSync(real);
      for (const n of names) {
        this.rmTree(real + '/' + n);
      }
      try {
        fs.rmdirSync(real);
      } catch (e) {
      }
    } else {
      try {
        fs.unlinkSync(real);
      } catch (e) {
      }
    }
  }

  private listDir(real: string): Entry[] {
    const out: Entry[] = [];
    const names = fs.listFileSync(real);
    for (const n of names) {
      if (n.startsWith('.')) {
        continue;
      }
      let st: fs.Stat;
      try {
        st = fs.statSync(real + '/' + n);
      } catch (e) {
        continue;
      }
      out.push({
        name: n,
        type: st.isDirectory() ? 'dir' : 'file',
        size: st.isDirectory() ? 0 : st.size,
        mtime: Math.floor(st.mtime)
      });
    }
    out.sort((a: Entry, b: Entry) => {
      if (a.type !== b.type) {
        return a.type === 'dir' ? -1 : 1;
      }
      return a.name.localeCompare(b.name);
    });
    return out;
  }

  private paramStr(p: RpcParams | undefined, key: string): string {
    if (p === undefined) {
      return '';
    }
    if (key === 'path') {
      return p.path ?? '';
    }
    if (key === 'destDir') {
      return p.destDir ?? '';
    }
    if (key === 'newName') {
      return p.newName ?? '';
    }
    if (key === 'src') {
      return p.src ?? '';
    }
    if (key === 'name') {
      return p.name ?? '';
    }
    if (key === 'content') {
      return p.content ?? '';
    }
    if (key === 'version') {
      return p.version ?? '';
    }
    if (key === 'tmpDir') {
      return p.tmpDir ?? '';
    }
    return '';
  }

  private handleRpc(ctx: ConnCtx, req: RpcReq): void {
    const m = req.method ?? '';
    const p = req.params;
    try {
      if (m === 'list') {
        const v = this.paramStr(p, 'path');
        const dir = this.isDirPath(v) ? v : v + '/';
        const entries = this.listDir(this.safePath(dir));
        this.sendJson(ctx, 200, this.respEntries(entries));
        this.finish(ctx);
        return;
      }
      if (m === 'read') {
        const v = this.paramStr(p, 'path');
        const real = this.safePath(v);
        const st = fs.statSync(real);
        if (st.size > 1024 * 1024) {
          this.sendJson(ctx, 406, this.respErr('文件过大，无法在线编辑'));
          this.finish(ctx);
          return;
        }
        const text = fs.readTextSync(real);
        this.sendJson(ctx, 200, this.respContent(text, this.versionOf(real)));
        this.finish(ctx);
        return;
      }
      if (m === 'write') {
        const v = this.paramStr(p, 'path');
        const real = this.safePath(v);
        const force = p !== undefined && p.force === true;
        let exists = false;
        try {
          exists = fs.accessSync(real);
        } catch (e) {
          exists = false;
        }
        if (exists && !force) {
          const ver = this.paramStr(p, 'version');
          if (ver !== '' && ver !== this.versionOf(real)) {
            this.sendJson(ctx, 409, this.respErr('文件已被修改'));
            this.finish(ctx);
            return;
          }
        }
        this.writeAll(real, enc(this.paramStr(p, 'content')));
        this.sendJson(ctx, 200, this.respVersion(this.versionOf(real)));
        this.finish(ctx);
        return;
      }
      if (m === 'mkdir') {
        const dir = this.safePath(this.paramStr(p, 'path'));
        const name = this.paramStr(p, 'name');
        const target = dir + '/' + name;
        let exists = false;
        try {
          exists = fs.accessSync(target);
        } catch (e) {
          exists = false;
        }
        if (exists) {
          this.sendJson(ctx, 409, this.respErr('已存在'));
          this.finish(ctx);
          return;
        }
        fs.mkdirSync(target);
        this.sendJson(ctx, 200, this.respOk());
        this.finish(ctx);
        return;
      }
      if (m === 'delete') {
        const real = this.safePath(this.paramStr(p, 'path'));
        this.rmTree(real);
        this.sendJson(ctx, 200, this.respOk());
        this.finish(ctx);
        return;
      }
      if (m === 'rename') {
        const srcV = this.trimSlash(this.paramStr(p, 'src'));
        const src = this.safePath(srcV);
        const name = this.paramStr(p, 'newName');
        if (name === '' || name.indexOf('/') >= 0) {
          this.sendJson(ctx, 400, this.respErr('名称非法'));
          this.finish(ctx);
          return;
        }
        const parent = src.substring(0, src.lastIndexOf('/'));
        const dest = parent + '/' + name;
        let exists = false;
        try {
          exists = fs.accessSync(dest);
        } catch (e) {
          exists = false;
        }
        if (exists) {
          this.sendJson(ctx, 409, this.respErr('目标已存在'));
          this.finish(ctx);
          return;
        }
        fs.renameSync(src, dest);
        this.sendJson(ctx, 200, this.respOk());
        this.finish(ctx);
        return;
      }
      if (m === 'move') {
        const src = this.safePath(this.trimSlash(this.paramStr(p, 'src')));
        const destDirV = this.paramStr(p, 'destDir');
        const destDir = this.safePath(this.isDirPath(destDirV) ? destDirV : destDirV + '/');
        const base = src.substring(src.lastIndexOf('/') + 1);
        const dest = destDir + '/' + base;
        let exists = false;
        try {
          exists = fs.accessSync(dest);
        } catch (e) {
          exists = false;
        }
        if (exists) {
          this.sendJson(ctx, 409, this.respErr('目标已存在'));
          this.finish(ctx);
          return;
        }
        fs.renameSync(src, dest);
        this.sendJson(ctx, 200, this.respOk());
        this.finish(ctx);
        return;
      }
      if (m === 'merge') {
        const tmpDir = this.safePath(this.isDirPath(this.paramStr(p, 'tmpDir')) ? this.paramStr(p, 'tmpDir') : this.paramStr(p, 'tmpDir') + '/');
        const destDir = this.safePath(this.isDirPath(this.paramStr(p, 'destDir')) ? this.paramStr(p, 'destDir') : this.paramStr(p, 'destDir') + '/');
        const force = p !== undefined && p.force === true;
        const conflicts = this.collectConflicts(tmpDir, destDir);
        if (!force && conflicts.length > 0) {
          this.sendJson(ctx, 409, this.respConflicts(conflicts));
          this.finish(ctx);
          return;
        }
        this.mergeTree(tmpDir, destDir, force);
        this.rmTree(tmpDir);
        this.sendJson(ctx, 200, this.respOk());
        this.finish(ctx);
        return;
      }
      this.sendJson(ctx, 404, this.respErr('未知方法'));
      this.finish(ctx);
    } catch (e) {
      this.sendJson(ctx, 500, this.respErr(String(e)));
      this.finish(ctx);
    }
  }

  private collectConflicts(srcDir: string, destDir: string): string[] {
    const out: string[] = [];
    let names: string[];
    try {
      names = fs.listFileSync(srcDir);
    } catch (e) {
      return out;
    }
    for (const n of names) {
      if (n.startsWith('.')) {
        continue;
      }
      const s = srcDir + '/' + n;
      const d = destDir + '/' + n;
      let have = false;
      let dstIsDir = false;
      try {
        const dst = fs.statSync(d);
        have = true;
        dstIsDir = dst.isDirectory();
      } catch (e) {
        have = false;
      }
      const sst = fs.statSync(s);
      if (sst.isDirectory()) {
        if (have && !dstIsDir) {
          out.push(n);
        } else if (have && dstIsDir) {
          const sub = this.collectConflicts(s, d);
          for (const x of sub) {
            out.push(n + '/' + x);
          }
        }
      } else {
        if (have) {
          out.push(n);
        }
      }
    }
    return out;
  }

  private mergeTree(srcDir: string, destDir: string, force: boolean): void {
    const names = fs.listFileSync(srcDir);
    this.mkdirs(destDir);
    for (const n of names) {
      if (n.startsWith('.')) {
        continue;
      }
      const s = srcDir + '/' + n;
      const d = destDir + '/' + n;
      const sst = fs.statSync(s);
      if (sst.isDirectory()) {
        this.mergeTree(s, d, force);
      } else {
        let exists = false;
        try {
          exists = fs.accessSync(d);
        } catch (e) {
          exists = false;
        }
        if (exists) {
          if (force) {
            try {
              fs.unlinkSync(d);
            } catch (e) {
            }
          }
        }
        if (force || !exists) {
          const data = this.readAll(s);
          this.writeAll(d, data);
        }
      }
    }
  }

  private handleUpload(ctx: ConnCtx, body: Uint8Array, boundary: string): void {
    try {
      const tmpV = '/.upload/' + Date.now() + '/';
      const tmpReal = this.safePath(tmpV);
      this.mkdirs(tmpReal);
      this.saveMultipart(body, boundary, tmpReal);
      this.sendJson(ctx, 200, this.respTmp(tmpV));
    } catch (e) {
      this.sendJson(ctx, 500, this.respErr(String(e)));
    }
    this.finish(ctx);
  }

  private saveMultipart(body: Uint8Array, boundary: string, tmpReal: string): void {
    if (boundary === '') {
      return;
    }
    const delim = ascii('--' + boundary);
    const sep = ascii('\r\n\r\n');
    let pos = findBytes(body, delim, 0);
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
      const next = findBytes(body, delim, headerStart);
      if (next < 0) {
        break;
      }
      const headerEnd = findBytes(body, sep, headerStart);
      if (headerEnd < 0 || headerEnd > next) {
        break;
      }
      const headerText = dec(body.subarray(headerStart, headerEnd));
      let contentEnd = next;
      if (contentEnd >= 2 && body[contentEnd - 2] === 13 && body[contentEnd - 1] === 10) {
        contentEnd -= 2;
      }
      const name = TransferService.pickFileName(headerText);
      if (name !== '') {
        const rel = name.split('\\').join('/');
        const parts = rel.split('/');
        const safe: string[] = [];
        for (const part of parts) {
          if (part === '' || part === '.' || part === '..') {
            continue;
          }
          safe.push(part);
        }
        if (safe.length > 0) {
          let target = tmpReal;
          for (let i = 0; i < safe.length - 1; i++) {
            target = target + '/' + safe[i];
            this.mkdirs(target);
          }
          target = target + '/' + safe[safe.length - 1];
          this.writeAll(target, body.subarray(headerEnd + 4, contentEnd));
        }
      }
      pos = next;
    }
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
    return headerText.substring(from, to).trim();
  }

  private handleDownload(ctx: ConnCtx, query: string): void {
    try {
      let pathV = '';
      const pairs = query.split('&');
      for (const pair of pairs) {
        const eq = pair.indexOf('=');
        if (eq > 0 && pair.substring(0, eq) === 'path') {
          pathV = percentDecode(pair.substring(eq + 1));
        }
      }
      if (pathV === '') {
        this.sendText(ctx, 400, 'missing path');
        this.finish(ctx);
        return;
      }
      const isDir = this.isDirPath(pathV);
      const real = this.safePath(pathV);
      if (isDir) {
        const entries: ZipEntry[] = [];
        const base = real.substring(real.lastIndexOf('/') + 1);
        this.collectZip(real, base + '/', entries);
        const zip = this.buildZip(entries);
        this.sendBytes(ctx, 200, 'application/zip',
          zip, 'Content-Disposition: attachment; filename="files.zip"\r\n');
        this.finish(ctx);
        return;
      }
      const st = fs.statSync(real);
      if (st.size > 64 * 1024 * 1024) {
        this.sendText(ctx, 413, 'file too large');
        this.finish(ctx);
        return;
      }
      const data = this.readAll(real);
      const name = real.substring(real.lastIndexOf('/') + 1);
      this.sendBytes(ctx, 200, 'application/octet-stream', data,
        `Content-Disposition: attachment; filename="${name}"\r\n`);
      this.finish(ctx);
    } catch (e) {
      try {
        this.sendText(ctx, 500, 'download failed');
      } catch (e2) {
      }
      this.finish(ctx);
    }
  }

  private collectZip(dir: string, prefix: string, out: ZipEntry[]): void {
    let names: string[];
    try {
      names = fs.listFileSync(dir);
    } catch (e) {
      return;
    }
    for (const n of names) {
      const p = dir + '/' + n;
      const st = fs.statSync(p);
      if (st.isDirectory()) {
        this.collectZip(p, prefix + n + '/', out);
      } else {
        out.push({ name: prefix + n, data: this.readAll(p) });
      }
    }
  }

  private buildZip(entries: ZipEntry[]): Uint8Array {
    const chunks: Uint8Array[] = [];
    const central: Uint8Array[] = [];
    let offset = 0;
    for (const e of entries) {
      const nameBytes = enc(e.name);
      const crc = TransferService.crc32(e.data);
      const local = new Uint8Array(30 + nameBytes.length + e.data.length);
      const lv = new DataView(local.buffer, local.byteOffset, local.byteLength);
      lv.setUint32(0, 0x04034b50, true);
      lv.setUint16(4, 20, true);
      lv.setUint16(6, 0x0800, true);
      lv.setUint16(8, 0, true);
      lv.setUint16(10, 0, true);
      lv.setUint16(12, 0, true);
      lv.setUint32(14, crc, true);
      lv.setUint32(18, e.data.length, true);
      lv.setUint32(22, e.data.length, true);
      lv.setUint16(26, nameBytes.length, true);
      lv.setUint16(28, 0, true);
      local.set(nameBytes, 30);
      local.set(e.data, 30 + nameBytes.length);
      chunks.push(local);

      const cen = new Uint8Array(46 + nameBytes.length);
      const cv = new DataView(cen.buffer, cen.byteOffset, cen.byteLength);
      cv.setUint32(0, 0x02014b50, true);
      cv.setUint16(4, 20, true);
      cv.setUint16(6, 20, true);
      cv.setUint16(8, 0x0800, true);
      cv.setUint16(10, 0, true);
      cv.setUint16(12, 0, true);
      cv.setUint16(14, 0, true);
      cv.setUint32(16, crc, true);
      cv.setUint32(20, e.data.length, true);
      cv.setUint32(24, e.data.length, true);
      cv.setUint16(28, nameBytes.length, true);
      cv.setUint16(30, 0, true);
      cv.setUint16(32, 0, true);
      cv.setUint16(34, 0, true);
      cv.setUint16(36, 0, true);
      cv.setUint32(38, 0, true);
      cv.setUint32(42, offset, true);
      cen.set(nameBytes, 46);
      central.push(cen);

      offset += local.length;
    }
    let centralSize = 0;
    for (const c of central) {
      centralSize += c.length;
    }
    const eocd = new Uint8Array(22);
    const ev = new DataView(eocd.buffer);
    ev.setUint32(0, 0x06054b50, true);
    ev.setUint16(4, 0, true);
    ev.setUint16(6, 0, true);
    ev.setUint16(8, entries.length, true);
    ev.setUint16(10, entries.length, true);
    ev.setUint32(12, centralSize, true);
    ev.setUint32(16, offset, true);
    ev.setUint16(20, 0, true);

    let total = eocd.length;
    for (const c of chunks) {
      total += c.length;
    }
    for (const c of central) {
      total += c.length;
    }
    const out = new Uint8Array(total);
    let o = 0;
    for (const c of chunks) {
      out.set(c, o);
      o += c.length;
    }
    for (const c of central) {
      out.set(c, o);
      o += c.length;
    }
    out.set(eocd, o);
    return out;
  }

  private static crc32(data: Uint8Array): number {
    let c = 0xFFFFFFFF;
    for (const b of data) {
      c = CRC_TABLE[(c ^ b) & 0xFF] ^ (c >>> 8);
    }
    return (c ^ 0xFFFFFFFF) >>> 0;
  }
}
