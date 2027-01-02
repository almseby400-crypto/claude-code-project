import UIKit

/// What the user chose, in the app or on the keyboard.
struct Settings: Equatable {
    enum Style: Int { case small = 0, floating = 1 }
    var cat = 0, style = Style.small, color = 0, size = 1
    /// His temper scrambles the typing (see CatBrain.wild).
    var wild = true
    static let sizes = [CGSize(width: 55, height: 49), CGSize(width: 95, height: 85), CGSize(width: 140, height: 126)]
    /// Bigger on an iPad, where the keys are too.
    static let padSizes = [CGSize(width: 80, height: 72), CGSize(width: 112, height: 100), CGSize(width: 150, height: 135)]
    var padExtra: CGFloat { style == .small ? max(0, Settings.padSizes[size].height + 3 - 52) : 0 }
    /// Height the keyboard needs above its usual 52 pt suggestion row so that the cat does not cover the letters.
    var extra: CGFloat { style == .small ? max(0, Settings.sizes[size].height + 3 - 52) : 0 }

    static func load() -> Settings {
        let d = UserDefaults.standard
        return Settings(cat: min(1, max(0, d.integer(forKey: "cat"))), style: Style(rawValue: d.integer(forKey: "style")) ?? .small, color: min(Theme.all.count - 1, max(0, d.integer(forKey: "color"))), size: min(2, max(0, d.object(forKey: "size") as? Int ?? 1)), wild: !d.bool(forKey: "calm"))
    }
    func save() { let d = UserDefaults.standard; d.set(cat, forKey: "cat"); d.set(style.rawValue, forKey: "style"); d.set(color, forKey: "color"); d.set(size, forKey: "size"); d.set(!wild, forKey: "calm") }

    /// Everything in one number, so that a choice can never arrive half old and half new.
    var code: Int { cat | style.rawValue << 1 | color << 2 | size << 5 | (wild ? 0 : 128) }
    static let codes = (0..<256).filter { ($0 >> 2) & 7 < Theme.all.count && ($0 >> 5) & 3 < 3 }
    init(cat: Int = 0, style: Style = .small, color: Int = 0, size: Int = 1, wild: Bool = true) { self.cat = cat; self.style = style; self.color = color; self.size = size; self.wild = wild }
    init(code c: Int) { self.init(cat: c & 1, style: Style(rawValue: (c >> 1) & 1) ?? .small, color: min(Theme.all.count - 1, (c >> 2) & 7), size: min(2, (c >> 5) & 3), wild: c & 128 == 0) }
}

/// Colours of the little keyboard in front of the cat. The iPhone keyboard itself always keeps Apple's look.
struct Theme {
    var name: String, swatch: UIColor
    static let all = [Theme(name: "الأصلي", swatch: UIColor(hex: 0x2c2f38)), Theme(name: "وردي", swatch: UIColor(hex: 0xf3a3bf)), Theme(name: "سماوي", swatch: UIColor(hex: 0x8cc0ec)), Theme(name: "بنفسجي", swatch: UIColor(hex: 0xb69fe8)), Theme(name: "نعناعي", swatch: UIColor(hex: 0x8ad2b2))]
}
