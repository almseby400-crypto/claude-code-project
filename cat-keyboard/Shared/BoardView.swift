import UIKit

protocol BoardDelegate: AnyObject {
    func insert(_ s: String)
    func deleteBackward()
    func moveCursor(_ n: Int)
    func nextKeyboard()
    func hideKeyboard()
    var textBefore: String { get }
}

enum KeyKind: Hashable { case char(String), delete, shift, space, ret, letters, numbers, symbols, emoji, globe, language, tabs, tab, hide }

/// `fixed` is a width in points on a 390 pt wide phone; without it a letter takes one column.
struct Key {
    var kind: KeyKind, label: String, fixed: CGFloat?, alts: [String]
    /// On an iPad: width in letters, what shift gives, and which lower corner the sign sits in (-1 left, 1 right).
    var span: CGFloat = 1, up: String?, side = 0
    init(_ k: KeyKind, _ l: String, fixed: CGFloat? = nil, alts: [String] = []) { kind = k; label = l; self.fixed = fixed; self.alts = alts }
    static func ch(_ s: String, _ alts: [String] = []) -> Key { Key(.char(s), s, alts: alts) }
    static func pad(_ k: KeyKind, _ span: CGFloat, _ side: Int = 0) -> Key { pad(k, "", span, side) }
    static func pad(_ k: KeyKind, _ l: String, _ span: CGFloat, _ side: Int = 0, alts: [String] = []) -> Key { var n = Key(k, l, alts: alts); n.span = span; n.side = side; return n }
    /// A vowel sign needs a dotted circle to sit on.
    static func shown(_ s: String) -> String { if let u = s.unicodeScalars.first?.value, s.unicodeScalars.count == 1, (0x64B...0x652).contains(u) { return "\u{25CC}" + s }; return s }
    /// Two signs on one key, as on a computer: the lower one, and the upper one with shift or a long press.
    static func two(_ low: String, _ up: String, _ more: [String] = []) -> Key { var n = Key.ch(low, [up] + more); n.up = up; return n }
}

/// The iPhone's own key symbols, kept ready. They are fetched ahead on another thread, so the first tap on EN or shift never waits for them.
enum Symbols {
    private static let lock = NSLock()
    private static var kept: [String: UIImage] = [:]
    private static let size: CGFloat = BoardView.isPad ? 22 : 19
    static func get(_ n: String) -> UIImage? {
        lock.lock(); let k = kept[n]; lock.unlock(); if let k = k { return k }
        guard let i = UIImage(systemName: n, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .regular)) else { return nil }
        lock.lock(); kept[n] = i; lock.unlock(); return i
    }
    static func warm() { DispatchQueue.global(qos: .userInitiated).async { for n in ["shift", "shift.fill", "capslock.fill", "delete.left", "delete.right", "return", "return.right", "face.smiling", "globe", "arrow.right.to.line", "arrow.left.to.line", "keyboard.chevron.compact.down"] { _ = get(n) } } }
}

extension Array { subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil } }

final class KeyCap: UIView {
    private(set) var key: Key
    let label = UILabel(), icon = UIImageView(), corner = UILabel()
    private let pad: PadShape?
    init(_ k: Key, arabic: Bool, landscape: Bool, pad: PadShape?) {
        self.pad = pad
        key = k; super.init(frame: .zero)
        isUserInteractionEnabled = false; layer.cornerRadius = 8.5; layer.cornerCurve = .continuous
        var small = true; if case .char = k.kind { small = false }
        label.textAlignment = .center; label.adjustsFontSizeToFitWidth = true; label.minimumScaleFactor = 0.5; label.text = k.label
        label.font = .systemFont(ofSize: small ? 17 : landscape ? 21 : 25)
        if let p = pad { label.font = .systemFont(ofSize: p.key * (k.up != nil ? 0.28 : small ? 0.24 : 0.36)); if let u = k.up { corner.text = Key.shown(u); corner.font = label.font; corner.textAlignment = .center } }
        icon.contentMode = .center
        let names: [KeyKind: [String]] = [.delete: [arabic ? "delete.right" : "delete.left"], .shift: ["shift"], .ret: arabic ? ["return.right", "arrow.turn.down.right"] : ["return"], .globe: ["globe"], .emoji: ["face.smiling"], .tab: [arabic ? "arrow.left.to.line" : "arrow.right.to.line"], .hide: ["keyboard.chevron.compact.down"]]
        if let list = names[k.kind] {
            icon.image = list.lazy.compactMap { Symbols.get($0) }.first; label.text = nil
        }
        if k.kind == .language && pad == nil { label.font = .systemFont(ofSize: 16, weight: .medium) }
        if k.kind == .space { label.text = nil; corner.text = arabic ? "ع" : "EN"; corner.font = .systemFont(ofSize: 13); corner.textAlignment = .right }
        addSubview(label); addSubview(icon); addSubview(corner)
        isAccessibilityElement = true; accessibilityTraits = .keyboardKey
        let spoken: [KeyKind: String] = [.delete: "حذف", .shift: "شفت", .ret: "سطر جديد", .globe: "الكيبورد التالي", .space: "مسافة", .emoji: "إيموجي", .language: "تغيير اللغة", .tab: "تاب", .hide: "إخفاء الكيبورد"]
        accessibilityLabel = spoken[k.kind] ?? k.label
    }
    required init?(coder: NSCoder) { fatalError() }
    /// Capital or small, without building the key again.
    func setCase(_ up: Bool) { guard case .char(let s) = key.kind else { return }; let t = up ? s.uppercased() : s.lowercased(); if t != s { key.kind = .char(t); key.label = t; label.text = t; accessibilityLabel = t } }
    override func layoutSubviews() { super.layoutSubviews(); layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: 8.5).cgPath; label.frame = bounds.insetBy(dx: 1, dy: 0); icon.frame = bounds; corner.frame = CGRect(x: 0, y: bounds.height - 19, width: bounds.width - 6, height: 17)
        if key.up != nil { let h = bounds.height * 0.44, m = bounds.height * 0.06; corner.frame = CGRect(x: 0, y: m, width: bounds.width, height: h); label.frame = CGRect(x: 1, y: bounds.height - m - h, width: bounds.width - 2, height: h) }
        if pad != nil, key.side != 0 {      // in the lower corner, as on Apple's
            label.textAlignment = key.side < 0 ? .left : .right; icon.contentMode = key.side < 0 ? .bottomLeft : .bottomRight
            let m = max(8, bounds.width * 0.1), r = bounds.inset(by: UIEdgeInsets(top: bounds.height * 0.5, left: m, bottom: bounds.height * 0.1, right: m)); label.frame = r; icon.frame = r
        }
    }
}

