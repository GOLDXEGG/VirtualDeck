// 設定画面
import AppKit
import UniformTypeIdentifiers

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// 色見本のボタン
final class SwatchView: NSView {
    var onClick: (() -> Void)?
    let color: NSColor
    init(_ c: NSColor, frame: NSRect) {
        color = c
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = c.cgColor
        layer?.cornerRadius = 4
        layer?.borderWidth = 1
        layer?.borderColor = NSColor(white: 1, alpha: 0.18).cgColor
    }
    required init?(coder: NSCoder) { fatalError() }
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onClick?() }
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
}

/// 数値の入力欄＋増減ボタン
final class NumBox {
    let field = NSTextField()
    let stepper = NSStepper()
    let min: Int, max: Int
    init(_ min: Int, _ max: Int, _ value: Int, step: Int, x: CGFloat, y: CGFloat, in v: NSView) {
        self.min = min; self.max = max
        let f = NumberFormatter()
        f.minimum = NSNumber(value: min); f.maximum = NSNumber(value: max); f.allowsFloats = false
        field.formatter = f
        field.alignment = .right
        field.frame = NSRect(x: x, y: y, width: 50, height: 22)
        stepper.minValue = Double(min); stepper.maxValue = Double(max); stepper.increment = Double(step)
        stepper.valueWraps = false
        stepper.frame = NSRect(x: x + 52, y: y - 1, width: 19, height: 24)
        stepper.target = self
        stepper.action = #selector(stepped)
        v.addSubview(field); v.addSubview(stepper)
        value_ = value
    }
    @objc func stepped() { field.integerValue = stepper.integerValue }
    var isEnabled: Bool {
        get { field.isEnabled }
        set { field.isEnabled = newValue; stepper.isEnabled = newValue }
    }
    var value_: Int {
        get { Swift.max(min, Swift.min(max, field.integerValue == 0 && field.stringValue.isEmpty ? min : field.integerValue)) }
        set { let v = Swift.max(min, Swift.min(max, newValue)); field.integerValue = v; stepper.integerValue = v }
    }
}

final class ItemCell: NSTableCellView {
    let check = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    let chip = NSView()
    let title = NSTextField(labelWithString: "")
    override init(frame: NSRect) {
        super.init(frame: frame)
        chip.wantsLayer = true
        chip.layer?.cornerRadius = 2
        title.lineBreakMode = .byTruncatingTail
        addSubview(check); addSubview(chip); addSubview(title)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        let h = bounds.height
        check.frame = NSRect(x: 2, y: (h - 18) / 2, width: 20, height: 18)
        chip.frame = NSRect(x: 26, y: (h - 10) / 2, width: 10, height: 10)
        title.frame = NSRect(x: 42, y: (h - 17) / 2, width: bounds.width - 44, height: 17)
    }
}

/// スペースキーで表示 / 非表示を切り替えられる一覧
final class ItemTable: NSTableView {
    var onSpace: (() -> Void)?
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 49 { onSpace?(); return }
        super.keyDown(with: event)
    }
}

