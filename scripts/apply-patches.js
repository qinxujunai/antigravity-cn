#!/usr/bin/env node
'use strict';

/**
 * 抗微调语义补丁与 A1/A2 开关审计工具 (apply-patches.js)
 *
 * 用法：
 *   node apply-patches.js <viewerDir> [--audit-switches]
 *
 * 功能：
 *   1. 使用语义正则精准修补写死 3 分钟 (180000 / 180_000) 的额度过期阈值至 35 分钟 (2100000ms)；
 *      若上游已提升至 >= 1800000ms 或已应用补丁，则幂等跳过。
 *   2. --audit-switches 模式下检查 A1/A2 核心可控开关标识是否仍存在于上游源码中；
 *      若上游删除了关键开关导致无法克制隐藏侵入 UI，则以非 0 退出码熔断（供上游哨兵 CI 使用）。
 *   3. 对所有已修改 JS 文件执行 node --check 语法验证。
 */

const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');

const TARGET_MS = 35 * 60 * 1000;
const MIN_HEALTHY_MS = 1800000;

function parseArgs(argv) {
  let targetDir = null;
  let auditSwitches = false;
  for (const arg of argv) {
    if (arg === '--audit-switches') {
      auditSwitches = true;
    } else if (!arg.startsWith('-') && !targetDir) {
      targetDir = path.resolve(arg);
    }
  }
  if (!targetDir) {
    const base = process.env.LOCALAPPDATA || path.join(os.homedir(), '.local', 'share');
    targetDir = path.join(base, 'antigravity-context-viewer');
  }
  return { targetDir, auditSwitches };
}

function parseNumericExprMs(expr) {
  const clean = String(expr || '').replace(/_/g, '').replace(/\s+/g, '');
  if (/^\d+$/.test(clean)) return Number(clean);
  const mul = clean.match(/^\(?(\d+)\*(\d+)\*(\d+)\)?$/);
  if (mul) return Number(mul[1]) * Number(mul[2]) * Number(mul[3]);
  const mul2 = clean.match(/^\(?(\d+)\*(\d+)\)?$/);
  if (mul2) return Number(mul2[1]) * Number(mul2[2]);
  return NaN;
}

const SEMANTIC_RULES = [
  {
    name: 'const QUOTA_STALE_MS',
    files: ['src/renderer/main.js', 'lib/meter-renderer.js'],
    re: /(const\s+QUOTA_STALE_MS\s*=\s*)([\d_\s*()]+?)(\s*;)/g,
    replaceExpr: '35 * 60 * 1000'
  },
  {
    name: 'const QUOTA_DEFAULT_STALE_MS',
    files: ['src/renderer/compact-right-pane.js', 'lib/meter-renderer.js'],
    re: /(const\s+QUOTA_DEFAULT_STALE_MS\s*=\s*)([\d_\s*()]+?)(\s*;)/g,
    replaceExpr: '35 * 60 * 1000'
  },
  {
    name: 'const DEFAULT_STALE_SNAPSHOT_MS',
    files: ['lib/meter-renderer.js'],
    re: /(const\s+DEFAULT_STALE_SNAPSHOT_MS\s*=\s*)([\d_\s*()]+?)(\s*;)/g,
    replaceExpr: '35 * 60 * 1000'
  },
  {
    name: 'fetchMeta.staleThresholdMs fallback',
    files: ['lib/meter-core.js'],
    re: /(fetchMeta\.staleThresholdMs\)\s*\?\?\s*)(\(?[\d_\s*]+\)?)/g,
    replaceExpr: '(35 * 60 * 1000)'
  },
  {
    name: 'staleThresholdMs ternary fallback',
    files: ['src/renderer/main.js', 'lib/meter-renderer.js'],
    re: /(staleThresholdMs:\s*typeof\s+QUOTA_STALE_MS\s*===\s*'number'\s*\?\s*QUOTA_STALE_MS\s*:\s*)(\(?[\d_\s*]+\)?)/g,
    replaceExpr: '(35 * 60 * 1000)'
  }
];

const REQUIRED_SWITCHES = [
  'topbarUsageStyle',
  'sidebarAccountWidgetEnabled',
  'sessionFourViewsEnabled',
  'sessionStatusPillEnabled',
  'autoQuotaRefreshEnabled'
];

function applyPatches(targetDir) {
  let applied = 0;
  let alreadyOk = 0;
  const syntaxFiles = new Set();

  for (const rule of SEMANTIC_RULES) {
    for (const rel of rule.files) {
      const fullPath = path.join(targetDir, rel);
      if (!fs.existsSync(fullPath)) continue;

      const orig = fs.readFileSync(fullPath, 'utf8');
      let fileChanged = false;
      let matchCount = 0;

      const updated = orig.replace(rule.re, (full, prefix, expr, thirdArg) => {
        const suffix = typeof thirdArg === 'string' ? thirdArg : '';
        matchCount++;
        const ms = parseNumericExprMs(expr);
        if (Number.isFinite(ms) && ms >= MIN_HEALTHY_MS) {
          alreadyOk++;
          return full;
        }
        fileChanged = true;
        applied++;
        return `${prefix}${rule.replaceExpr}${suffix}`;
      });

      if (fileChanged) {
        fs.writeFileSync(fullPath, updated, 'utf8');
        syntaxFiles.add(fullPath);
        console.log(`PATCHED: ${rel} (${rule.name} -> ${TARGET_MS}ms)`);
      } else if (matchCount > 0) {
        syntaxFiles.add(fullPath);
      }
    }
  }

  for (const fp of syntaxFiles) {
    execFileSync(process.execPath, ['--check', fp], { stdio: 'pipe' });
  }

  return { applied, alreadyOk, checked: syntaxFiles.size };
}

function runSwitchAudit(targetDir) {
  const candidates = ['src/renderer/main.js', 'lib/meter-renderer.js']
    .map(rel => path.join(targetDir, rel))
    .filter(p => fs.existsSync(p));

  if (!candidates.length) {
    throw new Error('Switch audit failed: neither src/renderer/main.js nor lib/meter-renderer.js exists');
  }

  const combined = candidates.map(p => fs.readFileSync(p, 'utf8')).join('\n');
  const missing = REQUIRED_SWITCHES.filter(sw => !combined.includes(sw));
  if (missing.length > 0) {
    console.error(`SWITCH_AUDIT_FAILED missing=${missing.join(',')}`);
    process.exit(2);
  }
  console.log(`SWITCH_AUDIT_OK verified=${REQUIRED_SWITCHES.length}/${REQUIRED_SWITCHES.length}`);
}

function main() {
  const { targetDir, auditSwitches } = parseArgs(process.argv.slice(2));
  if (!fs.existsSync(targetDir)) {
    console.error(`ERROR: target directory does not exist: ${targetDir}`);
    process.exit(1);
  }

  const stats = applyPatches(targetDir);
  if (stats.applied === 0 && stats.alreadyOk === 0) {
    console.warn('WARN: no stale threshold patterns matched (upstream may have refactored this area)');
  }
  console.log(`PATCH_COMPLETE applied=${stats.applied} already_ok=${stats.alreadyOk} checked=${stats.checked}`);

  if (auditSwitches) {
    runSwitchAudit(targetDir);
  }
}

main();
