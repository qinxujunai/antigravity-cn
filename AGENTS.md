# AGENTS.md — AI 智能体安装、升级与验收规范

如果你是正在替用户安装、诊断或升级 **Antigravity 中文版 (`qinxujunai/antigravity-cn`)** 的 AI 智能体（Antigravity / Claude Code / Cursor / Codex 等），请严格遵循以下流程。

## 一、绝对红线

1. **严禁修改官方 Antigravity 客户端文件**：
   - macOS：禁止改动 `/Applications/Antigravity.app` 内任何文件（包括 `app.asar`），必须保持 Google 官方代码签名与 `ElectronAsarIntegrity` 完好。
   - Windows：禁止修改官方 `Antigravity.exe` 所在安装目录与 `app.asar`。
2. **严禁在对话内强杀当前宿主进程**：如果用户当前就在 Antigravity 对话内调用你，不要终止或重启 `Antigravity` 主进程；完成部署后引导用户自行打开「Antigravity 中文版」启动器。
3. **严禁画蛇添足**：不要额外编写桌面悬浮窗、菜单栏常驻小应用或多余弹窗。
4. **版本真相源**：始终以仓库根目录 `manifest.json` 的 `verifiedViewerTag` 为准；仅在用户明确要求救急时使用 `--tag latest`。

## 二、标准安装步骤

### macOS
```sh
# 默认：A1（经典顶栏 + 左下角切号菜单）+ 完整中文
sh scripts/install.sh

# 若用户要 100% 原版左下角设置或官方已内置中文：
sh scripts/install.sh --preset a2
sh scripts/install.sh --preset a1 --no-chinese
```
（无本地仓库时：`curl -fsSL https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.sh | sh`）

### Windows（PowerShell）
```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\scripts\install.ps1            # 默认 A1 + 完整中文
.\scripts\install.ps1 -Preset a2 -NoChinese
```
（在线执行：`irm https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.ps1 | iex`）

## 三、交付前诊断与 7 项验收门禁

1. 先跑跨平台一键诊断（离线/在线均可）：
   ```sh
   node "$HOME/.local/share/antigravity-zh-ops/doctor.js"         # macOS
   node "$env:LOCALAPPDATA\antigravity-zh-ops\doctor.js"          # Windows
   ```
2. 用户通过「Antigravity 中文版」打开客户端后，跑 7 项实时验收（若装的是 A2 预设或关闭了汉化，带上对应参数）：
   ```sh
   node "$HOME/.local/share/antigravity-zh-ops/verify-live-ui.js" --preset a1
   ```
3. 确认输出 `"ok": true`（全部 7 项 `pass: true`）且已肉眼检查截图后，才可向用户汇报完成。

## 四、升级与卸载

- **平滑升级（保留预设）**：macOS 运行 `sh "$HOME/.local/share/antigravity-zh-ops/update.sh"`
- **逃生尝试上游最新**：macOS 运行 `AG_CN_VIEWER_TAG=latest sh "$HOME/.local/share/antigravity-zh-ops/update.sh"`
- **彻底卸载**：macOS `sh scripts/uninstall.sh` / Windows `.\scripts\uninstall.ps1`
