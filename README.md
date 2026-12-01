# IPBar — macOS 桌面「IP 核查」双路小组件

[![macOS 14.0+](https://img.shields.io/badge/macOS-14.0%2B-007AFF?logo=apple&logoColor=white)](#支持什么系统)
[![Universal](https://img.shields.io/badge/Arch-Apple%20Silicon%20%2B%20Intel-34C759)](#支持什么系统)
[![Swift](https://img.shields.io/badge/Built%20with-Native%20Swift-F05138?logo=swift&logoColor=white)](#从源码编译与打包)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**IPBar** 是一个轻量级原生的 macOS 桌面小组件（WidgetKit）+ 顶部菜单栏伴侣工具，安装后仅约 **1 MB**，零第三方依赖。

它可以像 macOS 自带的「天气」「日历」「电池」一样常驻桌面，**双路同屏对比你的「代理出口 IP」与「本机直连 IP」**，并实时核查 **Claude / Gemini / OpenAI** 三大 AI 平台的出口合规性与可达性，帮你一眼抓出代理分流错位或高风险受限地区节点。

---

## 长什么样（界面预览）

### 1. 桌面小组件（支持默认毛玻璃 & 着色 Tinted 模式）

提供 **中号（`systemMedium` 双卡对比）** 与 **小号（`systemSmall` 紧凑双显）** 两种桌面尺寸，内置高对比度国家码徽章与状态标识：

![IPBar 桌面小组件预览](docs/preview-desktop.png)

### 2. 顶部菜单栏伴侣面板

顶部菜单栏实时显示当前出口国家代码（如 `US | CN`），点击可展开详细面板，查看三家 AI 平台实测结果、分别一键复制两个 IP、查看系统代理与 `utun` TUN 虚拟网卡接管状态，以及切换开机自启：

![IPBar 菜单栏面板预览](docs/preview-menubar.png)

---

## 支持什么系统

| 项目 | 支持范围与说明 |
| :--- | :--- |
| **系统版本** | **macOS 14.0 (Sonoma)** 及以上（含 macOS 15 Sequoia、macOS 26+；桌面小组件为 macOS 14 起原生支持） |
| **芯片架构** | **Universal 通用二进制** — 原生同时支持 **Apple Silicon (M1 / M2 / M3 / M4)** 与 **Intel Mac** |
| **代理软件** | 兼容 **Clash Verge / Mihomo / Surge / Sing-box / Shadowrocket** 等系统代理与 `utun` TUN 模式 |
| **体积与依赖** | 安装体积仅约 **1 MB**，100% 原生 Swift 构建，不依赖 Electron / Python / Node.js |

---

## 核心功能

- **双路 IP 同屏对比**：
  - **代理出口**：通过系统当前代理/路由探测 `claude.ai/cdn-cgi/trace`，真实反映 AI 平台看到的出口 IP、城市、Cloudflare 节点与运营商属性（`机房` / `常规`）。
  - **本机直连**：在请求中显式绕过 HTTP/SOCKS 系统代理，探测国内接口（Bilibili / 携程 / IP.SB 容灾），判断本地真实出口或 TUN 分流是否生效。
- **三大主流 AI 平台实测**：
  - **Claude**：核查 `claude.ai` 实际出口 IP 与 Anthropic 官方支持区域（拦截 `CN` / `HK` / `MO` / `RU` 等高风险地区）。
  - **Gemini**：探测 `generativelanguage.googleapis.com` / `gemini.google.com` 可达性与 Google Gemini 支持区域。
  - **OpenAI**：探测 `chatgpt.com/cdn-cgi/trace` 实际出口 IP，快速揪出“Claude 走美国、ChatGPT 误走香港”的规则分流坑。
- **代理 & TUN 自动识别**：自动读取 macOS 系统代理设置与 `198.18.0.0/15` 段的 `utun` 虚拟网卡，直出 **`TUN · 分流`**、**`TUN · 全局`**、**`仅系统代理`** 或 **`直连模式`** 结论。
- **自动联动刷新**：网络切换或代理节点变化时自动防抖重检并刷新桌面小组件；点击桌面小组件可立即触发刷新。

---

## 如何安装

### 方式一：下载 `.dmg` 安装包（推荐）

1. 前往本仓库右侧的 **[Releases](https://github.com/liuandgong/ipbar/releases)** 页面，下载最新的 **`IPBar-1.1.0-universal.dmg`**。
2. 双击打开 `.dmg`，将 **`IPBar.app`** 拖入右侧 **`Applications（应用程序）`** 文件夹。
3. **首次打开解除系统拦截（重要）**：
   由于本工具为个人开源免费分享，未经 Apple 付费开发者公证；首次从浏览器或聊天软件下载打开时，macOS 可能会提示「无法验证开发者」或「已损坏，无法打开」。
   请打开系统自带的 **「终端（Terminal）」**，复制运行下面这一行命令即可：
   ```bash
   xattr -cr /Applications/IPBar.app && open /Applications/IPBar.app
   ```
   > 以后更新或直接打开无需再执行；如果只提示“无法验证开发者”，也可以在 `系统设置 → 隐私与安全性` 底部点击「仍要打开」。
4. **添加到 macOS 桌面**：
   - 在电脑桌面空白处 **右键** → 选择 **「编辑小组件...」**。
   - 在搜索框输入 **`IP 核查`** 或 **`IPBar`**。
   - 选择 **小号** 或 **中号** 样式，拖放到桌面上即可。

### 方式二：从源码一键编译安装

无需安装庞大的 Xcode.app，只要电脑有 macOS CommandLineTools（`xcode-select --install`）即可：

```bash
git clone https://github.com/liuandgong/ipbar.git
cd ipbar
./scripts/build.sh
./scripts/install.sh
```

---

## 常见问题（FAQ）

1. **为什么浏览器查 IP 网站显示国内 IP，小组件却显示美国 IP？**
   - 说明你开启了代理的 **规则分流模式（Rule）**：国内 IP 查询网站走直连，而 `claude.ai` / `chatgpt.com` 走海外代理节点。现在小组件的右卡会同时展示「本机直连」，左卡展示「代理出口」，两边对比一目了然。
2. **为什么开启 TUN 后，两边都显示同一个美国 IP？**
   - 开启全局或代理规则命中探测接口时，底层 `utun` 会一并接管直连流量，此时顶部标签会自动提示 **`TUN · 全局`** / **`全局已接管`**。
3. **添加到「应用程序」后，桌面“编辑小组件”里搜不到 `IP 核查`？**
   - 请确保已经先打开运行过一次 `/Applications/IPBar.app`。如果仍未出现，可在终端执行以下命令手动刷新系统小组件缓存：
     ```bash
     pluginkit -a /Applications/IPBar.app/Contents/PlugIns/IPBarWidget.appex && killall chronod
     ```
4. **隐私安全吗？会上传我的 IP 吗？**
   - 完全不会。软件没有任何自建后端、统计或遥测代码，所有探测请求均由你的 Mac 直接发往公开接口（`claude.ai/cdn-cgi/trace`、`chatgpt.com/cdn-cgi/trace`、`generativelanguage.googleapis.com`、`ipwho.is`、`api.live.bilibili.com` 等）。

---

## 从源码编译与打包

- 本地原生架构快速构建：`./scripts/build.sh`
- 构建通用双架构（`arm64` + `x86_64`）：`./scripts/build.sh --universal`
- 打包通用 `.dmg` 分发镜像：`./scripts/package-dmg.sh`（输出到 `dist/IPBar-1.1.0-universal.dmg`）
- 命令行快速自检（输出 JSON）：`./build/IPBar.app/Contents/MacOS/IPBar --check`

## License

[MIT](LICENSE)
