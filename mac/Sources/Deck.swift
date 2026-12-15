// ボタン板本体（常に最前面・フォーカスを奪わないパネル）、メニューバーのアイコン、ドロップダウンモード
import AppKit

let bgColor = NSColor(srgbRed: 24 / 255, green: 26 / 255, blue: 31 / 255, alpha: 1)
let headerColor = NSColor(srgbRed: 36 / 255, green: 39 / 255, blue: 46 / 255, alpha: 1)
let borderColor = NSColor(srgbRed: 70 / 255, green: 75 / 255, blue: 88 / 255, alpha: 1)

/// 前面のアプリからフォーカスを奪わないパネル
final class DeckPanel: NSPanel {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        backgroundColor = bgColor
        hasShadow = true
        isMovable = false
        isReleasedWhenClosed = false
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    // 画面外（上端の向こう）からすべり込ませるため、位置の自動補正をしない
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

final class RootView: PassiveView {
    override func draw(_ dirtyRect: NSRect) {
        bgColor.setFill()
        bounds.fill()
        borderColor.setStroke()
        NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5)).stroke()
    }
}

/// 上のバー: ドラッグで移動、ダブルクリックで折りたたみ
final class HeaderView: PassiveView {
    var onDragEnd: (() -> Void)?
    var onDoubleClick: (() -> Void)?
    var canDrag: () -> Bool = { true }
    private var start = NSPoint.zero
    private var origin = NSPoint.zero
    private var dragging = false

    override func draw(_ dirtyRect: NSRect) {
        headerColor.setFill()
        bounds.fill()
    }
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { onDoubleClick?(); return }
        guard canDrag(), let w = window else { return }
        dragging = true
        start = NSEvent.mouseLocation
        origin = w.frame.origin
    }
    override func mouseDragged(with event: NSEvent) {
        guard dragging, let w = window else { return }
        let p = NSEvent.mouseLocation
        w.setFrameOrigin(NSPoint(x: origin.x + p.x - start.x, y: origin.y + p.y - start.y))
    }
    override func mouseUp(with event: NSEvent) {
        if dragging { dragging = false; onDragEnd?() }
    }
}

final class HeaderButton: PassiveView {
    var onClick: (() -> Void)?
    let glyph: String
    private var hover = false
    init(_ glyph: String, tip: String) {
        self.glyph = glyph
        super.init(frame: .zero)
        toolTip = tip
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {
        (hover ? NSColor(srgbRed: 60 / 255, green: 64 / 255, blue: 74 / 255, alpha: 1) : headerColor).setFill()
        bounds.fill()
        let ps = NSMutableParagraphStyle(); ps.alignment = .center
        let s = NSAttributedString(string: glyph, attributes: [
            .font: NSFont.systemFont(ofSize: 11), .paragraphStyle: ps,
            .foregroundColor: NSColor(srgbRed: 170 / 255, green: 176 / 255, blue: 190 / 255, alpha: 1)])
        let h = s.size().height
        s.draw(in: CGRect(x: 0, y: (bounds.height - h) / 2, width: bounds.width, height: h))
    }
    private var tracking: NSTrackingArea?
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        tracking = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(tracking!)
    }
    override func mouseEntered(with event: NSEvent) { hover = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hover = false; needsDisplay = true }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onClick?() }
    }
}

/// 画面の端に数秒だけ出る通知（Windows 版のバルーン通知の代わり）
final class Toast {
    static var panel: NSPanel?
    static var timer: Timer?

