# IPBar v1.1.0 — 「IP 核查」macOS 桌面小组件 & 菜单栏双路监控

在 macOS 桌面上像原生「天气 / 电池 / 日历」一样放置透明毛玻璃小组件，**双路同屏对比代理出口与本机直连 IP**，并实测 **Claude / Gemini / OpenAI** 三大 AI 平台环境是否可用。

## 支持环境

- **操作系统**：macOS 14.0 (Sonoma) 及以上（含 macOS 15 Sequoia 及更新版本）
- **处理器架构**：Universal 通用二进制（原生支持 **Apple Silicon M1–M4** 与 **Intel** Mac）
- **代理兼容**：自动适配 Clash Verge / Mihomo / Surge / Sing-box 等系统代理与 `utun` TUN 模式

## 核心特性

- **双路对比显示**：中号小组件左右双卡对比「代理出口」与「本机直连」，小号小组件紧凑双显。
- **三大 AI 平台实测**：并发探测 `claude.ai`、`generativelanguage.googleapis.com` / `gemini.google.com`、`chatgpt.com`，快速发现分流节点不一致或地区受限问题。
- **代理与 TUN 状态识别**：自动检测系统代理端口与 `198.18.0.0/15` TUN 虚拟网卡，标注 `TUN · 分流` / `TUN · 全局` / `仅系统代理` / `直连模式`。
- **原生外观适配**：支持 macOS 桌面默认毛玻璃与着色（Tinted）模式；菜单栏常驻伴侣支持一键复制 IP、网络变化自动联动刷新及开机自启。

## 下载与安装

下载附件 **`IPBar-1.1.0-universal.dmg`**（约 976 KB）：

1. 双击打开 `.dmg`，将 **`IPBar.app`** 拖入右侧 **`Applications（应用程序）`**。
2. **首次打开提示处理（重要）**：本软件为个人开源免费分发，未经 Apple 付费公证；首次从浏览器/网盘下载打开若提示「无法验证开发者」或「已损坏」，请在「终端（Terminal）」执行一次以下命令后即可正常打开：
   ```bash
   xattr -cr /Applications/IPBar.app && open /Applications/IPBar.app
   ```
3. 桌面空白处 **右键 → 编辑小组件 → 搜索「IP 核查」**，拖到桌面即可。

## 校验信息

- 文件名：`IPBar-1.1.0-universal.dmg`
- 大小：976 KB
- SHA-256：`0b4078d8b2b3a95b792e1fe44008bfb8cac4014ad9eb20cb5179dbdf10f1764c`
