import UIKit
import notify

/// What the user chose, in the app or on the keyboard.
struct Settings: Equatable {
    enum Style: Int { case small = 0, floating = 1 }
    var cat = 0, style = Style.small, color = 0, size = 1
    static let sizes = [CGSize(width: 55, height: 49), CGSize(width: 95, height: 85), CGSize(width: 140, height: 126)]
    /// Height the keyboard needs above its usual 52 pt suggestion row so that the cat does not cover the letters.
    var extra: CGFloat { style == .small ? max(0, Settings.sizes[size].height + 3 - 52) : 0 }

    static func load() -> Settings {
        let d = UserDefaults.standard
        return Settings(cat: min(1, max(0, d.integer(forKey: "cat"))), style: Style(rawValue: d.integer(forKey: "style")) ?? .small, color: min(Theme.all.count - 1, max(0, d.integer(forKey: "color"))), size: min(2, max(0, d.object(forKey: "size") as? Int ?? 1)))
    }
    func save() { let d = UserDefaults.standard; d.set(cat, forKey: "cat"); d.set(style.rawValue, forKey: "style"); d.set(color, forKey: "color"); d.set(size, forKey: "size") }

    /// Everything in one number, so that a choice can never arrive half old and half new.
    var code: Int { cat | style.rawValue << 1 | color << 2 | size << 5 }
    static let codes = (0..<128).filter { ($0 >> 2) & 7 < Theme.all.count && $0 >> 5 < 3 }
    init(cat: Int = 0, style: Style = .small, color: Int = 0, size: Int = 1) { self.cat = cat; self.style = style; self.color = color; self.size = size }
    init(code c: Int) { self.init(cat: c & 1, style: Style(rawValue: (c >> 1) & 1) ?? .small, color: min(Theme.all.count - 1, (c >> 2) & 7), size: min(2, (c >> 5) & 3)) }
}

/// Keeps the app and the keyboard on the same choices. They are separate programs and the keyboard has no full access, so the
/// latest choice sits, with the time it was made, in the number iOS lets a system-wide notification carry. Whoever is behind catches up,
/// even when the other one is asleep in the background. Where iOS refuses that, the app answers the keyboard's hello with a plain signal.
enum Share {
    private static let name = "com.almseby.catkeyboard.settings"
    private static var token: Int32 = -1, listeners: [(Settings) -> Void] = []
    private(set) static var blocked = false
    private static var mine: UInt64 {
        get { UInt64(max(0, UserDefaults.standard.integer(forKey: "stamp"))) }
        set { UserDefaults.standard.set(Int(newValue), forKey: "stamp") }
    }
    static func begin(app: Bool, _ f: @escaping (Settings) -> Void) {
        listeners.append(f)                       // iOS may keep several keyboards alive in one process; all of them must hear
        if listeners.count > 1 { check(); return }
        if notify_register_dispatch(name, &token, DispatchQueue.main, { _ in check() }) != 0 { blocked = true }
        DispatchQueue.main.async { if app { CatLink.listen(["hello"]) { _ in CatLink.post("set.\(Settings.load().code)") } }
        else { CatLink.listen(Settings.codes.map { "set.\($0)" }) { n in if blocked, let c = Int(n.dropFirst(4)) { take(Settings(code: c)) } } } }
        check()
    }
    private static func take(_ s: Settings) { s.save(); listeners.forEach { $0(s) } }
    /// Compares notes; called whenever the app or the keyboard comes to the front.
    static func check() {
        var raw: UInt64 = 0
        if token < 0 || notify_get_state(token, &raw) != 0 { blocked = true; return }
        if raw >> 16 > mine { mine = raw >> 16; take(Settings(code: Int(raw & 0xffff))) }
        else if raw >> 16 < mine { push() }
    }
    static func publish(_ s: Settings) {
        s.save(); mine = max(UInt64(Date().timeIntervalSince1970 * 1000), mine + 1); push(); CatLink.post("set.\(s.code)")
    }
    private static func push() {
        guard token >= 0 else { return }
        if notify_set_state(token, mine << 16 | UInt64(Settings.load().code)) != 0 { blocked = true }
        notify_post(name)
    }
}

/// Colours of the little keyboard in front of the cat. The iPhone keyboard itself always keeps Apple's look.
struct Theme {
    var name: String, swatch: UIColor
    static let all = [Theme(name: "الأصلي", swatch: UIColor(hex: 0x2c2f38)), Theme(name: "وردي", swatch: UIColor(hex: 0xf3a3bf)), Theme(name: "سماوي", swatch: UIColor(hex: 0x8cc0ec)), Theme(name: "بنفسجي", swatch: UIColor(hex: 0xb69fe8)), Theme(name: "نعناعي", swatch: UIColor(hex: 0x8ad2b2))]
}