/// A keyboard laid out like the iPhone's own. Measurements come from a screenshot of it at 390 pt.
final class BoardView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    enum Page { case letters, numbers, symbols, emoji }
    weak var delegate: BoardDelegate?
    let mini = MiniCat()
    private let bubble = UIView(), bar = SuggestionBar()
    private(set) var settings = Settings()
    /// The user chose something here on the keyboard.
    var changed: ((Settings) -> Void)?
    private var panel: CatPanel?
    private var caps: [[KeyCap]] = [], arabic = UserDefaults.standard.object(forKey: "arabic") as? Bool ?? true
    private var page = Page.letters, shift = 0, byHand = false, lastShift = 0.0, lastSpace = 0.0, dark = false, builtShape: CGFloat = 0, cell = -1
    private var emojiGrid: UICollectionView?
    var showsGlobe = false { didSet { if oldValue != showsGlobe { rebuild() } } }

    private final class Press { var cap: KeyCap?; var timer: Timer?; var alts: [UILabel] = []; var pick = 0; var choosing = false; var startX: CGFloat = 0; var cursorX: CGFloat?; var slid = false; var done = false; var typed = false; var began = 0.0 }
    private var presses: [UITouch: Press] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame); Symbols.warm()
        isMultipleTouchEnabled = true; backgroundColor = .clear; semanticContentAttribute = .forceLeftToRight
        bar.choose = { [weak self] w in self?.complete(w) }; addSubview(bar); addSubview(mini); mini.dragging = { [weak self] in self?.placeWords(moving: true) }; mini.moved = { [weak self] in self?.setNeedsLayout() }; mini.held = { [weak self] in self?.showPanel() }
        mini.swapped = { [weak self] in guard let self = self else { return }; var s = self.settings; s.cat = 1 - s.cat; self.choose(s) }
        mini.brain.onRage = { [weak self] k in self?.rage(k) }
        bubble.isHidden = true; bubble.isUserInteractionEnabled = false; bubble.layer.cornerRadius = 11; bubble.layer.cornerCurve = .continuous
        bubble.layer.shadowOpacity = 0.3; bubble.layer.shadowRadius = 5; bubble.layer.shadowOffset = CGSize(width: 0, height: 2)
        rebuild()
    }
    required init?(coder: NSCoder) { fatalError() }

    func use(_ s: Settings) {
        settings = s; if mini.brain.kind != s.cat { mini.brain.setKind(s.cat) }
        mini.brain.wild = s.wild && !quiet; mini.brain.board = s.color; mini.isHidden = s.style != .small; mini.size = catSize; paint(); setNeedsLayout()
    }

    /// E-mail, web addresses and numbers are never scrambled.
    private var quiet = false { didSet { mini.brain.wild = settings.wild && !quiet } }
    private func choose(_ s: Settings) { use(s); changed?(s) }
    private func showPanel() {
        guard panel == nil else { return }
        let p = CatPanel(settings, dark: dark, change: { [weak self] s in self?.choose(s) }, close: { [weak self] in self?.panel?.removeFromSuperview(); self?.panel = nil; self?.rebuild() })
        panel = p; rebuild()
    }
    var isChoosing: Bool { panel != nil }
    func toggleChoices() { if panel == nil { showPanel() } else { panel?.removeFromSuperview(); panel = nil; rebuild() } }
    /// A new text field: e-mail and web addresses start in English, number fields with the numbers. The user's own language choice stays as it was.
    func open(for type: UIKeyboardType) {
        let saved = UserDefaults.standard.object(forKey: "arabic") as? Bool ?? true, latin: [UIKeyboardType] = [.emailAddress, .URL, .asciiCapable, .twitter], digits: [UIKeyboardType] = [.numberPad, .decimalPad, .phonePad, .numbersAndPunctuation, .asciiCapableNumberPad]
        quiet = latin.contains(type) || digits.contains(type); arabic = saved && !latin.contains(type); page = digits.contains(type) ? .numbers : .letters; shift = 0; panel?.removeFromSuperview(); panel = nil
        rebuild(); reread()
    }

    static let isPad = UIDevice.current.userInterfaceIdiom == .pad
    /// Nil on an iPhone, and for the small floating keyboard of an iPad, which is as wide as an iPhone's.
    static func shape(_ width: CGFloat) -> PadShape? { isPad && width > 600 ? PadShape(width: width, screen: UIScreen.main.bounds.size) : nil }
    static func height(width: CGFloat, _ s: Settings) -> CGFloat { if let p = shape(width) { return 52 + s.padExtra + p.keys }; return width > 500 ? 194 : 262 + s.extra }
    private var pad: PadShape? { BoardView.shape(bounds.width) }
    private var wide: Bool { bounds.width > 500 && pad == nil }
    /// Changes whenever the keys must be made anew.
    private var shape: CGFloat { pad.map { $0.key * 10_000 + $0.width } ?? (wide ? 1 : 0) }
    private var catSize: CGSize { pad != nil ? Settings.padSizes[settings.size] : Settings.sizes[wide ? 0 : settings.size] }
    private var extra: CGFloat { pad != nil ? settings.padExtra : wide ? 0 : settings.extra }
    private var top: CGFloat { (wide ? 38 : 52) + extra }

    // MARK: keys
    private let marks = ["\u{64B}", "\u{64C}", "\u{64D}", "\u{64E}", "\u{64F}", "\u{650}", "\u{651}", "\u{652}"]
    private let alt: [String: [String]] = ["ا": ["أ", "إ", "آ", "ٱ"], "ي": ["ئ", "ى"], "و": ["ؤ"], "ه": ["ة"], "ل": ["لا", "لأ", "لإ", "لآ"], "ء": ["ئ", "ؤ", "أ"], "ى": ["ئ"], "ف": ["ڤ"], "ك": ["گ"], "ج": ["چ"], "ب": ["پ"]]
    private func plain(_ s: String) -> [Key] { s.map { Key.ch(String($0)) } }
    /// On an iPad. Every row is as wide as 14.5 letters, and every letter sits where Apple's own iPad keyboard has it, in both languages.
    private func padRows() -> [[Key]] {
        func row(_ s: String, _ span: CGFloat) -> [Key] { plain(s).map { var k = $0; k.span = span; return k } }
        let other = Key.pad(page == .letters ? .numbers : .letters, page == .letters ? (arabic ? "١٢٣؟." : ".?123") : (arabic ? "أ ب ت" : "ABC"), 1.5, -1)
        var last = showsGlobe ? [Key.pad(.globe, 1.25, -1)] : []; last.append(other)
        if page == .emoji { last += [Key.pad(.tabs, 0), Key.pad(.delete, 1.5, 1)] }
        else {
            last += [Key.pad(.emoji, 1.25, -1), Key.pad(.space, 0)]
            var again = other; again.side = 1; last += [again, Key.pad(.hide, 1.5, 1)]
        }
        let used: CGFloat = last.reduce(0) { $0 + $1.span }; for i in last.indices where last[i].span == 0 { last[i].span = PadShape.units - used }
        let here = arabic ? "١٢٣٤٥٦٧٨٩٠" : "1234567890", there = (arabic ? "1234567890" : "١٢٣٤٥٦٧٨٩٠").map { String($0) }
        switch page {
        case .emoji: return [last]
        case .letters:
            var digits: [Key] = [Key.two("§", "±")]
            let signs = Array("!@#$%^&*()").map { String($0) }
            for (i, c) in here.enumerated() { let more: [String] = signs[i] == "#" ? ["﷼"] : []; digits.append(Key.two(String(c), signs[i], more + [there[i]])) }
            digits.append(Key.two("-", "_")); digits.append(Key.two("=", "+")); digits.append(Key.pad(.delete, 1.5, 1))
            let above: [String: String] = ["ض": "\u{64E}", "ص": "\u{64B}", "ث": "\u{650}", "ق": "\u{64D}", "ف": "\u{64F}", "غ": "\u{64C}", "ع": "\u{652}", "ه": "\u{651}", "خ": "[", "ح": "]", "ج": "{", "ة": "}", "ش": "«", "س": "»", "ي": "ى", "ا": "آ", "ن": "’", "م": "‘", "ك": ":", "ظ": "'", "ذ": "ئ", "د": "ء", "ز": "أ", "ر": "إ", "و": "ؤ"]
            func ar(_ s: String) -> [Key] {
                s.map { c in let l = String(c); var list: [String] = alt[l] ?? []; if let u = above[l], !list.contains(u) { list.append(u) }; var k = Key.ch(l, list); k.up = above[l]; return k }
            }
            func en(_ s: String) -> [Key] { plain(shift > 0 ? s.uppercased() : s) }
            let edge: CGFloat = arabic ? 1.25 : 2.25
            var a: [Key] = [Key.pad(.tab, 1.5, -1)], b: [Key] = [Key.pad(.language, arabic ? "EN" : "عربي", 1.75, -1)], c: [Key] = [Key.pad(.shift, edge, -1)]
            a += arabic ? ar("ضصثقفغعهخحجة") : en("qwertyuiop"); if !arabic { a.append(Key.two("[", "{")); a.append(Key.two("]", "}")) }; a.append(Key.two("\\", "|"))
            b += arabic ? ar("شسيبلاتنمك") : en("asdfghjkl"); c += arabic ? ar("ـظطذدزرو") : en("zxcvbnm")
            if arabic { b.append(Key.two("؛", "\"")); c.append(Key.two("،", "<")); c.append(Key.two(".", ">")); c.append(Key.two("/", "؟")) }
            else {
                b.append(Key.two(";", ":")); b.append(Key.two("'", "\""))
                c.append(Key.two(",", "<")); c.append(Key.two(".", ">")); c.append(Key.two("/", "?"))
            }
            b.append(Key.pad(.ret, 1.75, 1)); c.append(Key.pad(.shift, 2.25, 1))
            return [digits, a, b, c, last]
        case .numbers, .symbols:
            var a: [Key] = []
            for (i, c) in here.enumerated() { var k = Key.ch(String(c), [there[i]]); k.span = 1.3; a.append(k) }
            a.append(Key.pad(.delete, 1.5, 1))
            var c = row("[]{}#%^*+=", 1.275); c.append(Key.pad(.ret, 1.75, 1))
            return [a, row(arabic ? "-/:؛()﷼&@\"" : "-/:;()$&@\"", 1.45), c, row("_\\|~<>€£¥•" + (arabic ? ".،؟!'" : ".,?!'"), PadShape.units / 15), last]
        }
    }
    private func rows() -> [[Key]] {
        if pad != nil { return padRows() }
        var out: [[Key]]
        switch page {
        case .emoji: out = []
        case .letters where arabic:
            func ar(_ s: String) -> [Key] { s.map { Key.ch(String($0), alt[String($0)] ?? []) } }
            out = [ar("ضصثقفغعهخحج"), ar("شسيبلاتنمكة"), ar("ءظطذدزروى") + [Key(.delete, "", fixed: 42.7)]]
        case .letters:
            func en(_ s: String) -> [Key] { plain(shift > 0 ? s.uppercased() : s) }
            out = [en("qwertyuiop"), en("asdfghjkl"), [Key(.shift, "", fixed: 42.7)] + en("zxcvbnm") + [Key(.delete, "", fixed: 42.7)]]
        case .numbers:
            let pairs = zip(arabic ? "١٢٣٤٥٦٧٨٩٠" : "1234567890", arabic ? "1234567890" : "١٢٣٤٥٦٧٨٩٠")
            out = [pairs.map { Key.ch(String($0.0), [String($0.1)]) }, plain(arabic ? "-/:؛()﷼&@\"" : "-/:;()$&@\""),
                   [Key(.symbols, "#+=", fixed: 42.7)] + plain(arabic ? ".،؟!'" : ".,?!'") + [Key(.delete, "", fixed: 42.7)]]
        case .symbols:
            out = [plain("[]{}#%^*+="), plain("_\\|~<>€£¥•"), [Key(.numbers, arabic ? "١٢٣" : "123", fixed: 42.7)] + plain(arabic ? ".،؟!'" : ".,?!'") + [Key(.delete, "", fixed: 42.7)]]
        }
        var last = [Key(page == .letters ? .numbers : .letters, page == .letters ? (arabic ? "١٢٣" : "123") : (arabic ? "أ ب ت" : "ABC"), fixed: 39)]
        if page == .letters { last.append(Key(.language, arabic ? "EN" : "ع", fixed: 36)) }
        if showsGlobe { last.append(Key(.globe, "", fixed: 36)) }
        if page == .emoji { last += [Key(.tabs, ""), Key(.delete, "", fixed: 42.7)] }
        else {
            last += [Key(.emoji, "", fixed: 36), Key(.space, "")]
            if arabic && page == .letters { last.append(Key(.char("\u{64B}"), "\u{25CC}\u{64B}", fixed: 34, alts: marks)) }
            last.append(Key(.ret, "", fixed: page == .letters ? 62 : 90))
        }
        return out + [last]
    }
    private var built = ""
    /// Makes the keys, but only when they really differ from the ones on screen: opening the keyboard must be quick.
    private func rebuild() {
        let want = "\(page) \(arabic) \(showsGlobe) \(shape) \(panel != nil)"
        if want == built { showCase(); return }
        built = want
        for p in presses.values { p.timer?.invalidate(); p.done = true }; bubble.isHidden = true
        caps.flatMap { $0 }.forEach { $0.removeFromSuperview() }; builtShape = shape
        caps = rows().map { $0.map { KeyCap($0, arabic: arabic, landscape: wide, pad: pad) } }
        caps.flatMap { $0 }.forEach(addSubview)
        if page == .emoji { showEmoji() } else { emojiGrid?.removeFromSuperview(); emojiGrid = nil }
        if page == .emoji && panel == nil { addSubview(dot); addSubview(tabs) } else { dot.removeFromSuperview(); tabs.removeFromSuperview() }
        bar.isHidden = page == .emoji || panel != nil
        if let p = panel { caps.flatMap { $0 }.forEach { $0.isHidden = true }; emojiGrid?.isHidden = true; addSubview(p) }
        bringSubviewToFront(mini); addSubview(bubble); paint(); setNeedsLayout()
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        if shape != builtShape { rebuild() }
        let W = bounds.width, m: CGFloat = 3.6, k = wide ? 1.35 : W / 390, gap: CGFloat = 6.1, pitch: CGFloat = wide ? 39 : 54, h: CGFloat = wide ? 32 : 42.7
        mini.size = catSize
        if !mini.isHidden { mini.settle(in: bounds, above: pad == nil ? nil : top) }
        placeWords(moving: false)
        let from: CGFloat = mini.isHidden ? 6 : top
        if let p = pad {
            for (i, row) in caps.enumerated() {
                let r = i + 5 - caps.count; var x = PadShape.side
                for c in row { let w = c.key.span * p.unit; c.frame = CGRect(x: x, y: top + p.y(r), width: w - p.gapX, height: p.height(r)); x += w }
            }
            panel?.frame = CGRect(x: 0, y: top, width: W, height: bounds.height - top)
            emojiGrid?.frame = CGRect(x: 0, y: from, width: W, height: top + p.y(4) - p.gapY - from)
            if page == .emoji, let c = caps.last?.first(where: { $0.key.kind == .tabs }) { tabs.frame = c.frame; markTab() }
            return
        }
        let columns = CGFloat(arabic && page == .letters ? 11 : 10), P = (W - 2 * m) / columns
        for (i, row) in caps.enumerated() {
            let y = top + CGFloat(i + 4 - caps.count) * pitch, left = m + gap / 2, right = W - m - gap / 2
            if row.contains(where: { $0.key.kind == .space || $0.key.kind == .tabs }) {
                let fixed = row.reduce(0) { $0 + ($1.key.fixed ?? 0) * k }, free = right - left - fixed - gap * CGFloat(row.count - 1); var x = left
                for c in row { let w = c.key.fixed.map { $0 * k } ?? free; c.frame = CGRect(x: x, y: y, width: w, height: h); x += w + gap }
                continue
            }
            let first = row.first?.key.fixed != nil, end = row.last?.key.fixed != nil, mid = row.filter { $0.key.fixed == nil }
            if first, let c = row.first { c.frame = CGRect(x: left, y: y, width: (c.key.fixed ?? 0) * k, height: h) }
            if end, let c = row.last { let w = (c.key.fixed ?? 0) * k; c.frame = CGRect(x: right - w, y: y, width: w, height: h) }
            let stretch: CGFloat = first && mid.count == 5 ? 1.4 : 1, u = P * stretch
            var x = end && !first ? m : (W - u * CGFloat(mid.count)) / 2
            for c in mid { c.frame = CGRect(x: x + gap / 2, y: y, width: u - gap, height: h); x += u }
        }
        panel?.frame = CGRect(x: 0, y: top, width: W, height: bounds.height - top)
        emojiGrid?.frame = CGRect(x: 0, y: from, width: W, height: top + 3 * pitch - 4 - from)
        if page == .emoji, let c = caps.last?.first(where: { $0.key.kind == .tabs }) { tabs.frame = c.frame; markTab() }
    }
    /// The suggestions make room for the cat wherever he sits: both on his wide side, or one on each side when he is in the middle.
    /// They move along while he is being dragged, so he never covers a word.
    private func placeWords(moving: Bool) {
        let W = bounds.width, f = mini.frame, docked = !mini.isHidden && f.midY < top && f.maxY > extra, left = max(0, f.minX - 4), right = max(0, W - f.maxX - 4)
        bar.frame = CGRect(x: 0, y: extra, width: W, height: max(0, top - extra))
        let spots: [ClosedRange<CGFloat>]
        func halves(_ a: CGFloat, _ b: CGFloat) -> [ClosedRange<CGFloat>] { [a...((a + b) / 2), ((a + b) / 2)...b] }
        if !docked { spots = (0..<3).map { W / 3 * CGFloat($0)...(W / 3 * CGFloat($0 + 1)) } }
        else if min(left, right) > 62, max(left, right) < min(left, right) * 1.8 { spots = [0...left, (W - right)...W] }
        else if right >= left { spots = halves(W - right, W) } else { spots = halves(0, left) }
        bar.place(spots, moving: moving)
    }
    func setDark(_ d: Bool) { if d != dark { dark = d; paint() } }
    /// The outlined face, as on the iPhone's own keyboard: iOS swaps the two drawings by itself in dark mode.
    private var face: UIImage? { Symbols.get(traitCollection.userInterfaceStyle == .dark ? "face.smiling.inverse" : "face.smiling") ?? Symbols.get("face.smiling") }
    override func traitCollectionDidChange(_ p: UITraitCollection?) { super.traitCollectionDidChange(p); paint(); if page == .emoji { markTab() } }
    private func paint() {
        let ink: UIColor = dark ? .white : .black
        mini.dark = dark
        for c in caps.flatMap({ $0 }) {
            color(c, on: false); c.label.textColor = ink; c.icon.tintColor = ink; c.corner.textColor = c.key.up != nil ? ink : ink.withAlphaComponent(0.4)
            c.layer.shadowOpacity = dark || c.key.kind == .tabs ? 0 : 0.22; c.layer.shadowRadius = 0; c.layer.shadowOffset = CGSize(width: 0, height: 1)
            if c.key.kind == .emoji { c.icon.image = face }
            if c.key.kind == .shift { c.icon.image = Symbols.get(shift == 2 ? "capslock.fill" : shift == 1 ? "shift.fill" : "shift") }
        }
        bubble.backgroundColor = dark ? UIColor(white: 0.42, alpha: 1) : .white; bar.setInk(ink)
    }
    private func color(_ c: KeyCap, on: Bool) {
        var letter = false; if case .char = c.key.kind { letter = true }
        let down = on && (!letter || pad != nil)      // letters answer with their bubble, the rest by changing shade
        if c.key.kind == .tabs { c.backgroundColor = .clear; c.layer.shadowOpacity = 0; return }
        c.backgroundColor = dark ? UIColor(white: 1, alpha: down ? 0.36 : 0.18) : UIColor(white: down ? 0.78 : 1, alpha: 1)
    }

    // MARK: suggestions
    /// What stands before the cursor, kept here. Asking the other app for it can take long, and the next key would wait for the answer;
    /// so typing only ever uses this copy, and the keyboard reads the real text again once typing pauses.
    private var before = ""
    /// Words are marked in the text: the suggestions stay as they are, and choosing one replaces the marked words.
    private var marked = false
    func reread(marked m: Bool = false) { before = delegate?.textBefore ?? ""; marked = m; if !m { refreshSuggestions(); autoShift() } }
    private func write(_ s: String) { delegate?.insert(s); before += s; if before.count > 400 { before = String(before.suffix(200)) }; marked = false }
    private func unwrite() { delegate?.deleteBackward(); if !before.isEmpty && !marked { before.removeLast() }; marked = false }
    private func lastWord() -> String { String(before.reversed().prefix { $0.isLetter || $0 == "'" }.reversed()) }
    func refreshSuggestions() {
        let w = lastWord(), b = w.isEmpty ? before.trimmingCharacters(in: .whitespaces) : "", fresh = b.isEmpty || b.last.map { ".?!؟\n".contains($0) } ?? true || before.hasSuffix("\n")
        bar.update(word: w, last: fresh ? "" : String(b.reversed().prefix { $0.isLetter || $0 == "'" }.reversed()), fresh: fresh, arabic: arabic)
    }
    private func complete(_ shown: String) { let w = shown.trimmingCharacters(in: CharacterSet(charactersIn: "“”")); if !marked { for _ in lastWord() { unwrite() } }; write(w + " "); refreshSuggestions(); autoShift() }

    // MARK: touches
    private func d(_ r: CGRect, _ p: CGPoint) -> CGFloat { hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY) * 1.4) }
    private func cap(at p: CGPoint) -> KeyCap? { caps.flatMap { $0 }.min { d($0.frame, p) < d($1.frame, p) } }
    private func tellCat(_ p: CGPoint) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let n = min(2, max(0, Int(p.y / bounds.height * 3))) * 5 + min(4, max(0, Int(p.x / bounds.width * 5)))
        if n != cell { cell = n; CatLink.finger(n); mini.brain.finger(n) }
    }
    private func show(_ s: String) { CatLink.pressed(s); let n = CatLink.name(for: s); if let k = CatLink.table[n] { mini.brain.press(slot: k.slot, label: n == "other" && s.count == 1 ? s : k.label) } }
    private func put(_ s: String) { write(s); show(s) }
    private func erase() { unwrite(); show("⌫") }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if panel != nil { return }
        for t in touches {
            for (o, p) in presses where o !== t { if t.timestamp - p.began < 0.3 { p.choosing = false }; finish(p) }          // fast typing: commit the finger still down
            let at = t.location(in: self); cell = -1
            guard let c = cap(at: at) else { continue }
            let p = Press(); p.cap = c; p.startX = at.x; p.began = t.timestamp; presses[t] = p; color(c, on: true); UIDevice.current.playInputClick()
            switch c.key.kind {
            case .delete:
                erase(); p.done = true; let since = CACurrentMediaTime(); var n = 0
                p.timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                    guard CACurrentMediaTime() - since > 0.45, let self = self else { return }; n += 1
                    self.erase(); if n > 20 { self.unwrite(); self.unwrite() }
                }
            case .space:                                                // types at once, the moment it is touched; hold, then slide to move the cursor
                p.done = true; p.typed = true; space(); refreshSuggestions()
                p.timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self, weak p] _ in
                    guard let self = self, let p = p, self.presses.values.contains(where: { $0 === p }) else { return }
                    p.cursorX = .nan; self.caps.flatMap { $0 }.forEach { $0.label.alpha = 0.15; $0.icon.alpha = 0.15 }
                }
            case .char: if pad == nil { showBubble(p, [c.key.label]) }; hold(p)
            default: break
            }
        }
    }
    private func hold(_ p: Press) {
        p.timer?.invalidate(); p.timer = nil
        guard let c = p.cap, !c.key.alts.isEmpty else { return }
        p.timer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self, weak p] _ in
            guard let self = self, let p = p, !p.done else { return }
            self.showBubble(p, c.key.alts); p.choosing = true; self.highlight(p, 0)
        }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let at = t.location(in: self); tellCat(at)
            guard let p = presses[t] else { continue }
            if let x = p.cursorX {
                if x.isNaN { p.cursorX = at.x; continue }
                let n = Int((at.x - x) / 9); if n != 0 { takeBack(p); p.slid = true; p.cursorX = x + CGFloat(n) * 9; delegate?.moveCursor(arabic ? -n : n) }
                continue
            }
            guard !p.done, let c = p.cap else { continue }
            guard case .char = c.key.kind else { continue }
            if p.choosing { highlight(p, min(p.alts.count - 1, max(0, Int((at.x - bubble.frame.minX) / choice)))) }
            else if let n = cap(at: at), n !== c, case .char = n.key.kind { color(c, on: false); p.cap = n; color(n, on: true); if pad == nil { showBubble(p, [n.key.label]) }; hold(p) }
        }
    }
    /// A short tap stays a tap even if the phone was busy for a moment: what counts is when the finger really lifted.
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { if let p = presses[t] { if t.timestamp - p.began < 0.3 { p.choosing = false }; finish(p); endCursor(p) }; presses[t] = nil } }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { if let p = presses[t] { if !stays(t, p) { p.done = true; if p.cursorX == nil { takeBack(p) } }; p.slid = true; finish(p); endCursor(p); bubble.isHidden = true }; presses[t] = nil } }
    /// iOS sometimes takes a tap away for a gesture of its own. A finger still resting on its key meant that key.
    private func stays(_ t: UITouch, _ p: Press) -> Bool { !p.choosing && (p.cap?.frame.insetBy(dx: -8, dy: -8).contains(t.location(in: self)) ?? false) }
    /// The press on the space bar turned out to be for moving the cursor, or a swipe: the space it typed goes away again.
    private func takeBack(_ p: Press) { if p.typed { p.typed = false; if before.hasSuffix(" ") { unwrite(); if stop { unwrite(); write(" ") } }; lastSpace = 0 } }
    private func endCursor(_ p: Press) { if p.cursorX != nil { p.cursorX = nil; caps.flatMap { $0 }.forEach { $0.label.alpha = 1; $0.icon.alpha = 1 } } }
    private func setArabic(_ a: Bool) { arabic = a; UserDefaults.standard.set(a, forKey: "arabic"); page = .letters; shift = 0; rebuild(); reread() }

    private func finish(_ p: Press) {
        p.timer?.invalidate(); p.timer = nil
        guard let c = p.cap else { return }
        color(c, on: false)
        if p.done { return }; p.done = true
        switch c.key.kind {
        case .char(let s):
            bubble.isHidden = true; put(p.choosing ? (p.alts[p.pick].accessibilityLabel ?? s) : shift > 0 && byHand ? c.key.up ?? s : s)
            if shift == 1 { shift = 0; showCase() }
        case .space: break
        case .ret: write("\n"); show("↵"); autoShift()
        case .shift:
            let now = CACurrentMediaTime(); shift = shift == 0 ? 1 : (shift == 1 && now - lastShift < 0.35 ? 2 : 0); lastShift = now; byHand = shift > 0; showCase()
        case .letters: page = .letters; rebuild()
        case .numbers: page = .numbers; rebuild()
        case .symbols: page = .symbols; rebuild()
        case .emoji: page = .emoji; rebuild()
        case .globe: delegate?.nextKeyboard()
        case .hide: delegate?.hideKeyboard()
        case .tab: write("\t"); show("⇥")
        case .language: setArabic(!arabic); return
        case .tabs: jump(p.startX)
        case .delete: break
        }
        refreshSuggestions()
    }
    private var stop = false      // the last space became a full stop
    private func space() {
        let now = CACurrentMediaTime(), b = before
        if now - lastSpace < 0.4, b.hasSuffix(" "), let l = b.dropLast().last, l.isLetter || l.isNumber { unwrite(); write(". "); show(" "); lastSpace = 0; stop = true }
        else { put(" "); lastSpace = now; stop = false }
        if page == .numbers || page == .symbols { page = .letters; rebuild() }
        autoShift()
    }
    private func showCase() { if page == .letters && (!arabic || pad != nil) { caps.flatMap { $0 }.forEach { $0.setCase(shift > 0) }; paint() } }
    func autoShift() {
        guard !arabic, page == .letters, shift != 2 else { return }
        let b = before, t = b.trimmingCharacters(in: .whitespaces)
        let want = t.isEmpty || b.hasSuffix("\n") || (b.hasSuffix(" ") && (t.last.map { ".?!".contains($0) } ?? false)) ? 1 : 0
        if want != shift { shift = want; byHand = false; showCase() }
    }

    // MARK: a rage
    /// What he does to the text is real: the letters land at the cursor and stay. What was there before is never touched.
    private var turn = 0, yarn: CGImage?
    private func later(_ s: Double, _ n: Int, _ f: @escaping (BoardView) -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + s) { [weak self] in if let b = self, b.turn == n, b.window != nil { f(b) } }
    }
    private func rage(_ cat: Int) {
        guard window != nil, panel == nil else { return }
        turn += 1; let n = turn
        if cat == 0 {
            for s in CatBrain.blows { later(s, n) { $0.blow() } }
            later((CatBrain.blows.last ?? 0) + 0.4, n) { $0.refreshSuggestions(); $0.autoShift() }
        } else {
            if yarn == nil { DispatchQueue.global(qos: .userInitiated).async { let i = Pictures.get("yarn").flatMap { UIImage(data: $0) }?.cgImage; DispatchQueue.main.async { [weak self] in self?.yarn = i } } }
            later(CatBrain.release, n) { $0.toss(n) }
        }
    }
    private func targets() -> [KeyCap] { caps.flatMap { $0 }.filter { if case .char(let s) = $0.key.kind { return page != .letters || (s != "ـ" && s.unicodeScalars.first?.properties.isAlphabetic == true && !(0x64B...0x652).contains(s.unicodeScalars.first?.value ?? 0)) }; return false } }
    private func strike(_ c: KeyCap?) {
        guard let c = c, case .char(let s) = c.key.kind else { put(String((arabic ? "هخعتثقصغ" : "asdfjkl").randomElement()!)); return }
        put(s); c.backgroundColor = UIColor(white: dark ? 1 : 0.5, alpha: 0.5)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self, weak c] in if let c = c { self?.color(c, on: false) } }
    }
    /// Both paws come down: four letters, and every key jumps.
    private func blow() {
        let keys = targets(), W = bounds.width
        for side in [0.3, 0.7] as [CGFloat] {
            let x = W * (side + .random(in: -0.1...0.1)), y = keys.randomElement()?.center.y ?? 0
            let near = keys.sorted { hypot($0.center.x - x, $0.center.y - y) < hypot($1.center.x - x, $1.center.y - y) }.prefix(5).shuffled()
            if near.isEmpty { strike(nil); strike(nil) } else { near.prefix(2).forEach { strike($0) } }
        }
        for c in caps.flatMap({ $0 }) {
            let up = CAKeyframeAnimation(keyPath: "transform.translation.y"); up.values = [0, -CGFloat.random(in: 5...15), 3, 0]; up.keyTimes = [0, 0.35, 0.8, 1]
            let tilt = CAKeyframeAnimation(keyPath: "transform.rotation.z"); tilt.values = [0, CGFloat.random(in: -0.16...0.16), 0]
            let all = CAAnimationGroup(); all.animations = [up, tilt]; all.duration = 0.34; c.layer.add(all, forKey: "jump")
        }
    }
    /// The ball of yarn flies from her paw, rolls along the rows and off the edge, types what it rolls over and leaves its thread behind.
    private func toss(_ n: Int) {
        let keys = targets(), W = bounds.width, tall = keys.first?.bounds.height ?? 42, r = tall * 0.62
        var ys: [CGFloat] = Array(Set(keys.map { $0.center.y.rounded() })).sorted().suffix(3)
        if ys.isEmpty { ys = [0.45, 0.65, 0.85].map { bounds.height * $0 } }
        let f = mini.frame, from = mini.isHidden ? CGPoint(x: W * 0.2, y: 0) : CGPoint(x: f.minX + f.width * 0.37, y: f.minY + f.height * 0.5)
        let right = from.x < W / 2, near = right ? W * 0.13 : W * 0.87, far = W - near
        var way = [CGPoint(x: near, y: ys[0])], sign: CGFloat = right ? 1 : -1, x = near
        for (i, y) in ys.enumerated() {
            x = x == near ? far : near; way.append(CGPoint(x: x, y: y))
            if i + 1 < ys.count {      // round the end and back along the next row
                let h = (ys[i + 1] - y) / 2
                for k in 1...5 { let a = CGFloat(k) / 6 * .pi; way.append(CGPoint(x: x + sign * sin(a) * h, y: y + h - cos(a) * h)) }
                way.append(CGPoint(x: x, y: ys[i + 1])); sign = -sign
            }
        }
        way.append(CGPoint(x: x + sign * (near < W / 2 ? near : W - near) + sign * r * 1.6, y: ys[ys.count - 1]))
        var far2: [CGFloat] = [0]; for i in 1..<way.count { far2.append(far2[i - 1] + hypot(way[i].x - way[i - 1].x, way[i].y - way[i - 1].y)) }
        let length = far2[far2.count - 1]
        func place(_ d: CGFloat) -> CGPoint {
            let i = max(1, far2.firstIndex { $0 >= d } ?? far2.count - 1), a = way[i - 1], b = way[i], k = min(1, max(0, (d - far2[i - 1]) / max(0.01, far2[i] - far2[i - 1])))
            return CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
        }
        let ball = CALayer(), thread = CAShapeLayer(), line = UIBezierPath(); line.move(to: from)
        ball.bounds = CGRect(x: 0, y: 0, width: 2 * r, height: 2 * r); ball.contents = yarn; ball.position = from; ball.zPosition = 51
        if yarn == nil { ball.backgroundColor = UIColor(hex: 0xe8364f).cgColor; ball.cornerRadius = r }
        ball.shadowOpacity = 0.35; ball.shadowRadius = 4; ball.shadowOffset = CGSize(width: 0, height: 4); ball.shadowPath = CGPath(ellipseIn: ball.bounds.insetBy(dx: 2, dy: 2), transform: nil)
        thread.strokeColor = UIColor(hex: 0xe8364f).cgColor; thread.fillColor = nil; thread.lineWidth = max(3, r * 0.13); thread.lineCap = .round; thread.lineJoin = .round; thread.zPosition = 50
        thread.shadowOpacity = 0.25; thread.shadowRadius = 1; thread.shadowOffset = CGSize(width: 0, height: 1)
        layer.addSublayer(thread); layer.addSublayer(ball)
        let t0 = CACurrentMediaTime(), air = 0.38, roll = 2.3; var last: KeyCap?, hit = 0.0, typed = 0
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] tm in
            let t = CACurrentMediaTime() - t0
            guard let self = self, self.window != nil, self.turn == n, t < air + roll else {
                tm.invalidate(); ball.removeFromSuperlayer()
                CATransaction.begin(); CATransaction.setAnimationDuration(0.7); CATransaction.setCompletionBlock { thread.removeFromSuperlayer() }; thread.opacity = 0; CATransaction.commit()
                self?.refreshSuggestions(); self?.autoShift(); return
            }
            CATransaction.begin(); CATransaction.setDisableActions(true)
            if t < air {
                let k = CGFloat(t / air), to = way[0], s = 0.35 + 0.65 * k
                ball.position = CGPoint(x: from.x + (to.x - from.x) * k, y: from.y + (to.y - from.y) * k - sin(k * .pi) * 34); ball.transform = CATransform3DRotate(CATransform3DMakeScale(s, s, 1), k * 5, 0, 0, 1); line.addLine(to: ball.position)
            } else {
                let d = CGFloat((t - air) / roll) * length, p = place(d); ball.position = p; ball.transform = CATransform3DMakeRotation(5 + d / r, 0, 0, 1)
                line.addLine(to: CGPoint(x: p.x, y: p.y + sin(d / 17) * r * 0.2))
                let under = keys.first { $0.frame.insetBy(dx: -3, dy: -7).contains(p) }
                if t - hit > 0.12, typed < 16, p.x > 0, p.x < W, keys.isEmpty || (under != nil && under !== last) { last = under; hit = t; typed += 1; self.strike(under) }
            }
            thread.path = line.cgPath; CATransaction.commit()
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    // MARK: letter bubble and long-press choices
    private var choice: CGFloat { pad == nil ? 42 : 60 }
    private func showBubble(_ p: Press, _ items: [String]) {
        guard let c = p.cap else { return }
        bubble.subviews.forEach { $0.removeFromSuperview() }; p.alts = []; p.pick = 0
        let w = max(CGFloat(items.count) * choice, 46), h: CGFloat = pad == nil ? 52 : 66, x = min(max(3, c.frame.midX - w / 2), max(3, bounds.width - w - 3))
        bubble.frame = CGRect(x: x, y: max(0, c.frame.minY - h - 5), width: w, height: h)
        for (i, s) in items.enumerated() {
            let l = UILabel(frame: CGRect(x: CGFloat(i) * w / CGFloat(items.count), y: 0, width: w / CGFloat(items.count), height: h).insetBy(dx: 2, dy: 4))
            var mark = false; if let u = s.unicodeScalars.first?.value, s.unicodeScalars.count == 1, (0x64B...0x652).contains(u) { mark = true }
            l.text = mark ? "\u{25CC}" + s : s; l.accessibilityLabel = s; l.textAlignment = .center; l.font = .systemFont(ofSize: 31); l.textColor = dark ? .white : .black
            l.layer.cornerRadius = 8; l.clipsToBounds = true; bubble.addSubview(l); p.alts.append(l)
        }
        bubble.isHidden = false; bringSubviewToFront(bubble)
    }
    private func highlight(_ p: Press, _ i: Int) {
        p.pick = i
        for (k, l) in p.alts.enumerated() { l.backgroundColor = k == i ? .systemBlue : .clear; l.textColor = k == i || dark ? .white : .black }
    }

    // MARK: emoji
    /// Apple's own groups in Apple's order: faces and people, animals, food, sport, travel, things, signs, flags.
    private static let groups: [[String]] = {
        guard let u = Bundle.main.url(forResource: "emoji", withExtension: "txt"), let t = try? String(contentsOf: u, encoding: .utf8) else { return [] }
        return t.split(separator: "\n").map { $0.split(separator: " ").map(String.init) }
    }()
    private static let tabNames = [["clock"], ["face.smiling"], ["pawprint"], ["fork.knife", "cart"], ["soccerball", "sportscourt"], ["car"], ["lightbulb"], ["heart"], ["flag"]]
    private var recent: [String] = [], tab = 1
    private let tabs = UIStackView(), dot = UIView()
    private func showEmoji() {
        guard emojiGrid == nil else { return }
        recent = UserDefaults.standard.stringArray(forKey: "recent") ?? ["😂", "❤️", "😭", "🥺", "😍", "🙏", "🔥", "🌹", "👍", "✨", "🤍", "😅"]
        let f = UICollectionViewFlowLayout(); f.itemSize = pad == nil ? CGSize(width: 43, height: 38) : CGSize(width: 66, height: 60); f.minimumInteritemSpacing = 0; f.minimumLineSpacing = 3; f.scrollDirection = .horizontal; f.sectionInset = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 14)
        let g = UICollectionView(frame: bounds, collectionViewLayout: f); g.backgroundColor = .clear; g.dataSource = self; g.delegate = self; g.showsHorizontalScrollIndicator = false; g.accessibilityIdentifier = "emoji"
        g.register(UICollectionViewCell.self, forCellWithReuseIdentifier: "e"); addSubview(g); emojiGrid = g
        if tabs.arrangedSubviews.isEmpty {
            tabs.distribution = .fillEqually; tabs.isUserInteractionEnabled = false; dot.isUserInteractionEnabled = false; dot.layer.cornerRadius = 14
            for n in BoardView.tabNames { let v = UIImageView(image: n.lazy.compactMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: 15)) }.first); v.contentMode = .center; tabs.addArrangedSubview(v) }
        }
        tab = 0
    }
    private func jump(_ x: CGFloat) {
        guard let g = emojiGrid, tabs.bounds.width > 0 else { return }
        let n = min(BoardView.groups.count, max(0, Int((x - tabs.frame.minX) / tabs.bounds.width * CGFloat(BoardView.tabNames.count))))
        guard let a = g.layoutAttributesForItem(at: IndexPath(item: 0, section: n)) else { return }
        g.setContentOffset(CGPoint(x: min(a.frame.minX - 8, max(0, g.contentSize.width - g.bounds.width)), y: 0), animated: false); tab = n; markTab()
    }
    private func markTab() {
        for (i, v) in tabs.arrangedSubviews.enumerated() { v.tintColor = (dark ? UIColor.white : .black).withAlphaComponent(i == tab ? 0.9 : 0.5) }
        (tabs.arrangedSubviews[safe: 1] as? UIImageView)?.image = face?.applyingSymbolConfiguration(UIImage.SymbolConfiguration(pointSize: 15))
        dot.backgroundColor = (dark ? UIColor.white : .black).withAlphaComponent(0.12)
        let w = tabs.bounds.width / CGFloat(BoardView.tabNames.count); dot.frame = CGRect(x: tabs.frame.minX + w * (CGFloat(tab) + 0.5) - 14, y: tabs.frame.midY - 14, width: 28, height: 28)
    }
    func scrollViewDidScroll(_ s: UIScrollView) {
        guard let g = emojiGrid, s === g, s.isDragging || s.isDecelerating, let p = g.indexPathForItem(at: CGPoint(x: s.contentOffset.x + 60, y: 20)), p.section != tab else { return }
        tab = p.section; markTab()
    }
    private func emoji(_ i: IndexPath) -> String { i.section == 0 ? recent[i.item] : BoardView.groups[i.section - 1][i.item] }
    func numberOfSections(in v: UICollectionView) -> Int { BoardView.groups.count + 1 }
    func collectionView(_ v: UICollectionView, numberOfItemsInSection s: Int) -> Int { s == 0 ? recent.count : BoardView.groups[s - 1].count }
    func collectionView(_ v: UICollectionView, cellForItemAt i: IndexPath) -> UICollectionViewCell {
        let c = v.dequeueReusableCell(withReuseIdentifier: "e", for: i)
        let l = c.contentView.subviews.first as? UILabel ?? { let l = UILabel(frame: c.contentView.bounds); l.font = .systemFont(ofSize: pad == nil ? 30 : 46); l.textAlignment = .center; l.adjustsFontSizeToFitWidth = true; c.contentView.addSubview(l); return l }()
        l.text = emoji(i); return c
    }
    func collectionView(_ v: UICollectionView, didSelectItemAt i: IndexPath) {
        let e = emoji(i); UIDevice.current.playInputClick(); put(e)
        var r = UserDefaults.standard.stringArray(forKey: "recent") ?? recent; r.removeAll { $0 == e }; r.insert(e, at: 0); UserDefaults.standard.set(Array(r.prefix(32)), forKey: "recent")      // shown from the next time on, as on the iPhone's own
    }

    /// For the tests: the suggestions and the cat never share a place.
