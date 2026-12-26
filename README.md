# Antigravity 中文版 (`antigravity-cn`)

> 零改盘、保留官方签名、克制贴合原版的 **Google Antigravity** 中文启动器与自动化部署套件（macOS / Windows）。

- **官方网站**：<https://qinxujunai.github.io/antigravity-cn/>
- **发行下载**：<https://github.com/qinxujunai/antigravity-cn/releases/latest>

---

## 两种安装方式（推荐方式一）

### 方式一：复制一句话交给你的 AI（最省心 · 强烈推荐）

直接把下面这句话发给你电脑里的 **Antigravity / Claude Code / Cursor / Codex**：

```text
请读取 https://github.com/qinxujunai/antigravity-cn 的 AGENTS.md 和 README.md，帮我在当前电脑上按标准流程免改盘安装「Antigravity 中文版」（保留官方客户端签名，应用 A1 克制预设和 35 分钟过期阈值补丁），安装完成后跑完 7 项自动验收并给我结果。
```

> 为什么推荐这种方式？AI 会自动识别你的系统与 Node 路径、在本地现场编译签名启动器（避开 macOS Gatekeeper “已损坏”拦截），并自动跑完 7 项验收自检。

### 方式二：一行命令或下载压缩包

#### macOS（Apple Silicon / Intel）

```sh
curl -fsSL https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.sh | sh
```

#### Windows（PowerShell）

```powershell
irm https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.ps1 | iex
```

也可以前往 [Releases 页面](https://github.com/qinxujunai/antigravity-cn/releases/latest) 下载 `antigravity-cn-v1.0.0.zip`，解压后按需运行 `scripts/install.sh` 或 `scripts/install.ps1`。

**前置要求**：已安装官方 Antigravity 客户端、`Node.js >= 22.4.0`、`git`（macOS 可选 `clang` 以编译原生二进制启动器）。

---

## 核心设计原则

- **零改盘保留官方签名**：绝不修改 `Antigravity.app` 或 `app.asar`，通过本地回环 CDP 动态注入中文词库与状态看板。
- **三态智能启动器**：
  - 未启动 → 自动以中文模式（带调试端口）拉起；
  - 已在中文模式运行 → 仅置前聚焦窗口，绝不重复重启；
  - 已在原版英文模式运行 → 优雅切换至中文模式（Windows 带原生确认弹窗）。
- **A1 原版克制预设**：只保留右上角清爽经典顶栏（额度、上下文、速度、Token、CLI）和左下角一键切号菜单；默认关闭四视角横条、标题旁「待确认」胶囊、悬浮圆球、搜索框旁三态主题开关与备用账号直连查询。
- **独家 35 分钟过期阈值补丁**：自动修复上游 `v1.0.x` 将刷新周期改为 15/30 分钟却仍保留 3 分钟过期阈值导致长期误报「过期」的问题。
- **防休眠自动同步词库**：macOS 使用 `StartCalendarInterval`（每日 12:00，休眠错过唤醒自动补跑）+ 客户端版本变化即时检测 + 20 小时节流 + 双日志 1MB 轮转。
- **7 项自动验收门禁**：内置 `verify-live-ui.js`，自动核查签名、界面洁净度、顶栏完整度、额度新鲜度与补丁、中文生效、10 秒零闪烁与实机截屏。

---

## 一键卸载

```sh
# macOS
curl -fsSL https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/uninstall.sh | sh

# Windows (PowerShell)
irm https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/uninstall.ps1 | iex
```

卸载脚本不会触碰官方 Antigravity 客户端。

---

## 致谢与免责声明

本项目为非官方社区开源工具，遵循 [MIT License](LICENSE)，核心运行能力基于以下优秀开源项目（均采用 MIT 协议）：

- [elviscjn-cjn/antigravity-context-viewer](https://github.com/elviscjn-cjn/antigravity-context-viewer)（锁定稳定基线 `v1.0.65`）
- [antigravity-cn-community/Antigravity-Chinese-Localization](https://github.com/antigravity-cn-community/Antigravity-Chinese-Localization)（实时汉化词库）

本仓库仅包含原创的跨平台免改盘启动器、自动化部署脚本、最小补丁、验收工具与官网源码，不包含任何第三方闭源或二进制客户端文件。
