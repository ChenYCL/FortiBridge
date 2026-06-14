// FortiBridge 渲染层
let snap = { configs: [], activeId: null, settings: {}, state: 'idle', error: '' };
let editingId = null;

const $ = (id) => document.getElementById(id);
const uid = () => 'c_' + Math.random().toString(36).slice(2, 10);

function stateLabel(s) {
  return ({ idle: '未连接', connecting: '连接中…', connected: '已连接', disconnecting: '断开中…', error: '错误' })[s] || s;
}
function stateColor(s) {
  return ({ connected: '#22c55e', connecting: '#f59e0b', disconnecting: '#f59e0b', error: '#ef4444', idle: '#6b7280' })[s] || '#6b7280';
}

function render() {
  // 配置列表
  const list = $('cfgList');
  list.innerHTML = '';
  const q = ($('search').value || '').toLowerCase();
  snap.configs.filter(c => !q || (c.name + c.host).toLowerCase().includes(q)).forEach(c => {
    const li = document.createElement('li');
    li.className = 'cfg' + (c.id === snap.activeId ? ' active' : '');
    const cur = (snap.state === 'connected' || snap.state === 'connecting') && c.id === snap.activeId;
    li.innerHTML = `
      <span class="dot ${cur ? 'on' : ''}"></span>
      <div class="cfg-info"><div class="cfg-name">${escapeHtml(c.name)}</div>
      <div class="cfg-host">${escapeHtml(c.host || '未设置')}:${c.port || ''}</div></div>`;
    li.onclick = () => { window.api.setActive(c.id).then(r => { snap.configs = r.configs; snap.activeId = r.activeId; render(); }); };
    li.oncontextmenu = (e) => { e.preventDefault(); if (confirm(`删除配置「${c.name}」？`)) window.api.deleteConfig(c.id).then(r => { snap.configs = r.configs; snap.activeId = r.activeId; render(); }); };
    list.appendChild(li);
  });

  const cfg = snap.configs.find(c => c.id === snap.activeId);
  $('cfgName').textContent = cfg ? cfg.name : '未选择配置';
  $('cfgSub').textContent = cfg ? `${cfg.host || '未设置'}:${cfg.port || ''} · ${cfg.username || '无用户名'}` : '';

  const badge = $('statusBadge');
  badge.textContent = stateLabel(snap.state);
  badge.style.color = stateColor(snap.state);
  badge.style.borderColor = stateColor(snap.state) + '55';

  const busy = (snap.state === 'connecting' || snap.state === 'connected');
  $('btnConnect').disabled = busy;
  $('btnDisconnect').disabled = (snap.state === 'idle' || snap.state === 'disconnecting');
  $('btnRestart').disabled = (snap.state === 'idle');

  if (snap.error) { $('errBox').textContent = snap.error; $('errBox').classList.remove('hidden'); }
  else $('errBox').classList.add('hidden');

  // 证书信任（从日志提取 openfortivpn 建议的指纹）
  refreshTrust(cfg);
}

