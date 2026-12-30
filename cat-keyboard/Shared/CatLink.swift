import Foundation

/// Tells the floating cat which key was pressed. Keyboard and app are separate programs, so each press is one
/// system-wide signal with a fixed name. Signals carry no text and nothing is stored; the names are known in advance.
enum CatLink {
    static let prefix = "com.almseby.catkeyboard.k."
    static let rows: [[String]] = [
        ["ضصثقفغعهخحج", "qwertyuiop", "١٢٣٤٥٦٧٨٩٠", "1234567890", "[]{}#%^*+="],
        ["شسيبلاتنمكة", "asdfghjkl", "-/:؛()﷼&@\"", ";$", "_\\|~<>€£¥•"],
        ["ءظطذدزروى", "zxcvbnm", ".،؟!'", ",?"],
    ]
    static let extra: [String: String] = ["أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ئ": "ي", "ؤ": "و", "لا": "ل", "لأ": "ل", "لإ": "ل", "لآ": "ل"]

    struct Key { let label: String, slot: Int }
    /// name suffix -> what the cat does with it
    static let table: [String: Key] = {
        var t: [String: Key] = ["del": Key(label: "⌫", slot: 34), "ret": Key(label: "↵", slot: 35), "space": Key(label: "", slot: 33), "other": Key(label: "•", slot: 27)]
        for (r, sets) in rows.enumerated() {
            for s in sets { let n = s.count; for (i, c) in s.enumerated() { t[code(String(c))] = Key(label: String(c), slot: r * 11 + min(10, n < 6 ? 3 + i : i * 11 / n)) } }
        }
        for (k, base) in extra { if let b = t[code(base)] { t[code(k)] = Key(label: k, slot: b.slot) } }
        return t
    }()
    static func code(_ s: String) -> String { s.unicodeScalars.map { String($0.value, radix: 16) }.joined(separator: "_") }

    private static func post(_ n: String) {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName((prefix + n) as CFString), nil, nil, true)
    }
    static func pressed(_ s: String) {
        let n = ["⌫": "del", "↵": "ret", " ": "space"][s] ?? code(s.lowercased())
        post(table[n] == nil ? "other" : n)
    }
    /// Finger cell on a 5 x 3 grid over the keyboard.
    static func finger(_ cell: Int) { post("m\(cell)") }
    static var allNames: [String] { Array(table.keys) + (0..<15).map { "m\($0)" } }
}
