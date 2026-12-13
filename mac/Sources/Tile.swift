// ボタン1個分の表示（画像・アニメGIF・文字の重ね描き）
import AppKit

/// クリックしてもウィンドウを前に出さない（前面のアプリからフォーカスを奪わない）ための共通設定
class PassiveView: NSView {
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// 文字を描くビュー。画像の上でも読めるよう縁取りや帯を付けられる
final class TileTextView: PassiveView {
    enum Mode { case plain, outlined, band }
    var text = "" { didSet { needsDisplay = true } }
    var color = NSColor.white { didSet { needsDisplay = true } }
    var mode = Mode.plain { didSet { needsDisplay = true } }
    var vAlign = 0 // -1 = 上, 0 = 中央, 1 = 下
    var font = NSFont.systemFont(ofSize: 11.5)

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func attributed(_ c: NSColor, _ f: NSFont) -> NSAttributedString {
        let ps = NSMutableParagraphStyle()
        ps.alignment = .center
        ps.lineBreakMode = .byWordWrapping
        return NSAttributedString(string: text, attributes: [.font: f, .foregroundColor: c, .paragraphStyle: ps])
    }

    func measure(width: CGFloat) -> CGSize {
        let f = mode == .outlined ? NSFont.boldSystemFont(ofSize: font.pointSize) : font
        let r = attributed(color, f).boundingRect(with: CGSize(width: width, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading])
        return CGSize(width: ceil(r.width), height: ceil(r.height))
    }

    override func draw(_ dirtyRect: NSRect) {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return }
        var r = bounds
        if mode == .band {
            NSColor(white: 0, alpha: 160 / 255).setFill()
            r.fill()
        }
        r = r.insetBy(dx: mode == .band ? 2 : 3, dy: mode == .band ? 3 : vAlign < 0 ? 1 : 3)
        let f = mode == .outlined ? NSFont.boldSystemFont(ofSize: font.pointSize) : font
        let h = min(r.height, measure(width: r.width).height + 2)
        let y: CGFloat = vAlign < 0 ? r.minY : vAlign > 0 ? r.maxY - h : r.minY + (r.height - h) / 2
        let tr = CGRect(x: r.minX, y: y, width: r.width, height: h)
        if mode == .outlined {
            let bright = (color.usingColorSpace(.sRGB)?.brightnessComponent ?? 1) > 0.45
            let outline = bright ? NSColor(white: 0.04, alpha: 1) : NSColor.white
            let o = attributed(outline, f)
            for dx in -1...1 { for dy in -1...1 where dx != 0 || dy != 0 {
                o.draw(with: tr.offsetBy(dx: CGFloat(dx), dy: CGFloat(dy)), options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine])
            } }
        }
        attributed(color, f).draw(with: tr, options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine])
    }
}

final class TileView: PassiveView {
    var onClick: (() -> Void)?
    var base = DeckItem.defaultBack { didSet { refreshColors() } }
    var textPos = "" { didSet { needsLayout = true } }
    var label: String { get { textView.text } set { textView.text = newValue; needsLayout = true } }
    var fore: NSColor { get { textView.color } set { textView.color = newValue } }

    private let imageView = NSImageView()
    private let overlay = NSView()
    private let textView = TileTextView()
    private var image: NSImage?
    private var style = ""
    private var hover = false, down = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        imageView.animates = true
        imageView.imageScaling = .scaleAxesIndependently
        imageView.unregisterDraggedTypes()
        imageView.isEditable = false
        overlay.wantsLayer = true
        addSubview(imageView)
        addSubview(overlay)
        addSubview(textView)
        refreshColors()
    }
    required init?(coder: NSCoder) { fatalError() }

    // 画像やテキストの子ビューではなく、タイル自身がクリックを受け取る
    override func hitTest(_ point: NSPoint) -> NSView? {
        return frame.contains(point) ? self : nil
    }

    func setTile(_ img: NSImage?, _ iconStyle: String) {
        image = img
        style = iconStyle
        imageView.image = img
        imageView.isHidden = img == nil
        needsLayout = true
    }

    private func refreshColors() {
        let hasImage = image != nil && (style == "image" || style == "full")
        if hasImage {
            layer?.backgroundColor = base.cgColor
            let ov: NSColor = style == "image"
                ? (down ? NSColor(white: 0, alpha: 90 / 255) : hover ? NSColor(white: 1, alpha: 40 / 255) : .clear)
                : (down ? NSColor(white: 1, alpha: 90 / 255) : hover ? NSColor(white: 1, alpha: 45 / 255) : .clear)
            overlay.layer?.backgroundColor = ov.cgColor
        } else {
            let c = down ? base.blended(withFraction: 0.45, of: .white) ?? base
                : hover ? base.blended(withFraction: 0.14, of: .white) ?? base : base
            layer?.backgroundColor = c.cgColor
            overlay.layer?.backgroundColor = NSColor.clear.cgColor
        }
    }

    override func layout() {
        super.layout()
        let r = bounds
        overlay.frame = r
        refreshColors()
        let hasText = !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        textView.isHidden = false
        guard let img = image, img.size.width > 0, img.size.height > 0 else {
            textView.mode = .plain; textView.vAlign = 0
            textView.frame = r
            return
        }
        let iw = img.size.width, ih = img.size.height
        if style == "image" || style == "full" {
            // ボタン全体を覆うように拡大（縦横比は保ち、はみ出しは切る）
            let sc = max(r.width / iw, r.height / ih)
            let w = iw * sc, h = ih * sc
            imageView.frame = CGRect(x: (r.width - w) / 2, y: (r.height - h) / 2, width: w, height: h)
            if style == "image" {
                textView.mode = .outlined
                textView.isHidden = !hasText || textPos == "none"
                textView.vAlign = textPos == "top" ? -1 : textPos == "center" ? 0 : 1
                textView.frame = r.insetBy(dx: 1, dy: 1)
            } else {
                textView.mode = .band
                textView.vAlign = 0
                textView.isHidden = !hasText
                let ts = textView.measure(width: r.width - 4)
                let bandH = min(r.height, ts.height + 6)
                textView.frame = CGRect(x: 0, y: r.height - bandH, width: r.width, height: bandH)
            }
        } else {
            let box = hasText ? r.height * 0.42 : r.height * 0.66
            let sc = min(box / iw, box / ih)
            let w = iw * sc, h = ih * sc
            let top = hasText ? r.height * 0.12 : (r.height - h) / 2
            imageView.frame = CGRect(x: (r.width - w) / 2, y: top, width: w, height: h)
            textView.mode = .plain
            textView.vAlign = -1
            let ty = top + h
            textView.frame = CGRect(x: 0, y: ty - 2, width: r.width, height: max(0, r.height - ty + 4))
        }
    }

    // ---- マウス ----
    private var tracking: NSTrackingArea?
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        // アプリが前面でなくてもホバー表示する
        tracking = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(tracking!)
    }
    override func mouseEntered(with event: NSEvent) { hover = true; refreshColors(); NSCursor.pointingHand.set() }
    override func mouseExited(with event: NSEvent) { hover = false; down = false; refreshColors(); NSCursor.arrow.set() }
    override func mouseDown(with event: NSEvent) { down = true; refreshColors() }
    override func mouseDragged(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        if inside != down { down = inside; refreshColors() }
    }
    override func mouseUp(with event: NSEvent) {
        let wasDown = down
        down = false
        refreshColors()
        if wasDown && bounds.contains(convert(event.locationInWindow, from: nil)) { onClick?() }
    }
}
