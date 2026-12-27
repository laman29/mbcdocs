import { socket } from '@kit.NetworkKit';
import { wifiManager } from '@kit.ConnectivityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { taskpool, util } from '@kit.ArkTS';
import { AppLog } from './AppLog';
import { getCurrentLang, tr, tr1, tr2 } from './I18n';

const PAGE: string = `<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>mbcdocs 文件面板</title>
<style>
  :root {
    --bg: #ffffff;
    --fg: #111827;
    --muted: #6b7280;
    --line: #e5e7eb;
    --line-soft: #f0f1f3;
    --hover: #f5f6f8;
    --sel: #e8f0fe;
    --accent: #2563eb;
    --danger: #dc2626;
    --radius: 0.375em;
    --row-h: 2.375em;
    --w-size: 6.5em;
    --w-mtime: 10em;
    --w-act: 7.5em;
  }
  * { box-sizing: border-box; }
  html, body { height: 100%; }
  body {
    margin: 0; background: var(--bg); color: var(--fg);
    font: 1rem/1.45 system-ui, -apple-system, "Segoe UI", "Noto Sans SC", "PingFang SC", sans-serif;
    display: flex; flex-direction: column; overflow: hidden;
  }
  .hidden { display: none !important; }
  .muted { color: var(--muted); }
  .grow { flex: 1 1 auto; min-width: 0; }
  .ellip { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  button {
    font: inherit; font-size: 0.9em; padding: 0.25em 0.8em;
    border: 0.0625em solid var(--line); background: #fff; color: var(--fg);
    border-radius: var(--radius); cursor: pointer; white-space: nowrap;
  }
  button:hover:not(:disabled) { background: var(--hover); }
  button:disabled { opacity: 0.45; cursor: default; }
  button.primary { background: var(--accent); border-color: var(--accent); color: #fff; }
  button.primary:hover:not(:disabled) { filter: brightness(0.95); }
  button.danger { color: #fff; background: var(--danger); border-color: var(--danger); }
  input[type="text"] {
    font: inherit; font-size: 0.9em; padding: 0.25em 0.5em;
    border: 0.0625em solid var(--line); border-radius: var(--radius);
    background: #fff; color: inherit; width: 100%;
  }
  header {
    flex: 0 0 auto; border-bottom: 0.0625em solid var(--line);
    padding: 0.45em 0.75em; display: flex; flex-direction: column; gap: 0.45em; background: #fff;
  }
  .pathbar {
    display: flex; align-items: center; white-space: nowrap;
    overflow: hidden; min-height: 1.7em; font-size: 1.05em;
  }
  .pathbar .seg { cursor: pointer; border-radius: 0.2em; padding: 0 0.1em; }
  .pathbar .seg:hover { background: var(--hover); text-decoration: underline; }
  .pathbar .sep2 { color: var(--muted); }
  .toolbar { display: flex; flex-wrap: wrap; align-items: center; gap: 0.45em; }
  .toolbar .sep { width: 0.0625em; height: 1.4em; background: var(--line); }
  main { flex: 1 1 auto; display: flex; min-height: 0; }
  .list-pane { position: relative; flex: 1 1 auto; display: flex; flex-direction: column; min-width: 0; }
  .list-head {
    flex: 0 0 auto; display: grid;
    grid-template-columns: minmax(0, 1fr) var(--w-size) var(--w-mtime) var(--w-act);
    border-bottom: 0.0625em solid var(--line); background: #fafafa; user-select: none;
  }
  .list-head .cell {
    padding: 0.3em 0.65em; font-size: 0.85em; color: var(--muted);
    white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
  }
  .viewport { flex: 1 1 auto; overflow: auto; position: relative; min-height: 0; }
  .row {
    display: grid; grid-template-columns: minmax(0, 1fr) var(--w-size) var(--w-mtime) var(--w-act);
    height: var(--row-h); line-height: var(--row-h);
    border-bottom: 0.0625em solid var(--line-soft); user-select: none; cursor: default;
  }
  .row:hover { background: var(--hover); }
  .row.sel { background: var(--sel); }
  .row .cell { font-size: 0.92em; padding: 0 0.65em; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; min-width: 0; }
  .row .c-name { display: flex; align-items: center; gap: 0.35em; }
  .row .c-name .icon { flex: 0 0 auto; width: 1.4em; text-align: center; font-size: 0.9em; }
  .row .c-name .name-text { flex: 1 1 auto; min-width: 0; overflow: hidden; text-overflow: ellipsis; }
  .row .c-num { text-align: right; color: var(--muted); }
  .row .c-act { display: flex; align-items: center; gap: 0.25em; }
  .row .c-act button { padding: 0.05em 0.45em; font-size: 0.8em; line-height: 1.5; }
  .empty {
    position: absolute; inset: 0; display: flex; align-items: center; justify-content: center;
    color: var(--muted); pointer-events: none; font-size: 0.95em;
  }
  .staged {
    flex: 0 0 22vw; min-width: 13em; max-width: 40vw;
    border-left: 0.0625em solid var(--line); display: flex; flex-direction: column;
    min-height: 0; background: #fcfcfd;
  }
  .staged-head {
    flex: 0 0 auto; display: flex; align-items: center; justify-content: space-between;
    gap: 0.5em; padding: 0.5em 0.75em; border-bottom: 0.0625em solid var(--line);
    font-size: 0.9em; font-weight: 600;
  }
  .staged-body { flex: 1 1 auto; overflow: auto; padding: 0.5em 0.75em; font-size: 0.88em; }
  .staged-foot { flex: 0 0 auto; display: flex; justify-content: flex-end; padding: 0.5em 0.75em; border-top: 0.0625em solid var(--line); }
  .frow { padding: 0.08em 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  footer.upload-zone {
    flex: 0 0 auto; display: flex; align-items: center; gap: 0.5em;
    padding: 0.4em 0.75em; border-top: 0.0625em solid var(--line); background: #fff; font-size: 0.9em;
  }
  .drop {
    flex: 1 1 auto; border: 0.0625em dashed var(--line); border-radius: var(--radius);
    padding: 0.45em 0.7em; color: var(--muted); text-align: center; cursor: pointer;
    transition: background 0.15s, border-color 0.15s, color 0.15s;
  }
  .drop.over { background: var(--sel); border-color: var(--accent); color: var(--fg); }
  .upload-status { flex: 0 0 auto; color: var(--muted); font-size: 0.85em; min-width: 6em; text-align: right; }
  .queue { flex: 0 1 32vw; max-height: 4.2em; overflow: auto; font-size: 0.8em; color: var(--muted); border-left: 0.0625em solid var(--line); padding-left: 0.6em; }
  .upbtns { display: flex; gap: 0.4em; flex: 0 0 auto; }
  #toasts { position: fixed; right: 1em; bottom: 1em; display: flex; flex-direction: column; gap: 0.45em; z-index: 50; max-width: 34vw; }
  .toast {
    background: #111827; color: #fff; padding: 0.5em 0.8em; border-radius: var(--radius);
    font-size: 0.85em; box-shadow: 0 0.25em 0.75em rgba(0,0,0,0.18); word-break: break-word;
  }
  .toast.err { background: #b91c1c; }
  .toast.ok { background: #15803d; }
  .overlay {
    position: fixed; inset: 0; z-index: 40; display: flex; align-items: center;
    justify-content: center; padding: 2vh 2vw; background: rgba(17,24,39,0.35);
  }
  .modal {
    display: flex; flex-direction: column; width: min(42em, 92vw); max-height: 88vh;
    background: #fff; border-radius: 0.5em; box-shadow: 0 0.5em 2em rgba(0,0,0,0.2); overflow: hidden;
  }
  .modal.wide { width: min(60em, 96vw); }
  .modal-head {
    display: flex; align-items: center; justify-content: space-between; gap: 0.5em;
    padding: 0.65em 1em; border-bottom: 0.0625em solid var(--line); font-weight: 600;
  }
  .modal-body { padding: 0.9em 1em; overflow: auto; display: flex; flex-direction: column; gap: 0.6em; }
  .modal-foot { display: flex; justify-content: flex-end; gap: 0.5em; padding: 0.65em 1em; border-top: 0.0625em solid var(--line); }
  .icon-btn { border: none; background: transparent; font-size: 1.2em; line-height: 1; padding: 0 0.3em; color: var(--muted); }
  .icon-btn:hover:not(:disabled) { background: var(--hover); color: var(--fg); }
  .field { display: flex; align-items: center; gap: 0.6em; }
  .field > label { flex: 0 0 5em; color: var(--muted); font-size: 0.9em; }
  .editor {
    width: 100%; height: 52vh; resize: vertical; font-size: 0.9em; line-height: 1.5;
    font-family: ui-monospace, SFMono-Regular, Consolas, "Liberation Mono", monospace;
    border: 0.0625em solid var(--line); border-radius: var(--radius); padding: 0.5em 0.65em;
    white-space: pre; overflow: auto;
  }
  .tablewrap { max-height: 40vh; overflow: auto; border: 0.0625em solid var(--line); border-radius: var(--radius); }
  .conflict-table { width: 100%; border-collapse: collapse; font-size: 0.85em; }
  .conflict-table th, .conflict-table td { padding: 0.3em 0.55em; text-align: left; white-space: nowrap; border-bottom: 0.0625em solid var(--line-soft); }
  .conflict-table th { color: var(--muted); font-weight: 500; background: #fafafa; }
</style>
</head>
<body>

<header>
  <div id="pathbar" class="pathbar"></div>
  <div class="toolbar">
    <button type="button" id="btnRefresh">刷新</button>
    <button type="button" id="btnMkdir">新建文件夹</button>
    <button type="button" id="btnNewFile">新建文件</button>
    <button type="button" id="btnEdit">编辑</button>
    <span class="sep"></span>
    <button type="button" id="btnRename">重命名</button>
    <button type="button" id="btnMove">移动</button>
    <button type="button" id="btnDownload">下载</button>
    <span class="sep"></span>
    <button type="button" id="btnDelete" class="danger">删除</button>
    <span class="grow"></span>
    <span id="selInfo" class="muted" style="font-size:0.85em"></span>
  </div>
</header>

<main>
  <section class="list-pane">
    <div class="list-head">
      <div class="cell">名称</div>
      <div class="cell" style="text-align:right">大小</div>
      <div class="cell">修改时间</div>
      <div class="cell">操作</div>
    </div>
    <div id="viewport" class="viewport"><div id="rows"></div></div>
    <div id="empty" class="empty hidden">空文件夹</div>
  </section>
  </main>

<footer class="upload-zone">
  <div class="upbtns"><button type="button" id="pickFiles" class="primary">上传文件</button><button type="button" id="pickDir">上传文件夹</button></div>
  <div id="drop" class="drop">或把文件拖到这里</div>
  <div id="queue" class="queue hidden"></div>
  <div class="upbtns">
    <button type="button" id="btnStage" class="primary" disabled>上传</button>
    <button type="button" id="btnClearQueue" disabled>清空</button>
  </div>
  <div id="uploadStatus" class="upload-status"></div>
</footer>

<input type="file" id="fileInput" multiple class="hidden">
<input type="file" id="dirInput" multiple webkitdirectory directory class="hidden">
<div id="toasts"></div>
<div id="modalRoot"></div>

<script>
var path = '/';
var list = [];
var sel = null;

function E(id) { return document.getElementById(id); }
function toast(msg, kind) {
  var d = document.createElement('div');
  d.className = 'toast' + (kind ? ' ' + kind : '');
  d.textContent = msg;
  E('toasts').appendChild(d);
  setTimeout(function () { d.remove(); }, kind === 'err' ? 5000 : 2600);
}
function esc(s) { return String(s).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
function fmt(n) { if (n < 1024) return n + ' B'; if (n < 1048576) return (n / 1024).toFixed(1) + ' KB'; return (n / 1048576).toFixed(2) + ' MB'; }
function tm(t) {
  var d = new Date(t * 1000);
  function p(x) { return (x < 10 ? '0' : '') + x; }
  return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate()) + ' ' + p(d.getHours()) + ':' + p(d.getMinutes());
}
function abs(name) { return path === '/' ? '/' + name : path + name; }
function api(method, params) {
  return fetch('/api', {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ method: method, params: params || {} })
  }).then(function (r) { return r.json().then(function (j) { j.__status = r.status; return j; }); });
}
function renderPath() {
  var bar = E('pathbar');
  bar.innerHTML = '';
  var root = document.createElement('span');
  root.className = 'seg'; root.textContent = '/'; root.onclick = function () { go('/'); };
  bar.appendChild(root);
  var segs = path.split('/').filter(Boolean);
  var acc = '';
  segs.forEach(function (s, i) {
    if (i > 0) {
      var sp = document.createElement('span'); sp.className = 'sep2'; sp.textContent = '/'; bar.appendChild(sp);
    }
    acc += '/' + s;
    var a = document.createElement('span'); a.className = 'seg'; a.textContent = s;
    var target = acc + '/';
    a.onclick = function () { go(target); };
    bar.appendChild(a);
  });
  if (segs.length) {
    var tail = document.createElement('span'); tail.className = 'sep2'; tail.textContent = '/'; bar.appendChild(tail);
  }
}
function go(p) { path = p; sel = null; renderPath(); reload(); }
function reload() {
  api('list', { path: path }).then(function (j) {
    if (!j.ok) { toast(j.reason || '加载失败', 'err'); return; }
    list = j.entries || [];
    renderList();
  }).catch(function (e) { toast('请求失败: ' + e, 'err'); });
}
function renderList() {
  var rows = E('rows');
  rows.innerHTML = '';
  E('empty').className = list.length ? 'empty hidden' : 'empty';
  list.forEach(function (it) {
    var isDir = it.type === 'dir';
    var tr = document.createElement('div');
    tr.className = 'row' + (sel && sel.name === it.name ? ' sel' : '');
    var n = document.createElement('div');
    n.className = 'cell c-name';
    n.innerHTML = '<span class="icon">' + (isDir ? '📁' : '📄') + '</span><span class="name-text">' + esc(it.name) + (isDir ? ' /' : '') + '</span>';
    n.onclick = function (e) { onRowClick(e, it); };
    n.ondblclick = function () { if (!isDir) openEdit(abs(it.name)); };
    n.oncontextmenu = function (e) { e.preventDefault(); onRowClick(e, it); };
    var sz = document.createElement('div'); sz.className = 'cell c-num'; sz.textContent = isDir ? '-' : fmt(it.size);
    var mt = document.createElement('div'); mt.className = 'cell muted'; mt.textContent = tm(it.mtime);
    var ac = document.createElement('div'); ac.className = 'cell c-act';
    if (isDir) {
      var bOpen = document.createElement('button'); bOpen.textContent = '打开'; bOpen.onclick = function () { go(abs(it.name) + '/'); }; ac.appendChild(bOpen);
    } else {
      var bDl = document.createElement('button'); bDl.textContent = '下载'; bDl.onclick = function () { download(abs(it.name)); }; ac.appendChild(bDl);
      var bEd = document.createElement('button'); bEd.textContent = '编辑'; bEd.onclick = function () { openEdit(abs(it.name)); }; ac.appendChild(bEd);
    }
    tr.appendChild(n); tr.appendChild(sz); tr.appendChild(mt); tr.appendChild(ac);
    rows.appendChild(tr);
  });
  updateSel();
}
var lastNavAt = 0;
function onRowClick(e, it) {
  if (lastNavAt && Date.now() - lastNavAt < 280) return;
  if (it.type === 'dir') { lastNavAt = Date.now(); go(abs(it.name) + '/'); return; }
  sel = it; renderList(); updateSel();
}
function updateSel() {
  E('selInfo').textContent = sel ? sel.name : '';
  var editing = sel && sel.type === 'file';
  E('btnEdit').disabled = !editing;
  E('btnRename').disabled = !sel;
  E('btnMove').disabled = !sel;
  E('btnDelete').disabled = !sel;
  E('btnDownload').disabled = !sel;
}
function download(p) { location.href = '/api/download?path=' + encodeURIComponent(p); }

function showModal(title, bodyHTML, buttons, wide) {
  var root = E('modalRoot');
  root.innerHTML =
    '<div class="overlay"><div class="modal' + (wide ? ' wide' : '') + '">' +
    '<div class="modal-head"><span>' + esc(title) + '</span><button type="button" class="icon-btn" id="mClose">×</button></div>' +
    '<div class="modal-body" id="mBody">' + bodyHTML + '</div>' +
    '<div class="modal-foot" id="mFoot"></div></div></div>';
  E('mClose').onclick = closeModal;
  var foot = E('mFoot');
  (buttons || []).forEach(function (b) {
    var el = document.createElement('button');
    el.type = 'button'; el.textContent = b.text;
    if (b.kind === 'primary') el.className = 'primary';
    if (b.kind === 'danger') el.className = 'danger';
    el.onclick = function () { b.onClick(); };
    foot.appendChild(el);
  });
  return root;
}
function closeModal() { E('modalRoot').innerHTML = ''; }

function mkdirDialog() {
  showModal('新建文件夹',
    '<div class="field"><label>名称</label><input type="text" id="mName" value="新建文件夹"></div>',
    [{ text: '取消', onClick: closeModal }, {
      text: '创建', kind: 'primary', onClick: function () {
        var name = E('mName').value.trim();
        if (!name) { toast('名称不能为空', 'err'); return; }
        api('mkdir', { path: path, name: name }).then(function (j) {
          closeModal();
          if (!j.ok) { toast(j.reason || '创建失败', 'err'); return; }
          toast('已创建 ' + name, 'ok'); reload();
        });
      }
    }]);
}
function renameDialog() {
  if (!sel) return;
  var old = sel.name;
  showModal('重命名',
    '<div class="field"><label>新名称</label><input type="text" id="mName" value="' + esc(old) + '"></div>',
    [{ text: '取消', onClick: closeModal }, {
      text: '确定', kind: 'primary', onClick: function () {
        var name = E('mName').value.trim();
        if (!name) { toast('名称不能为空', 'err'); return; }
        var np = sel.type === 'dir' ? abs(old) + '/' : abs(old);
        api('rename', { src: np, newName: name }).then(function (j) {
          closeModal();
          if (!j.ok) { toast(j.reason || '重命名失败', 'err'); return; }
          toast('已重命名', 'ok'); sel = null; reload();
        });
      }
    }]);
}
function moveDialog() {
  if (!sel) return;
  showModal('移动到',
    '<div class="field"><label>目标目录</label><input type="text" id="mDest" value="/"></div>',
    [{ text: '取消', onClick: closeModal }, {
      text: '移动', kind: 'primary', onClick: function () {
        var d = E('mDest').value.trim();
        if (!d) { toast('目录不能为空', 'err'); return; }
        if (d.charAt(d.length - 1) !== '/') d += '/';
        var np = sel.type === 'dir' ? abs(sel.name) + '/' : abs(sel.name);
        api('move', { src: np, destDir: d }).then(function (j) {
          closeModal();
          if (!j.ok) { toast(j.reason || '移动失败', 'err'); return; }
          toast('已移动', 'ok'); sel = null; reload();
        });
      }
    }]);
}
function deleteDialog() {
  if (!sel) return;
  var np = sel.type === 'dir' ? abs(sel.name) + '/' : abs(sel.name);
  showModal('删除', '<div>确定删除 <b>' + esc(sel.name) + (sel.type === 'dir' ? '/' : '') + '</b> ？</div>',
    [{ text: '取消', onClick: closeModal }, {
      text: '删除', kind: 'danger', onClick: function () {
        api('delete', { path: np, recursive: true }).then(function (j) {
          closeModal();
          if (!j.ok) { toast(j.reason || '删除失败', 'err'); return; }
          toast('已删除', 'ok'); sel = null; reload();
        });
      }
    }]);
}
function openEdit(p) {
  api('read', { path: p }).then(function (j) {
    if (!j.ok) { toast(j.reason || '读取失败', 'err'); return; }
    var ver = j.version;
    showModal('编辑 ' + p,
      '<textarea class="editor" id="mText"></textarea>',
      [{ text: '关闭', onClick: closeModal }, {
        text: '保存', kind: 'primary', onClick: function () { saveEdit(p, ver, false); }
      }], true);
    E('mText').value = j.content;
  });
}
function saveEdit(p, ver, force) {
  api('write', { path: p, content: E('mText').value, version: force ? '' : ver, force: force }).then(function (j) {
    if (j.ok) { closeModal(); toast('已保存', 'ok'); reload(); return; }
    if (j.__status === 409) {
      showModal('文件已被修改', '<div>文件在别处被改过，是否覆盖？</div>',
        [{ text: '取消', onClick: closeModal }, { text: '覆盖', kind: 'danger', onClick: function () { saveEdit(p, ver, true); } }]);
      return;
    }
    toast(j.reason || '保存失败', 'err');
  });
}

var pending = [];
function relName(f) { return f.webkitRelativePath || f.name; }
function countPending() { return pending.length; }
function addPending(files) {
  if (!files || !files.length) return;
  for (var i = 0; i < files.length; i++) {
    var nm = relName(files[i]);
    var dup = false;
    for (var j = 0; j < pending.length; j++) { if (relName(pending[j]) === nm) { dup = true; break; } }
    if (!dup) pending.push(files[i]);
  }
  renderQueue();
}
function renderQueue() {
  var q = E('queue');
  if (!pending.length) { q.className = 'queue hidden'; q.innerHTML = ''; }
  else {
    var names = [];
    for (var i = 0; i < pending.length && i < 6; i++) names.push(esc(relName(pending[i])));
    q.className = 'queue';
    q.innerHTML = '待上传 ' + pending.length + ' 个：' + names.join('、') + (pending.length > 6 ? ' …' : '');
  }
  E('btnStage').disabled = pending.length === 0;
  E('btnClearQueue').disabled = pending.length === 0;
}
function uploadPending() {
  if (!pending.length) return;
  var items = pending.slice();
  var dest = path;
  var done = 0;
  E('uploadStatus').textContent = 'Uploading...';
  function next() {
    if (done >= items.length) {
      E('uploadStatus').textContent = 'Upload complete';
      E('fileInput').value = '';
      pending = [];
      renderQueue();
      reload();
      toast('Upload complete', 'ok');
      return;
    }
    var f = items[done];
    fetch('/api/uploadraw?path=' + encodeURIComponent(dest) + '&name=' + encodeURIComponent(relName(f)), {
      method: 'POST',
      headers: { 'Content-Type': 'application/octet-stream' },
      body: f
    }).then(function (r) { return r.json(); }).then(function (j) {
      if (!j.ok) {
        E('uploadStatus').textContent = '';
        toast(j.reason || 'Upload failed', 'err');
        return;
      }
      done++;
      next();
    }).catch(function (e) {
      E('uploadStatus').textContent = '';
      toast('Upload failed: ' + e, 'err');
    });
  }
  next();
}function existsName(name) {
  for (var i = 0; i < list.length; i++) { if (list[i].name === name) return true; }
  return false;
}
function suggestName(base, ext) {
  var name = base + ext;
  if (!existsName(name)) return name;
  for (var n = 1; n < 1000; n++) {
    var cand = base + '(' + n + ')' + ext;
    if (!existsName(cand)) return cand;
  }
  return name;
}
function createFile(name, force) {
  var np = (path === '/' ? '/' : path) + name;
  api('write', { path: np, content: '', version: '', force: force }).then(function (j) {
    if (!j.ok) { toast(j.reason || '创建失败', 'err'); return; }
    closeModal();
    toast('已创建 ' + name, 'ok');
    reload();
    openEdit(np);
  });
}
function newFileDialog() {
  var sug = suggestName('未命名', '.txt');
  showModal('新建文件',
    '<div class="field"><label>名称</label><input type="text" id="mName" value="' + esc(sug) + '"></div>',
    [{ text: '取消', onClick: closeModal }, {
      text: '创建', kind: 'primary', onClick: function () {
        var name = E('mName').value.trim();
        if (!name) { toast('名称不能为空', 'err'); return; }
        if (!existsName(name)) { createFile(name, false); return; }
        showModal('文件已存在', '<div><b>' + esc(name) + '</b> 已存在，是否覆盖为空文件？</div>',
          [{ text: '取消', onClick: function () { closeModal(); newFileDialog(); } },
          { text: '覆盖', kind: 'danger', onClick: function () { createFile(name, true); } }]);
      }
    }]);
  E('mName').value = sug;
}
E('btnRefresh').onclick = reload;
E('btnNewFile').onclick = newFileDialog;
E('btnStage').onclick = uploadPending;
E('btnClearQueue').onclick = function () { pending = []; renderQueue(); };
E('btnMkdir').onclick = mkdirDialog;
E('btnEdit').onclick = function () { if (sel && sel.type === 'file') openEdit(abs(sel.name)); };
E('btnRename').onclick = renameDialog;
E('btnMove').onclick = moveDialog;
E('btnDownload').onclick = function () { if (sel) download(sel.type === 'dir' ? abs(sel.name) + '/' : abs(sel.name)); };
E('btnDelete').onclick = deleteDialog;
E('drop').onclick = function () { E('fileInput').click(); };
E('pickFiles').onclick = function () { E('fileInput').click(); };
E('pickDir').onclick = function () { E('dirInput').click(); };
E('dirInput').onchange = function () { addPending(E('dirInput').files); E('dirInput').value = ''; };
E('fileInput').onchange = function () { addPending(E('fileInput').files); E('fileInput').value = ''; };
['dragenter', 'dragover'].forEach(function (ev) {
  E('drop').addEventListener(ev, function (e) { e.preventDefault(); E('drop').className = 'drop over'; });
});
['dragleave', 'drop'].forEach(function (ev) {
  E('drop').addEventListener(ev, function (e) { e.preventDefault(); E('drop').className = 'drop'; });
});
E('drop').addEventListener('drop', function (e) {
  if (e.dataTransfer && e.dataTransfer.files && e.dataTransfer.files.length) addPending(e.dataTransfer.files);
});
renderPath(); reload();
</script>
</body>
</html>`;

