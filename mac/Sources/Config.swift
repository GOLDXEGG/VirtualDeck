// 設定データと deck.json の読み書き（書式は Windows 版と共通）
import AppKit

struct DeckError: LocalizedError {
    let message: String
    init(_ m: String) { message = m }
    var errorDescription: String? { message }
}

final class DeckItem {
    static let defaultBack = NSColor(srgbRed: 52 / 255, green: 56 / 255, blue: 66 / 255, alpha: 1)

    var label = ""
    var type = "run"
    var target = ""
    var args = ""
    var colorHex = ""
    var icon = ""        // 画像 / GIF / .app のパス（相対パスは設定フォルダ基準）
    var textColor = ""   // 文字色 #RRGGBB（空なら白）
    var textPos = ""     // 画像ボタンでの文字位置: "" = 下, "center", "top", "none"
    var iconStyle = ""   // "" = 小さく表示, "full" = 全面＋文字帯, "image" = 画像ボタン
    var disabled = false // true ならボタン板に表示しない（設定は残す）

    var back: NSColor { DeckUtil.color(colorHex) ?? DeckItem.defaultBack }
    var fore: NSColor { DeckUtil.color(textColor) ?? .white }

    func clone() -> DeckItem {
        let c = DeckItem()
        c.label = label; c.type = type; c.target = target; c.args = args; c.colorHex = colorHex
        c.icon = icon; c.iconStyle = iconStyle; c.textColor = textColor; c.textPos = textPos; c.disabled = disabled
        return c
    }

    var listTitle: String {
        let l = label.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        return (l.isEmpty ? "(名前なし)" : l) + "   〔" + type + "〕"
    }
}

final class DeckConfig {
    var columns = 4
    var size = 76
    var opacity = 1.0
    var dropdown = false          // 画面上端にカーソルを当てると上から出てくるモード
    var dropPosition = "center"   // 上端のどこから出すか: "center" / "left" / "right"
    var dropTrigger = "dwell"     // "dwell" = 上端に留まる / "shake" = 上端でカーソルを左右にゆする
    var dropDelay = 120           // dwell のとき、出るまでの時間（ミリ秒）
    var hideDelay = 350           // カーソルが離れてから引っ込むまでの時間（ミリ秒）
    var items: [DeckItem] = []

    func clone() -> DeckConfig {
        let c = DeckConfig()
        c.columns = columns; c.size = size; c.opacity = opacity; c.dropdown = dropdown
        c.dropPosition = dropPosition; c.dropTrigger = dropTrigger; c.dropDelay = dropDelay; c.hideDelay = hideDelay
        c.items = items.map { $0.clone() }
        return c
    }
}

enum ConfigIO {
    static let types = ["run", "url", "folder", "cmd", "keys", "text", "gather"]

    // ---- 読み込み ----
    static func load(_ url: URL) throws -> DeckConfig {
        let data = try Data(contentsOf: url)
        let obj: Any
        do { obj = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) }
        catch { throw DeckError("JSON の書式が正しくありません（カンマや \" の閉じ忘れなど）") }
        guard let root = obj as? [String: Any] else { throw DeckError("JSON の一番外側は { } にしてください") }

        let cfg = DeckConfig()
        cfg.columns = max(1, Int(num(root["columns"], 4)))
        cfg.size = max(32, Int(num(root["size"], 76)))
        cfg.opacity = max(0.2, min(1.0, num(root["opacity"], 1.0)))
        cfg.dropdown = bool(root["dropdown"])
        let pos = str(root["dropPosition"]).lowercased()
        cfg.dropPosition = pos == "left" || pos == "right" ? pos : "center"
        cfg.dropTrigger = str(root["dropTrigger"]).lowercased() == "shake" ? "shake" : "dwell"
        cfg.dropDelay = max(0, min(3000, Int(num(root["dropDelay"], 120))))
        cfg.hideDelay = max(100, min(5000, Int(num(root["hideDelay"], 350))))

