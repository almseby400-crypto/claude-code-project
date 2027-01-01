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
        // nothing, or only one: the commonest words that begin most like this one, found in one pass
        if out.count < 2, let first = p.first {
            let t = Array(p); var best: [(n: Int, word: String)] = []
            for e in list(arabic) where e.plain.first == first && e.plain != p && !out.contains(e.word) {
                var n = 0; for c in e.plain { if n < t.count, c == t[n] { n += 1 } else { break } }
                if best.count < 2 || n > best[1].n { best.append((n, e.word)); best.sort { $0.n > $1.n }; if best.count > 2 { best.removeLast() } }
            }
            for b in best where out.count < 2 { out.append(b.word) }
        }
        return out
    }

    private static var after: [Bool: [String: [String]]] = [:]
    private static let usual: [Bool: [String]] = [true: ["في", "على", "من", "اللي", "مع", "بس", "ما", "إن", "عشان", "هذا"], false: ["the", "and", "to", "is", "in", "for", "with", "I", "that", "a"]]
    /// What often comes after the word just finished. A word that is not in the list gets common words, but not the same ones every time.
    static func next(after last: String, arabic: Bool) -> [String] {
        if after[arabic] == nil, let u = Bundle.main.url(forResource: arabic ? "next-ar" : "next-en", withExtension: "txt"), let t = try? String(contentsOf: u, encoding: .utf8) {
            var d: [String: [String]] = [:]
            for l in t.split(separator: "\n") { let w = l.split(separator: " ").map(String.init); if w.count > 1, d[plain(w[0])] == nil { var n: [String] = []; for x in w.dropFirst() where !n.contains(x) { n.append(x) }; d[plain(w[0])] = n } }
            after = [arabic: d]
        }
        let p = plain(last), pool = (usual[arabic] ?? []).filter { plain($0) != p }; var out = after[arabic]?[p] ?? []
        let start = p.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } % max(1, pool.count)
        for i in 0..<pool.count where out.count < 3 { let w = pool[(start + i * 3) % pool.count]; if !out.contains(w) { out.append(w) } }
        return out
    }
}
