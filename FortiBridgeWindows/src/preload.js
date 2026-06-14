const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('api', {
  getSnapshot: () => ipcRenderer.invoke('get-snapshot'),
  upsertConfig: (c) => ipcRenderer.invoke('upsert-config', c),
  deleteConfig: (id) => ipcRenderer.invoke('delete-config', id),
  setActive: (id) => ipcRenderer.invoke('set-active', id),
  getPassword: (id) => ipcRenderer.invoke('get-password', id),
  connect: (id) => ipcRenderer.invoke('connect', id),
  disconnect: () => ipcRenderer.invoke('disconnect'),
  restart: (id) => ipcRenderer.invoke('restart', id),
  saveSettings: (s) => ipcRenderer.invoke('save-settings', s),
  detectBackend: () => ipcRenderer.invoke('detect-backend'),
  pickBackend: () => ipcRenderer.invoke('pick-backend'),
  checkDeps: () => ipcRenderer.invoke('check-deps'),
  onState: (cb) => ipcRenderer.on('state', (e, s) => cb(s)),
  onLog: (cb) => ipcRenderer.on('log', (e, line) => cb(line)),
  onDataChange: (cb) => ipcRenderer.on('data', (e, d) => cb(d))
});
