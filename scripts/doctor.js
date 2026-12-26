#!/usr/bin/env node
'use strict';

/**
 * Antigravity 中文版跨平台一键诊断工具 (doctor.js)
 * 无需打开客户端也能排查常见问题，并用简洁中文给出修复建议。
 *
 * 用法：
 *   node doctor.js [--json] [--ci-mock]
 */

const fs = require('fs');
const os = require('os');
const path = require('path');
const http = require('http');
const { execFileSync } = require('child_process');

const args = new Set(process.argv.slice(2));
const jsonMode = args.has('--json');
const ciMock = args.has('--ci-mock');

function resolvePaths() {
  const home = os.homedir();
  const isWin = process.platform === 'win32';
  const localAppData = process.env.LOCALAPPDATA || path.join(home, 'AppData', 'Local');
  const viewerDir = process.env.AG_CN_VIEWER_DIR
    ? path.resolve(process.env.AG_CN_VIEWER_DIR)
    : isWin
      ? path.join(localAppData, 'antigravity-context-viewer')
      : path.join(home, '.local', 'share', 'antigravity-context-viewer');
  const opsDir = process.env.AG_CN_OPS_DIR
    ? path.resolve(process.env.AG_CN_OPS_DIR)
    : isWin
      ? path.join(localAppData, 'antigravity-zh-ops')
      : path.join(home, '.local', 'share', 'antigravity-zh-ops');
  const stateDir = isWin
    ? path.join(localAppData, 'AntigravityContextMeter')
    : path.join(home, 'Library', 'Application Support', 'AntigravityContextMeter');
  const planPath = path.join(home, '.gemini', 'antigravity', 'custom_plan_v1.json');
  const officialApp = process.env.AG_CN_OFFICIAL_APP || '/Applications/Antigravity.app';
  const launcherApp = process.env.AG_CN_LAUNCHER_APP || '/Applications/Antigravity 中文版.app';
  return { isWin, viewerDir, opsDir, stateDir, planPath, officialApp, launcherApp };
}

function probeCdp(port = 58321) {
  return new Promise(resolve => {
    const req = http.get({ hostname: '127.0.0.1', port, path: '/json/version', timeout: 1200 }, res => {
      let body = '';
      res.on('data', c => (body += c));
      res.on('end', () => resolve({ online: res.statusCode === 200, status: res.statusCode, body }));
    });
    req.on('error', () => resolve({ online: false }));
    req.on('timeout', () => {
      req.destroy();
      resolve({ online: false });
    });
  });
}

