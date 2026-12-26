#!/usr/bin/env node
'use strict';

/**
 * 跨平台 7 项实时界面与运行状态自动验收门禁（macOS / Windows 通用）
 *
 * 用法：
 *   node verify-live-ui.js [--preset a1|a2] [--no-chinese] [--screenshot <path>]
 */

const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');

function resolveViewerDir() {
  if (process.env.AG_CN_VIEWER_DIR) return path.resolve(process.env.AG_CN_VIEWER_DIR);
  if (process.platform === 'win32') {
    const base = process.env.LOCALAPPDATA || path.join(os.homedir(), 'AppData', 'Local');
    return path.join(base, 'antigravity-context-viewer');
  }
  return path.join(os.homedir(), '.local', 'share', 'antigravity-context-viewer');
}

const VIEWER_DIR = resolveViewerDir();
const DEFAULT_SHOT = path.join(os.tmpdir(), 'antigravity-cn-verify.png');

function parseArgs(argv) {
  let screenshotPath = DEFAULT_SHOT;
  let preset = 'a1';
  let expectChinese = true;
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === '--screenshot' && argv[i + 1]) {
      screenshotPath = argv[++i];
    } else if (argv[i] === '--preset' && argv[i + 1]) {
      const v = String(argv[++i]).toLowerCase();
      if (v === 'a1' || v === 'a2') preset = v;
    } else if (argv[i] === '--no-chinese') {
      expectChinese = false;
    }
  }
  return { screenshotPath, preset, expectChinese };
}

function sleep(ms) {
  return new Promise(resolve => setTimeout(resolve, ms));
}

function checkIntegrity() {
  if (process.platform === 'darwin') {
    const verify = appPath => {
      try {
        execFileSync('/usr/bin/codesign', ['--verify', '--deep', '--strict', appPath], { stdio: 'pipe' });
        return { ok: true, path: appPath };
      } catch (err) {
        return { ok: false, path: appPath, error: (err.stderr || err.message || '').toString().trim() };
      }
    };
    const official = verify('/Applications/Antigravity.app');
    const launcherPath = '/Applications/Antigravity 中文版.app';
    const launcher = fs.existsSync(launcherPath) ? verify(launcherPath) : { ok: true, path: launcherPath, skipped: true };
    return { pass: official.ok && launcher.ok, platform: 'darwin', official, launcher };
  }
  return { pass: true, platform: process.platform, note: 'Non-macOS runtime: verify official app.asar remains unmodified manually if needed.' };
}

