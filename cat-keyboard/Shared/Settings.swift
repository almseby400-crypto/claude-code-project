import UIKit

/// Choices made in the app. The keyboard is a separate program without full access, so it cannot read the app's storage:
/// whenever it opens it says hello, and the app, if it is on screen, answers with the current choices, which the keyboard then remembers.
struct Settings: Equatable {
    enum Style: Int { case small = 0, floating = 1 }
    var cat = 0, style = Style.small, color = 0

    static func load() -> Settings {
        let d = UserDefaults.standard
        return Settings(cat: min(1, max(0, d.integer(forKey: "cat"))), style: Style(rawValue: d.integer(forKey: "style")) ?? .small, color: min(Theme.all.count - 1, max(0, d.integer(forKey: "color"))))
    }
    func save() { let d = UserDefaults.standard; d.set(cat, forKey: "cat"); d.set(style.rawValue, forKey: "style"); d.set(color, forKey: "color") }

    static let hello = "hello"
    var signals: [String] { ["set.cat\(cat)", "set.style\(style.rawValue)", "set.color\(color)"] }
    static var allSignals: [String] { (0..<2).map { "set.cat\($0)" } + (0..<2).map { "set.style\($0)" } + Theme.all.indices.map { "set.color\($0)" } }
    mutating func apply(_ n: String) {
        guard let v = n.last.flatMap({ Int(String($0)) }) else { return }
        if n.hasPrefix("set.cat") { cat = v } else if n.hasPrefix("set.style") { style = Style(rawValue: v) ?? .small } else if n.hasPrefix("set.color") { color = min(v, Theme.all.count - 1) }
    }
}

/// `nil` colours mean the iPhone's own look, dark or light.
struct Theme {
    var name: String, back: UIColor?, key: UIColor?, ink: UIColor?, accent: UIColor?
    static let all = [
        Theme(name: "الأصلي", back: nil, key: nil, ink: nil, accent: nil),
        Theme(name: "وردي", back: UIColor(hex: 0xf8cfdc), key: UIColor(hex: 0xfff4f8), ink: UIColor(hex: 0x5a1f35), accent: UIColor(hex: 0xf08fb0)),
        Theme(name: "سماوي", back: UIColor(hex: 0xc9e0f6), key: UIColor(hex: 0xf4faff), ink: UIColor(hex: 0x173a5c), accent: UIColor(hex: 0x86bdee)),
        Theme(name: "بنفسجي", back: UIColor(hex: 0xd9cdf2), key: UIColor(hex: 0xfaf7ff), ink: UIColor(hex: 0x3a2a63), accent: UIColor(hex: 0xb49ae6)),
        Theme(name: "نعناعي", back: UIColor(hex: 0xc6e9d9), key: UIColor(hex: 0xf4fdf9), ink: UIColor(hex: 0x164a35), accent: UIColor(hex: 0x7fcfae)),
    ]
}
