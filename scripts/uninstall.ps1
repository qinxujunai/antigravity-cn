#Requires -Version 5.1
<#
  Antigravity 中文版 (antigravity-cn) — Windows 一键干净卸载器
  绝不触碰官方 Antigravity 安装目录与数字签名。
#>

$ErrorActionPreference = 'SilentlyContinue'

$BaseDir = Join-Path $env:LOCALAPPDATA 'antigravity-context-viewer'
$OpsDir  = Join-Path $env:LOCALAPPDATA 'antigravity-zh-ops'
$Desktop = [Environment]::GetFolderPath('Desktop')
$LnkPath = Join-Path $Desktop 'Antigravity 中文版.lnk'

Write-Host '==> 停止并移除计划任务与后台守护...'
Unregister-ScheduledTask -TaskName 'AntigravityCN-Watcher' -Confirm:$false
if (Test-Path (Join-Path $BaseDir 'cli.js')) {
  node (Join-Path $BaseDir 'cli.js') stop-watch
}

Write-Host '==> 删除桌面快捷方式与本地运行时...'
Remove-Item -Force $LnkPath
Remove-Item -Recurse -Force $BaseDir, "$BaseDir.bak", $OpsDir

Write-Host '✅ 卸载完成！官方 Antigravity 未受任何影响。'