async function inspectPageState(cdpClient) {
  return await cdpClient.evaluateValue(`(() => {
    const meter = window.__AGContextMeter || null;
    const strip = document.getElementById('ag-classic-topbar-strip-host');
    const profilePage = document.getElementById('ag-profile-home-page');
    const profileOpen = Boolean(profilePage && !profilePage.hidden && getComputedStyle(profilePage).display !== 'none');

    const stripUnits = [];
    if (strip?.shadowRoot) {
      for (const id of ['badge-quota', 'badge', 'badge-speed', 'badge-tokens', 'btn-cli']) {
        const el = strip.shadowRoot.getElementById(id);
        if (!el) continue;
        const txt = (el.textContent || '').replace(/\\s+/g, ' ').trim();
        if (txt) stripUnits.push({ id, text: txt });
      }
    }
    const visibleBarText = stripUnits.map(p => p.text).join(' | ');
    const stripRect = strip ? strip.getBoundingClientRect() : null;

    const forbiddenSelectors = [
      '#ag-session-status-pill-host',
      '#ag-om-session-tabs',
      '#ag-om-session-views-root',
      '#ag-context-meter-radial-orb',
      '#ag-theme-tri-switch-host'
    ];
    const forbiddenFound = [];
    for (const sel of forbiddenSelectors) {
      const el = document.querySelector(sel);
      if (el) {
        const er = el.getBoundingClientRect();
        const st = getComputedStyle(el);
        if (st.display !== 'none' && st.visibility !== 'hidden' && er.width > 0 && er.height > 0) {
          forbiddenFound.push(sel);
        }
      }
    }

    const accHost = document.getElementById('ag-sidebar-account-host');
    let accInfo = null;
    if (accHost) {
      const r = accHost.getBoundingClientRect();
      const st = getComputedStyle(accHost);
      const txt = (accHost.shadowRoot?.textContent || accHost.textContent || '').replace(/\\s+/g, ' ').trim();
      accInfo = {
        visible: st.display !== 'none' && st.visibility !== 'hidden' && r.width > 0 && r.height > 0,
        x: Math.round(r.x),
        y: Math.round(r.y),
        w: Math.round(r.width),
        h: Math.round(r.height),
        hasText: txt.length > 0
      };
    }

    // 检查左下角原生「设置 / Settings」按钮（供 A2 预设验证）
    const nativeSettings = [];
    for (const el of document.querySelectorAll('button, [role="button"], a')) {
      if (el.closest('#ag-sidebar-account-host, #ag-classic-topbar-strip-host')) continue;
      const txt = (el.textContent || '').replace(/\\s+/g, ' ').trim();
      if (txt === '设置' || txt === 'Settings') {
        const r = el.getBoundingClientRect();
        const st = getComputedStyle(el);
        if (!el.hidden && st.display !== 'none' && st.visibility !== 'hidden' && r.width > 0 && r.height > 0 && r.y > 400 && r.x < 360) {
          nativeSettings.push({ text: txt, x: Math.round(r.x), y: Math.round(r.y) });
        }
      }
    }

    const bodyText = document.body ? document.body.innerText : '';
    const hasNewChatZh = bodyText.includes('新建对话');
    const hasPluginOrSettingsZh = bodyText.includes('插件') || bodyText.includes('设置') || Boolean(accInfo?.visible);
    const hasZhDom = Boolean(window.__AGY_I18N_INITIALIZED__ || window.__agyDomTranslatorInitialized);

    const quotaRaw = typeof meter?.getModelQuotaStateForTest === 'function' ? meter.getModelQuotaStateForTest() : null;
    const quotaSummary = quotaRaw ? (quotaRaw.view || quotaRaw.summary || null) : null;
    const autoQuota = typeof meter?.getAutoQuotaSettingsForTest === 'function' ? meter.getAutoQuotaSettingsForTest() : null;
    const hotCtx = window.__AGContextMeterHotReloadContext || null;

    return {
      title: document.title,
      version: meter?.version || null,
      topbarUsageStyle: typeof meter?.getTopbarUsageStyle === 'function' ? meter.getTopbarUsageStyle() : null,
      hotInjectedAt: hotCtx?.hotInjectedAt || null,
      hasZhDom,
      hasNewChatZh,
      hasPluginOrSettingsZh,
      forbiddenFound,
      accInfo,
      nativeSettings,
      profileOpen,
      stripRect: stripRect ? { x: Math.round(stripRect.x), y: Math.round(stripRect.y), w: Math.round(stripRect.width), h: Math.round(stripRect.height) } : null,
      stripUnitsCount: stripUnits.length,
      visibleBarText,
      autoQuotaRefreshEnabled: Boolean(autoQuota?.autoQuotaRefreshEnabled),
      quota: quotaRaw ? {
        syncState: quotaSummary?.syncState || null,
        activeStatus: quotaSummary?.activeStatus || null,
        activeStatusLabel: quotaSummary?.activeStatusLabel || null,
        staleThresholdMs: quotaSummary?.staleThresholdMs ?? null,
        lastSuccessAtMs: quotaRaw.state?.lastSuccessAtMs || null,
        error: quotaRaw.state?.error || null
      } : null
    };
  })()`);
}

