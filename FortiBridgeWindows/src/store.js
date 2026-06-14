const { app } = require('electron');
const path = require('path');
const fs = require('fs');

const file = () => path.join(app.getPath('userData'), 'configs.json');

function defaultSettings() {
  return {
    backendPath: '',          // forticlientsslvpn_cli.exe 路径，空=自动探测
    autoStart: false,         // 开机自启（Windows 注册表 Run）
    autoConnect: false,       // 启动时自动连接
    minimizeToTray: true      // 关闭时最小化到托盘
  };
}

function load() {
  try {
    const raw = JSON.parse(fs.readFileSync(file(), 'utf8'));
    return {
      configs: raw.configs || [],
      activeId: raw.activeId || null,
      settings: { ...defaultSettings(), ...(raw.settings || {}) }
    };
  } catch {
    return { configs: [], activeId: null, settings: defaultSettings() };
  }
}

function save(data) {
  fs.mkdirSync(path.dirname(file()), { recursive: true });
  fs.writeFileSync(file(), JSON.stringify(data, null, 2));
}

module.exports = { load, save, defaultSettings };
