import Cocoa
import WebKit
import Darwin

final class AppDelegate: NSObject, NSApplicationDelegate, WKUIDelegate, WKNavigationDelegate, WKDownloadDelegate, WKScriptMessageHandler {
    private var window: NSWindow!
    private var webView: WKWebView!
    private var serverProcess: Process?
    private var serverPort: UInt16 = 38420
    private var activeDownloads: [WKDownload: URL] = [:]

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenus()
        setupWindow()
        startLocalServerAndLoad()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopServer()
    }

    private func setupMenus() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于 PROTOGRID", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "隐藏 PROTOGRID", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "退出 PROTOGRID", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        // Edit menu (enables Cmd+C/V/X/A/Z in WKWebView)
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu

        // View menu
        let viewMenuItem = NSMenuItem()
        mainMenu.addItem(viewMenuItem)
        let viewMenu = NSMenu(title: "显示")
        let reloadItem = NSMenuItem(title: "刷新工作台", action: #selector(reloadWebView), keyEquivalent: "r")
        reloadItem.target = self
        viewMenu.addItem(reloadItem)
        let openBrowserItem = NSMenuItem(title: "在系统浏览器打开工作台", action: #selector(openInExternalBrowser), keyEquivalent: "o")
        openBrowserItem.target = self
        viewMenu.addItem(openBrowserItem)
        viewMenu.addItem(NSMenuItem.separator())
        viewMenu.addItem(withTitle: "进入/退出全屏", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        viewMenuItem.submenu = viewMenu

        // Window menu
        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "窗口")
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenuItem.submenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    private func setupWindow() {
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let width = min(1440, max(1120, screenFrame.width * 0.88))
        let height = min(920, max(720, screenFrame.height * 0.88))
        let rect = NSRect(
            x: screenFrame.midX - width / 2,
            y: screenFrame.midY - height / 2,
            width: width,
            height: height
        )

        window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "PROTOGRID"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = false
        window.minSize = NSSize(width: 960, height: 640)
        window.isReleasedWhenClosed = false

        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")
        config.userContentController.add(self, name: "winChrome")

        webView = WKWebView(frame: window.contentView!.bounds, configuration: config)
        webView.autoresizingMask = [.width, .height]
        webView.uiDelegate = self
        webView.navigationDelegate = self
        window.contentView?.addSubview(webView)

        let bootHtml = """
        <!DOCTYPE html><html lang="zh-CN"><head><meta charset="utf-8"><style>
        *{box-sizing:border-box;}
        body{margin:0;height:100vh;overflow:hidden;font-family:ui-monospace,-apple-system,"PingFang SC",sans-serif;background:#111111;color:#F4F4F0;position:relative;}
        .sh{position:fixed;inset:0;display:grid;grid-template-columns:repeat(4,1fr);}
        .b{height:100%;background:#111111;border-right:1px solid rgba(244,244,240,.08);}
        .b:nth-child(2){background:#161615;}
        .b:nth-child(4){background:#F4F4F0;border-right:none;border-left:1px solid rgba(17,17,17,.14);background-image:linear-gradient(to right,rgba(17,17,17,.05) 1px,transparent 1px),linear-gradient(to bottom,rgba(17,17,17,.05) 1px,transparent 1px);background-size:24px 24px;}
        .c{position:fixed;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:18px;}
        .box{background:rgba(17,17,17,.88);border:1px solid rgba(244,244,240,.16);padding:9px 18px;display:inline-flex;align-items:stretch;line-height:1;}
        .pl{font-family:'Arial Black',Impact,sans-serif;font-size:24px;font-weight:900;letter-spacing:-0.04em;color:#F4F4F0;padding-right:5px;display:inline-flex;align-items:center;}
        .pr{font-family:ui-monospace,monospace;font-size:17px;font-weight:700;background:#F4F4F0;color:#111111;padding:3px 8px;display:inline-flex;align-items:center;clip-path:polygon(0 0,calc(100% - 5px) 0,100% 5px,100% 100%,0 100%);}
        .pd{width:6px;height:6px;background:#FF4D00;align-self:flex-end;margin-left:5px;}
        .s{font-size:11px;letter-spacing:.1em;color:rgba(244,244,240,.62);background:rgba(17,17,17,.78);padding:4px 12px;}
        </style></head><body><div class="sh"><div class="b"></div><div class="b"></div><div class="b"></div><div class="b"></div></div><div class="c"><svg width="84" height="84" viewBox="0 0 512 512" fill="none"><rect x="44" y="44" width="424" height="424" rx="94" fill="#181817" stroke="rgba(255,255,255,0.16)" stroke-width="4"/><rect x="108" y="108" width="20" height="20" fill="#FF4D00"/><g fill="#F4F4F0"><rect x="170" y="152" width="26" height="22"/><rect x="148" y="174" width="26" height="22"/><rect x="126" y="196" width="26" height="22"/><rect x="104" y="218" width="26" height="22"/><rect x="126" y="240" width="26" height="22"/><rect x="148" y="262" width="26" height="22"/><rect x="170" y="284" width="26" height="22"/><rect x="316" y="196" width="26" height="22"/><rect x="338" y="218" width="26" height="22"/><rect x="360" y="240" width="26" height="22"/><rect x="382" y="262" width="26" height="22"/><rect x="360" y="284" width="26" height="22"/><rect x="338" y="306" width="26" height="22"/><rect x="316" y="328" width="26" height="22"/></g><g transform="rotate(22 256 256)"><rect x="236" y="92" width="40" height="328" fill="#FF4D00"/></g></svg><div class="box"><span class="pl">PROTO</span><span class="pr">GRID</span><i class="pd"></i></div><div class="s">INITIALIZING LOCAL HOST...</div></div></body></html>
        """
        webView.loadHTMLString(bootHtml, baseURL: nil)

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - WKScriptMessageHandler (Frameless Titlebar Drag & Zoom)
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "winChrome",
              let dict = message.body as? [String: Any],
              let action = dict["action"] as? String else { return }
        DispatchQueue.main.async {
            if action == "drag", let event = NSApp.currentEvent {
                self.window.performDrag(with: event)
            } else if action == "zoom" {
                self.window.performZoom(nil)
            }
        }
    }

    private func findFreePort(preferred: UInt16 = 38420) -> UInt16 {
        func canBind(_ port: UInt16) -> Bool {
            let sock = socket(AF_INET, SOCK_STREAM, 0)
            guard sock >= 0 else { return false }
            defer { Darwin.close(sock) }
            var yes: Int32 = 1
            setsockopt(sock, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = port.bigEndian
            addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
            let res = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    Darwin.bind(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            return res == 0
        }

        if canBind(preferred) { return preferred }
        for p in (preferred + 1)...(preferred + 80) {
            if canBind(p) { return p }
        }
        return preferred
    }

    private func findNodeBinary() -> String? {
        let fm = FileManager.default
        let candidates = [
            "/opt/homebrew/bin/node",
            "/usr/local/bin/node",
            "/usr/bin/node"
        ]
        for c in candidates {
            if fm.isExecutableFile(atPath: c) { return c }
        }
        if let pathEnv = ProcessInfo.processInfo.environment["PATH"] {
            for dir in pathEnv.split(separator: ":") {
                let candidate = String(dir) + "/node"
                if fm.isExecutableFile(atPath: candidate) { return candidate }
            }
        }
        return nil
    }

    private struct ResolvedRuntime {
        let workspaceRoot: String
        let serverScript: String
        let dataDir: String
        let importedDir: String
        let standalone: Bool
    }

    private func resolveRuntime() -> ResolvedRuntime? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let bundleParent = Bundle.main.bundleURL.deletingLastPathComponent().path

        // 1. Project directory mode: server.mjs next to PROTOGRID.app
        let siblingServer = (bundleParent as NSString).appendingPathComponent("server.mjs")
        if fm.fileExists(atPath: siblingServer) {
            return ResolvedRuntime(
                workspaceRoot: bundleParent,
                serverScript: siblingServer,
                dataDir: (bundleParent as NSString).appendingPathComponent("data"),
                importedDir: (bundleParent as NSString).appendingPathComponent("imported"),
                standalone: false
            )
        }

        // 2. Standalone bundled mode: Contents/Resources/hub/server.mjs
        if let resDir = Bundle.main.resourcePath {
            let bundledServer = (resDir as NSString).appendingPathComponent("hub/server.mjs")
            if fm.fileExists(atPath: bundledServer) {
                let isInApplications = bundleParent == "/Applications" || bundleParent.hasSuffix("/Applications")
                let workspaceRoot = isInApplications
                    ? (home as NSString).appendingPathComponent("Documents/PROTOGRID")
                    : bundleParent
                let dataDir = (home as NSString).appendingPathComponent("Library/Application Support/PROTOGRID/data")
                let importedDir = (workspaceRoot as NSString).appendingPathComponent("imported")
                try? fm.createDirectory(atPath: workspaceRoot, withIntermediateDirectories: true)
                try? fm.createDirectory(atPath: dataDir, withIntermediateDirectories: true)
                try? fm.createDirectory(atPath: importedDir, withIntermediateDirectories: true)
                return ResolvedRuntime(
                    workspaceRoot: workspaceRoot,
                    serverScript: bundledServer,
                    dataDir: dataDir,
                    importedDir: importedDir,
                    standalone: true
                )
            }
        }
        return nil
    }

    private func startLocalServerAndLoad() {
        guard let nodeBin = findNodeBinary() else {
            showFatalError("未检测到 Node.js 18+ 运行环境（/opt/homebrew/bin/node 或 /usr/local/bin/node）。请先安装 Node.js 后重试。")
            return
        }
        guard let runtime = resolveRuntime() else {
            showFatalError("未找到内置的 PROTOGRID 服务文件（Contents/Resources/hub/server.mjs）。")
            return
        }

        serverPort = findFreePort(preferred: 38420)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: nodeBin)
        proc.arguments = [runtime.serverScript]
        var env = ProcessInfo.processInfo.environment
        env["PROTOGRID_PORT"] = String(serverPort)
        env["PROTOGRID_WORKSPACE_ROOT"] = runtime.workspaceRoot
        env["PROTOGRID_DATA_DIR"] = runtime.dataDir
        env["PROTOGRID_IMPORTED_DIR"] = runtime.importedDir
        env["PROTOGRID_STANDALONE"] = runtime.standalone ? "1" : "0"
        proc.environment = env

        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe

        do {
            try proc.run()
            serverProcess = proc
        } catch {
            showFatalError("启动本地服务失败：\(error.localizedDescription)")
            return
        }

        pollHealthAndLoad(attempts: 0)
    }

    private func pollHealthAndLoad(attempts: Int) {
        let healthURL = URL(string: "http://127.0.0.1:\(serverPort)/api/health")!
        var req = URLRequest(url: healthURL)
        req.timeoutInterval = 0.8

        URLSession.shared.dataTask(with: req) { [weak self] _, response, _ in
            guard let self = self else { return }
            if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                DispatchQueue.main.async {
                    let appURL = URL(string: "http://127.0.0.1:\(self.serverPort)/")!
                    self.webView.load(URLRequest(url: appURL))
                }
            } else if attempts < 40 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    self.pollHealthAndLoad(attempts: attempts + 1)
                }
            } else {
                DispatchQueue.main.async {
                    self.showFatalError("本地服务在端口 \(self.serverPort) 启动超时，请检查工作区权限后重试。")
                }
            }
        }.resume()
    }

    private func showFatalError(_ msg: String) {
        let alert = NSAlert()
        alert.messageText = "PROTOGRID 启动失败"
        alert.informativeText = msg
        alert.alertStyle = .critical
        alert.runModal()
    }

    private func stopServer() {
        if let proc = serverProcess, proc.isRunning {
            proc.terminate()
        }
        serverProcess = nil
    }

    @objc private func reloadWebView() {
        webView.reload()
    }

    @objc private func openInExternalBrowser() {
        if let url = URL(string: "http://127.0.0.1:\(serverPort)/") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - WKUIDelegate (Native File Picker + Alert/Confirm)
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.beginSheetModal(for: window) { response in
            if response == .OK {
                completionHandler(panel.urls)
            } else {
                completionHandler(nil)
            }
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = NSAlert()
        alert.messageText = "提示"
        alert.informativeText = message
        alert.addButton(withTitle: "确定")
        alert.beginSheetModal(for: window) { _ in completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = NSAlert()
        alert.messageText = "请确认"
        alert.informativeText = message
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        alert.beginSheetModal(for: window) { resp in
            completionHandler(resp == .alertFirstButtonReturn)
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            NSWorkspace.shared.open(url)
        }
        return nil
    }

    // MARK: - WKNavigationDelegate & WKDownloadDelegate
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences, decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download, preferences)
            return
        }
        if let url = navigationAction.request.url,
           let scheme = url.scheme?.lowercased(),
           (scheme == "http" || scheme == "https"),
           url.host != "127.0.0.1" && url.host != "localhost" {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel, preferences)
            return
        }
        decisionHandler(.allow, preferences)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.canShowMIMEType {
            decisionHandler(.allow)
        } else {
            decisionHandler(.download)
        }
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = suggestedFilename.isEmpty ? "export.html" : suggestedFilename
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        panel.beginSheetModal(for: window) { resp in
            if resp == .OK, let dest = panel.url {
                try? FileManager.default.removeItem(at: dest)
                self.activeDownloads[download] = dest
                completionHandler(dest)
            } else {
                completionHandler(nil)
            }
        }
    }

    func downloadDidFinish(_ download: WKDownload) {
        if let dest = activeDownloads.removeValue(forKey: download) {
            NSWorkspace.shared.activateFileViewerSelecting([dest])
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
