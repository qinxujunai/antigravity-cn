#!/usr/bin/env node
'use strict';

/**
 * 为锁定版 antigravity-context-viewer (v1.0.65) 打上 35 分钟额度过期阈值补丁。
 * 根因：上游将自动刷新间隔改为前台 15 分钟 / 后台 30 分钟，但过期阈值仍写死 180000ms (3 分钟)，
 * 导致刷新 3 分钟后至下一次刷新之间被误判为 stale 并显示「过期」。
 * 本脚本幂等执行，并在完成后通过 node --check 做语法校验。
 */

const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const targetDir = process.argv[2]
  ? path.resolve(process.argv[2])
  : path.join(
      process.env.LOCALAPPDATA || path.join(require('os').homedir(), '.local', 'share'),
      'antigravity-context-viewer'
    );

const PATCHES = [
  {
    file: 'lib/meter-core.js',
    from: 'const staleThresholdMs = toPositiveFiniteOrNull(fetchMeta.staleThresholdMs) ?? 180000;',
    to: 'const staleThresholdMs = toPositiveFiniteOrNull(fetchMeta.staleThresholdMs) ?? (35 * 60 * 1000);'
  },
  {
    file: 'src/renderer/compact-right-pane.js',
    from: 'const QUOTA_DEFAULT_STALE_MS = 180_000;',
    to: 'const QUOTA_DEFAULT_STALE_MS = 35 * 60 * 1000;'
  },
  {
    file: 'src/renderer/main.js',
    from: "staleThresholdMs: typeof QUOTA_STALE_MS === 'number' ? QUOTA_STALE_MS : 180000,",
    to: "staleThresholdMs: typeof QUOTA_STALE_MS === 'number' ? QUOTA_STALE_MS : (35 * 60 * 1000),"
  },
  {
    file: 'src/renderer/main.js',
    from: 'const QUOTA_STALE_MS = 180000;',
    to: 'const QUOTA_STALE_MS = 35 * 60 * 1000;'
  },
  {
    file: 'lib/meter-renderer.js',
    from: 'const DEFAULT_STALE_SNAPSHOT_MS = 180000;',
    to: 'const DEFAULT_STALE_SNAPSHOT_MS = 35 * 60 * 1000;'
  },
  {
    file: 'lib/meter-renderer.js',
    from: 'const QUOTA_DEFAULT_STALE_MS = 180_000;',
    to: 'const QUOTA_DEFAULT_STALE_MS = 35 * 60 * 1000;'
  },
  {
    file: 'lib/meter-renderer.js',
    from: "staleThresholdMs: typeof QUOTA_STALE_MS === 'number' ? QUOTA_STALE_MS : 180000,",
    to: "staleThresholdMs: typeof QUOTA_STALE_MS === 'number' ? QUOTA_STALE_MS : (35 * 60 * 1000),"
  },
  {
    file: 'lib/meter-renderer.js',
    from: 'const QUOTA_STALE_MS = 180000;',
    to: 'const QUOTA_STALE_MS = 35 * 60 * 1000;'
  }
];

function main() {
  if (!fs.existsSync(targetDir)) {
    console.error(`ERROR: target directory does not exist: ${targetDir}`);
    process.exit(1);
  }

  let applied = 0;
  let skipped = 0;
  const syntaxFiles = new Set();

  for (const p of PATCHES) {
    const fullPath = path.join(targetDir, p.file);
    if (!fs.existsSync(fullPath)) {
      console.warn(`WARN: file missing, skipped: ${p.file}`);
      continue;
    }
    const content = fs.readFileSync(fullPath, 'utf8');
    if (content.includes(p.to)) {
      skipped++;
      syntaxFiles.add(fullPath);
      continue;
    }
    const count = content.split(p.from).length - 1;
    if (count !== 1) {
      throw new Error(`Patch mismatch in ${p.file}: expected 1 match for ${JSON.stringify(p.from)}, found ${count}`);
    }
    const updated = content.replace(p.from, p.to);
    fs.writeFileSync(fullPath, updated, 'utf8');
    applied++;
    syntaxFiles.add(fullPath);
    console.log(`PATCHED: ${p.file}`);
  }

  for (const filePath of syntaxFiles) {
    execFileSync(process.execPath, ['--check', filePath], { stdio: 'pipe' });
  }

  console.log(`PATCH_COMPLETE applied=${applied} already_patched=${skipped} checked=${syntaxFiles.size}`);
}

main();