        if let b = root["buttons"], !(b is NSNull) {
            guard let arr = b as? [Any] else { throw DeckError("\"buttons\" は [ ] の配列にしてください") }
            for o in arr {
                guard let d = o as? [String: Any] else { continue }
                let it = DeckItem()
                it.label = str(d["label"])
                it.type = str(d["type"]).lowercased()
                if it.type.isEmpty { it.type = "run" }
                it.target = str(d["target"])
                it.args = str(d["args"])
                it.colorHex = str(d["color"])
                it.icon = str(d["icon"])
                it.iconStyle = str(d["iconStyle"]).lowercased()
                it.textColor = str(d["textColor"])
                it.textPos = str(d["textPos"]).lowercased()
                it.disabled = bool(d["disabled"])
                cfg.items.append(it)
            }
        }
        return cfg
    }

    private static func num(_ v: Any?, _ def: Double) -> Double {
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String, let d = Double(s) { return d }
        return def
    }

    private static func bool(_ v: Any?) -> Bool {
        guard let n = v as? NSNumber else { return false }
        return CFGetTypeID(n) == CFBooleanGetTypeID() && n.boolValue
    }

    private static func str(_ v: Any?) -> String {
        guard let v = v, !(v is NSNull) else { return "" }
        let s = (v as? String) ?? "\(v)"
        return s.replacingOccurrences(of: "\r\n", with: "\n")
    }

    // ---- 書き出し（人が読みやすいよう1ボタン1行で整形） ----
    static let help = [
        "このファイルを保存するとボタン板に自動で反映されます（設定画面からも編集できます）",
        "type: run=アプリ/ファイル, url=Webページ, folder=フォルダ, cmd=コマンド, keys=キー操作, text=文字入力, gather=全ウィンドウを1つのモニターに集める（target 空=メイン / 数字=その番号のモニター）",
        "keys の例: cmd+c / cmd+shift+4 / cmd+c cmd+v（空白区切りで連続）/ mute volup voldown play next prev（Mac では win = cmd、alt = option）",
        "label と text の改行は \\n、color は #RRGGBB（空なら標準色）、target には ~ や $HOME / %USERPROFILE% などの環境変数も使えます",
        "icon: 画像のパス（png/jpg/gif/icns/app、アニメGIFも動きます。相対パスはこのファイルのフォルダ基準）、iconStyle: \"full\"=全面＋文字 / \"image\"=画像がボタンになる（文字は画像に重ねる）",
        "textColor: 文字色 #RRGGBB、textPos: 画像ボタンでの文字位置 \"top\" / \"center\" / 省略=下 / \"none\"=文字なし",
        "disabled: true にするとボタン板に表示しない（設定は残るので false にすれば戻る）",
        "dropdown: true にすると、普段は隠れていて、画面上端にカーソルを当てると上から降りてくる",
        "dropPosition: center / left / right（上端のどこから出すか）、dropTrigger: dwell=留まる / shake=左右にゆする",
        "dropDelay: dwell で出るまでのミリ秒、hideDelay: カーソルが離れてから引っ込むまでのミリ秒",
    ]

    static func save(_ url: URL, _ cfg: DeckConfig) throws {
        var s = "{\n  \"_help\": [\n"
        for (i, h) in help.enumerated() { s += "    " + q(h) + (i < help.count - 1 ? ",\n" : "\n") }
        s += "  ],\n"
        s += "  \"columns\": \(cfg.columns),\n"
        s += "  \"size\": \(cfg.size),\n"
        s += "  \"opacity\": " + String(format: "%.2f", cfg.opacity).replacingOccurrences(of: #"(\.\d)0$"#, with: "$1", options: .regularExpression) + ",\n"
        s += "  \"dropdown\": " + (cfg.dropdown ? "true" : "false") + ",\n"
        s += "  \"dropPosition\": " + q(cfg.dropPosition) + ",\n"
        s += "  \"dropTrigger\": " + q(cfg.dropTrigger) + ",\n"
        s += "  \"dropDelay\": \(cfg.dropDelay),\n"
        s += "  \"hideDelay\": \(cfg.hideDelay),\n"
        s += "  \"buttons\": [\n"
        for (i, it) in cfg.items.enumerated() {
            s += "    { \"label\": " + q(it.label) + ", \"type\": " + q(it.type) + ", \"target\": " + q(it.target)
            if !it.args.isEmpty { s += ", \"args\": " + q(it.args) }
            if !it.colorHex.isEmpty { s += ", \"color\": " + q(it.colorHex) }
            if !it.icon.isEmpty { s += ", \"icon\": " + q(it.icon) }
            if !it.iconStyle.isEmpty { s += ", \"iconStyle\": " + q(it.iconStyle) }
            if !it.textColor.isEmpty { s += ", \"textColor\": " + q(it.textColor) }
            if !it.textPos.isEmpty { s += ", \"textPos\": " + q(it.textPos) }
            if it.disabled { s += ", \"disabled\": true" }
            s += " }" + (i < cfg.items.count - 1 ? ",\n" : "\n")
        }
        s += "  ]\n}\n"

        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let tmp = url.appendingPathExtension("tmp")
        try s.data(using: .utf8)!.write(to: tmp)
        // 1つ前の設定を deck.json.bak に残す（リセットや編集ミスから戻せるように）
        if fm.fileExists(atPath: url.path) {
            let bak = url.appendingPathExtension("bak")
            try? fm.removeItem(at: bak)
            try? fm.copyItem(at: url, to: bak)
        }
        if rename(tmp.path, url.path) != 0 { throw DeckError("deck.json を書き込めませんでした（errno \(errno)）") }
    }

    private static func q(_ s: String) -> String {
        var r = "\""
        for c in s.unicodeScalars {
            switch c {
            case "\"": r += "\\\""
            case "\\": r += "\\\\"
            case "\n": r += "\\n"
            case "\r": break
            case "\t": r += "\\t"
            default:
                if c.value < 0x20 { r += String(format: "\\u%04x", c.value) } else { r.unicodeScalars.append(c) }
            }
        }
        return r + "\""
    }

    // ---- 初期設定 ----
    static func defaultConfig() -> DeckConfig {
        let cfg = DeckConfig()
        let rows: [(String, String, String, String)] = [
            ("テキスト\nエディット", "run", "TextEdit", ""),
            ("計算機", "run", "Calculator", ""),
            ("書類", "folder", "~/Documents", "#3a5a8c"),
            ("YouTube", "url", "https://www.youtube.com", "#a33a3a"),
            ("コピー", "keys", "cmd+c", "#2f6b4f"),
            ("貼り付け", "keys", "cmd+v", "#2f6b4f"),
            ("スクショ", "keys", "cmd+shift+4", "#6b4f8c"),
            ("Mission\nControl", "keys", "ctrl+up", "#6b4f8c"),
            ("⏯\n再生/停止", "keys", "play", "#8c6a2f"),
            ("🔉\n音量−", "keys", "voldown", "#8c6a2f"),
            ("🔊\n音量＋", "keys", "volup", "#8c6a2f"),
            ("🔇\nミュート", "keys", "mute", "#8c6a2f"),
        ]
        for r in rows {
            let it = DeckItem()
            it.label = r.0; it.type = r.1; it.target = r.2; it.colorHex = r.3
            cfg.items.append(it)
        }
        return cfg
    }
}

