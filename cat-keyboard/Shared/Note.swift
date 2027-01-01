import Foundation

/// How the app and the keyboard tell each other what was chosen. On a real iPhone a keyboard without full access is cut off from its own app:
/// no shared storage, no signals. What it may always do is read and write the text field it is typing in. So the app's own try-out field starts
/// with a few characters that show nothing on screen and carry the choices, and the keyboard answers in the same way. Only that field has them.
enum Note {
    private static let start: Unicode.Scalar = "\u{2060}", zero: Unicode.Scalar = "\u{2061}", one: Unicode.Scalar = "\u{2064}", answer: Unicode.Scalar = "\u{2062}", end: Unicode.Scalar = "\u{2063}"
    private static func bits(_ n: Int, _ count: Int) -> String { var s = String.UnicodeScalarView(); for i in 0..<count { s.append((n >> i) & 1 == 1 ? one : zero) }; return String(s) }
    private static func find(_ t: String, _ mark: Unicode.Scalar, _ count: Int) -> Int? {
        let u = Array(t.unicodeScalars)
        guard let i = u.lastIndex(of: mark), u.count > i + count + 1, u[i + count + 1] == end else { return nil }
        var n = 0
        for k in 0..<count { let c = u[i + 1 + k]; if c == one { n |= 1 << k } else if c != zero { return nil } }
        return n
    }
    /// From the app: the choices, and a number that goes up with every change.
    static func tag(_ code: Int, _ turn: Int) -> String { String(start) + bits(code & 127 | (turn & 255) << 7, 15) + String(end) }
    static func tag(in t: String) -> Int? { find(t, start, 15) }
    /// From the keyboard: what it is set to now.
    static func message(_ code: Int) -> String { String(answer) + bits(code, 7) + String(end) }
    static func message(in t: String) -> Int? { find(t, answer, 7) }
    static func clean(_ t: String) -> String { var s = String.UnicodeScalarView(); for c in t.unicodeScalars where !(0x2060...0x2064).contains(c.value) { s.append(c) }; return String(s) }
}
