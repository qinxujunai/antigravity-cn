#!/usr/bin/env node
'use strict';

/**
 * 将 Antigravity-Chinese-Localization 的 src/dictionary.js 词典安全合并进目标 i18n/zh-CN.json。
 * 带最小词条门禁与原子写入保护，防止下载残缺导致汉化退化。
 */

const fs = require('fs');
const path = require('path');

const [upstreamDictPath, targetJsonPath] = process.argv.slice(2);
if (!upstreamDictPath || !targetJsonPath) {
  console.error('Usage: node merge-i18n.js <upstream-dictionary.js> <target-zh-CN.json>');
  process.exit(1);
}

const upstream = require(path.resolve(upstreamDictPath));
const upstreamExact = upstream && upstream.dictionary && typeof upstream.dictionary === 'object'
  ? upstream.dictionary
  : null;
const upstreamCore = upstream && upstream.coreWords && typeof upstream.coreWords === 'object'
  ? upstream.coreWords
  : {};

if (!upstreamExact || Object.keys(upstreamExact).length < 1000) {
  console.error('Invalid upstream dictionary.js: missing or fewer than 1000 entries');
  process.exit(1);
}

const resolvedTarget = path.resolve(targetJsonPath);
const target = JSON.parse(fs.readFileSync(resolvedTarget, 'utf8'));
if (!target || typeof target !== 'object' || !target.exact || typeof target.exact !== 'object') {
  console.error('Invalid target zh-CN.json schema');
  process.exit(1);
}
if (!target.coreWords || typeof target.coreWords !== 'object') {
  target.coreWords = {};
}
if (!target.meta || typeof target.meta !== 'object') {
  target.meta = {};
}

let addedExact = 0;
let updatedExact = 0;
for (const [k, v] of Object.entries(upstreamExact)) {
  if (typeof k !== 'string' || !k || typeof v !== 'string' || !v) continue;
  if (!(k in target.exact)) {
    addedExact++;
  } else if (target.exact[k] !== v) {
    updatedExact++;
  }
  target.exact[k] = v;
}

let mergedCore = 0;
for (const [k, v] of Object.entries(upstreamCore)) {
  if (typeof k !== 'string' || !k || typeof v !== 'string' || !v) continue;
  if (target.coreWords[k] !== v) mergedCore++;
  target.coreWords[k] = v;
}

if (Object.keys(target.exact).length < 6000) {
  console.error(`Refusing to write suspiciously small zh-CN.json (exact=${Object.keys(target.exact).length})`);
  process.exit(1);
}

target.meta.syncedUpstreamAt = new Date().toISOString();
target.meta.upstreamSource = 'antigravity-cn-community/Antigravity-Chinese-Localization';

const serialized = JSON.stringify(target, null, 2) + '\n';
JSON.parse(serialized);

const tmpOut = `${resolvedTarget}.tmp-${process.pid}`;
fs.writeFileSync(tmpOut, serialized, 'utf8');
fs.renameSync(tmpOut, resolvedTarget);

console.log(
  `MERGED_OK exact_total=${Object.keys(target.exact).length} added=${addedExact} updated=${updatedExact} core_total=${Object.keys(target.coreWords).length} core_changed=${mergedCore}`
);
