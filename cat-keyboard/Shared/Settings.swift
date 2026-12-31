import UIKit

/// Choices made in the app. The keyboard is a separate program without full access, so it cannot read the app's storage:
/// whenever it opens it says hello, and the app, if it is on screen, answers with the current choices, which the keyboard then remembers.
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

    static let hello = "hello"
    var signals: [String] { ["set.cat\(cat)", "set.style\(style.rawValue)", "set.color\(color)", "set.size\(size)"] }
    static var allSignals: [String] { (0..<2).map { "set.cat\($0)" } + (0..<2).map { "set.style\($0)" } + Theme.all.indices.map { "set.color\($0)" } + (0..<3).map { "set.size\($0)" } }
    mutating func apply(_ n: String) {
        guard let v = n.last.flatMap({ Int(String($0)) }) else { return }
        if n.hasPrefix("set.cat") { cat = v } else if n.hasPrefix("set.style") { style = Style(rawValue: v) ?? .small } else if n.hasPrefix("set.color") { color = min(v, Theme.all.count - 1) } else if n.hasPrefix("set.size") { size = min(v, 2) }
    }
}

/// Colours of the little keyboard in front of the cat. The iPhone keyboard itself always keeps Apple's look.
struct Theme {
    var name: String, swatch: UIColor
    static let all = [Theme(name: "الأصلي", swatch: UIColor(hex: 0x2c2f38)), Theme(name: "وردي", swatch: UIColor(hex: 0xf3a3bf)), Theme(name: "سماوي", swatch: UIColor(hex: 0x8cc0ec)), Theme(name: "بنفسجي", swatch: UIColor(hex: 0xb69fe8)), Theme(name: "نعناعي", swatch: UIColor(hex: 0x8ad2b2))]
}
