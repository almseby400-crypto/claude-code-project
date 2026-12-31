import Foundation

/// The keyboard's own word lists, most common first (from wordfreq, CC BY-SA 4.0). iOS's spelling service could freeze a keyboard for
/// seconds, so it is not used. Only ever called from the suggestion bar's own thread.
enum Words {
    private static var lists: [Bool: [(plain: String, word: String)]] = [:]
    private static let same: [Character: Character] = ["أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ة": "ه", "ى": "ي", "ؤ": "و", "ئ": "ي"]
    /// Hamza, taa marbuta and capitals do not have to be typed right to find the word.
    static func plain(_ s: String) -> String { String(s.lowercased().map { same[$0] ?? $0 }) }
    private static func list(_ arabic: Bool) -> [(plain: String, word: String)] {
        if let l = lists[arabic] { return l }
        guard let u = Bundle.main.url(forResource: arabic ? "words-ar" : "words-en", withExtension: "txt"), let t = try? String(contentsOf: u, encoding: .utf8) else { return [] }
        let l = t.split(separator: "\n").map { (plain: plain(String($0)), word: String($0)) }
        lists = [arabic: l]; return l               // one language at a time keeps memory small
    }
    static func starting(with typed: String, arabic: Bool) -> [String] {
        let p = plain(typed), up = typed.first?.isUppercase ?? false; var out: [String] = []
        for e in list(arabic) where e.plain.hasPrefix(p) && e.word != typed.lowercased() {
            let w = up ? e.word.prefix(1).uppercased() + e.word.dropFirst() : e.word
            if w != typed { out.append(w); if out.count == 3 { break } }
        }
        return out
    }
}