    static func show(_ title: String, _ message: String, error: Bool = false, near: NSRect? = nil) {
        panel?.orderOut(nil)
        timer?.invalidate()
        let width: CGFloat = 320
        let tf = NSTextField(wrappingLabelWithString: message)
        tf.font = .systemFont(ofSize: 12)
        tf.textColor = NSColor(white: 0.85, alpha: 1)
        tf.preferredMaxLayoutWidth = width - 24
        let tl = NSTextField(labelWithString: title)
        tl.font = .boldSystemFont(ofSize: 12.5)
        tl.textColor = error ? NSColor(srgbRed: 1, green: 0.55, blue: 0.5, alpha: 1) : .white
        tl.lineBreakMode = .byTruncatingTail
        let mh = tf.sizeThatFits(NSSize(width: width - 24, height: 1000)).height
        let height = 12 + 18 + 4 + mh + 12
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let v = NSView(frame: p.contentRect(forFrameRect: p.frame))
        v.wantsLayer = true
        v.layer?.backgroundColor = NSColor(srgbRed: 36 / 255, green: 39 / 255, blue: 46 / 255, alpha: 0.97).cgColor
        v.layer?.cornerRadius = 10
        v.layer?.borderWidth = 1
        v.layer?.borderColor = borderColor.cgColor
        tl.frame = NSRect(x: 12, y: height - 12 - 18, width: width - 24, height: 18)
        tf.frame = NSRect(x: 12, y: 12, width: width - 24, height: mh)
        v.addSubview(tl); v.addSubview(tf)
        p.contentView = v

        let screen = near.flatMap { r in NSScreen.screens.first { $0.frame.intersects(r) } } ?? NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame
        var origin = NSPoint(x: vf.maxX - width - 16, y: vf.maxY - height - 12)
        if let r = near, r.width > 0 {
            // ボタン板の下（入らなければ上）に出す
            origin = NSPoint(x: min(max(r.midX - width / 2, vf.minX + 8), vf.maxX - width - 8), y: r.minY - height - 8)
            if origin.y < vf.minY { origin.y = min(r.maxY + 8, vf.maxY - height) }
        }
        p.setFrameOrigin(origin)
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.15; p.animator().alphaValue = 1 }
        panel = p
        timer = Timer.scheduledTimer(withTimeInterval: 4.5, repeats: false) { _ in
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.3; p.animator().alphaValue = 0 }, completionHandler: {
                p.orderOut(nil)
                if panel === p { panel = nil }
            })
        }
    }
}

final class DeckController: NSObject, NSMenuDelegate {
    let headerH: CGFloat = 24
    let gap: CGFloat = 6
    let pollMs = 20.0, animMs = 170.0

    let dir = DeckUtil.baseDir
    lazy var configURL = dir.appendingPathComponent("deck.json")
    lazy var posURL = dir.appendingPathComponent("deck.pos")

    var cfg = DeckConfig()
    var settings: SettingsController?
    var collapsed = false

    let panel = DeckPanel()
    let root = RootView()
    let header = HeaderView()
    let body = PassiveView()
    let titleLabel = NSTextField(labelWithString: "  ⠿ VirtualDeck")
    var statusItem: NSStatusItem!
    let menu = NSMenu()
    var menuOpen = false

    // ---- ドロップダウンモード（画面上端の中央から降りてくる） ----
    enum DropState { case off, hidden, showing, shown, hiding }
    var drop = DropState.off
    var pollTimer: Timer?
    var animTimer: Timer?
    var animStart = Date()
    var animFrom: CGFloat = 0, animTo: CGFloat = 0
    var dropScreen = NSRect.zero   // メニューバーより下の部分
    var screenTop: CGFloat = 0     // 画面の本当の上端（メニューバーの上）
    var dwellMs = 0.0, outsideMs = 0.0
    var inDropMode: Bool { drop != .off }

    override init() {
        super.init()
        panel.contentView = root
        root.addSubview(header)
        root.addSubview(body)
        buildHeader()
        buildMenus()
        ensureConfig()
        loadConfig()
        restorePosition()
        watchConfig()
        applyDropMode()
        if !inDropMode { panel.orderFrontRegardless() }
    }

