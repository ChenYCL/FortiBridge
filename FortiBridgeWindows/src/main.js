const { app, BrowserWindow, ipcMain, Tray, Menu, nativeImage, dialog } = require('electron');
const path = require('path');
const store = require('./store');
const { VPNController } = require('./vpn');

let win, tray;
let data = { configs: [], activeId: null, settings: store.defaultSettings() };
const vpn = new VPNController();

const reload = () => { data = store.load(); };
const persist = () => store.save(data);
const iconFile = () => path.join(__dirname, '..', 'build', 'icon.png');
// 开机自启：macOS 开发态未签名调用会报 "Operation not permitted"，跳过；Windows/打包版正常注册
function setAutoStart(on) {
  if (process.platform === 'darwin' && !app.isPackaged) return;
  try { app.setLoginItemSettings({ openAtLogin: !!on }); } catch (e) { console.warn('setLoginItemSettings:', e.message); }
}

function snapshot() {
  return {
    configs: data.configs.map(c => ({ ...c, password: undefined })),
    activeId: data.activeId,
    settings: data.settings,
    state: vpn.state,
    error: vpn.error,
    platform: process.platform
  };
}

function createWindow() {
  win = new BrowserWindow({
    width: 980, height: 660, minWidth: 820, minHeight: 560,
    title: 'FortiBridge',
    icon: iconFile(),
    backgroundColor: '#1e1e2e',
    autoHideMenuBar: true,
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, nodeIntegration: false }
  });
  win.loadFile(path.join(__dirname, 'renderer', 'index.html'));
  win.on('close', (e) => {
    if (data.settings.minimizeToTray && tray && !app.isQuitting) { e.preventDefault(); win.hide(); }
  });
}

function updateTray() {
  if (!tray) return;
  const menu = Menu.buildFromTemplate([
    { label: `FortiBridge — ${vpn.state}`, enabled: false },
    { type: 'separator' },
    ...data.configs.map(c => ({
      label: `${data.activeId === c.id ? '● ' : '○ '}${c.name}`,
      click: () => { data.activeId = c.id; persist(); vpnRestartOrConnect(c); win.webContents.send('data', snapshot()); updateTray(); }
    })),
    { type: 'separator' },
    { label: '断开连接', enabled: !!vpn.proc, click: () => vpn.disconnect() },
    { label: '显示主窗口', click: () => { win.show(); win.focus(); } },
    { type: 'separator' },
    { label: '退出', click: () => { app.isQuitting = true; app.quit(); } }
  ]);
  tray.setContextMenu(menu);
  tray.setToolTip(`FortiBridge — ${vpn.state}`);
  tray.on('click', () => { win.show(); win.focus(); });
}

function createTray() {
  const img = nativeImage.createFromPath(iconFile());
  tray = new Tray(img.isEmpty() ? nativeImage.createEmpty() : img);
  updateTray();
}

function vpnRestartOrConnect(cfg) {
  if (vpn.state === 'connected' || vpn.state === 'connecting') vpn.restart(cfg, data.settings);
  else vpn.connect(cfg, data.settings);
}

vpn.onState = () => { if (win) win.webContents.send('state', vpn.status()); updateTray(); };
vpn.onLog = (line) => { if (win) win.webContents.send('log', line); };

// ---------------- IPC ----------------
ipcMain.handle('get-snapshot', () => snapshot());
// 密码不进 snapshot（被抹成 undefined），编辑配置时单独按 id 回填
ipcMain.handle('get-password', (e, id) => {
  const cfg = data.configs.find(c => c.id === id);
  return cfg ? (cfg.password || '') : '';
});
ipcMain.handle('upsert-config', (e, cfg) => {
  const idx = data.configs.findIndex(c => c.id === cfg.id);
  if (idx >= 0) data.configs[idx] = { ...data.configs[idx], ...cfg };
  else data.configs.push(cfg);
  if (!data.activeId) data.activeId = cfg.id;
  persist(); updateTray(); return snapshot();
});
ipcMain.handle('delete-config', (e, id) => {
  data.configs = data.configs.filter(c => c.id !== id);
  if (data.activeId === id) data.activeId = data.configs[0]?.id || null;
  persist(); updateTray(); return snapshot();
});
ipcMain.handle('set-active', (e, id) => { data.activeId = id; persist(); updateTray(); return snapshot(); });
ipcMain.handle('connect', (e, id) => {
  const cfg = data.configs.find(c => c.id === id);
  if (!cfg) return { ok: false, msg: '配置不存在' };
  data.activeId = id; persist(); updateTray();
  return vpn.connect(cfg, data.settings);
});
ipcMain.handle('disconnect', () => { vpn.disconnect(); return true; });
ipcMain.handle('restart', (e, id) => {
  const cfg = data.configs.find(c => c.id === id);
  if (cfg) vpn.restart(cfg, data.settings);
  return true;
});
ipcMain.handle('save-settings', (e, s) => {
  data.settings = { ...data.settings, ...s };
  setAutoStart(data.settings.autoStart);
  persist(); return snapshot();
});
ipcMain.handle('detect-backend', () => vpn.detectBackend(data.settings));
ipcMain.handle('pick-backend', async () => {
  const r = await dialog.showOpenDialog(win, {
    title: '选择 forticlientsslvpn_cli.exe',
    filters: [{ name: 'EXE', extensions: ['exe'] }],
    properties: ['openFile']
  });
  if (!r.canceled && r.filePaths[0]) { data.settings.backendPath = r.filePaths[0]; persist(); }
  return data.settings.backendPath;
});
ipcMain.handle('check-deps', () => {
  const backend = vpn.detectBackend(data.settings);
  return {
    items: [
      { name: 'FortiClient SSLVPN CLI（VPN 后端）', ok: !!backend, detail: backend || '未找到：请装 FortiClient SSLVPN 客户端，或在设置指定 forticlientsslvpn_cli.exe 路径', fixable: true },
      { name: '多配置存储', ok: true, detail: 'JSON · ' + path.join('userData', 'configs.json') },
      { name: '开机自启', ok: !!data.settings.autoStart, detail: data.settings.autoStart ? '已开启（注册表 Run）' : '未开启（设置里可开）' }
    ]
  };
});

const gotLock = app.requestSingleInstanceLock();
if (!gotLock) { app.quit(); }
else {
  app.on('second-instance', () => { if (win) { win.show(); win.focus(); } });
  app.whenReady().then(() => {
    reload();
    createWindow();
    createTray();
    setAutoStart(data.settings.autoStart);
    if (data.settings.autoConnect && data.activeId) {
      const cfg = data.configs.find(c => c.id === data.activeId);
      if (cfg) setTimeout(() => vpn.connect(cfg, data.settings), 1500);
    }
  });
  app.on('window-all-closed', () => { if (process.platform !== 'darwin' && !tray) app.quit(); });
  app.on('before-quit', () => { app.isQuitting = true; tray = null; });
}
