<div align="center">
  <img src="./macos/protogrid-icon.svg" width="96" height="96" alt="PROTOGRID Icon" />
  <h1>PROTOGRID</h1>
  <p><strong>Swiss Industrial Constructivism Local HTML Prototype Workbench</strong><br/>专为 AI 时代产品经理、设计师与独立开发者打造的本地 HTML 原型托管工作台</p>
  <p>
    <a href="https://protogrid.vercel.app"><strong>🌐 在线交互 Demo (Vercel)</strong></a>
    &nbsp;·&nbsp;
    <a href="https://github.com/Maropion03/protogrid/releases/latest"><strong> 下载 macOS App (Apple Silicon)</strong></a>
    &nbsp;·&nbsp;
    <a href="#quick-start"><strong>⚡ 快速开始</strong></a>
  </p>
</div>

---

> 每天用 AI（Claude / Gemini / Cursor / v0）生成一堆单文件可交互 `.html` 原型和评审文档，结果全部散落在 `Downloads/` 里找不到、预览还要来回切标签页？
>
> **PROTOGRID** 是一个**零依赖、纯本地运行**的 HTML 原型工作台：自动扫描本地目录、按需求分组管理、60fps 高清缩略图画廊、支持全局拖拽挂载，以及点击内嵌预览 → 按需零重载全屏沉浸评审。

<p align="center">
  <img src="./assets/banner-gallery.png" alt="PROTOGRID Gallery View" width="100%" />
</p>

<p align="center">
  <img src="./assets/banner-preview.png" alt="PROTOGRID Embedded Preview" width="100%" />
</p>

---

## 核心特性 Features

- **瑞士工业构成主义美学（Swiss Industrial Constructivism）**
  - 骨白建筑图纸底 `#F4F4F0` + `1px` 极细结构线 + 制图十字准星 `+` + 克制的国际信号橙 `#FF4D00` 信号灯体系；
  - 960ms 慢速丝滑百叶幕板冷启动动画 + Split-Type Tension 混排碰撞字标（双击左上角 Logo 可随时重播）；
  - 4 项纯 GPU 微交互：鼠标阻尼视差几何图腾、机械字符解码（Scramble Text）、全屏扫描线拖拽蒙版、Hover 浮层操作 Dock。
- **60/120fps 高清画廊与零重载全屏评审**
  - 后端调用本机 Headless Chrome 按文件 `mtime` 缓存 1280×800 PNG 缩略图，彻底告别多 `iframe` 卡顿；
  - **两段式预览**：点击卡片在右侧内嵌展示（保留左侧目录秒切），按 `F` 或点「全屏放大」原位进入零重载沉浸全屏，按 `ESC` 逐层退出，`← / →` 切换上下原型。
- **零依赖 · 极致轻量**
  - 本地服务 `server.mjs` 纯 Node.js 原生模块实现，**0 个 npm 第三方依赖**；
  - macOS 原生桌面壳 `PROTOGRID.app` 基于纯 Swift AppKit + `WKWebView` 编译（仅 ~156 KB 原生二进制），关闭窗口自动回收本地服务。
- **Web Demo 浏览器即开即玩**
  - 部署到 Vercel 等静态托管平台时自动切换为 **Interactive Web Demo Mode**，内置 5 套交互原型，且支持直接将本地 `.html` 拖入浏览器挂载预览（基于浏览器本地存储 + Blob URL，零上传隐私安全）。

---

## 快速开始 Quick Start

### 方式 1：直接下载 macOS 桌面应用（推荐）

前往 [Releases](https://github.com/Maropion03/protogrid/releases/latest) 下载 `PROTOGRID-macOS-arm64.zip`（需本机已安装 Node.js 18+）：

1. 解压后将 `PROTOGRID.app` 拖入 `/Applications`（默认托管 `~/Documents/PROTOGRID`，支持全局拖入 `.html`）；
   或将 `PROTOGRID.app` 直接放入任意包含 `.html` 文件的本地项目目录中，双击即可自动扫描该目录。
2. 首次打开如遇 macOS 未签名安全提示，右键点击 App 选择「打开」，或在终端执行：
   ```bash
   xattr -cr /Applications/PROTOGRID.app
   ```

### 方式 2：零依赖命令行运行（macOS / Linux / Windows）

```bash
git clone https://github.com/Maropion03/protogrid.git
cd protogrid

# 托管任意包含 HTML 原型的本地文件夹
node server.mjs --dir ~/Downloads/my-prototypes --port 38420
```

浏览器打开 `http://127.0.0.1:38420` 即可使用。

### 方式 3：本地从源码编译 macOS App

```bash
npm run build:mac
# 产物输出至 dist/PROTOGRID.app 与 dist/PROTOGRID-macOS-arm64.zip
```

---

## 快捷键 Shortcuts

| 快捷键 | 功能 |
| :--- | :--- |
| `⌘K` / `Ctrl+K` | 聚焦全局搜索 |
| `⌘B` / `Ctrl+B` | 折叠 / 展开左侧需求目录 |
| `⌘[` / `⌘]` | 浏览历史后退 / 前进 |
| `F` | 预览态进入 / 退出零重载全屏 |
| `←` / `→` | 切换上一个 / 下一个原型 |
| `ESC` | 退出全屏 → 返回画廊 → 关闭抽屉 |
| 双击左上角 Logo | 重播构成主义百叶启动动画 |

---

## 目录结构 Project Structure

```text
protogrid/
├── server.mjs           # 零依赖 Node.js 本地服务与 Headless Chrome 缩略图缓存
├── public/
│   ├── index.html       # 完整前端工作台（支持 Local API / Static Web Demo 双模式）
│   └── demos/           # 5 套内置交互原型与预渲染缩略图（用于 Vercel Demo）
├── macos/
│   ├── main.swift       # 原生 Swift AppKit + WKWebView 无边框桌面壳
│   ├── build_app.sh     # 一键编译 standalone .app 与 .zip 打包脚本
│   └── protogrid-icon.svg
└── vercel.json          # Vercel 静态部署配置
```

---

## License

[MIT](./LICENSE) © 2026 Maropion