async function main() {
  const { screenshotPath, preset, expectChinese } = parseArgs(process.argv.slice(2));
  const localApiPath = fs.existsSync(path.join(VIEWER_DIR, 'lib', 'local-api.js'))
    ? path.join(VIEWER_DIR, 'lib', 'local-api.js')
    : path.join(VIEWER_DIR, 'local-api.js');

  if (!fs.existsSync(localApiPath)) {
    console.error(`ERROR: local-api.js not found under ${VIEWER_DIR}`);
    process.exit(1);
  }
  const { discoverAntigravityCdp, createCdpClient } = require(localApiPath);

  const checks = {};
  checks['1_integrity'] = checkIntegrity();

  const discovered = await discoverAntigravityCdp({});
  const pages = (Array.isArray(discovered.pages) && discovered.pages.length ? discovered.pages : [discovered.page]).filter(
    p => p && p.webSocketDebuggerUrl && !String(p.url || '').startsWith('chrome-error:')
  );
  if (!pages.length) {
    throw new Error('未找到可用的 Antigravity 主窗口 CDP 页面（请通过「Antigravity 中文版」启动）');
  }

  const client = await createCdpClient(pages[0].webSocketDebuggerUrl, { timeoutMs: 6000 });
  try {
    let snap = await inspectPageState(client);
    const deadline = Date.now() + 12000;
    while (
      Date.now() < deadline &&
      (!snap.version || (expectChinese && !snap.hasZhDom) || !snap.quota || snap.quota.syncState !== 'fresh' || snap.stripUnitsCount < 3)
    ) {
      await sleep(1000);
      snap = await inspectPageState(client);
    }

    const bottomLeftOk = preset === 'a2'
      ? !snap.accInfo?.visible && snap.nativeSettings.length > 0
      : Boolean(snap.accInfo && snap.accInfo.visible);

    checks['2_ui_preset_fidelity'] = {
      pass: snap.forbiddenFound.length === 0 && bottomLeftOk && snap.topbarUsageStyle === 'classic',
      preset,
      forbiddenFound: snap.forbiddenFound,
      topbarUsageStyle: snap.topbarUsageStyle,
      sidebarAccountWidget: snap.accInfo,
      nativeSettings: snap.nativeSettings
    };

    const barText = snap.visibleBarText || '';
    const pctMatches = barText.match(/\d+%/g) || [];
    const hasForbiddenBarWord = /(过期|数据过期|未知|失败)/.test(barText);
    const stripSizeOk = snap.profileOpen ? snap.stripUnitsCount >= 3 : Boolean(snap.stripRect && snap.stripRect.w > 120 && snap.stripRect.h >= 16);
    checks['3_classic_topbar'] = {
      pass: Boolean(stripSizeOk && pctMatches.length >= 2 && !hasForbiddenBarWord),
      profileOpen: snap.profileOpen,
      stripRect: snap.stripRect,
      stripUnitsCount: snap.stripUnitsCount,
      visibleBarText: barText,
      pctCount: pctMatches.length,
      hasForbiddenBarWord
    };

    checks['4_quota_fresh_and_patched'] = {
      pass:
        Boolean(snap.version) &&
        snap.autoQuotaRefreshEnabled === true &&
        Boolean(snap.quota && snap.quota.syncState === 'fresh') &&
        Number(snap.quota?.staleThresholdMs || 0) >= 1800000,
      version: snap.version,
      autoQuotaRefreshEnabled: snap.autoQuotaRefreshEnabled,
      quota: snap.quota
    };

    checks['5_chinese_i18n'] = expectChinese
      ? {
          pass: Boolean(snap.hasZhDom && snap.hasNewChatZh && snap.hasPluginOrSettingsZh),
          expected: true,
          hasZhDom: snap.hasZhDom,
          hasNewChatZh: snap.hasNewChatZh,
          hasPluginOrSettingsZh: snap.hasPluginOrSettingsZh
        }
      : {
          pass: true,
          expected: false,
          skipped: true
        };

    const samples = [];
    const baseHotAt = snap.hotInjectedAt;
    for (let i = 0; i < 5; i++) {
      await sleep(2000);
      const s = await inspectPageState(client);
      const t = s.visibleBarText || '';
      const sBottomOk = preset === 'a2' ? !s.accInfo?.visible : Boolean(s.accInfo?.visible);
      samples.push({
        idx: i + 1,
        hotInjectedAt: s.hotInjectedAt,
        stripUnitsCount: s.stripUnitsCount,
        syncState: s.quota?.syncState || null,
        staleThresholdMs: s.quota?.staleThresholdMs ?? null,
        hasForbiddenBarWord: /(过期|数据过期|未知|失败)/.test(t),
        bottomLeftOk: sBottomOk
      });
    }
    const stabilityPass =
      Boolean(baseHotAt) &&
      samples.every(
        s =>
          s.hotInjectedAt === baseHotAt &&
          s.stripUnitsCount >= 3 &&
          !s.hasForbiddenBarWord &&
          s.bottomLeftOk &&
          s.syncState === 'fresh' &&
          Number(s.staleThresholdMs || 0) >= 1800000
      );
    checks['6_stability_10s'] = { pass: stabilityPass, baseHotInjectedAt: baseHotAt, samples };

    fs.mkdirSync(path.dirname(screenshotPath), { recursive: true });
    const shot = await client.call('Page.captureScreenshot', { format: 'png' }, 10000);
    let shotSaved = false;
    let shotSize = 0;
    if (shot && shot.data) {
      const buf = Buffer.from(shot.data, 'base64');
      fs.writeFileSync(screenshotPath, buf);
      shotSaved = fs.existsSync(screenshotPath);
      shotSize = buf.length;
    }
    checks['7_screenshot'] = { pass: shotSaved && shotSize > 10000, path: screenshotPath, bytes: shotSize };

    const allPass = Object.values(checks).every(c => c.pass === true);
    console.log(JSON.stringify({ ok: allPass, preset, expectChinese, timestamp: new Date().toISOString(), checks }, null, 2));
    if (!allPass) process.exitCode = 1;
  } finally {
    client.close();
  }
}

main().catch(err => {
  console.error('VERIFY_ERROR:', err?.message || err);
  process.exit(1);
});
