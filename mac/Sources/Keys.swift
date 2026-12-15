// キー操作・文字入力を前面のアプリに送る
import AppKit
import Carbon.HIToolbox

enum KeySender {
    // 修飾キー: (フラグ, 押下イベント用のキーコード)
    static let modifiers: [String: (CGEventFlags, CGKeyCode)] = [
        "ctrl": (.maskControl, 59), "control": (.maskControl, 59),
        "shift": (.maskShift, 56),
        "alt": (.maskAlternate, 58), "opt": (.maskAlternate, 58), "option": (.maskAlternate, 58),
        "cmd": (.maskCommand, 55), "command": (.maskCommand, 55), "win": (.maskCommand, 55),
        "fn": (.maskSecondaryFn, 63),
    ]

    static let special: [String: CGKeyCode] = [
        "enter": 36, "return": 36, "esc": 53, "escape": 53, "tab": 48, "space": 49,
        "bs": 51, "backspace": 51, "del": 117, "delete": 117, "ins": 114, "insert": 114, "help": 114,
        "home": 115, "end": 119, "pgup": 116, "pageup": 116, "pgdn": 121, "pagedown": 121,
        "up": 126, "down": 125, "left": 123, "right": 124,
        "eisu": 102, "英数": 102, "kana": 104, "かな": 104,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100,
        "f9": 101, "f10": 109, "f11": 103, "f12": 111, "f13": 105, "f14": 107, "f15": 113,
        "f16": 106, "f17": 64, "f18": 79, "f19": 80, "f20": 90,
    ]

    // NX_KEYTYPE_*（メディアキー）
    static let media: [String: Int] = [
        "volup": 0, "volume_up": 0, "voldown": 1, "volume_down": 1, "mute": 7, "volume_mute": 7,
        "play": 16, "playpause": 16, "next": 17, "prev": 18,
    ]

