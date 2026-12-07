<div align="center">
  <img src="./macos/protogrid-icon.svg" width="96" height="96" alt="PROTOGRID Icon" />
  <h1>PROTOGRID</h1>
  <p><strong>Local HTML Prototype &amp; Interactive PRD Workbench</strong><br/>A calm, local-first workspace for organizing and presenting AI-generated HTML prototypes and interactive HTML PRDs.</p>
  <p>
    <strong>English</strong> &nbsp;|&nbsp; <a href="./README.zh-CN.md">简体中文</a>
  </p>
  <p>
    <a href="https://protogrid.vercel.app"><strong>Live Web Demo (Vercel)</strong></a>
    &nbsp;·&nbsp;
    <a href="https://github.com/Maropion03/protogrid/releases/latest"><strong>Download macOS App (Apple Silicon)</strong></a>
    &nbsp;·&nbsp;
    <a href="#quick-start"><strong>Quick Start</strong></a>
  </p>
</div>

---

> Generating interactive single-file `.html` prototypes and PRDs every day with Claude, Gemini, Cursor, or v0 — only to lose them in a chaotic `Downloads/` folder of `final_v3_fixed.html` files?
>
> **PROTOGRID** is a **zero-dependency, local-first** workbench that turns scattered HTML prototypes and interactive HTML PRDs into a visual thumbnail gallery organized by feature/requirement, complete with drag-and-drop mounting, embedded review, and zero-reload fullscreen presentation.

<p align="center">
  <img src="./assets/banner-gallery.png" alt="PROTOGRID Gallery View" width="100%" />
</p>

<p align="center">
  <img src="./assets/banner-preview.png" alt="PROTOGRID Embedded Preview" width="100%" />
</p>

---

## Features

- **Visual Gallery Organized by Requirement**
  - Automatically scans your local workspace for `.html` files and caches crisp `1280×800` PNG thumbnails locally (via Headless Chrome, keyed by file `mtime`) for smooth 60/120fps scrolling — no sluggish multi-iframe grids.
  - Group prototypes and HTML PRDs by requirement/feature with `P0`/`P1` priority badges, pin active drafts, archive old iterations without deleting source files, and search instantly with `⌘K`.
- **Two-Stage Review: Embedded First, Fullscreen On Demand**
  - Click any card to read or interact with the HTML PRD / prototype right next to the sidebar directory for 1-second switching between specs.
  - Press `F` to promote the active document or prototype to **zero-reload fullscreen** (preserving all in-page state and inline edits), switch specs with `← / →`, toggle `1280px` laptop viewport simulation, and step back with `ESC`.
- **Global Drag-and-Drop Mounting**
  - Drop any local `.html` file anywhere onto the window to mount it into a group immediately — zero manual folder wrangling.
- **Swiss Industrial Constructivism Aesthetic**
  - Bone-white architectural grid canvas (`#F4F4F0`), `1px` hairlines, restrained Signal Orange (`#FF4D00`) status accents, a 4-blade dark shutter cold-boot animation (double-click the top-left logo to replay), and hover-only floating action docks that stay out of your way.
- **Zero Dependencies · Local-First Privacy**
  - Backend (`server.mjs`) runs purely on Node.js built-ins — **0 npm dependencies**.
  - Native macOS shell (`PROTOGRID.app`) is compiled from pure Swift AppKit + `WKWebView` (~156 KB binary, zero Electron bloat). All files stay on your disk with zero cloud uploads.
- **Zero-Install Interactive Web Demo**
  - When deployed statically (e.g., on Vercel), PROTOGRID automatically switches to **Web Demo Mode** with 5 built-in interactive showcase HTML PRDs & prototypes and browser-side drag-and-drop mounting (powered by `localStorage` + Blob URLs, completely private in your browser).

---

## Quick Start

### Option 1: macOS Desktop App (Recommended)

Download `PROTOGRID-macOS-arm64.zip` from [Releases](https://github.com/Maropion03/protogrid/releases/latest) (requires Node.js 18+ installed locally):

1. Unzip and drag `PROTOGRID.app` into `/Applications` (defaults to hosting `~/Documents/PROTOGRID` and accepts global drag-and-drop `.html` files) — **or** drop `PROTOGRID.app` directly inside any project folder containing `.html` files to auto-scan that workspace.
2. On first launch, if macOS Gatekeeper flags the ad-hoc signature, right-click `PROTOGRID.app` → **Open**, or run:
   ```bash
   xattr -cr /Applications/PROTOGRID.app
   ```

### Option 2: Zero-Dependency CLI (macOS / Linux / Windows)

```bash
git clone https://github.com/Maropion03/protogrid.git
cd protogrid

# Host any local folder containing HTML prototypes & PRDs
node server.mjs --dir ~/Downloads/my-prototypes --port 38420
```

Then open `http://127.0.0.1:38420` in your browser.

### Option 3: Build the macOS App from Source

```bash
npm run build:mac
# Outputs dist/PROTOGRID.app and dist/PROTOGRID-macOS-arm64.zip
```

---

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘K` / `Ctrl+K` | Focus global search |
| `⌘B` / `Ctrl+B` | Toggle sidebar |
| `⌘[` / `⌘]` | Navigate history back / forward |
| `F` | Toggle zero-reload fullscreen preview |
| `←` / `→` | Previous / next prototype |
| `ESC` | Exit fullscreen → return to gallery → close drawer |
| Double-click top-left logo | Replay 4-blade shutter boot animation |

---

## Project Structure

```text
protogrid/
├── server.mjs           # Zero-dependency Node.js server & Headless Chrome thumbnail cache
├── public/
│   ├── index.html       # Full workbench UI (auto-switches between Local API & Web Demo)
│   └── demos/           # 5 interactive showcase prototypes & pre-rendered thumbnails
├── macos/
│   ├── main.swift       # Native Swift AppKit + WKWebView frameless desktop shell
│   ├── build_app.sh     # One-command standalone .app + .zip build script
│   └── protogrid-icon.svg
└── vercel.json          # Static deployment config for Vercel Web Demo
```

---

## License

[MIT](./LICENSE) © 2026 Maropion
