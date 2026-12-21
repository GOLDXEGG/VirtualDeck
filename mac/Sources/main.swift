// 起動処理・ボタンの動作・ログイン時の自動起動
import AppKit
import ServiceManagement

enum Actions {
    /// 引数の文字列を、"…" でくくった部分を1つとして分ける
    static func splitArgs(_ s: String) -> [String] {
        var out: [String] = [], cur = "", quoted = false, has = false
        for ch in s {
            if ch == "\"" { quoted.toggle(); has = true; continue }
            if ch == " " && !quoted { if has || !cur.isEmpty { out.append(cur) }; cur = ""; has = false; continue }
            cur.append(ch)
        }
        if has || !cur.isEmpty { out.append(cur) }
        return out
    }

    static func launch(_ exe: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        p.currentDirectoryURL = URL(fileURLWithPath: NSHomeDirectory())
        try p.run()
    }

    /// アプリ・ファイルを開く。アプリ名だけ（"Safari"）でも、パスでも、コマンド名でもよい
    static func run(_ target: String, _ argString: String) throws {
        let args = splitArgs(DeckUtil.expand(argString))
        let t = DeckUtil.unquote(DeckUtil.expand(target))
        if t.isEmpty { throw DeckError("対象が空です") }
        if let url = URL(string: t), let scheme = url.scheme, scheme.count > 1, !t.hasPrefix("/") {
            NSWorkspace.shared.open(url)  // "x-apple.systempreferences:" などの URL もそのまま開く
            return
        }
        guard let path = DeckUtil.resolveRun(t) else { throw DeckError("見つかりません: " + t) }
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: path, isDirectory: &isDir)
        let isApp = path.hasSuffix(".app")
        if !isApp && !isDir.boolValue && FileManager.default.isExecutableFile(atPath: path)
            && !["sh", "command", "zsh", "py", "rb", "pl"].contains((path as NSString).pathExtension) {
            try launch(path, args)             // 実行ファイルは直接起動
            return
        }
        if args.isEmpty {
            NSWorkspace.shared.open(URL(fileURLWithPath: path))
        } else if isApp {
            try launch("/usr/bin/open", ["-a", path, "--args"] + args)
        } else {
            try launch("/usr/bin/open", [path])
        }
    }

    static func openURL(_ target: String) throws {
        let t = DeckUtil.expand(target).trimmingCharacters(in: .whitespaces)
        guard let u = URL(string: t), u.scheme != nil else { throw DeckError("URL の書式が正しくありません: " + t) }
        NSWorkspace.shared.open(u)
    }

    static func openFolder(_ target: String) throws {
        let t = DeckUtil.unquote(DeckUtil.expand(target))
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: t, isDirectory: &isDir) else { throw DeckError("見つかりません: " + t) }
        NSWorkspace.shared.open(URL(fileURLWithPath: t, isDirectory: isDir.boolValue))
    }

    /// コマンドを裏で実行（ウィンドウなし）。zsh で実行するので、パイプや && も使える
    static func shell(_ target: String, _ args: String) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["-c", target + (args.isEmpty ? "" : " " + args)]
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin")
        p.environment = env
        p.currentDirectoryURL = URL(fileURLWithPath: NSHomeDirectory())
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
    }
}

/// ログイン時の自動起動（システム設定の「ログイン項目」に VirtualDeck として登録される）
enum Startup {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) throws {
        if on {
            try SMAppService.mainApp.register()
            if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var deck: DeckController!

    func applicationDidFinishLaunching(_ n: Notification) {
        buildMainMenu()
        deck = DeckController()
        if CommandLine.arguments.contains("--settings") { deck.openSettings() }
    }

    /// Finder などからもう一度開かれたら設定画面を出す
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        deck.openSettings()
        return false
    }

    func applicationWillTerminate(_ n: Notification) { deck?.shutdown() }

    /// メニューバーに出ないアプリでも、設定画面でコピー＆ペーストなどのショートカットが効くようにする
    func buildMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "VirtualDeck を終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: "編集")
        edit.addItem(withTitle: "取り消す", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "やり直す", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "カット", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "コピー", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "ペースト", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "すべてを選択", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)

        let winItem = NSMenuItem()
        let win = NSMenu(title: "ウインドウ")
        win.addItem(withTitle: "閉じる", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        winItem.submenu = win
        main.addItem(winItem)
        NSApp.mainMenu = main
    }
}

// ---- 起動 ----
// VirtualDeck --login on/off ：ログイン時に自動で起動の登録だけして終わる（メニューの項目と同じ。uninstall.sh が使う）
if let i = CommandLine.arguments.firstIndex(of: "--login"), i + 1 < CommandLine.arguments.count {
    do { try Startup.set(CommandLine.arguments[i + 1] == "on") } catch { print("失敗: \(error.localizedDescription)") }
    print("--login の結果: ログイン時に自動で起動は" + (Startup.isEnabled ? "オン" : "オフ"))
    exit(0)
}

// 2つ目は起動しない（すでに動いているほうに設定画面を出させる）
let me = NSRunningApplication.current
if let bid = Bundle.main.bundleIdentifier,
   let other = NSRunningApplication.runningApplications(withBundleIdentifier: bid).first(where: { $0 != me }) {
    other.activate()
    exit(0)
}

/// 予期しないエラーは error.log（設定フォルダ）に残して、アプリは続行する
enum ErrorLog {
    static var url: URL { DeckUtil.baseDir.appendingPathComponent("error.log") }

    static func write(_ text: String) {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let entry = f.string(from: Date()) + "\n" + text + "\n\n"
        guard let data = entry.data(using: .utf8) else { return }
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile(); h.write(data); try? h.close()
        } else {
            try? data.write(to: url)
        }
    }

    static func describe(_ e: NSException) -> String {
        "\(e.name.rawValue): \(e.reason ?? "")\n" + e.callStackSymbols.joined(separator: "\n")
    }
}

final class DeckApplication: NSApplication {
    // イベント処理中に起きた例外はここに来る（既定では記録して続行するだけなので、ログに残して知らせる）
    override func reportException(_ e: NSException) {
        ErrorLog.write(ErrorLog.describe(e))
        Toast.show("VirtualDeck: エラーが発生しました", (e.reason ?? e.name.rawValue) + "\n詳細は設定フォルダの error.log に記録しました。", error: true)
    }
}

// 受け止めきれずに終了する例外も、終了前に記録だけはしておく
NSSetUncaughtExceptionHandler { e in ErrorLog.write("（終了）" + ErrorLog.describe(e)) }


let app = DeckApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // Dock に出さない（メニューバーに常駐）
app.run()