    /// 現在のキーボード配列での「文字 → キーコード」と「キーコード → 文字」（JIS / US どちらでも正しく送れるように）
    static func layoutMaps() -> (toCode: [Character: CGKeyCode], toChar: [CGKeyCode: Character]) {
        var toCode: [Character: CGKeyCode] = [:]
        var toChar: [CGKeyCode: Character] = [:]
        if let src = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
           let raw = TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData) {
            let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
            data.withUnsafeBytes { (buf: UnsafeRawBufferPointer) in
                guard let layout = buf.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return }
                for code in 0..<128 {
                    var dead: UInt32 = 0
                    var chars = [UniChar](repeating: 0, count: 4)
                    var len = 0
                    let st = UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                            OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, 4, &len, &chars)
                    guard st == noErr, len == 1, chars[0] > 32, chars[0] < 127 else { continue }
                    // テンキーより通常のキーを優先（先に見つかった方）
                    let ch = Character(Unicode.Scalar(chars[0])!).lowercased().first!
                    if toCode[ch] == nil { toCode[ch] = CGKeyCode(code) }
                    toChar[CGKeyCode(code)] = ch
                }
            }
        }
        return (toCode, toChar)
    }

    static func ensureAccess() throws {
        if CGPreflightPostEventAccess() { return }
        CGRequestPostEventAccess()
        throw DeckError("キー操作を送るには「システム設定 › プライバシーとセキュリティ › アクセシビリティ」で VirtualDeck を許可してください")
    }

    static let source = CGEventSource(stateID: .hidSystemState)

    static func post(_ code: CGKeyCode, down: Bool, flags: CGEventFlags) {
        guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
        e.flags = flags
        e.post(tap: .cghidEventTap)
    }

    static func postMedia(_ key: Int) {
        for down in [true, false] {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
            let data1 = (key << 16) | ((down ? 0xa : 0xb) << 8)
            let ev = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags, timestamp: 0,
                                        windowNumber: 0, context: nil, subtype: 8, data1: data1, data2: -1)
            ev?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    /// "cmd+shift+s" や "cmd+c cmd+v"（空白区切りで連続入力）
    static func sendCombos(_ spec: String) throws {
        try ensureAccess()
        let map = layoutMaps().toCode
        // 先に全部解釈して、途中で不明なキーがあれば何も送らない
        enum Step { case media(Int), keys([(CGEventFlags, CGKeyCode)], CGKeyCode?) }
        var steps: [Step] = []
        for combo in spec.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }) {
            var mods: [(CGEventFlags, CGKeyCode)] = []
            var main: CGKeyCode? = nil
            var mediaKey: Int? = nil
            for raw in combo.split(separator: "+", omittingEmptySubsequences: false) {
                var k = raw.trimmingCharacters(in: .whitespaces).lowercased()
                if k.isEmpty { k = "+" } // "ctrl++" のような書き方
                if let m = modifiers[k] { mods.append(m); continue }
                if let m = media[k] { mediaKey = m; continue }
                if k == "prtsc" || k == "printscreen" {   // スクリーンショット（全画面）
                    mods += [modifiers["cmd"]!, modifiers["shift"]!]
                    main = map["3"] ?? 20
                    continue
                }
                if k == "stop" { throw DeckError("stop キーは macOS では使えません（play で再生/停止を切り替えられます）") }
                if let c = special[k] { main = c; continue }
                if k.count == 1, let c = map[k.first!] { main = c; continue }
                throw DeckError("不明なキー名: " + k)
            }
            if let m = mediaKey { steps.append(.media(m)) } else { steps.append(.keys(mods, main)) }
        }
        for step in steps {
            switch step {
            case .media(let m):
                postMedia(m)
            case .keys(let mods, let main):
                // 修飾キーも実際に押したように送る（システムのショートカットにも効くように）
                var flags: CGEventFlags = []
                for m in mods { flags.insert(m.0); post(m.1, down: true, flags: flags) }
                if let c = main {
                    post(c, down: true, flags: flags)
                    post(c, down: false, flags: flags)
                }
                for m in mods.reversed() { flags.remove(m.0); post(m.1, down: false, flags: flags) }
            }
            usleep(40_000)
        }
    }

    /// 文字を入力する。日本語入力（IME）がオンでも崩れないよう、クリップボード経由で貼り付ける。
    /// 改行のところでは Enter を送る（Windows 版と同じ動き）。クリップボードの中身は後で元に戻す。
    static func sendText(_ text: String) throws {
        try ensureAccess()
        let pb = NSPasteboard.general
        let saved: [[NSPasteboard.PasteboardType: Data]] = (pb.pasteboardItems ?? []).map { item in
            var d: [NSPasteboard.PasteboardType: Data] = [:]
            for t in item.types { if let v = item.data(forType: t) { d[t] = v } }
            return d
        }
        let vCode = layoutMaps().toCode["v"] ?? 9
        let lines = text.replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n")
        for (i, line) in lines.enumerated() {
            if !line.isEmpty {
                pb.clearContents()
                pb.setString(line, forType: .string)
                post(55, down: true, flags: .maskCommand)
                post(vCode, down: true, flags: .maskCommand)
                post(vCode, down: false, flags: .maskCommand)
                post(55, down: false, flags: [])
                usleep(120_000) // 貼り付けが処理されるのを待つ
            }
            if i < lines.count - 1 {
                post(36, down: true, flags: [])
                post(36, down: false, flags: [])
                usleep(40_000)
            }
        }
        // 相手のアプリが貼り付け終わってから元に戻す
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            pb.clearContents()
            if saved.isEmpty { return }
            let items: [NSPasteboardItem] = saved.map { d in
                let it = NSPasteboardItem()
                for (t, v) in d { it.setData(v, forType: t) }
                return it
            }
            pb.writeObjects(items)
        }
    }

    /// 設定画面の「キー記録」用: 押されたキーを "cmd+shift+s" のような名前にする
    static func comboName(_ e: NSEvent) -> String? {
        let code = CGKeyCode(e.keyCode)
        if [54, 55, 56, 57, 58, 59, 60, 61, 62, 63].contains(code) { return nil } // 修飾キー単体
        var name: String? = nil
        let preferred = ["enter", "esc", "tab", "space", "bs", "del", "ins", "home", "end", "pgup", "pgdn",
                         "up", "down", "left", "right", "eisu", "kana"]
        for n in preferred where special[n] == code { name = n; break }
        if name == nil {
            for (n, c) in special where c == code && n.hasPrefix("f") && n.count <= 3 { name = n; break }
        }
        if name == nil, code == 76 { name = "enter" } // テンキーの Enter
        if name == nil, let ch = layoutMaps().toChar[code], ch != "+" { name = String(ch) }
        guard let key = name else { return nil }
        var parts: [String] = []
        let f = e.modifierFlags
        if f.contains(.control) { parts.append("ctrl") }
        if f.contains(.option) { parts.append("alt") }
        if f.contains(.shift) { parts.append("shift") }
        if f.contains(.command) { parts.append("cmd") }
        parts.append(key)
        return parts.joined(separator: "+")
    }
}
