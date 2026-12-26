# AGENTS.md — AI 智能体安装与验收规范

如果你是正在替用户安装或排查 **Antigravity 中文版 (`qinxujunai/antigravity-cn`)** 的 AI 智能体（Antigravity / Claude Code / Cursor / Codex 等），请严格遵循以下流程与安全红线。

## 一、绝对红线（严禁违反）

1. **严禁修改官方 Antigravity 客户端文件**：
   - macOS：禁止改动 `/Applications/Antigravity.app` 内的任何文件（包括 `app.asar`），必须保持 Google 官方代码签名与 `ElectronAsarIntegrity` 100% 完好。
   - Windows：禁止修改官方 `Antigravity.exe` 所在安装目录与 `app.asar`。
2. **严禁在对话内强杀当前宿主进程**：如果用户当前就在 Antigravity 对话内调用你，不要终止或重启 `Antigravity` 主进程；完成部署后引导用户自行双击「Antigravity 中文版」启动即可。
3. **严禁画蛇添足**：不要额外开发桌面悬浮窗、菜单栏常驻小应用或多余弹窗。本项目采用已验证的 **A1 原版克制预设**：
   - 保留经典右上角顶栏（`topbarUsageStyle: "classic"`）；
   - 保留左下角一键切号菜单（`sidebarAccountWidgetEnabled: true`）；
   - 关闭四视角标签栏、标题旁「待确认」胶囊、悬浮圆球、搜索框旁三态主题开关与备用账号直连查询。
4. **不要擅自升级上游主程序版本**：本项目锁定验证通过的 `elviscjn-cjn/antigravity-context-viewer` `v1.0.65` 并自动应用 `scripts/apply-patches.js`（将写死 3 分钟的 `QUOTA_STALE_MS` 修正为 35 分钟以匹配 15m/30m 刷新周期）。汉化词库会自动同步 `Antigravity-Chinese-Localization` 最新提交。

## 二、标准安装步骤

### macOS
1. 前置检查：确认 `/Applications/Antigravity.app` 存在、`node -v` >= `22.4.0`、已安装 `git` 与 `curl`。
2. 运行一键安装器：
   ```sh
   sh scripts/install.sh
   ```
   （若无本地仓库，可执行：`curl -fsSL https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.sh | sh`）
3. 安装完成后，启动器 `/Applications/Antigravity 中文版.app` 会在用户本机现场编译并完成 ad-hoc 签名，不会触发 Gatekeeper“已损坏”报错。
4. 验证官方签名未被破坏：
   ```sh
   codesign --verify --deep --strict "/Applications/Antigravity.app"
   codesign --verify --deep --strict "/Applications/Antigravity 中文版.app"
   ```

### Windows
1. 前置检查：确认已安装官方 Antigravity、`node -v` >= `22.4.0` 与 Git for Windows。
2. 运行一键安装器（PowerShell）：
   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass -Force
   .\scripts\install.ps1
   ```
   （或在线执行：`irm https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.ps1 | iex`）
3. 确认桌面生成「Antigravity 中文版」快捷方式（通过 `wscript.exe` 隐藏窗口启动，无黑框控制台）。

## 三、交付前必过的 7 项验收门禁

引导用户通过「Antigravity 中文版」打开客户端后，运行验收脚本：

```sh
# macOS
node "$HOME/.local/share/antigravity-zh-ops/verify-live-ui.js"

# Windows
node "$env:LOCALAPPDATA\antigravity-zh-ops\verify-live-ui.js"
```

只有当输出 `"ok": true`（以下 7 项全部 `pass: true`）且已肉眼核对生成的截屏图像无异常时，才可向用户汇报完成：

1. `1_integrity`：官方客户端签名完好（零改盘）。
2. `2_a1_ui_and_account_menu`：无四视角/待确认胶囊/悬浮球/主题三态开关，左下角切号菜单可见。
3. `3_classic_topbar`：经典顶栏渲染完整，无「过期 / 数据过期 / 未知 / 失败」。
4. `4_quota_fresh_and_patched`：运行版本 `1.0.65`，`autoQuotaRefreshEnabled: true`，`syncState: "fresh"`，`staleThresholdMs >= 1800000`。
5. `5_chinese_i18n`：汉化引擎已初始化，界面关键菜单为简体中文。
6. `6_stability_10s`：10 秒内连续 5 次采样 `hotInjectedAt` 恒定不变（零闪烁）。
7. `7_screenshot`：成功截取实时窗口 PNG 截图。

## 四、卸载方式

- macOS：`sh scripts/uninstall.sh`
- Windows：`.\scripts\uninstall.ps1`