async function main() {
  const paths = resolvePaths();
  const checks = [];
  const add = (id, label, status, detail, hint = '') => {
    checks.push({ id, label, status, detail, hint });
  };

  // 1. Node.js 版本
  const nodeVer = process.versions.node;
  const [major, minor] = nodeVer.split('.').map(Number);
  const nodeOk = major > 22 || (major === 22 && minor >= 4);
  add(
    'node',
    'Node.js 环境',
    nodeOk ? 'ok' : 'fail',
    `v${nodeVer}`,
    nodeOk ? '' : '请升级 Node.js 至 22.4.0 及以上版本（macOS: brew install node）'
  );

  // 2. 官方客户端与签名
  if (process.platform === 'darwin') {
    if (fs.existsSync(paths.officialApp)) {
      if (ciMock) {
        add('official_app', '官方客户端', 'ok', `已找到 ${paths.officialApp} (CI 模拟模式)`);
      } else {
        try {
          execFileSync('/usr/bin/codesign', ['--verify', '--deep', '--strict', paths.officialApp], { stdio: 'pipe' });
          add('official_app', '官方客户端与签名', 'ok', '官方签名 100% 完好');
        } catch {
          add('official_app', '官方客户端与签名', 'fail', '官方签名校验失败', '请重新下载官方 Antigravity.app 覆盖安装');
        }
      }
    } else {
      add('official_app', '官方客户端', 'fail', `未找到 ${paths.officialApp}`, '请先安装官方 Antigravity 客户端');
    }
    add(
      'launcher_app',
      '中文版启动器',
      fs.existsSync(paths.launcherApp) ? 'ok' : 'warn',
      fs.existsSync(paths.launcherApp) ? `已就绪 (${paths.launcherApp})` : '未找到中文版启动器',
      fs.existsSync(paths.launcherApp) ? '' : '重新运行 scripts/install.sh 可自动重建'
    );
  } else if (process.platform === 'win32') {
    const winCandidates = [
      process.env.AG_CN_OFFICIAL_EXE,
      path.join(process.env.LOCALAPPDATA || '', 'Programs', 'Antigravity', 'Antigravity.exe'),
      path.join(process.env.ProgramFiles || '', 'Antigravity', 'Antigravity.exe')
    ].filter(Boolean);
    const found = winCandidates.find(p => fs.existsSync(p));
    add(
      'official_app',
      '官方客户端',
      found ? 'ok' : 'fail',
      found ? `已找到 ${found}` : '未找到官方 Antigravity.exe',
      found ? '' : '请先安装官方 Antigravity Windows 客户端'
    );
  } else {
    add('official_app', '运行平台', 'warn', `当前平台 ${process.platform}`, '官方安装器主要面向 macOS 与 Windows');
  }

  // 3. 本地运行时与补丁状态
  const pkgPath = path.join(paths.viewerDir, 'package.json');
  if (fs.existsSync(pkgPath)) {
    let ver = 'unknown';
    try {
      ver = JSON.parse(fs.readFileSync(pkgPath, 'utf8')).version || 'unknown';
    } catch {}
    const rendererCandidates = [
      path.join(paths.viewerDir, 'src', 'renderer', 'main.js'),
      path.join(paths.viewerDir, 'lib', 'meter-renderer.js')
    ].filter(p => fs.existsSync(p));
    const patched = rendererCandidates.some(p => fs.readFileSync(p, 'utf8').includes('35 * 60 * 1000'));
    add(
      'runtime',
      '插件运行时与补丁',
      patched ? 'ok' : 'warn',
      `v${ver} · 35 分钟过期补丁${patched ? '已生效' : '未检测到'}`,
      patched ? '' : `运行 node "${path.join(paths.opsDir, 'apply-patches.js')}" "${paths.viewerDir}"`
    );
  } else {
    add('runtime', '插件运行时', 'fail', `未找到 ${paths.viewerDir}`, '请重新运行 install.sh / install.ps1');
  }

  // 4. 预设与汉化配置
  let chineseEnabled = null;
  let presetLabel = '未检测到';
  try {
    const mod = JSON.parse(fs.readFileSync(path.join(paths.stateDir, 'modules.json'), 'utf8'));
    chineseEnabled = mod?.modules?.chinese?.enabled;
  } catch {}
  try {
    const cp = JSON.parse(fs.readFileSync(paths.planPath, 'utf8'));
    const ui = cp?.uiPreferences || {};
    presetLabel = ui.sidebarAccountWidgetEnabled === false ? 'A2（纯净原版设置）' : 'A1（经典顶栏 + 左下角切号）';
  } catch {}
  add(
    'config',
    '预设与汉化配置',
    chineseEnabled !== null ? 'ok' : 'warn',
    `预设: ${presetLabel} · 汉化: ${chineseEnabled === false ? '已关闭（官方中文模式）' : chineseEnabled === true ? '已开启' : '未读取到配置'}`,
    ''
  );

  // 5. 常驻守护与 CDP 在线状态（CI 模拟模式下仅做提示）
  if (ciMock) {
    add('cdp', 'CDP 调试端口', 'ok', 'CI 模拟模式已跳过实时窗口探测');
  } else {
    const cdp = await probeCdp(58321);
    if (cdp.online) {
      add('cdp', '调试端口与汉化通道', 'ok', '127.0.0.1:58321 在线');
    } else {
      add(
        'cdp',
        '调试端口与汉化通道',
        'warn',
        '未检测到 58321 端口（客户端未启动或当前为纯英文模式）',
        '请通过「Antigravity 中文版」启动器打开客户端'
      );
    }

    if (process.platform === 'darwin') {
      try {
        const uid = process.getuid();
        const out = execFileSync('/bin/launchctl', ['print', `gui/${uid}/com.elviscjn.antigravity-context-meter`], {
          stdio: 'pipe',
          encoding: 'utf8'
        });
        const running = out.includes('state = running');
        add(
          'daemon',
          '后台常驻守护',
          running ? 'ok' : 'warn',
          running ? 'launchd 单实例运行中' : 'launchd 已加载但未处于 running 状态',
          running ? '' : `运行 launchctl kickstart -k gui/${uid}/com.elviscjn.antigravity-context-meter`
        );
      } catch {
        add('daemon', '后台常驻守护', 'warn', 'LaunchAgent 未加载', '重新运行 scripts/install.sh 修复');
      }
    }
  }

  const hasFail = checks.some(c => c.status === 'fail');
  if (jsonMode) {
    console.log(JSON.stringify({ ok: !hasFail, platform: process.platform, checks }, null, 2));
  } else {
    console.log('Antigravity 中文版 · 环境诊断报告');
    console.log('--------------------------------');
    const icons = { ok: '✅', warn: '⚠️', fail: '❌' };
    for (const c of checks) {
      console.log(`${icons[c.status]} ${c.label}: ${c.detail}`);
      if (c.hint) console.log(`   👉 建议: ${c.hint}`);
    }
  }

  if (hasFail) process.exit(1);
}

main().catch(err => {
  console.error('DOCTOR_ERROR:', err?.message || err);
  process.exit(1);
});