final class SettingsController: NSObject, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate {
    static let typeNames = [
        "run — アプリ・ファイルを開く",
        "url — Webページを開く",
        "folder — フォルダを開く",
        "cmd — コマンドを裏で実行",
        "keys — キー操作を送る",
        "text — 文字を入力する",
        "gather — ウィンドウを1つのモニターに集める",
    ]
    static let typeHints = [
        "対象: アプリ名（Safari など）か、アプリ・ファイルのパス。\n引数: アプリに渡すオプション（任意）。",
        "対象: 開きたいURL（https://〜）。既定のブラウザで開きます。",
        "対象: フォルダのパス。~/Downloads のように ~ や $HOME も使えます。",
        "対象: ターミナル（zsh）で実行するコマンド。ウィンドウは出ません。\n例: open -a Music / say おはよう / pmset displaysleepnow",
        "対象: 送るキー。「キー記録」を押してから実際のキーを押すと自動入力されます。\n例: cmd+c / cmd+shift+4 / cmd+c cmd+v（空白で連続）\n特殊: mute volup voldown play next prev / eisu kana",
        "対象: 入力したい文字（日本語OK）。改行のところでは Enter が送られます。\n入力欄では普通に Enter で改行できます。",
        "開いているウィンドウを全部1つのモニターに移します（フルスクリーンのものは除く）。\n対象: 空欄ならメインディスプレイ。数字を書くとその番号のディスプレイ（1 = メイン）へ集めます。",
    ]
    static let iconStyles = ["", "full", "image"]
    static let textPositions = ["", "center", "top", "none"]
    static let presets = ["#3a5a8c", "#2f6b7a", "#2f6b4f", "#6b4f8c", "#8c3a6b", "#a33a3a", "#8c6a2f", "#5a5a5a"]
    static let textPresets = ["#ffffff", "#111111", "#ffd23c", "#ff5a5a", "#5ad2ff"]

    let window: NSWindow
    let configURL: URL
    let onSaved: () -> Void
    var onClose: (() -> Void)?
    var cfg: DeckConfig
    var loading = false
    var recording = false
    var recordFresh = false
    var keyMonitor: Any?
    var shownItem: DeckItem?

    let content = FlippedView()
    let table = ItemTable()
    let txtLabel = NSTextField()
    let txtTarget = NSTextField()
    let txtArgs = NSTextField()
    let txtIcon = NSTextField()
    let cmbType = NSPopUpButton()
    let cmbIconStyle = NSPopUpButton()
    let cmbTextPos = NSPopUpButton()
    let preview = TileView(frame: NSRect(x: 574, y: 32, width: 82, height: 82))
    let wellColor = NSColorWell()
    let wellText = NSColorWell()
    var btnBrowse: NSButton!, btnRecord: NSButton!
    let lblHint = NSTextField(wrappingLabelWithString: "")
    var numCols: NumBox!, numSize: NumBox!, numOpacity: NumBox!
    var numDropDelay: NumBox!, numHideDelay: NumBox!
    let cmbDropPos = NSPopUpButton()
    let cmbDropTrigger = NSPopUpButton()
    static let dropPositions = ["center", "left", "right"]
    static let dropTriggers = ["dwell", "shake"]
    let chkDrop = NSButton(checkboxWithTitle: "画面の上から出す（ドロップダウン）", target: nil, action: nil)
    var editors: [NSView] = []
    var baseTops: [(NSView, CGFloat)] = []