    // ---- 見た目 ----
    func buildHeader() {
        titleLabel.font = .systemFont(ofSize: 11.5)
        titleLabel.textColor = NSColor(srgbRed: 150 / 255, green: 156 / 255, blue: 170 / 255, alpha: 1)
        header.addSubview(titleLabel)
        let items: [(String, String, () -> Void)] = [
            ("✕", "閉じる", { NSApp.terminate(nil) }),
            ("—", "折りたたみ", { [weak self] in self?.toggleCollapse() }),
            ("⚙", "設定", { [weak self] in self?.openSettings() }),
        ]
        for (g, t, f) in items {
            let b = HeaderButton(g, tip: t)
            b.onClick = f
            header.addSubview(b)
        }
        header.onDoubleClick = { [weak self] in self?.toggleCollapse() }
        header.canDrag = { [weak self] in !(self?.inDropMode ?? true) }
        header.onDragEnd = { [weak self] in
            guard let self = self else { return }
            self.panel.setFrameOrigin(self.clampToScreen(self.panel.frame).origin)
            self.savePosition()
        }
    }

    func layoutChrome(width: CGFloat) {
        header.frame = NSRect(x: 1, y: 1, width: width - 2, height: headerH)
        var x = header.frame.width
        for v in header.subviews.compactMap({ $0 as? HeaderButton }) {
            x -= 26
            v.frame = NSRect(x: x, y: 0, width: 26, height: headerH)
        }
        titleLabel.frame = NSRect(x: 0, y: (headerH - 16) / 2, width: max(0, x), height: 16)
    }

