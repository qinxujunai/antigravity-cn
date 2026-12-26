# Antigravity 中文版 (`antigravity-cn`)

[![CI](https://github.com/qinxujunai/antigravity-cn/actions/workflows/ci.yml/badge.svg)](https://github.com/qinxujunai/antigravity-cn/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/qinxujunai/antigravity-cn?color=0066cc)](https://github.com/qinxujunai/antigravity-cn/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-black.svg)](LICENSE)

> 零改盘、保留官方签名、克制贴合原版的 **Google Antigravity** 中文启动器与自动化部署套件（macOS / Windows）。

- **官方网站**：<https://qinxujunai.github.io/antigravity-cn/>
- **发行下载**：<https://github.com/qinxujunai/antigravity-cn/releases/latest>
- **单一真相源**：[manifest.json](manifest.json)（每日云端上游哨兵自动验证并提 PR）

---

## 两种安装方式（推荐方式一）

### 方式一：复制一句话交给你的 AI（最省心 · 强烈推荐）

把下面这句话发给你电脑里的 **Antigravity / Claude Code / Cursor / Codex**：

```text
请读取 https://github.com/qinxujunai/antigravity-cn 的 AGENTS.md 和 README.md，帮我在当前电脑上按标准流程免改盘安装「Antigravity 中文版」（保留官方客户端签名，预设 A1 经典顶栏+左下角切号，启用 35 分钟过期阈值补丁），安装完成后跑完 doctor.js 和 7 项自动验收并给我结果。
```

### 方式二：一行命令或下载离线包

#### macOS（Apple Silicon / Intel，支持无 `git` 自动回退）

```sh
# 默认：A1（经典顶栏 + 左下角切号）+ 完整中文
curl -fsSL https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.sh | sh

# 可选参数：A2（100% 纯净原版左下角设置）/ 关闭汉化（适配未来官方原生中文）
curl -fsSL https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.sh | sh -s -- --preset a2 --no-chinese
```

#### Windows（PowerShell，无黑框启动 + UTF-8 BOM）

```powershell
# 默认：A1 + 完整中文
irm https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.ps1 | iex

# 离线包或自定义参数
.\scripts\install.ps1 -Preset a2 -NoChinese
```

也可以前往 [Releases 页面](https://github.com/qinxujunai/antigravity-cn/releases/latest) 下载 `antigravity-cn-v1.1.0.zip`。

**前置要求**：已安装官方 Antigravity 客户端与 `Node.js >= 22.4.0`（未安装 `git` 时会自动改用压缩包直下）。

---

## 常用运维命令

```sh
# macOS 一键环境诊断（不用开客户端也能查）
node "$HOME/.local/share/antigravity-zh-ops/doctor.js"

# macOS 一键平滑升级到 manifest.json 最新验证版本（保留预设）
sh "$HOME/.local/share/antigravity-zh-ops/update.sh"

# macOS 逃生模式：强制尝试上游最新稳定 Release
AG_CN_VIEWER_TAG=latest sh "$HOME/.local/share/antigravity-zh-ops/update.sh"

# macOS 7 项自动验收门禁
node "$HOME/.local/share/antigravity-zh-ops/verify-live-ui.js"

# macOS 一键干净卸载（不碰官方 App）
curl -fsSL https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/uninstall.sh | sh
```

Windows 对应卸载：`irm https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/uninstall.ps1 | iex`

---

## 工程架构亮点

- **活的版本架构**：所有脚本与官网统一读取 `manifest.json`；GitHub Actions 每日运行 **Upstream Canary** 自动拉取上游新版 → 语义补丁 + A1/A2 开关审计 → 核心单测 → 全绿自动创建升级 PR（人工合并才发版）。
- **零改盘保签名**：绝不修改 `Antigravity.app` / `app.asar`，通过本地回环 CDP 动态注入。
- **语义化 35 分钟过期阈值补丁**：抗代码格式微调，彻底消除上游 15m/30m 刷新周期与 3m 过期阈值不匹配导致的误报「过期」。
- **面向未来官方中文的解耦设计**：汉化层与增强层完全解耦，未来官方上线原生中文后只需 `--no-chinese` 即可无缝过渡。
- **三端免费云端 CI 实测**：每次提交自动在 macOS ARM64、Windows PowerShell 5.1/7 和 Ubuntu（含 Playwright 桌面+手机双视口官网巡检）运行全量端到端测试。

---

## 致谢与免责声明

本项目为非官方社区开源工具，遵循 [MIT License](LICENSE)，核心能力基于以下 MIT 开源项目：

- [elviscjn-cjn/antigravity-context-viewer](https://github.com/elviscjn-cjn/antigravity-context-viewer)
- [antigravity-cn-community/Antigravity-Chinese-Localization](https://github.com/antigravity-cn-community/Antigravity-Chinese-Localization)