    init(configURL: URL, current: DeckConfig, onSaved: @escaping () -> Void) {
        self.configURL = configURL
        self.onSaved = onSaved
        cfg = current.clone()
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 668, height: 628),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        super.init()
        window.title = "VirtualDeck 設定"
        window.appearance = NSAppearance(named: .darkAqua)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = content
        build()
        table.reloadData()
        if !cfg.items.isEmpty { table.selectRowIndexes([0], byExtendingSelection: false) }
        showSelected()
    }

    // ---- 部品作成 ----
    @discardableResult
    func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat) -> NSTextField {
        let l = NSTextField(labelWithString: text)
        l.textColor = .secondaryLabelColor
        l.frame = NSRect(x: x, y: y, width: w, height: 18)
        content.addSubview(l)
        return l
    }

    func field(_ f: NSTextField, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        f.frame = NSRect(x: x, y: y, width: w, height: h)
        f.delegate = self
        f.cell?.wraps = h > 30
        f.cell?.isScrollable = h <= 30
        f.usesSingleLineMode = h <= 30
        content.addSubview(f)
        editors.append(f)
    }

    @discardableResult
    func button(_ title: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.bezelStyle = .rounded
        b.frame = NSRect(x: x - 4, y: y - 2, width: w + 8, height: 30)
        content.addSubview(b)
        return b
    }

    func popup(_ p: NSPopUpButton, _ titles: [String], _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ action: Selector) {
        p.addItems(withTitles: titles)
        p.frame = NSRect(x: x - 2, y: y - 2, width: w + 4, height: 26)
        p.target = self
        p.action = action
        content.addSubview(p)
        editors.append(p)
    }

    func build() {
        // ---- 左: ボタン一覧 ----
        label("ボタン一覧（チェックを外すと非表示）", 12, 10, 236)
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("item"))
        col.width = 220
        table.addTableColumn(col)
        table.headerView = nil
        table.rowHeight = 24
        table.dataSource = self
        table.delegate = self
        table.allowsEmptySelection = true
        table.onSpace = { [weak self] in
            guard let self = self, self.table.selectedRow >= 0 else { return }
            self.toggleEnabled(self.table.selectedRow)
        }
        let scroll = NSScrollView(frame: NSRect(x: 12, y: 32, width: 236, height: 494))
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        content.addSubview(scroll)

        button("＋追加", 12, 534, 58, #selector(addItem))
        button("複製", 74, 534, 50, #selector(duplicateItem))
        button("削除", 128, 534, 50, #selector(deleteItem))
        button("▲", 186, 534, 28, #selector(moveUp))
        button("▼", 220, 534, 28, #selector(moveDown))

        // ---- 右: 選択中ボタンの編集 ----
        let lx: CGFloat = 268, fx: CGFloat = 334
        label("表示名", lx, 34, 64)
        field(txtLabel, fx, 32, 218, 50)
        txtLabel.placeholderString = "Enter で改行"

        preview.onClick = { [weak self] in
            guard let self = self else { return }
            let a = NSAlert()
            a.messageText = "プレビューです。実際の動作はボタン板で試してください。"
            a.beginSheetModal(for: self.window)
        }
        content.addSubview(preview)
        editors.append(preview)

        label("種類", lx, 92, 64)
        popup(cmbType, Self.typeNames, fx, 89, 218, #selector(typeChanged))

        label("対象", lx, 126, 64)
        field(txtTarget, fx, 123, 218, 24)
        btnBrowse = button("参照…", 558, 123, 98, #selector(browse))
        btnRecord = button("● キー記録", 558, 123, 98, #selector(toggleRecord))
        editors += [btnBrowse, btnRecord]

        label("引数", lx, 160, 64)
        field(txtArgs, fx, 157, 322, 24)

        label("色", lx, 194, 64)
        wellColor.frame = NSRect(x: fx, y: 191, width: 40, height: 24)
        wellColor.target = self
        wellColor.action = #selector(colorPicked)
        content.addSubview(wellColor)
        let none = button("標準", fx + 44, 191, 46, #selector(colorDefault))
        editors += [wellColor, none]
        for (i, hex) in Self.presets.enumerated() {
            let sw = SwatchView(DeckUtil.color(hex)!, frame: NSRect(x: fx + 98 + CGFloat(i) * 28, y: 191, width: 24, height: 24))
            sw.toolTip = hex
            sw.onClick = { [weak self] in self?.setColor(hex) }
            content.addSubview(sw)
            editors.append(sw)
        }

        label("アイコン", lx, 228, 64)
        field(txtIcon, fx, 225, 146, 24)
        txtIcon.placeholderString = "画像のパス（任意）"
        let bi = button("画像…", 488, 225, 56, #selector(browseIcon))
        editors.append(bi)
        popup(cmbIconStyle, ["小さく表示", "全面＋文字帯", "画像ボタン"], 552, 225, 104, #selector(iconStyleChanged))

        label("文字色", lx, 262, 64)
        wellText.frame = NSRect(x: fx, y: 259, width: 40, height: 24)
        wellText.target = self
        wellText.action = #selector(textColorPicked)
        content.addSubview(wellText)
        let tnone = button("標準", fx + 44, 259, 46, #selector(textColorDefault))
        editors += [wellText, tnone]
        for (i, hex) in Self.textPresets.enumerated() {
            let sw = SwatchView(DeckUtil.color(hex)!, frame: NSRect(x: fx + 98 + CGFloat(i) * 28, y: 259, width: 24, height: 24))
            sw.toolTip = "文字色 " + hex
            sw.onClick = { [weak self] in self?.setTextColor(hex) }
            content.addSubview(sw)
            editors.append(sw)
        }
        popup(cmbTextPos, ["文字:下", "文字:中央", "文字:上", "文字なし"], 572, 259, 84, #selector(textPosChanged))
        cmbTextPos.toolTip = "画像ボタンのときの文字の位置"

        lblHint.frame = NSRect(x: lx, y: 300, width: 388, height: 80)
        lblHint.textColor = .secondaryLabelColor
        lblHint.font = .systemFont(ofSize: 12)
        content.addSubview(lblHint)

        // ---- 右下: 全体設定 ----
        let sep = NSBox(frame: NSRect(x: lx, y: 396, width: 388, height: 1)); sep.boxType = .separator
        content.addSubview(sep)
        label("ボタン板全体", lx, 404, 200)
        label("列数", lx, 432, 60)
        numCols = NumBox(1, 12, cfg.columns, step: 1, x: fx, y: 429, in: content)
        label("ボタンの大きさ", 424, 432, 100)
        numSize = NumBox(40, 200, cfg.size, step: 4, x: 526, y: 429, in: content)
        label("不透明度 %", lx, 466, 80)
        numOpacity = NumBox(20, 100, Int((cfg.opacity * 100).rounded()), step: 5, x: fx + 14, y: 463, in: content)
        chkDrop.frame = NSRect(x: 424, y: 464, width: 240, height: 20)
        chkDrop.state = cfg.dropdown ? .on : .off
        chkDrop.toolTip = "普段は隠しておき、画面上端にカーソルを当てると上から降りてきます"
        content.addSubview(chkDrop)
        chkDrop.target = self
        chkDrop.action = #selector(updateDropUI)

        // ドロップダウンの細かい設定
        label("出る位置", lx, 503, 64)
        cmbDropPos.addItems(withTitles: ["上の中央", "上の左端", "上の右端"])
        cmbDropPos.frame = NSRect(x: fx - 2, y: 498, width: 114, height: 26)
        cmbDropPos.selectItem(at: max(0, Self.dropPositions.firstIndex(of: cfg.dropPosition) ?? 0))
        content.addSubview(cmbDropPos)
        label("出し方", 460, 503, 50)
        cmbDropTrigger.addItems(withTitles: ["上端に留まる", "上端で左右にゆする"])
        cmbDropTrigger.frame = NSRect(x: 512, y: 498, width: 146, height: 26)
        cmbDropTrigger.selectItem(at: max(0, Self.dropTriggers.firstIndex(of: cfg.dropTrigger) ?? 0))
        cmbDropTrigger.toolTip = "「ゆする」は、上端でカーソルを左右に素早く3回ほど往復させると出ます。うっかり出るのを防げます"
        cmbDropTrigger.target = self
        cmbDropTrigger.action = #selector(updateDropUI)
        content.addSubview(cmbDropTrigger)
        label("出るまで ms", lx, 537, 80)
        numDropDelay = NumBox(0, 3000, cfg.dropDelay, step: 50, x: fx + 14, y: 534, in: content)
        numDropDelay.field.toolTip = "「上端に留まる」のとき、何ミリ秒留まったら出すか（1000 = 1秒）"
        label("引っ込むまで ms", 460, 537, 104)
        numHideDelay = NumBox(100, 5000, cfg.hideDelay, step: 50, x: 568, y: 534, in: content)
        numHideDelay.field.toolTip = "カーソルがボタン板から離れて何ミリ秒で引っ込むか"
        updateDropUI()

        // ---- 下部ボタン ----
        let sep2 = NSBox(frame: NSRect(x: 0, y: 574, width: 668, height: 1)); sep2.boxType = .separator
        content.addSubview(sep2)
        button("JSONを直接編集", 12, 586, 126, #selector(openJson))
        button("初期設定に戻す", 150, 586, 120, #selector(resetToDefault))
        button("適用", 374, 586, 64, #selector(apply))
        button("キャンセル", 448, 586, 84, #selector(cancel))
        let ok = button("保存して閉じる", 542, 586, 114, #selector(saveAndClose))
        ok.bezelColor = .controlAccentColor
        ok.keyEquivalent = "s"
        ok.keyEquivalentModifierMask = .command

        // text 型で対象欄が広がるときの基準位置
        for v in content.subviews { baseTops.append((v, v.frame.minY)) }
    }

    // ---- 一覧 ----
    func numberOfRows(in tableView: NSTableView) -> Int { cfg.items.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = (tableView.makeView(withIdentifier: NSUserInterfaceItemIdentifier("cell"), owner: nil) as? ItemCell) ?? {
            let c = ItemCell(frame: .zero)
            c.identifier = NSUserInterfaceItemIdentifier("cell")
            c.check.target = self
            c.check.action = #selector(checkClicked(_:))
            return c
        }()
        let it = cfg.items[row]
        let on = !it.disabled
        cell.check.state = on ? .on : .off
        cell.check.tag = row
        cell.chip.layer?.backgroundColor = (on ? it.back : it.back.withAlphaComponent(0.4)).cgColor
        cell.title.stringValue = it.listTitle + (on ? "" : "  （非表示）")
        cell.title.textColor = on ? .labelColor : .tertiaryLabelColor
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        // 同じボタンのままなら入力欄を書き換えない（日本語入力の変換を壊さないため）
        if let s = selectedItem, s === shownItem { return }
        showSelected()
    }

    @objc func checkClicked(_ sender: NSButton) { toggleEnabled(sender.tag) }

    @objc func updateDropUI() {
        let on = chkDrop.state == .on
        cmbDropPos.isEnabled = on
        cmbDropTrigger.isEnabled = on
        numHideDelay.isEnabled = on
        numDropDelay.isEnabled = on && cmbDropTrigger.indexOfSelectedItem == 0 // ゆするときは時間を使わない
    }

    func toggleEnabled(_ row: Int) {
        guard row >= 0 && row < cfg.items.count else { return }
        cfg.items[row].disabled.toggle()
        refreshRow(row)
    }

    func refreshRow(_ row: Int) {
        guard row >= 0 && row < cfg.items.count else { return }
        table.reloadData(forRowIndexes: [row], columnIndexes: [0])
    }

    var selectedIndex: Int { table.selectedRow }
    var selectedItem: DeckItem? { selectedIndex >= 0 && selectedIndex < cfg.items.count ? cfg.items[selectedIndex] : nil }
    func cur() -> DeckItem { selectedItem ?? DeckItem() }

    func select(_ i: Int) {
        table.reloadData()
        if i >= 0 && i < cfg.items.count {
            table.selectRowIndexes([i], byExtendingSelection: false)
            table.scrollRowToVisible(i)
        }
        shownItem = nil
        showSelected()
    }

    @objc func addItem() {
        let it = DeckItem()
        it.label = "新しいボタン"
        it.type = "run"
        let at = selectedIndex >= 0 ? selectedIndex + 1 : cfg.items.count
        cfg.items.insert(it, at: at)
        select(at)
        window.makeFirstResponder(txtLabel)
        txtLabel.currentEditor()?.selectAll(nil)
    }

    @objc func duplicateItem() {
        let i = selectedIndex
        guard i >= 0 else { return }
        cfg.items.insert(cfg.items[i].clone(), at: i + 1)
        select(i + 1)
    }

    @objc func deleteItem() {
        let i = selectedIndex
        guard i >= 0 else { return }
        cfg.items.remove(at: i)
        select(cfg.items.isEmpty ? -1 : min(i, cfg.items.count - 1))
    }

    @objc func moveUp() { move(-1) }
    @objc func moveDown() { move(1) }
    func move(_ dir: Int) {
        let i = selectedIndex, j = i + dir
        guard i >= 0, j >= 0, j < cfg.items.count else { return }
        cfg.items.swapAt(i, j)
        select(j)
    }

    // ---- 編集欄 ----
    func showSelected() {
        shownItem = selectedItem
        setRecording(false)
        let has = selectedItem != nil
        for v in editors { (v as? NSControl)?.isEnabled = has }
        loading = true
        let it = cur()
        txtLabel.stringValue = has ? it.label : ""
        let ti = ConfigIO.types.firstIndex(of: it.type) ?? 0
        cmbType.selectItem(at: has ? ti : -1)
        txtTarget.stringValue = has ? it.target : ""
        txtArgs.stringValue = has ? it.args : ""
        txtIcon.stringValue = has ? it.icon : ""
        cmbIconStyle.selectItem(at: has ? max(0, Self.iconStyles.firstIndex(of: it.iconStyle) ?? 0) : -1)
        cmbTextPos.selectItem(at: has ? max(0, Self.textPositions.firstIndex(of: it.textPos) ?? 0) : -1)
        loading = false
        updateTypeUI()
        updatePreview()
    }

    var currentType: String {
        let i = cmbType.indexOfSelectedItem
        return i >= 0 ? ConfigIO.types[i] : ""
    }

    func updateTypeUI() {
        let type = currentType
        let has = selectedItem != nil
        btnBrowse.isHidden = type == "keys"
        btnRecord.isHidden = type != "keys"
        btnBrowse.isEnabled = has && (type == "run" || type == "folder")
        txtArgs.isEnabled = has && (type == "run" || type == "cmd")
        txtTarget.placeholderString = type == "gather" ? "空欄 = メインディスプレイ" : nil

        let multi = type == "text"
        txtTarget.cell?.wraps = multi
        txtTarget.cell?.isScrollable = !multi
        txtTarget.usesSingleLineMode = !multi
        var f = txtTarget.frame
        f.size.height = multi ? 58 : 24
        txtTarget.frame = f
        let i = cmbType.indexOfSelectedItem
        lblHint.stringValue = i >= 0 && has ? Self.typeHints[i] : "左の一覧からボタンを選ぶか、「＋追加」で作成します。"

        // text 型は対象欄が広がるので、下の欄をずらす
        let shift: CGFloat = multi ? 34 : 0
        for (v, top) in baseTops where v !== txtTarget && v !== btnBrowse && v !== btnRecord && top > 140 && top < 380 {
            v.setFrameOrigin(NSPoint(x: v.frame.minX, y: top + shift))
        }
    }

    func changed() {
        refreshRow(selectedIndex) // 一覧は名前と色だけ描き直す（入力中の変換は壊さない）
        updatePreview()
    }

    func updatePreview() {
        let it = cur()
        let has = selectedItem != nil
        preview.label = has ? it.label : ""
        preview.base = has ? it.back : NSColor(white: 0.2, alpha: 1)
        preview.fore = has ? it.fore : .white
        preview.textPos = has ? it.textPos : ""
        preview.setTile(has ? DeckUtil.loadIcon(it) : nil, has ? it.iconStyle : "")
        wellColor.color = has ? it.back : .darkGray
        wellText.color = has ? it.fore : .white
    }

    // 入力欄の変更
    func controlTextDidChange(_ obj: Notification) {
        guard !loading, let f = obj.object as? NSTextField, selectedItem != nil else { return }
        let it = cur()
        switch f {
        case txtLabel: it.label = f.stringValue.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        case txtTarget: it.target = f.stringValue.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        case txtArgs: it.args = f.stringValue
        case txtIcon: it.icon = f.stringValue.trimmingCharacters(in: .whitespaces)
        default: return
        }
        changed()
    }

    // 表示名と text の対象欄では Enter で改行する
    func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
        if sel == #selector(NSResponder.insertNewline(_:)) {
            if control === txtLabel || (control === txtTarget && currentType == "text") {
                textView.insertNewlineIgnoringFieldEditor(nil)
                return true
            }
        }
        return false
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        if (obj.object as? NSTextField) === txtTarget { setRecording(false) }
    }

    @objc func typeChanged() {
        guard cmbType.indexOfSelectedItem >= 0 else { return }
        if !loading, selectedItem != nil { cur().type = ConfigIO.types[cmbType.indexOfSelectedItem]; changed() }
        setRecording(false)
        updateTypeUI()
    }

    @objc func iconStyleChanged() {
        guard !loading, selectedItem != nil, cmbIconStyle.indexOfSelectedItem >= 0 else { return }
        cur().iconStyle = Self.iconStyles[cmbIconStyle.indexOfSelectedItem]
        changed()
    }

    @objc func textPosChanged() {
        guard !loading, selectedItem != nil, cmbTextPos.indexOfSelectedItem >= 0 else { return }
        cur().textPos = Self.textPositions[cmbTextPos.indexOfSelectedItem]
        changed()
    }

    func setColor(_ hex: String) {
        guard selectedItem != nil else { return }
        cur().colorHex = hex
        changed()
    }
    @objc func colorPicked() { setColor(DeckUtil.hex(wellColor.color)) }
    @objc func colorDefault() { setColor("") }

    func setTextColor(_ hex: String) {
        guard selectedItem != nil else { return }
        cur().textColor = hex
        changed()
    }
    @objc func textColorPicked() { setTextColor(DeckUtil.hex(wellText.color)) }
    @objc func textColorDefault() { setTextColor("") }

    func setField(_ f: NSTextField, _ s: String) {
        f.stringValue = s
        controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: f))
    }

    @objc func browse() {
        let p = NSOpenPanel()
        if currentType == "folder" {
            p.canChooseDirectories = true
            p.canChooseFiles = false
        } else {
            p.canChooseFiles = true
            p.treatsFilePackagesAsDirectories = false
            p.directoryURL = URL(fileURLWithPath: "/Applications")
        }
        p.beginSheetModal(for: window) { [weak self] r in
            guard let self = self, r == .OK, let u = p.url else { return }
            self.setField(self.txtTarget, u.path)
            if self.txtLabel.stringValue == "新しいボタン" {
                self.setField(self.txtLabel, u.deletingPathExtension().lastPathComponent)
            }
        }
    }

    @objc func browseIcon() {
        let p = NSOpenPanel()
        p.canChooseFiles = true
        p.allowedContentTypes = [.image, .applicationBundle, .icns]
        let icons = DeckUtil.baseDir.appendingPathComponent("icons")
        p.directoryURL = icons
        p.message = "画像を設定フォルダの icons に置いてから選ぶと、相対パスで保存されます"
        p.beginSheetModal(for: window) { [weak self] r in
            guard let self = self, r == .OK, let u = p.url else { return }
            var path = u.path
            // 設定フォルダ以下なら相対パスで保存（フォルダごと移動しても壊れない）
            let base = DeckUtil.baseDir.path + "/"
            if path.hasPrefix(base) { path = String(path.dropFirst(base.count)) }
            self.setField(self.txtIcon, path)
            // 画像を選んだら「画像ボタン」にする（アプリのアイコンは小さく表示のまま）
            if !path.hasSuffix(".app") {
                self.cmbIconStyle.selectItem(at: 2)
                self.iconStyleChanged()
            }
        }
    }

    // ---- キー記録 ----
    @objc func toggleRecord() { setRecording(!recording) }

    func setRecording(_ on: Bool) {
        if recording == on { return }
        recording = on
        recordFresh = true
        btnRecord.title = on ? "■ 記録中…" : "● キー記録"
        btnRecord.bezelColor = on ? NSColor.systemRed : nil
        if on {
            window.makeFirstResponder(txtTarget)
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
                guard let self = self, self.recording, e.window === self.window else { return e }
                guard let combo = KeySender.comboName(e) else { return nil }
                let curText = self.txtTarget.stringValue.trimmingCharacters(in: .whitespaces)
                self.setField(self.txtTarget, self.recordFresh || curText.isEmpty ? combo : curText + " " + combo)
                self.recordFresh = false
                self.txtTarget.currentEditor()?.moveToEndOfDocument(nil)
                return nil
            }
        } else if let m = keyMonitor {
            NSEvent.removeMonitor(m)
            keyMonitor = nil
        }
    }

    // ---- 保存 ----
    @discardableResult
    func save() -> Bool {
        window.makeFirstResponder(nil) // 編集中の内容を確定
        cfg.columns = numCols.value_
        cfg.size = numSize.value_
        cfg.opacity = Double(numOpacity.value_) / 100
        cfg.dropdown = chkDrop.state == .on
        cfg.dropPosition = Self.dropPositions[max(0, cmbDropPos.indexOfSelectedItem)]
        cfg.dropTrigger = Self.dropTriggers[max(0, cmbDropTrigger.indexOfSelectedItem)]
        cfg.dropDelay = numDropDelay.value_
        cfg.hideDelay = numHideDelay.value_
        do {
            try ConfigIO.save(configURL, cfg)
            onSaved()
            return true
        } catch {
            let a = NSAlert()
            a.messageText = "保存できませんでした"
            a.informativeText = error.localizedDescription
            a.alertStyle = .critical
            a.beginSheetModal(for: window)
            return false
        }
    }

    @objc func apply() { save() }
    @objc func cancel() { window.close() }
    @objc func saveAndClose() { if save() { window.close() } }

    @objc func resetToDefault() {
        let a = NSAlert()
        a.messageText = "初期設定に戻す"
        a.informativeText = "ボタンと全体の設定を初期状態に戻します。\n\n「適用」か「保存して閉じる」を押すまでは反映されません。\n保存すると、それまでの設定は deck.json.bak に残ります。"
        a.alertStyle = .warning
        a.addButton(withTitle: "戻す")
        a.addButton(withTitle: "キャンセル")
        a.beginSheetModal(for: window) { [weak self] r in
            guard let self = self, r == .alertFirstButtonReturn else { return }
            self.cfg = ConfigIO.defaultConfig()
            self.numCols.value_ = self.cfg.columns
            self.numSize.value_ = self.cfg.size
            self.numOpacity.value_ = Int((self.cfg.opacity * 100).rounded())
            self.chkDrop.state = self.cfg.dropdown ? .on : .off
            self.cmbDropPos.selectItem(at: max(0, Self.dropPositions.firstIndex(of: self.cfg.dropPosition) ?? 0))
            self.cmbDropTrigger.selectItem(at: max(0, Self.dropTriggers.firstIndex(of: self.cfg.dropTrigger) ?? 0))
            self.numDropDelay.value_ = self.cfg.dropDelay
            self.numHideDelay.value_ = self.cfg.hideDelay
            self.updateDropUI()
            self.select(self.cfg.items.isEmpty ? -1 : 0)
        }
    }

    @objc func openJson() {
        let a = NSAlert()
        a.messageText = "いまの変更を保存してから deck.json をテキストエディタで開きます。"
        a.addButton(withTitle: "OK")
        a.addButton(withTitle: "キャンセル")
        a.beginSheetModal(for: window) { [weak self] r in
            guard let self = self, r == .alertFirstButtonReturn, self.save() else { return }
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            p.arguments = ["-t", self.configURL.path]
            try? p.run()
            self.window.close()
        }
    }

    func windowWillClose(_ notification: Notification) {
        setRecording(false)
        onClose?()
    }
}