function enc(s: string): Uint8Array {
  if (s.length === 0) {
    return new Uint8Array(0);
  }
  const out = new util.TextEncoder().encodeInto(s);
  return out === undefined ? new Uint8Array(0) : out;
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
  chunks: Uint8Array[] = [];
  bodyLen: number = 0;
  body: Uint8Array = new Uint8Array(0);
  sink: MultipartSink | null = null;
  tmpV: string = '';
  tmpReal: string = '';
  uploadDestV: string = '/';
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
@Concurrent
function writeChunkTask(fd: number, data: ArrayBuffer): void {
  fs.writeSync(fd, data);
}

class WriteItem {
  fd: number = -1;
  data: ArrayBuffer = new ArrayBuffer(0);

  constructor(fd: number, data: ArrayBuffer) {
    this.fd = fd;
    this.data = data;
  }
}

class MultipartSink {
  private delim: Uint8Array;
  private buf: Uint8Array = new Uint8Array(0);
  private tmpReal: string = '';
  private fd: number = -1;
  private inBody: boolean = false;
  private count: number = 0;
  private parts: Uint8Array[] = [];
  private partsLen: number = 0;
  private queue: WriteItem[] = [];
  private writing: boolean = false;
  private closingFds: number[] = [];
  private writeErr: string = '';
  private rawMode: boolean = false;
  private rawName: string = '';

  constructor(tmpReal: string, boundary: string, rawName: string = '') {
    this.tmpReal = tmpReal;
    this.delim = ascii('\r\n--' + boundary);
    this.rawName = rawName;
    this.rawMode = rawName !== '';
  }

  feed(data: Uint8Array): void {
    if (this.rawMode) {
      if (this.fd < 0) {
        this.startFile(this.rawName);
      }
      this.writeSlice(data);
      return;
    }
    const step = 65536;
    let off = 0;
    while (off < data.length) {
      const end = Math.min(off + step, data.length);
      const part = data.subarray(off, end);
      const merged = new Uint8Array(this.buf.length + part.length);
      merged.set(this.buf, 0);
      merged.set(part, this.buf.length);
      this.buf = merged;
      this.pump();
      off = end;
    }
    if (data.length === 0) {
      this.pump();
    }
  }

  finish(): Promise<number> {
    if (!this.rawMode) {
      this.pump();
    }
    this.closeFile();
    return new Promise<number>((resolve, reject) => {
      const check = (): void => {
        if (this.writeErr !== '') {
          reject(new Error(this.writeErr));
          return;
        }
        if (!this.writing && this.queue.length === 0) {
          try {
            this.flushOut();
          } catch (e) {
            reject(e);
            return;
          }
          if (!this.writing && this.queue.length === 0) {
            this.closeDoneFds();
            resolve(this.count);
            return;
          }
        }
        setTimeout(check, 10);
      };
      check();
    });
  }

  private pump(): void {
    let guard = 0;
    while (guard < 100000) {
      guard++;
      if (!this.inBody) {
        const he = findBytes(this.buf, ascii('\r\n\r\n'), 0);
        if (he < 0) {
          return;
        }
        const head = dec(this.buf.subarray(0, he));
        this.buf = this.copy(this.buf.subarray(he + 4));
        const name = TransferService.pickFileName(head);
        if (name === '') {
          const d0 = findBytes(this.buf, this.delim, 0);
          if (d0 < 0) {
            return;
          }
          this.buf = this.copy(this.buf.subarray(d0 + this.delim.length));
          this.skipLead();
          continue;
        }
        this.startFile(name);
        this.inBody = true;
        continue;
      }
      const d = findBytes(this.buf, this.delim, 0);
      if (d < 0) {
        const keep = this.delim.length + 1;
        if (this.buf.length > keep) {
          this.writeSlice(this.buf.subarray(0, this.buf.length - keep));
          this.buf = this.copy(this.buf.subarray(this.buf.length - keep));
        }
        return;
      }
      this.writeSlice(this.buf.subarray(0, d));
      this.closeFile();
      this.inBody = false;
      this.buf = this.copy(this.buf.subarray(d + this.delim.length));
      this.skipLead();
    }
  }

  private skipLead(): void {
    if (this.buf.length >= 2 && this.buf[0] === 45 && this.buf[1] === 45) {
      this.buf = this.copy(this.buf.subarray(2));
    }
    if (this.buf.length >= 2 && this.buf[0] === 13 && this.buf[1] === 10) {
      this.buf = this.copy(this.buf.subarray(2));
    }
  }

  private copy(a: Uint8Array): Uint8Array {
    const out = new Uint8Array(a.length);
    out.set(a, 0);
    return out;
  }

  private startFile(name: string): void {
    const rel = name.split('\\').join('/');
    const parts = rel.split('/');
    let base = '';
    for (const part of parts) {
      if (part === '' || part === '.' || part === '..') {
        continue;
      }
      base = part;
    }
    if (base === '') {
      this.fd = -1;
      return;
    }
    try {
      fs.mkdirSync(this.tmpReal);
    } catch (e) {
    }
    const target = this.tmpReal + '/' + base;
    this.fd = fs.openSync(target, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC).fd;
    this.count = this.count + 1;
  }

  private writeSlice(data: Uint8Array): void {
    if (this.fd < 0 || data.length === 0) {
      return;
    }
    const copy = new Uint8Array(data.length);
    copy.set(data, 0);
    this.parts.push(copy);
    this.partsLen += copy.length;
    if (this.partsLen >= 1048576) {
      this.flushOut();
    }
  }

  private flushOut(): void {
    if (this.fd < 0 || this.partsLen === 0) {
      return;
    }
    const ab = new ArrayBuffer(this.partsLen);
    const all = new Uint8Array(ab);
    let off = 0;
    for (const part of this.parts) {
      all.set(part, off);
      off += part.length;
    }
    this.parts = [];
    this.partsLen = 0;
    this.queue.push(new WriteItem(this.fd, ab));
    this.pumpWrite();
  }

  private pumpWrite(): void {
    if (this.writing) {
      return;
    }
    if (this.queue.length === 0) {
      this.closeDoneFds();
      return;
    }
    const item = this.queue.shift() as WriteItem;
    this.writing = true;
    taskpool.execute(writeChunkTask, item.fd, item.data).then(() => {
      this.writing = false;
      this.pumpWrite();
    }).catch((e: Object) => {
      this.writing = false;
      this.writeErr = String(e);
      this.pumpWrite();
    });
  }

  private closeDoneFds(): void {
    for (const fd of this.closingFds) {
      try {
        fs.closeSync(fd);
      } catch (e) {
      }
    }
    this.closingFds = [];
  }

  private closeFile(): void {
    if (this.fd < 0) {
      return;
    }
    this.flushOut();
    const fd = this.fd;
    this.fd = -1;
    this.closingFds.push(fd);
    this.pumpWrite();
  }
}
class ZipMeta {
  name: string = '';
  real: string = '';
  size: number = 0;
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
  status: string = tr(getCurrentLang(), 'status_idle');
  doneCount: number = 0;

  private server: socket.TCPSocketServer | null = null;
  private rootDir: string = '';
  private conns: ConnCtx[] = [];
  private uploadedCount: number = 0;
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
    this.uploadedCount = 0;
    try {
      this.rmTree(this.rootDir + '/.upload');
    } catch (e) {
    }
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
        this.status = tr(getCurrentLang(), 'status_none');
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
    this.status = tr(getCurrentLang(), 'status_idle');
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
    if (ctx.headerEnd < 0) {
      const merged = new Uint8Array(ctx.pending.length + add.length);
      merged.set(ctx.pending, 0);
      merged.set(add, ctx.pending.length);
      ctx.pending = merged;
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
            let b = val.substring(bi + 9).trim();
            if (b.startsWith('"') && b.endsWith('"')) {
              b = b.substring(1, b.length - 1);
            }
            ctx.boundary = b;
          }
        }
      }
      const rest = ctx.pending.length > ctx.headerEnd
        ? new Uint8Array(ctx.pending.subarray(ctx.headerEnd)) : new Uint8Array(0);
      ctx.pending = new Uint8Array(0);
      if (ctx.method === 'POST') {
        this.totalBytes = ctx.contentLength;
        this.t0 = Date.now();
        if (ctx.url.startsWith('/api/upload')) {
          ctx.tmpV = '/.upload/' + Date.now() + '/';
          ctx.tmpReal = this.safePath(ctx.tmpV);
          this.mkdirs(ctx.tmpReal);
          let rawName = '';
          let isRaw = ctx.url.startsWith('/api/uploadraw');
          const qi = ctx.url.indexOf('?');
          if (qi >= 0) {
            const pairs = ctx.url.substring(qi + 1).split('&');
            for (const pair of pairs) {
              const eq = pair.indexOf('=');
              if (eq > 0) {
                const key = pair.substring(0, eq);
                if (key === 'path') {
                  ctx.uploadDestV = percentDecode(pair.substring(eq + 1));
                } else if (key === 'name') {
                  rawName = percentDecode(pair.substring(eq + 1));
                }
              }
            }
          }
          if (isRaw) {
            if (rawName === '') {
              rawName = 'upload.bin';
            }
            ctx.sink = new MultipartSink(ctx.tmpReal, '', rawName);
          } else {
            ctx.sink = new MultipartSink(ctx.tmpReal, ctx.boundary);
          }
        }
      }
      if (ctx.sink !== null) {
        try {
          ctx.sink.feed(rest);
        } catch (err) {
          this.sendJson(ctx, 500, this.respErr(String(err)));
          this.finish(ctx);
          return;
        }
        ctx.bodyLen = rest.length;
      } else if (ctx.method === 'POST') {
        if (rest.length > 0) {
          ctx.chunks.push(rest);
        }
        ctx.bodyLen = rest.length;
      }
      this.gotBytes = ctx.bodyLen;
    } else if (ctx.method === 'POST' && !ctx.done) {
      if (ctx.sink !== null) {
        try {
          ctx.sink.feed(add);
        } catch (err) {
          this.sendJson(ctx, 500, this.respErr(String(err)));
          this.finish(ctx);
          return;
        }
      } else {
        ctx.chunks.push(add);
      }
      ctx.bodyLen += add.length;
      this.gotBytes = ctx.bodyLen;
    }

    if (ctx.method === 'POST') {
      if (ctx.contentLength > 262144) {
        this.updateProgress();
      }
      if (ctx.bodyLen < ctx.contentLength) {
        return;
      }
    }
    if (ctx.done) {
      return;
    }
    ctx.done = true;

    if (ctx.sink !== null) {
      ctx.sink.finish().then((n: number) => {
        this.completeUpload(ctx, n);
      }).catch((e: Object) => {
        this.sendJson(ctx, 500, this.respErr(String(e)));
        this.finish(ctx);
      });
      return;
    }

    if (ctx.method === 'POST' && ctx.contentLength > 0) {
      const body = new Uint8Array(ctx.bodyLen);
      let off = 0;
      for (const part of ctx.chunks) {
        body.set(part, off);
        off += part.length;
      }
      ctx.body = body;
    }
    this.dispatch(ctx);
  }
  private updateProgress(): void {
    if (this.totalBytes <= 0) {
      return;
    }
    const done = Math.min(this.gotBytes, this.totalBytes);
    const remain = this.totalBytes - done;
    if (remain <= 0) {
      return;
    }
    const remainMiB = (remain / 1024 / 1024).toFixed(2);
    let eta = 0;
    const dt = (Date.now() - this.t0) / 1000;
    if (dt > 0.3 && done > 0) {
      const rate = done / dt;
      eta = rate > 0 ? Math.ceil(remain / rate) : 0;
    }
    const lang = getCurrentLang();
    const tail = eta > 0 ? tr1(lang, 'status_eta', `${eta}`) : tr(lang, 'status_transferring');
    this.status = tr2(lang, 'status_remaining', remainMiB, tail);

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
          await this.handleDownload(ctx, query);
          return;
        }
        if (route === '/api/status') {
          this.sendJson(ctx, 200, this.respStatus());
          this.finish(ctx);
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
      const body = ctx.body;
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

  private completeUpload(ctx: ConnCtx, n: number): void {
    try {
      if (n <= 0) {
        this.rmTree(ctx.tmpReal);
        this.sendJson(ctx, 400, this.respErr('娌℃湁鏀跺埌鏂囦欢'));
        this.finish(ctx);
        return;
      }
      const destV = ctx.uploadDestV === '' ? '/' : ctx.uploadDestV;
      const destReal = this.safePath(this.isDirPath(destV) ? destV : destV + '/');
      this.mkdirs(destReal);
      this.moveTree(ctx.tmpReal, destReal);
      this.rmTree(ctx.tmpReal);
      this.uploadedCount = this.uploadedCount + n;
      this.doneCount = this.doneCount + 1;
      this.status = tr1(getCurrentLang(), 'status_uploaded', `${this.uploadedCount}`);
      this.sendJson(ctx, 200, this.respOk());
    } catch (e) {
      this.sendJson(ctx, 500, this.respErr(String(e)));
    }
    this.finish(ctx);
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

  private respStatus(): Resp {
    const r = new Resp();
    r.ok = true;
    r.reason = this.status;
    r.version = String(this.uploadedCount);
    return r;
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

  private moveTree(srcDir: string, destDir: string): void {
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
        this.moveTree(s, d);
        continue;
      }
      let exists = false;
      let destIsDir = false;
      try {
        const dst = fs.statSync(d);
        exists = true;
        destIsDir = dst.isDirectory();
      } catch (e) {
        exists = false;
      }
      if (destIsDir) {
        throw new Error('目标已存在同名文件夹: ' + n);
      }
      try {
        fs.renameSync(s, d);
      } catch (e) {
        if (exists) {
          fs.unlinkSync(d);
        }
        fs.renameSync(s, d);
      }
    }
  }

  private handleUpload(ctx: ConnCtx, body: Uint8Array, boundary: string): void {
    try {
      const tmpV = '/.upload/' + Date.now() + '/';
      const tmpReal = this.safePath(tmpV);
      this.mkdirs(tmpReal);
      const n = this.saveMultipart(body, boundary, tmpReal);
      this.uploadedCount = this.uploadedCount + n;
      this.doneCount = this.doneCount + 1;
      this.status = tr1(getCurrentLang(), 'status_uploaded', `${this.uploadedCount}`);
      this.sendJson(ctx, 200, this.respTmp(tmpV));
    } catch (e) {
      this.sendJson(ctx, 500, this.respErr(String(e)));
    }
    this.finish(ctx);
  }

  private saveMultipart(body: Uint8Array, boundary: string, tmpReal: string): number {
    if (boundary === '') {
      return 0;
    }
    let count = 0;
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
          count = count + 1;
        }
      }
      pos = next;
    }
    return count;
  }

  static pickFileName(headerText: string): string {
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

  private sendHead(ctx: ConnCtx, code: number, mime: string, contentLength: number, extra: string): void {
    let h = `HTTP/1.1 ${code} OK\r\nContent-Type: ${mime}\r\nConnection: close\r\nAccess-Control-Allow-Origin: *\r\n`;
    if (contentLength >= 0) {
      h += `Content-Length: ${contentLength}\r\n`;
    }
    h += extra;
    h += '\r\n';
    ctx.conn.send({ data: ascii(h).buffer }).catch(() => {
    });
  }

  private async sendChunk(ctx: ConnCtx, data: Uint8Array): Promise<void> {
    const buf = data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength);
    await ctx.conn.send({ data: buf });
  }

  private async streamFile(ctx: ConnCtx, real: string, size: number): Promise<void> {
    const file = fs.openSync(real, fs.OpenMode.READ_ONLY);
    try {
      const chunkSize = 262144;
      let off = 0;
      while (off < size) {
        const len = Math.min(chunkSize, size - off);
        const ab = new ArrayBuffer(len);
        const n = fs.readSync(file.fd, ab, { offset: off, length: len });
        if (n <= 0) {
          break;
        }
        await this.sendChunk(ctx, new Uint8Array(ab, 0, n));
        off += n;
      }
    } finally {
      fs.closeSync(file);
    }
  }

  private async handleDownload(ctx: ConnCtx, query: string): Promise<void> {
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
        await this.zipDir(ctx, real);
        this.finish(ctx);
        return;
      }
      const st = fs.statSync(real);
      const name = real.substring(real.lastIndexOf('/') + 1);
      this.sendHead(ctx, 200, 'application/octet-stream', st.size,
        `Content-Disposition: attachment; filename="${name}"\r\n`);
      await this.streamFile(ctx, real, st.size);
      this.finish(ctx);
    } catch (e) {
      try {
        this.sendText(ctx, 500, 'download failed');
      } catch (e2) {
      }
      this.finish(ctx);
    }
  }

  private collectZipMeta(dir: string, prefix: string, out: ZipMeta[]): void {
    let names: string[];
    try {
      names = fs.listFileSync(dir);
    } catch (e) {
      return;
    }
    for (const n of names) {
      if (n.startsWith('.')) {
        continue;
      }
      const p = dir + '/' + n;
      const st = fs.statSync(p);
      if (st.isDirectory()) {
        this.collectZipMeta(p, prefix + n + '/', out);
      } else {
        out.push({ name: prefix + n, real: p, size: st.size });
      }
    }
  }

  private static crcUpdate(c: number, data: Uint8Array): number {
    let v = c;
    for (const b of data) {
      v = CRC_TABLE[(v ^ b) & 0xFF] ^ (v >>> 8);
    }
    return v >>> 0;
  }

  private async zipDir(ctx: ConnCtx, real: string): Promise<void> {
    const entries: ZipMeta[] = [];
    const base = real.substring(real.lastIndexOf('/') + 1);
    this.collectZipMeta(real, base + '/', entries);
    this.sendHead(ctx, 200, 'application/zip', -1, '');
    const central: Uint8Array[] = [];
    let offset = 0;
    for (const e of entries) {
      const nameBytes = enc(e.name);
      const local = new Uint8Array(30 + nameBytes.length);
      const lv = new DataView(local.buffer);
      lv.setUint32(0, 0x04034b50, true);
      lv.setUint16(4, 20, true);
      lv.setUint16(6, 0x0808, true);
      lv.setUint16(8, 0, true);
      lv.setUint16(10, 0, true);
      lv.setUint16(12, 0, true);
      lv.setUint32(14, 0, true);
      lv.setUint32(18, 0, true);
      lv.setUint32(22, 0, true);
      lv.setUint16(26, nameBytes.length, true);
      lv.setUint16(28, 0, true);
      local.set(nameBytes, 30);
      const localOffset = offset;
      await this.sendChunk(ctx, local);
      offset += local.length;

      let crc = 0xFFFFFFFF;
      const file = fs.openSync(e.real, fs.OpenMode.READ_ONLY);
      try {
        const chunkSize = 262144;
        let off = 0;
        while (off < e.size) {
          const len = Math.min(chunkSize, e.size - off);
          const ab = new ArrayBuffer(len);
          const n = fs.readSync(file.fd, ab, { offset: off, length: len });
          if (n <= 0) {
            break;
          }
          const u8 = new Uint8Array(ab, 0, n);
          crc = TransferService.crcUpdate(crc, u8);
          await this.sendChunk(ctx, u8);
          off += n;
        }
      } finally {
        fs.closeSync(file);
      }
      const crcVal = (crc ^ 0xFFFFFFFF) >>> 0;
      const desc = new Uint8Array(16);
      const dv = new DataView(desc.buffer);
      dv.setUint32(0, 0x08074b50, true);
      dv.setUint32(4, crcVal, true);
      dv.setUint32(8, e.size, true);
      dv.setUint32(12, e.size, true);
      await this.sendChunk(ctx, desc);
      offset += e.size + 16;

      const cen = new Uint8Array(46 + nameBytes.length);
      const cv = new DataView(cen.buffer);
      cv.setUint32(0, 0x02014b50, true);
      cv.setUint16(4, 20, true);
      cv.setUint16(6, 20, true);
      cv.setUint16(8, 0x0808, true);
      cv.setUint16(10, 0, true);
      cv.setUint16(12, 0, true);
      cv.setUint16(14, 0, true);
      cv.setUint32(16, crcVal, true);
      cv.setUint32(20, e.size, true);
      cv.setUint32(24, e.size, true);
      cv.setUint16(28, nameBytes.length, true);
      cv.setUint16(30, 0, true);
      cv.setUint16(32, 0, true);
      cv.setUint16(34, 0, true);
      cv.setUint16(36, 0, true);
      cv.setUint32(38, 0, true);
      cv.setUint32(42, localOffset, true);
      cen.set(nameBytes, 46);
      central.push(cen);
    }
    let centralSize = 0;
    for (const c of central) {
      centralSize += c.length;
    }
    for (const c of central) {
      await this.sendChunk(ctx, c);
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
    await this.sendChunk(ctx, eocd);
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