function escapeHtml(s) { return String(s).replace(/[&<>"']/g, c => ({ '&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;' }[c])); }

let logText = [];
function appendLog(line) {
  logText.push(line);
  if (logText.length > 3000) logText = logText.slice(-3000);
  const pre = $('log');
  pre.textContent = logText.join('\n');
  if ($('autoScroll').checked) pre.scrollTop = pre.scrollHeight;
}

// 证书信任检测
function refreshTrust(cfg) {
  const box = $('trustBox');
  if (!cfg || cfg.trustedCert) { box.classList.add('hidden'); return; }
  const m = logText.join('\n').match(/--trusted-cert=([0-9a-fA-F]{64})|trusted-cert\s*=\s*([0-9a-fA-F]{64})/);
  if (m) {
    const digest = m[1] || m[2];
    $('trustDigest').textContent = digest;
    $('btnTrust').onclick = async () => {
      cfg.trustedCert = digest;
      await window.api.upsertConfig(cfg);
      await window.api.restart(cfg.id);
    };
    box.classList.remove('hidden');
  } else {
    box.classList.add('hidden');
  }
}

// ---------- 事件 ----------
$('btnConnect').onclick = () => snap.activeId && window.api.connect(snap.activeId);
$('btnDisconnect').onclick = () => window.api.disconnect();
$('btnRestart').onclick = () => snap.activeId && window.api.restart(snap.activeId);
$('btnEdit').onclick = () => openEditor(snap.configs.find(c => c.id === snap.activeId));
$('btnAdd').onclick = () => openEditor(null);
$('btnSettings').onclick = async () => { await loadSettings(); $('settings').classList.remove('hidden'); };
$('btnClear').onclick = () => { logText = []; $('log').textContent = ''; };
$('search').oninput = render;

// 编辑器
function openEditor(cfg) {
  editingId = cfg ? cfg.id : null;
  const c = cfg || { id: uid(), name: '新配置', host: '', port: 10443, username: '', password: '', trustedCert: '', setRoutes: true, setDns: true, note: '' };
  $('editorTitle').textContent = cfg ? '编辑配置' : '新增配置';
  $('f_name').value = c.name; $('f_host').value = c.host; $('f_port').value = c.port;
  $('f_username').value = c.username; $('f_password').value = c.password || (cfg ? '' : '');
  $('f_trustedCert').value = c.trustedCert || '';
  $('f_setRoutes').checked = c.setRoutes !== false; $('f_setDns').checked = c.setDns !== false;
  $('f_note').value = c.note || '';
  $('editor').classList.remove('hidden');
  if (cfg) window.api.getPassword(cfg.id).then(p => $('f_password').value = p);
}
$('editorCancel').onclick = () => $('editor').classList.add('hidden');
$('editorSave').onclick = async () => {
  const c = {
    id: editingId || uid(), name: $('f_name').value.trim() || '未命名', host: $('f_host').value.trim(),
    port: parseInt($('f_port').value) || 443, username: $('f_username').value.trim(),
    password: $('f_password').value, trustedCert: $('f_trustedCert').value.trim(),
    setRoutes: $('f_setRoutes').checked, setDns: $('f_setDns').checked, note: $('f_note').value
  };
  const r = await window.api.upsertConfig(c);
  snap.configs = r.configs; snap.activeId = r.activeId; $('editor').classList.add('hidden'); render();
};

// 设置
async function loadSettings() {
  $('s_autoStart').checked = !!snap.settings.autoStart;
  $('s_autoConnect').checked = !!snap.settings.autoConnect;
  $('s_minimizeToTray').checked = snap.settings.minimizeToTray !== false;
  const be = await window.api.detectBackend();
  $('backendPath').textContent = be || snap.settings.backendPath || '（未设置，将自动探测）';
  await renderDeps();
}
async function renderDeps() {
  const d = await window.api.checkDeps();
  $('deps').innerHTML = d.items.map(i => `
    <div class="dep ${i.ok ? '' : 'bad'}">
      <span class="dep-ico">${i.ok ? '✅' : '⚠️'}</span>
      <div><div class="dep-name">${escapeHtml(i.name)}</div><div class="dep-detail">${escapeHtml(i.detail)}</div></div>
    </div>`).join('');
}
['s_autoStart', 's_autoConnect', 's_minimizeToTray'].forEach(id => {
  $(id).onchange = async () => {
    const r = await window.api.saveSettings({
      autoStart: $('s_autoStart').checked, autoConnect: $('s_autoConnect').checked,
      minimizeToTray: $('s_minimizeToTray').checked
    });
    snap.settings = r.settings;
  };
});
$('btnPickBackend').onclick = async () => { const p = await window.api.pickBackend(); $('backendPath').textContent = p || '（未设置）'; };
$('settingsClose').onclick = () => $('settings').classList.add('hidden');
document.querySelectorAll('.tab').forEach(t => t.onclick = () => {
  document.querySelectorAll('.tab').forEach(x => x.classList.remove('active'));
  t.classList.add('active');
  document.querySelectorAll('.tab-body').forEach(b => b.classList.toggle('hidden', b.dataset.tab !== t.dataset.tab));
});

// ---------- 启动 ----------
window.api.onState(s => { snap.state = s.state; snap.error = s.error || ''; render(); });
window.api.onLog(line => { appendLog(line); });
window.api.onDataChange(d => { snap.configs = d.configs; snap.activeId = d.activeId; snap.settings = d.settings; render(); });
window.api.getSnapshot().then(s => { snap = s; render(); });
