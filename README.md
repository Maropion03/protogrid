<div align="center">
  <img src="./macos/protogrid-icon.svg" width="96" height="96" alt="PROTOGRID Icon" />
  <h1>PROTOGRID</h1>
  <p><strong>Local HTML Prototype &amp; Interactive PRD Workbench</strong><br/>专为 AI 时代产品经理、设计师与独立开发者打造的本地 HTML 原型与交互式 PRD 托管工作台</p>
  <p>
    <strong>简体中文</strong> &nbsp;|&nbsp; <a href="./README.en.md">English</a>
  </p>
  <p>
    <a href="https://protogrid.vercel.app"><strong>在线交互 Demo (Vercel)</strong></a>
    &nbsp;·&nbsp;
    <a href="https://github.com/Maropion03/protogrid/releases/latest"><strong>下载 macOS App (Apple Silicon)</strong></a>
    &nbsp;·&nbsp;
    <a href="#快速开始"><strong>快速开始</strong></a>
  </p>
</div>

---

> 每天用 AI（Claude / Gemini / Cursor / v0）生成一堆单文件可交互 `.html` 原型和评审文档，结果全部散落在 `Downloads/` 里找不到、预览还要来回切标签页？
>
> **PROTOGRID** 是一个**零依赖、纯本地运行**的本地 HTML 原型与交互式 PRD 工作台：自动扫描本地目录、按需求分组管理、60fps 高清缩略图画廊、支持全局拖拽挂载，以及点击内嵌预览 → 按需零重载全屏沉浸评审。

<p align="center">
  <img src="./assets/banner-gallery.png" alt="PROTOGRID Gallery View" width="100%" />
</p>

<p align="center">
  <img src="./assets/banner-preview.png" alt="PROTOGRID Embedded Preview" width="100%" />
</p>

---

## 核心特性

- **按需求分组 + 60fps 缩略图画廊**
  - 后端调用本机 Headless Chrome 按文件 `mtime` 缓存 `1280×800` PNG 缩略图，告别多 `iframe` 卡顿；
  - 支持按需求创建分组、打 `P0`/`P1` 标签、置顶常用稿、归档旧稿（不删本地原文件）与 `⌘K` 全局毫秒搜索。
- **两段式评审：先内嵌，按需零重载全屏**
  - 点击卡片先在右侧内嵌打开并直接阅读/操作交互式 PRD 与原型（保留左侧目录 1 秒切稿）；
  - 按 `F` 原位进入零重载全屏演示（保留当前交互与编辑状态），`← / →` 切上下稿，支持 `1280px` 笔记本视口模拟，`ESC` 逐层退出。
- **瑞士工业构成主义克制美学**
  - 骨白建筑图纸底 `#F4F4F0` + `1px` 极细结构线 + 国际信号橙 `#FF4D00` 信号灯点缀 + 4 栏深炭黑百叶开屏（双击左上角 Logo 可随时重播）+ Hover 浮层操作条。
- **零依赖 · 纯本地隐私安全**
  - 本地服务 `server.mjs` 纯 Node.js 原生实现，**0 个 npm 第三方依赖**；
  - macOS 原生桌面壳 `PROTOGRID.app` 基于纯 Swift AppKit + `WKWebView` 编译（仅 ~156 KB 原生二进制），所有文件留在本地磁盘，零上传。
- **Vercel 网页版即开即玩**
  - 静态部署时自动切换为 **Interactive Web Demo Mode**，内置 5 套交互式 PRD 与原型示例，且支持直接将本地 `.html` 拖入浏览器挂载预览（基于浏览器本地存储 + Blob URL，零上传）。

---

## 快速开始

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

# 托管任意包含 HTML 原型与 PRD 的本地文件夹
node server.mjs --dir ~/Downloads/my-prototypes --port 38420
```

浏览器打开 `http://127.0.0.1:38420` 即可使用。

### 方式 3：本地从源码编译 macOS App

```bash
npm run build:mac
# 产物输出至 dist/PROTOGRID.app 与 dist/PROTOGRID-macOS-arm64.zip
```

---

## 快捷键

| 快捷键 | 功能 |
| :--- | :--- |
| `⌘K` / `Ctrl+K` | 聚焦全局搜索 |
| `⌘B` / `Ctrl+B` | 折叠 / 展开左侧需求目录 |
| `⌘[` / `⌘]` | 浏览历史后退 / 前进 |
| `F` | 预览态进入 / 退出零重载全屏 |
| `←` / `→` | 切换上一个 / 下一个原型 |
| `ESC` | 退出全屏 → 返回画廊 → 关闭抽屉 |
| 双击左上角 Logo | 重播 4 栏百叶启动动画 |

---

## 目录结构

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