enum DeckUtil {
    /// 設定ファイル・画像の置き場所: ~/Library/Application Support/VirtualDeck
    static let baseDir: URL = {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VirtualDeck", isDirectory: true)
        try? FileManager.default.createDirectory(at: u.appendingPathComponent("icons"), withIntermediateDirectories: true)
        return u
    }()

    static func color(_ hex: String) -> NSColor? {
        var h = hex.trimmingCharacters(in: .whitespaces)
        guard h.hasPrefix("#") else { return nil }
        h.removeFirst()
        if h.count == 3 { h = h.map { "\($0)\($0)" }.joined() }
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        return NSColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
                       blue: CGFloat(v & 0xff) / 255, alpha: 1)
    }

    static func hex(_ c: NSColor) -> String {
        let s = c.usingColorSpace(.sRGB) ?? c
        return String(format: "#%02x%02x%02x", Int(round(s.redComponent * 255)), Int(round(s.greenComponent * 255)), Int(round(s.blueComponent * 255)))
    }

    /// ~、$VAR / ${VAR}、%VAR%（Windows 版の書式。USERPROFILE は HOME として扱う）を展開
    static func expand(_ s: String) -> String {
        let env = ProcessInfo.processInfo.environment
        func lookup(_ name: String) -> String? {
            if let v = env[name] { return v }
            if name.uppercased() == "USERPROFILE" { return NSHomeDirectory() }
            return nil
        }
        var r = s
        for pattern in [#"%([A-Za-z_][A-Za-z0-9_]*)%"#, #"\$\{([A-Za-z_][A-Za-z0-9_]*)\}"#, #"\$([A-Za-z_][A-Za-z0-9_]*)"#] {
            let re = try! NSRegularExpression(pattern: pattern)
            for m in re.matches(in: r, range: NSRange(r.startIndex..., in: r)).reversed() {
                let name = String(r[Range(m.range(at: 1), in: r)!])
                if let v = lookup(name) { r.replaceSubrange(Range(m.range, in: r)!, with: v) }
            }
        }
        if r == "~" || r.hasPrefix("~/") { r = NSHomeDirectory() + r.dropFirst() }
        return r
    }

    static func unquote(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t.count >= 2, t.hasPrefix("\""), t.hasSuffix("\"") { return String(t.dropFirst().dropLast()) }
        return t
    }

    /// run の対象を実在のパスにする。アプリ名だけ（"TextEdit" など）なら .app を探す
    static func resolveRun(_ target: String) -> String? {
        let t = unquote(expand(target))
        if t.isEmpty { return nil }
        let fm = FileManager.default
        if t.hasPrefix("/") { return fm.fileExists(atPath: t) ? t : nil }
        let appName = t.hasSuffix(".app") ? t : t + ".app"
        let home = NSHomeDirectory()
        for dir in ["/Applications", "/System/Applications", "/System/Applications/Utilities",
                    "/Applications/Utilities", home + "/Applications", "/System/Library/CoreServices/Applications"] {
            let p = dir + "/" + appName
            if fm.fileExists(atPath: p) { return p }
        }
        if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: t) { return u.path }
        let path = (ProcessInfo.processInfo.environment["PATH"] ?? "") + ":/opt/homebrew/bin:/usr/local/bin"
        for dir in path.split(separator: ":") {
            let p = String(dir) + "/" + t
            if fm.isExecutableFile(atPath: p) { return p }
        }
        return nil
    }

    static func resolveIconPath(_ icon: String) -> String? {
        var p = unquote(expand(icon))
        if p.isEmpty { return nil }
        if !p.hasPrefix("/") { p = baseDir.appendingPathComponent(p).path }
        return FileManager.default.fileExists(atPath: p) ? p : nil
    }

    /// ボタンに描く画像。icon 指定があればそれ、無ければ run のアプリのアイコン
    static func loadIcon(_ it: DeckItem) -> NSImage? {
        if !it.icon.isEmpty {
            guard let p = resolveIconPath(it.icon) else { return nil }
            let ext = (p as NSString).pathExtension.lowercased()
            if ext == "app" || ext == "exe" || ext == "lnk" { return NSWorkspace.shared.icon(forFile: p) }
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: p, isDirectory: &isDir), isDir.boolValue {
                return NSWorkspace.shared.icon(forFile: p)
            }
            return NSImage(contentsOfFile: p)
        }
        if it.type == "run", let f = resolveRun(it.target) {
            return NSWorkspace.shared.icon(forFile: f)
        }
        return nil
    }
}