    func buildMenus() {
        menu.delegate = self
        menu.autoenablesItems = false
        func add(_ title: String, _ action: Selector) -> NSMenuItem {
            let it = NSMenuItem(title: title, action: action, keyEquivalent: "")
            it.target = self
            menu.addItem(it)
            return it
        }
        _ = add("表示 / 非表示", #selector(menuToggleVisible))
        _ = add("設定…", #selector(menuSettings))
        _ = add("deck.json を直接編集", #selector(menuEditJson))
        _ = add("設定を再読み込み", #selector(menuReload))
        _ = add("折りたたみ / 展開", #selector(menuCollapse))
        _ = add("設定フォルダを開く", #selector(menuOpenFolder))
        menu.addItem(.separator())
        _ = add("ログイン時に自動で起動", #selector(menuAutostart)).tag = 1
        _ = add("画面の上から出す（ドロップダウン）", #selector(menuDropdown)).tag = 2
        _ = add("アクセシビリティの設定を開く…", #selector(menuAccessibility))
        menu.addItem(.separator())
        _ = add("VirtualDeck を終了", #selector(menuQuit))
        root.menu = menu

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = statusItem.button {
            let img = NSImage(named: "AppIcon") ?? NSApp.applicationIconImage
            let small = img?.copy() as? NSImage
            small?.size = NSSize(width: 18, height: 18)
            b.image = small
            b.toolTip = "VirtualDeck"
        }
        statusItem.menu = menu
    }

    func menuWillOpen(_ m: NSMenu) {
        menuOpen = true
        m.item(withTag: 1)?.state = Startup.isEnabled ? .on : .off
        m.item(withTag: 2)?.state = cfg.dropdown ? .on : .off
    }
    func menuDidClose(_ m: NSMenu) { menuOpen = false }

    @objc func menuToggleVisible() {
        if !inDropMode {
            if panel.isVisible { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
            return
        }
        if drop == .hidden {
            let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.screens[0]
            slideIn(screen, grace: 2500)
        } else if drop == .shown { slideOut() }
    }
    @objc func menuSettings() { openSettings() }
    @objc func menuEditJson() { editConfig() }
    @objc func menuReload() { loadConfig() }
    @objc func menuCollapse() { toggleCollapse() }
    @objc func menuOpenFolder() { NSWorkspace.shared.open(dir) }
    @objc func menuAutostart() {
        do { try Startup.set(!Startup.isEnabled) }
        catch { alert("自動起動の設定を変更できませんでした", error.localizedDescription) }
    }
    @objc func menuDropdown() {
        cfg.dropdown.toggle()
        do { try ConfigIO.save(configURL, cfg) } catch { alert("保存できませんでした", error.localizedDescription) }
        applyDropMode()
    }
    @objc func menuAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc func menuQuit() { NSApp.terminate(nil) }

    func alert(_ title: String, _ message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = message
        a.runModal()
    }

    // ---- 設定の読み込み ----
    func ensureConfig() {
        if FileManager.default.fileExists(atPath: configURL.path) { return }
        do { try ConfigIO.save(configURL, ConfigIO.defaultConfig()) }
        catch { alert("deck.json を作れませんでした", error.localizedDescription) }
    }

    var lastStamp: (Date, Int)?
    var watchTimer: Timer?

    func stamp() -> (Date, Int)? {
        guard let a = try? FileManager.default.attributesOfItem(atPath: configURL.path),
              let d = a[.modificationDate] as? Date, let s = a[.size] as? Int else { return nil }
        return (d, s)
    }

    /// deck.json が保存されたら自動で読み直す（エディタの「別名で保存して置き換え」にも対応できるよう、時刻を見張る）
    func watchConfig() {
        lastStamp = stamp()
        watchTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self = self, let s = self.stamp() else { return }
            if let l = self.lastStamp, l.0 == s.0, l.1 == s.1 { return }
            self.lastStamp = s
            self.loadConfig()
        }
    }

    func loadConfig() {
        do {
            cfg = try ConfigIO.load(configURL)
            lastStamp = stamp()
        } catch {
            Toast.show("deck.json の書式エラー", error.localizedDescription + "\n（前の状態のまま表示しています）",
                       error: true, near: panel.isVisible ? panel.frame : nil)
            return
        }
        buildButtons(cfg.items.filter { !$0.disabled })
        if pollTimer != nil { applyDropMode() }
    }

    func buildButtons(_ items: [DeckItem]) {
        body.subviews.forEach { $0.removeFromSuperview() }
        let size = CGFloat(cfg.size)
        let cols = max(1, min(cfg.columns, max(1, items.count)))
        let rows = max(1, (items.count + cols - 1) / cols)
        for (i, it) in items.enumerated() {
            let b = TileView(frame: NSRect(x: gap + CGFloat(i % cols) * (size + gap), y: gap + CGFloat(i / cols) * (size + gap),
                                           width: size, height: size))
            b.label = it.label
            b.base = it.back
            b.fore = it.fore
            b.textPos = it.textPos
            b.setTile(DeckUtil.loadIcon(it), it.iconStyle)
            b.toolTip = it.type + ": " + it.target + (it.args.isEmpty ? "" : " " + it.args)
            b.menu = menu
            b.onClick = { [weak self, weak b] in
                guard let self = self, let b = b else { return }
                self.execute(it, b)
            }
            body.addSubview(b)
        }
        let w = gap + CGFloat(cols) * (size + gap)
        let h = gap + CGFloat(rows) * (size + gap)
        body.frame = NSRect(x: 1, y: 1 + headerH, width: w, height: h)
        if !inDropMode { panel.alphaValue = CGFloat(cfg.opacity) }
        applySize()
    }

    func panelSize(collapsed c: Bool) -> NSSize {
        NSSize(width: body.frame.width + 2, height: headerH + 2 + (c ? 0 : body.frame.height))
    }

    func applySize() {
        if inDropMode {
            body.isHidden = false
            let s = panelSize(collapsed: false)
            let old = panel.frame
            panel.setFrame(NSRect(x: old.minX, y: old.maxY - s.height, width: s.width, height: s.height), display: true)
            layoutChrome(width: s.width)
            return
        }
        body.isHidden = collapsed
        let old = panel.frame
        let vf = screenFor(old).visibleFrame
        // 画面の下半分にあるときは下端を固定して上に向かって伸び縮みする
        let anchorBottom = old.midY < vf.midY
        let s = panelSize(collapsed: collapsed)
        let r = NSRect(x: old.minX, y: anchorBottom ? old.minY : old.maxY - s.height, width: s.width, height: s.height)
        panel.setFrame(clampToScreen(r), display: true)
        layoutChrome(width: s.width)
    }

    func screenFor(_ r: NSRect) -> NSScreen {
        var best = NSScreen.main ?? NSScreen.screens[0], bestArea: CGFloat = -1
        for s in NSScreen.screens {
            let x = s.frame.intersection(r)
            let a = x.isNull ? 0 : x.width * x.height
            if a > bestArea { bestArea = a; best = s }
        }
        return best
    }

    /// ウィンドウ全体が画面（メニューバーと Dock を除く）に収まる位置に寄せる
    func clampToScreen(_ r: NSRect) -> NSRect {
        let vf = screenFor(r).visibleFrame
        var o = r.origin
        o.x = max(vf.minX, min(o.x, vf.maxX - r.width))
        o.y = max(vf.minY, min(o.y, vf.maxY - r.height))
        return NSRect(origin: o, size: r.size)
    }

    func toggleCollapse() {
        if inDropMode { return }
        collapsed.toggle()
        applySize()
        savePosition()
    }

    // ---- 実行 ----
    func execute(_ it: DeckItem, _ b: TileView) {
        do {
            switch it.type {
            case "run": try Actions.run(it.target, it.args)
            case "url": try Actions.openURL(it.target)
            case "folder": try Actions.openFolder(it.target)
            case "cmd": try Actions.shell(it.target, it.args)
            case "keys": try KeySender.sendCombos(it.target)
            case "text": try KeySender.sendText(it.target)
            case "gather":
                guard AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) else {
                    throw DeckError("ウィンドウを動かすには「システム設定 › プライバシーとセキュリティ › アクセシビリティ」で VirtualDeck を許可してください")
                }
                let areas = WindowGather.workAreas()
                let me = ProcessInfo.processInfo.processIdentifier
                let apps = NSWorkspace.shared.runningApplications
                    .filter { $0.activationPolicy == .regular && $0.processIdentifier != me && !$0.isTerminated }
                    .map { $0.processIdentifier }
                let target = it.target
                let near = panel.frame
                DispatchQueue.global(qos: .userInitiated).async {
                    let result = Result { try WindowGather.run(target: target, areas: areas, apps: apps) }
                    DispatchQueue.main.async {
                        switch result {
                        case .success(let (moved, failed)):
                            if failed > 0 {
                                Toast.show("VirtualDeck", "\(moved) 個移動しました。\(failed) 個は移動できませんでした（大きさを変えられないウィンドウなど）", near: near)
                            }
                        case .failure(let e):
                            self.showError(it, b, e)
                        }
                    }
                }
            default:
                throw DeckError("不明な種類: \(it.type)（run / url / folder / cmd / keys / text / gather）")
            }
        } catch {
            showError(it, b, error)
        }
    }

    func showError(_ it: DeckItem, _ b: TileView, _ error: Error) {
        let old = b.base
        b.base = NSColor(srgbRed: 170 / 255, green: 50 / 255, blue: 50 / 255, alpha: 1)
        Toast.show("VirtualDeck: " + it.label.replacingOccurrences(of: "\n", with: " "), error.localizedDescription,
                   error: true, near: panel.isVisible ? panel.frame : nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { b.base = old }
    }

    func editConfig() {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        p.arguments = ["-t", configURL.path]   // 既定のテキストエディタで開く
        try? p.run()
    }

    func openSettings() {
        if let s = settings, s.window.isVisible {
            NSApp.activate(ignoringOtherApps: true)
            s.window.makeKeyAndOrderFront(nil)
            return
        }
        let current: DeckConfig
        do { current = try ConfigIO.load(configURL) }
        catch {
            NSApp.activate(ignoringOtherApps: true)
            let a = NSAlert()
            a.messageText = "deck.json を読み込めません"
            a.informativeText = error.localizedDescription + "\n\nテキストエディタで開いて直しますか？"
            a.addButton(withTitle: "開く")
            a.addButton(withTitle: "キャンセル")
            if a.runModal() == .alertFirstButtonReturn { editConfig() }
            return
        }
        let s = SettingsController(configURL: configURL, current: current) { [weak self] in self?.loadConfig() }
        s.onClose = { [weak self] in self?.settings = nil }
        settings = s
        NSApp.activate(ignoringOtherApps: true)
        s.window.center()
        s.window.makeKeyAndOrderFront(nil)
    }

    // ---- 位置の保存（x, 上端の y, 折りたたみ） ----
    func savePosition() {
        if inDropMode { return } // 通常モードの位置を残しておく
        let f = panel.frame
        try? "\(Int(f.minX)),\(Int(f.maxY)),\(collapsed ? 1 : 0)".write(to: posURL, atomically: true, encoding: .utf8)
    }

    func restorePosition() {
        let vf = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        var top = NSPoint(x: vf.maxX - panel.frame.width - 20, y: vf.maxY - 60)
        if let s = try? String(contentsOf: posURL, encoding: .utf8) {
            let v = s.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ",")
            if v.count >= 2, let x = Double(v[0]), let y = Double(v[1]) {
                let p = NSPoint(x: x, y: y)
                if NSScreen.screens.contains(where: { $0.visibleFrame.contains(NSPoint(x: p.x + 20, y: p.y - 10)) }) { top = p }
            }
            if v.count > 2, v[2] == "1" { collapsed = true }
        }
        body.isHidden = collapsed
        let s = panelSize(collapsed: collapsed)
        panel.setFrame(clampToScreen(NSRect(x: top.x, y: top.y - s.height, width: s.width, height: s.height)), display: true)
        layoutChrome(width: s.width)
    }

    // ---- ドロップダウンモード ----
    func applyDropMode() {
        if cfg.dropdown && drop == .off {
            savePosition()
            collapsed = false
            drop = .hidden
            applySize()
            panel.orderOut(nil)
            pollTimer = Timer.scheduledTimer(withTimeInterval: pollMs / 1000, repeats: true) { [weak self] _ in self?.dropPoll() }
        } else if !cfg.dropdown && drop != .off {
            pollTimer?.invalidate(); pollTimer = nil
            animTimer?.invalidate(); animTimer = nil
            drop = .off
            panel.level = .floating
            panel.alphaValue = CGFloat(cfg.opacity)
            restorePosition()
            panel.orderFrontRegardless()
        } else if drop == .shown {
            panel.setFrameOrigin(NSPoint(x: dropX(), y: dropScreen.maxY - panel.frame.height)) // ボタン数や出る位置が変わったら置き直す
        }
    }

    func dropX() -> CGFloat {
        switch cfg.dropPosition {
        case "left": return dropScreen.minX
        case "right": return dropScreen.maxX - panel.frame.width
        default: return dropScreen.midX - panel.frame.width / 2
        }
    }

    /// 上端のうち反応する範囲（左右どちらか寄せのときはその端から、中央なら真ん中）
    func inHotZone(_ c: NSPoint, _ s: NSRect) -> Bool {
        // 留まる: 上端ぴったり / ゆする: 左右に動かすと少し下にずれやすいので上端から16pxまで
        let band: CGFloat = cfg.dropTrigger == "shake" ? 16 : 3
        if c.y < s.maxY - band { return false }
        let span = max(panel.frame.width, 320)
        switch cfg.dropPosition {
        case "left": return c.x < s.minX + span
        case "right": return c.x >= s.maxX - span
        default: return abs(c.x - s.midX) <= span / 2
        }
    }

    // ゆすり検知: 上端で左右に向きを変えた時刻の記録
    var shakeTurns: [TimeInterval] = []
    var shakeLastX: CGFloat? = nil
    var shakeDir: CGFloat = 0

    func resetTrigger() {
        dwellMs = 0
        shakeTurns.removeAll()
        shakeLastX = nil
        shakeDir = 0
    }

    /// 上端で左右に3回以上、短い間に向きを変えたら「ゆすった」とみなす
    func detectShake(_ x: CGFloat) -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        guard let last = shakeLastX else { shakeLastX = x; return false }
        let dx = x - last
        if abs(dx) < 6 { return false } // 細かい手ぶれは無視
        let dir: CGFloat = dx > 0 ? 1 : -1
        if shakeDir != 0 && dir != shakeDir { shakeTurns.append(now) }
        shakeDir = dir
        shakeLastX = x
        shakeTurns.removeAll { now - $0 > 0.7 }
        return shakeTurns.count >= 3
    }

    func dropPoll() {
        let c = NSEvent.mouseLocation
        if drop == .hidden {
            // 画面のいちばん上の行（y = maxY ちょうど）も、その画面に含める
            guard let screen = NSScreen.screens.first(where: {
                let s = $0.frame
                return c.x >= s.minX && c.x < s.maxX && c.y >= s.minY && c.y <= s.maxY
            }) else { resetTrigger(); return }
            if !inHotZone(c, screen.frame) { resetTrigger(); return }
            if cfg.dropTrigger == "shake" {
                if detectShake(c.x) { resetTrigger(); slideIn(screen, grace: 0) }
                return
            }
            dwellMs += pollMs
            // 少し留まったら出す（通りすがりで出ないように）
            if dwellMs >= Double(cfg.dropDelay) { resetTrigger(); slideIn(screen, grace: 0) }
        } else if drop == .shown {
            let f = panel.frame
            let r = f.insetBy(dx: -28, dy: -28)
            // パネルと画面上端のあいだ（メニューバーやノッチのあたり）も「中」とみなす
            let above = NSRect(x: f.minX - 28, y: f.maxY, width: f.width + 56, height: max(0, screenTop + 4 - f.maxY))
            if menuOpen || r.contains(c) || above.contains(c) { if outsideMs > 0 { outsideMs = 0 }; return }
            outsideMs += pollMs
            if outsideMs >= Double(cfg.hideDelay) { slideOut() }
        }
    }

    /// grace: 出した直後にカーソルが外にあっても引っ込めない時間（メニューから出したとき用）
    func slideIn(_ screen: NSScreen, grace: Double) {
        dwellMs = 0
        outsideMs = -grace
        // メニューバーのすぐ下に降ろす（ノッチがあっても隠れないように）
        let vf = screen.visibleFrame
        dropScreen = NSRect(x: screen.frame.minX, y: vf.minY, width: screen.frame.width, height: vf.maxY - vf.minY)
        screenTop = screen.frame.maxY
        let h = panel.frame.height
        animFrom = dropScreen.maxY       // 下端の y: パネル全体が上に隠れた状態
        animTo = dropScreen.maxY - h
        panel.setFrameOrigin(NSPoint(x: dropX(), y: animFrom))
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        drop = .showing
        startAnim()
    }

    func slideOut() {
        animFrom = panel.frame.minY
        animTo = dropScreen.maxY
        drop = .hiding
        startAnim()
    }

    func startAnim() {
        animStart = Date()
        animTimer?.invalidate()
        animTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 120, repeats: true) { [weak self] _ in self?.dropAnimate() }
    }

    func dropAnimate() {
        let t = min(1.0, Date().timeIntervalSince(animStart) * 1000 / animMs)
        let ease = 1 - pow(1 - t, 3) // ease-out
        let showing = drop == .showing
        panel.setFrameOrigin(NSPoint(x: panel.frame.minX, y: (animFrom + (animTo - animFrom) * CGFloat(ease)).rounded()))
        panel.alphaValue = CGFloat(cfg.opacity * (showing ? ease : 1 - ease))
        if t < 1.0 { return }
        animTimer?.invalidate(); animTimer = nil
        if showing { drop = .shown } else { drop = .hidden; panel.orderOut(nil) }
    }

    func shutdown() {
        savePosition()
    }
}