var wordPlaces: [CGRect] { layoutIfNeeded(); return bar.places.map { $0.offsetBy(dx: bar.frame.minX, dy: bar.frame.minY) } }
    var words: [String] { bar.words }
    var wordsClearOfCat: Bool { let w = wordPlaces; return mini.isHidden || !w.contains { $0.insetBy(dx: 1, dy: 2).intersects(mini.frame) } }
    var emojiTab: Int { tab }
    /// Where a key is; the tests press there.
    func point(of k: KeyKind) -> CGPoint? { layoutIfNeeded(); return caps.flatMap { $0 }.first { $0.key.kind == k }.map { CGPoint(x: $0.frame.midX, y: $0.frame.midY) } }
}

/// Word suggestions above the keys. Nothing typed is kept.
final class SuggestionBar: UIView {
    var choose: ((String) -> Void)?
    private var spots: [ClosedRange<CGFloat>] = []
    private var arabic = true
    private let buttons = (0..<3).map { _ in UIButton(type: .system) }, lines = (0..<2).map { _ in UIView() }
    override init(frame: CGRect) {
        super.init(frame: frame)
        for b in buttons { b.titleLabel?.font = .systemFont(ofSize: BoardView.isPad ? 21 : 17); b.titleLabel?.lineBreakMode = .byTruncatingTail; b.addTarget(self, action: #selector(tap(_:)), for: .touchUpInside); addSubview(b) }
        lines.forEach(addSubview)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func tap(_ b: UIButton) { if let t = b.title(for: .normal), !t.isEmpty { choose?(t) } }
    func setInk(_ c: UIColor) { buttons.forEach { $0.setTitleColor(c.withAlphaComponent(0.72), for: .normal) }; lines.forEach { $0.backgroundColor = c.withAlphaComponent(0.18) } }
    /// Only the words themselves take taps; the room between them belongs to the cat and the keys.
    override func hitTest(_ p: CGPoint, with e: UIEvent?) -> UIView? { let v = super.hitTest(p, with: e); return v === self ? nil : v }
    /// One stretch of the row for each word, from left to right.
    func place(_ s: [ClosedRange<CGFloat>], moving: Bool) {
        guard s != spots || bounds.height != laid else { return }
        let jump = moving && !spots.isEmpty && (s.count != spots.count || zip(s, spots).contains { abs($0.lowerBound - $1.lowerBound) > 24 })
        spots = s; if jump { UIView.animate(withDuration: 0.2, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) { self.arrange() } } else { arrange() }
    }
    private var laid: CGFloat = -1
    private func arrange() {
        let n = spots.count, H = bounds.height; laid = H
        for (i, b) in buttons.enumerated() { b.isHidden = i >= n; if i < n { let s = spots[arabic ? n - 1 - i : i]; b.frame = CGRect(x: s.lowerBound, y: 0, width: s.upperBound - s.lowerBound, height: max(0, H - 4)).insetBy(dx: min(6, (s.upperBound - s.lowerBound) / 2), dy: 0) } }
        for (i, l) in lines.enumerated() { let on = i + 1 < n && abs(spots[i].upperBound - spots[i + 1].lowerBound) < 1; l.isHidden = !on; if on { l.frame = CGRect(x: spots[i].upperBound, y: H * 0.26, width: 1, height: H * 0.44) } }
    }
    override func layoutSubviews() { super.layoutSubviews(); arrange() }
    var places: [CGRect] { buttons.filter { !$0.isHidden }.map(\.frame) }
    var words: [String] { buttons.filter { !$0.isHidden }.map { $0.title(for: .normal) ?? "" } }
    private static let desk = DispatchQueue(label: "cat.words", qos: .utility)
    private var asked = 0
    /// Looks words up on another thread once typing pauses for a moment; keys never wait for the dictionary.
    func update(word: String, last: String, fresh: Bool, arabic: Bool) {
        if arabic != self.arabic { self.arabic = arabic; setNeedsLayout() }
        asked += 1; let n = asked
        // nothing typed yet: words people start with
        if word.isEmpty && fresh { show(arabic ? ["السلام", "أنا", "كيف"] : ["I", "The", "I'm"]); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) { [weak self] in
            guard let self = self, self.asked == n else { return }
            SuggestionBar.desk.async { [weak self] in
                var list = word.isEmpty ? Words.next(after: last, arabic: arabic) : Words.starting(with: word, arabic: arabic); if list.count < 2 { list.append("“\(word)”") }
                DispatchQueue.main.async { if let s = self, s.asked == n { s.show(list) } }
            }
        }
    }
    private func show(_ list: [String]) {      // laid out in reading order: Arabic starts on the right
        UIView.performWithoutAnimation { for i in 0..<3 { let w = i < list.count ? list[i] : ""; if buttons[i].title(for: .normal) ?? "" != w { buttons[i].setTitle(w, for: .normal); buttons[i].layoutIfNeeded() } } }
    }
}
