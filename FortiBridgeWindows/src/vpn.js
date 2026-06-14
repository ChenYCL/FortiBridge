const { spawn } = require('child_process');
const fs = require('fs');

// forticlientsslvpn_cli.exe 常见安装位置（自动探测）
const WIN_CLI_CANDIDATES = [
  'C:\\Program Files\\Fortinet\\SslvpnClient\\64bit\\forticlientsslvpn_cli.exe',
  'C:\\Program Files\\Fortinet\\FortiClient\\forticlientsslvpn_cli.exe',
  'C:\\Program Files (x86)\\Fortinet\\SslvpnClient\\64bit\\forticlientsslvpn_cli.exe',
  'C:\\Program Files\\Fortinet\\SslvpnClient\\forticlientsslvpn_cli.exe',
  'C:\\Program Files\\Fortinet\\FortiClient\\SslvpnClient\\64bit\\forticlientsslvpn_cli.exe'
];

class VPNController {
  constructor() {
    this.proc = null;
    this.state = 'idle';        // idle / connecting / connected / disconnecting / error
    this.error = '';
    this.onLog = () => {};
    this.onState = () => {};
  }

  status() { return { state: this.state, error: this.error }; }

  detectBackend(settings) {
    if (settings.backendPath && fs.existsSync(settings.backendPath)) return settings.backendPath;
    if (process.platform === 'win32') {
      for (const c of WIN_CLI_CANDIDATES) if (fs.existsSync(c)) return c;
    }
    return null;
  }

  buildArgs(cfg) {
    if (process.platform === 'win32') {
      // forticlientsslvpn_cli.exe -h host:port -u user  (密码走 stdin)
      const a = ['-h', `${cfg.host}:${cfg.port}`, '-u', cfg.username || ''];
      return a;
    }
    // macOS/Linux 测试：用 openfortivpn（若存在）
    const a = ['-c', '/dev/null', `--set-routes=${cfg.setRoutes ? 1 : 0}`, `--set-dns=${cfg.setDns ? 1 : 0}`];
    if (cfg.username) a.push('--username', cfg.username);
    if (cfg.trustedCert) a.push(`--trusted-cert=${cfg.trustedCert}`);
    a.push(`${cfg.host}:${cfg.port}`);
    return a;
  }

  connect(cfg, settings) {
    if (this.proc) return { ok: false, msg: '已有连接在运行' };
    let backend = this.detectBackend(settings);
    if (!backend) {
      this.setState('error', '未找到 VPN 后端：Windows 请安装 FortiClient SSLVPN 客户端，或在设置里指定 forticlientsslvpn_cli.exe 路径');
      return { ok: false, msg: this.error };
    }
    const args = this.buildArgs(cfg);
    this.log(`启动后端: ${backend}`);
    this.log(`参数: ${args.join(' ')}`);
    let proc;
    try {
      proc = spawn(backend, args, { windowsHide: false });
    } catch (e) {
      this.setState('error', `启动失败: ${e.message}`);
      return { ok: false, msg: this.error };
    }
    this.proc = proc;
    this.setState('connecting', '');

    const handleOut = (d) => {
      const s = d.toString();
      this.log(s);
      // 多语言/多客户端的"已连接"标志
      if (/Tunnel is up|Status:\s*running|Got addresses|Connected to VPN|登录成功|已连接|Logged out/i.test(s)) {
        this.setState('connected', '');
      }
    };
    proc.stdout.on('data', handleOut);
    proc.stderr.on('data', handleOut);
    proc.on('error', (e) => { this.log(`[错误] ${e.message}`); this.setState('error', `进程错误: ${e.message}`); this.proc = null; });
    proc.on('exit', (code) => {
      this.log(`进程退出 code=${code}`);
      this.proc = null;
      this.setState(code === 0 ? 'idle' : 'error', code === 0 ? '' : `退出码 ${code}`);
    });
    // 喂密码（CLI 从 stdin 读，避免出现在进程列表）
    if (cfg.password) {
      try { proc.stdin.write(cfg.password + '\n'); } catch {}
    }
    return { ok: true, msg: 'connecting' };
  }

  disconnect() {
    if (!this.proc) return;
    this.setState('disconnecting', '');
    try { this.proc.kill(); } catch {}
    setTimeout(() => { if (this.proc) { try { this.proc.kill('SIGKILL'); } catch {} } }, 3000);
  }

  restart(cfg, settings) {
    this.disconnect();
    setTimeout(() => this.connect(cfg, settings), 1000);
  }

  log(text) {
    const stamp = new Date().toISOString();
    for (const line of String(text).split(/\r?\n/)) {
      if (line.trim()) this.onLog(`${stamp} ${line}`);
    }
  }
  setState(s, err) { this.state = s; this.error = err || ''; this.onState(this.state, this.error); }
}

module.exports = { VPNController, WIN_CLI_CANDIDATES };
