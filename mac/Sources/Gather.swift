// 開いているウィンドウを1つのモニターに集める（アクセシビリティ API を使用）
import AppKit
import ApplicationServices

enum WindowGather {
    /// 画面の作業領域（メニューバーと Dock を除く）を、AX と同じ左上原点の座標で返す
    static func workAreas() -> [CGRect] {
        guard let primary = NSScreen.screens.first else { return [] }
        let h = primary.frame.height
        return NSScreen.screens.map { s in
            let v = s.visibleFrame
            return CGRect(x: v.minX, y: h - v.maxY, width: v.width, height: v.height)
        }
    }

    /// target: 空 / "primary" = メインディスプレイ、数字 = その番号（1 = メイン、以降は接続順）
    static func pickTarget(_ areas: [CGRect], _ target: String) throws -> Int {
        let t = target.trimmingCharacters(in: .whitespaces).lowercased()
        if let n = Int(t), n >= 1 {
            if n <= areas.count { return n - 1 }
            throw DeckError("モニター \(n) が見つかりません（接続数: \(areas.count)）")
        }
        return 0
    }

    static func attr<T>(_ el: AXUIElement, _ name: String) -> T? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success else { return nil }
        return v as? T
    }

    static func point(_ el: AXUIElement) -> CGPoint? {
        guard let v: AXValue = attr(el, kAXPositionAttribute) else { return nil }
        var p = CGPoint.zero
        return AXValueGetValue(v, .cgPoint, &p) ? p : nil
    }

    static func size(_ el: AXUIElement) -> CGSize? {
        guard let v: AXValue = attr(el, kAXSizeAttribute) else { return nil }
        var s = CGSize.zero
        return AXValueGetValue(v, .cgSize, &s) ? s : nil
    }

    @discardableResult
    static func setPoint(_ el: AXUIElement, _ p: CGPoint) -> Bool {
        var p = p
        guard let v = AXValueCreate(.cgPoint, &p) else { return false }
        return AXUIElementSetAttributeValue(el, kAXPositionAttribute as CFString, v) == .success
    }

    @discardableResult
    static func setSize(_ el: AXUIElement, _ s: CGSize) -> Bool {
        var s = s
        guard let v = AXValueCreate(.cgSize, &s) else { return false }
        return AXUIElementSetAttributeValue(el, kAXSizeAttribute as CFString, v) == .success
    }

    static func screenIndex(_ areas: [CGRect], _ r: CGRect) -> Int? {
        let c = CGPoint(x: r.midX, y: r.midY)
        if let i = areas.firstIndex(where: { $0.contains(c) }) { return i }
        // 中心がどの画面にも無いときは、いちばん重なっている画面
        var best: Int? = nil, bestArea: CGFloat = 0
        for (i, a) in areas.enumerated() {
            let x = a.intersection(r)
            if !x.isNull, x.width * x.height > bestArea { bestArea = x.width * x.height; best = i }
        }
        return best
    }

    /// 戻り値: (移動できた数, 移動できなかった数)。アクセシビリティ API を使うのでメインスレッド以外で呼ぶ
    static func run(target: String, areas: [CGRect], apps: [pid_t]) throws -> (Int, Int) {
        guard !areas.isEmpty else { return (0, 0) }
        let destIndex = try pickTarget(areas, target)
        let dest = areas[destIndex]
        var moved = 0, failed = 0

        for pid in apps {
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 1.0)
            guard let windows: [AXUIElement] = attr(app, kAXWindowsAttribute) else { continue }
            for w in windows {
                guard let sub: String = attr(w, kAXSubroleAttribute), sub == kAXStandardWindowSubrole as String else { continue }
                if let fs: Bool = attr(w, "AXFullScreen"), fs { continue } // フルスクリーンは専用の操作スペースなので触らない
                guard let p = point(w), let s = size(w) else { continue }
                let r = CGRect(origin: p, size: s)
                guard let srcIndex = screenIndex(areas, r), srcIndex != destIndex else { continue }
                let src = areas[srcIndex]
                let minimized: Bool = attr(w, kAXMinimizedAttribute) ?? false

                // 画面いっぱいに広げていたウィンドウは、移動先でも画面いっぱいにする
                let filled = abs(r.width - src.width) < 24 && abs(r.height - src.height) < 24
                var nw = min(r.width, dest.width), nh = min(r.height, dest.height)
                var nx = dest.minX + (r.minX - src.minX)
                var ny = dest.minY + (r.minY - src.minY)
                if filled { nw = dest.width; nh = dest.height; nx = dest.minX; ny = dest.minY }
                nx = max(dest.minX, min(nx, dest.maxX - nw))
                ny = max(dest.minY, min(ny, dest.maxY - nh))

                // 大きい画面から小さい画面へ移すときに備えて、位置→大きさ→位置の順に設定
                setPoint(w, CGPoint(x: nx, y: ny))
                if nw != r.width || nh != r.height { setSize(w, CGSize(width: nw, height: nh)) }
                setPoint(w, CGPoint(x: nx, y: ny))

                if minimized { continue } // 最小化中のものは結果を数えない（戻したときに移動先に出る）
                if let np = point(w), let ns = size(w),
                   screenIndex(areas, CGRect(origin: np, size: ns)) == destIndex { moved += 1 } else { failed += 1 }
            }
        }
        return (moved, failed)
    }
}
