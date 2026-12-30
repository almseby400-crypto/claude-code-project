import UIKit

protocol BoardDelegate: AnyObject {
    func insert(_ s: String)
    func deleteBackward()
    func moveCursor(_ n: Int)
    func nextKeyboard()
    var textBefore: String { get }
}

enum KeyKind: Equatable { case char(String), delete, shift, space, ret, letters, numbers, symbols, lang, globe }

struct Key {
    var kind: KeyKind, label: String, weight: CGFloat, alts: [String]
    init(_ k: KeyKind, _ l: String, _ w: CGFloat = 1, _ a: [String] = []) { kind = k; label = l; weight = w; alts = a }
    static func ch(_ s: String, _ alts: [String] = []) -> Key { Key(.char(s), s, 1, alts) }
}

final class KeyCap: UIView {
    let key: Key, label = UILabel(), icon = UIImageView()
    var isMod: Bool { if case .char = key.kind { return false }; return key.kind != .space }
    init(_ k: Key, landscape: Bool) {
        key = k; super.init(frame: .zero)
        isUserInteractionEnabled = false; layer.cornerRadius = 8; layer.cornerCurve = .continuous
        layer.shadowOffset = CGSize(width: 0, height: 1); layer.shadowRadius = 0; layer.shadowOpacity = 0.3
        label.textAlignment = .center; label.adjustsFontSizeToFitWidth = true; label.minimumScaleFactor = 0.5
        label.text = k.label; label.font = .systemFont(ofSize: isMod || k.kind == .space ? 16 : landscape ? 20 : 24)
        icon.contentMode = .center
        let names: [KeyKind: String] = [.delete: "delete.left", .shift: "shift", .ret: "return", .globe: "globe"]
        if let n = names[k.kind] { icon.image = UIImage(systemName: n, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18)); label.text = nil }
        addSubview(label); addSubview(icon)
        isAccessibilityElement = true; accessibilityTraits = .keyboardKey
        let spoken: [KeyKind: String] = [.delete: "حذف", .shift: "شفت", .ret: "سطر جديد", .globe: "الكيبورد التالي", .space: "مسافة"]
        accessibilityLabel = spoken[k.kind] ?? k.label
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() { super.layoutSubviews(); label.frame = bounds.insetBy(dx: 2, dy: 0); icon.frame = bounds }
}
extension KeyKind: Hashable {}

/// The whole keyboard: a strip with the cat on the left and a cursor pad, then the keys.
final class BoardView: UIView {
    enum Page { case letters, numbers, symbols }
    weak var delegate: BoardDelegate?
    let cat = CatView()
    private let who = UIButton(type: .system)
    private let pad = UIView(), padLabel = UILabel(), bubble = UIView()
    private var caps: [[KeyCap]] = [], units: [CGFloat] = []
    private var arabic = UserDefaults.standard.object(forKey: "arabic") as? Bool ?? true
    private var page = Page.letters, shift = 0, lastShift = 0.0, lastSpace = 0.0, dark = false, builtWide = false
    var showsGlobe = false { didSet { if oldValue != showsGlobe { rebuild() } } }

    private final class Press { var cap: KeyCap?; var timer: Timer?; var alts: [UILabel] = []; var pick = 0; var padX: CGFloat? = nil; var done = false }
    private var presses: [UITouch: Press] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true; backgroundColor = .clear; semanticContentAttribute = .forceLeftToRight
        pad.isUserInteractionEnabled = false; pad.layer.cornerRadius = 16; pad.layer.cornerCurve = .continuous
        padLabel.textAlignment = .center; padLabel.font = .systemFont(ofSize: 14); padLabel.numberOfLines = 2
        padLabel.text = "اسحب هنا لتحريك مؤشر الكتابة"
        pad.addSubview(padLabel); addSubview(pad); addSubview(cat); addSubview(who)
        who.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold); who.layer.cornerRadius = 16; who.layer.cornerCurve = .continuous
        who.addTarget(self, action: #selector(switchCat), for: .touchUpInside)
        cat.onSwitch = { [weak self] in self?.nameCat() }; nameCat()
        bubble.isHidden = true; bubble.isUserInteractionEnabled = false; bubble.layer.cornerRadius = 10
        bubble.layer.shadowOpacity = 0.3; bubble.layer.shadowRadius = 4; bubble.layer.shadowOffset = CGSize(width: 0, height: 1)
        rebuild()
    }
    required init?(coder: NSCoder) { fatalError() }

    static func height(landscape: Bool) -> CGFloat { landscape ? 60 + 4 * 38 + 4 : 94 + 4 * 54 + 4 }
    private var wide: Bool { bounds.width > 500 }
    private var strip: CGFloat { wide ? 60 : 94 }

    @objc private func switchCat() { cat.toggleKind() }
    private func nameCat() { who.setTitle(CatView.names[1 - cat.kind], for: .normal); who.accessibilityLabel = "التبديل إلى " + CatView.names[1 - cat.kind] }

    // MARK: layout of the keys
    private func rows() -> ([[Key]], CGFloat) {
        var out: [[Key]], u: CGFloat = 10
        func plain(_ s: String) -> [Key] { s.map { Key.ch(String($0)) } }
        switch page {
        case .letters where arabic:
            u = 11
            let alt: [String: [String]] = ["ا": ["أ", "إ", "آ", "ٱ"], "ي": ["ئ", "ى"], "و": ["ؤ"], "ه": ["ة"], "ل": ["لا", "لأ", "لإ", "لآ"], "ء": ["ئ", "ؤ", "أ"], "ى": ["ئ"], "ف": ["ڤ"], "ك": ["گ"], "ج": ["چ"], "ب": ["پ"]]
            func ar(_ s: String) -> [Key] { s.map { Key.ch(String($0), alt[String($0)] ?? []) } }
            out = [ar("ضصثقفغعهخحج"), ar("شسيبلاتنمكة"), ar("ءظطذدزروى") + [Key(.delete, "", 2)]]
        case .letters:
            func en(_ s: String) -> [Key] { plain(shift > 0 ? s.uppercased() : s) }
            out = [en("qwertyuiop"), en("asdfghjkl"), [Key(.shift, "", 1.5)] + en("zxcvbnm") + [Key(.delete, "", 1.5)]]
        case .numbers:
            let pairs = Array(zip(arabic ? "١٢٣٤٥٦٧٨٩٠" : "1234567890", arabic ? "1234567890" : "١٢٣٤٥٦٧٨٩٠"))
            out = [pairs.map { Key.ch(String($0.0), [String($0.1)]) }, plain(arabic ? "-/:؛()﷼&@\"" : "-/:;()$&@\""),
                   [Key(.symbols, "#+=", 1.5)] + plain(arabic ? ".،؟!'" : ".,?!'").map { var k = $0; k.weight = 1.4; return k } + [Key(.delete, "", 1.5)]]
        case .symbols:
            let marks = ["\u{64B}", "\u{64C}", "\u{64D}", "\u{64E}", "\u{64F}", "\u{650}", "\u{651}"].map { Key(.char($0), "ـ" + $0) }
            out = [plain("[]{}#%^*+="), plain("_\\|~<>€£¥•"), [Key(.numbers, arabic ? "١٢٣" : "123", 1.5)] + marks + [Key(.delete, "", 1.5)]]
        }
        var bottom = [Key(page == .letters ? .numbers : .letters, page == .letters ? (arabic ? "١٢٣" : "123") : (arabic ? "أ ب ت" : "ABC"), 1.4)]
        if showsGlobe { bottom.append(Key(.globe, "", 1.1)) }
        bottom.append(Key(.lang, arabic ? "EN" : "ع", 1.2))
        bottom.append(Key(.space, arabic ? "مسافة" : "space", 0))
        bottom.append(Key.ch(".", arabic ? ["،", "؟", "!", "؛"] : [",", "?", "!", "'"]))
        bottom.append(Key(.ret, "", 2))
        let used = bottom.reduce(0) { $0 + $1.weight }
        for i in bottom.indices where bottom[i].kind == .space { bottom[i].weight = u - used }
        out.append(bottom); return (out, u)
    }
    private func rebuild() {
        cancelAll(); caps.flatMap { $0 }.forEach { $0.removeFromSuperview() }
        let (r, u) = rows(); builtWide = wide
        caps = r.map { $0.map { KeyCap($0, landscape: wide) } }; units = r.map { _ in u }
        caps.flatMap { $0 }.forEach(addSubview)
        addSubview(bubble); paint(); setNeedsLayout()
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        if wide != builtWide { rebuild() }
        let W = bounds.width, side: CGFloat = 3
        cat.frame = CGRect(x: 6, y: 4, width: (strip - 6) * 1.12, height: strip - 6)
        who.frame = CGRect(x: W - 70, y: 4, width: 64, height: strip - 6)
        pad.frame = CGRect(x: cat.frame.maxX + 8, y: 4, width: max(0, who.frame.minX - cat.frame.maxX - 16), height: strip - 6)
        padLabel.frame = pad.bounds.insetBy(dx: 12, dy: 4)
        let rh = (bounds.height - strip - 4) / CGFloat(max(1, caps.count)), gy: CGFloat = wide ? 6 : 11, gx: CGFloat = 6
        for (i, row) in caps.enumerated() {
            let unit = (W - side * 2) / units[i], sum = row.reduce(0) { $0 + $1.key.weight }
            var x = side + (units[i] - sum) / 2 * unit
            for c in row { let w = c.key.weight * unit; c.frame = CGRect(x: x + gx / 2, y: strip + CGFloat(i) * rh + gy / 2, width: w - gx, height: rh - gy); x += w }
        }
    }
    func setDark(_ d: Bool) { if d != dark { dark = d; paint() } }
    private func paint() {
        let ink: UIColor = dark ? .white : .black
        for c in caps.flatMap({ $0 }) { color(c, on: false); c.label.textColor = ink; c.icon.tintColor = ink; c.layer.shadowColor = UIColor.black.cgColor
            if c.key.kind == .shift { c.icon.image = UIImage(systemName: shift == 2 ? "capslock.fill" : shift == 1 ? "shift.fill" : "shift", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18)) } }
        pad.backgroundColor = dark ? UIColor(white: 1, alpha: 0.1) : UIColor(white: 0, alpha: 0.06)
        who.backgroundColor = UIColor(hex: 0xf7a83e); who.setTitleColor(.black, for: .normal)
        padLabel.textColor = ink.withAlphaComponent(0.7)
        bubble.backgroundColor = dark ? UIColor(white: 0.36, alpha: 1) : .white
    }
    private func color(_ c: KeyCap, on: Bool) {
        let light = c.isMod != on
        c.backgroundColor = dark ? UIColor(white: 1, alpha: light ? 0.14 : 0.3) : light ? UIColor(red: 0.67, green: 0.69, blue: 0.73, alpha: 1) : .white
        if c.key.kind == .ret && !on { c.backgroundColor = UIColor(hex: 0xf7a83e); c.icon.tintColor = .black }
    }

    // MARK: touches
    private func cap(at p: CGPoint) -> KeyCap? {
        guard p.y > strip - 2 else { return nil }
        return caps.flatMap { $0 }.min { d($0.frame, p) < d($1.frame, p) }
    }
    private func d(_ r: CGRect, _ p: CGPoint) -> CGFloat { hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY) * 1.4) }
    private func tellCat(_ p: CGPoint, down: Bool) { cat.finger(CGPoint(x: p.x / max(1, bounds.width), y: p.y / max(1, bounds.height)), down: down) }
    private func tap(_ c: KeyCap) {
        guard let row = caps.firstIndex(where: { $0.contains { $0 === c } }) else { return }
        let names: [KeyKind: String] = [.delete: "⌫", .ret: "↵", .shift: "⇧", .space: arabic ? "مسافة" : "space", .globe: "◍"]
        cat.press(row: row, x: c.frame.midX / max(1, bounds.width), label: names[c.key.kind] ?? c.key.label); UIDevice.current.playInputClick()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            for (o, p) in presses where o !== t { finish(p) }          // fast typing: commit the finger still down
            let p = Press(), at = t.location(in: self); presses[t] = p; tellCat(at, down: true)
            guard let c = cap(at: at) else { p.padX = at.x; continue }
            p.cap = c; color(c, on: true); tap(c)
            switch c.key.kind {
            case .delete:
                delegate?.deleteBackward(); p.done = true; var n = 0
                p.timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self, weak c] _ in
                    n += 1; guard n > 4, let self = self else { return }
                    self.delegate?.deleteBackward(); if n > 25 { self.delegate?.deleteBackward(); self.delegate?.deleteBackward() }
                    if n % 2 == 0, let c = c { self.tap(c) }
                }
            case .char: showBubble(p, [c.key.label]); hold(p)
            default: break
            }
        }
    }
    private func hold(_ p: Press) {
        p.timer?.invalidate(); p.timer = nil
        guard let c = p.cap, !c.key.alts.isEmpty else { return }
        p.timer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self, weak p] _ in
            guard let self = self, let p = p, !p.done else { return }
            self.showBubble(p, c.key.alts); self.highlight(p, 0)
        }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { guard let p = presses[t] else { continue }
            let at = t.location(in: self); tellCat(at, down: true)
            if let x = p.padX {
                let n = Int((at.x - x) / 9)
                if n != 0 { p.padX = x + CGFloat(n) * 9; delegate?.moveCursor(arabic ? -n : n) }
                continue
            }
            guard !p.done, let c = p.cap, case .char = c.key.kind else { continue }
            if p.alts.count > 1 || (p.alts.count == 1 && p.alts[0].text != c.key.label) {
                let x = at.x - bubble.frame.minX
                highlight(p, min(p.alts.count - 1, max(0, Int(x / 42))))
            } else if let n = cap(at: at), n !== c, case .char = n.key.kind { color(c, on: false); p.cap = n; color(n, on: true); showBubble(p, [n.key.label]); hold(p) }
        }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { if let p = presses[t] { finish(p) }; presses[t] = nil }; if presses.isEmpty { cat.lift() } }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { for t in touches { if let p = presses[t] { p.done = true; finish(p) }; presses[t] = nil }; cat.lift() }
    private func cancelAll() { for p in presses.values { p.timer?.invalidate(); p.done = true }; bubble.isHidden = true }

    private func finish(_ p: Press) {
        p.timer?.invalidate(); p.timer = nil
        guard let c = p.cap else { return }
        color(c, on: false)
        if case .char = c.key.kind, !p.done { bubble.isHidden = true }
        if p.done { return }; p.done = true
        switch c.key.kind {
        case .char(let s):
            let isAlt = p.alts.count > 1 || (p.alts.count == 1 && p.alts[0].text != c.key.label)
            delegate?.insert(isAlt ? (p.alts[p.pick].text ?? s) : s)
            if shift == 1 { shift = 0; if page == .letters && !arabic { rebuild() } }
        case .space:
            let now = CACurrentMediaTime(), before = delegate?.textBefore ?? ""
            if now - lastSpace < 0.4, before.hasSuffix(" "), let l = before.dropLast().last, l.isLetter || l.isNumber { delegate?.deleteBackward(); delegate?.insert(". "); lastSpace = 0 }
            else { delegate?.insert(" "); lastSpace = now }
            if page != .letters { page = .letters; rebuild() } else { autoShift() }
        case .ret: delegate?.insert("\n"); autoShift()
        case .shift:
            let now = CACurrentMediaTime(); shift = shift == 0 ? 1 : (shift == 1 && now - lastShift < 0.35 ? 2 : 0); lastShift = now; rebuild()
        case .letters: page = .letters; rebuild()
        case .numbers: page = .numbers; rebuild()
        case .symbols: page = .symbols; rebuild()
        case .lang: arabic.toggle(); UserDefaults.standard.set(arabic, forKey: "arabic"); page = .letters; shift = 0; rebuild(); autoShift()
        case .globe: delegate?.nextKeyboard()
        case .delete: break
        }
    }
    func autoShift() {
        guard !arabic, page == .letters, shift != 2 else { return }
        let b = (delegate?.textBefore ?? ""), t = b.trimmingCharacters(in: .whitespaces)
        let want = t.isEmpty || b.hasSuffix("\n") || (b.hasSuffix(" ") && ".?!".contains(t.last!)) ? 1 : 0
        if want != shift { shift = want; rebuild() }
    }

    // MARK: letter bubble and long-press choices
    private func showBubble(_ p: Press, _ items: [String]) {
        guard let c = p.cap else { return }
        bubble.subviews.forEach { $0.removeFromSuperview() }; p.alts = []; p.pick = 0
        let w = max(CGFloat(items.count) * 42, 42), h: CGFloat = 48
        let x = min(max(4, c.frame.midX - w / 2), bounds.width - w - 4)
        bubble.frame = CGRect(x: x, y: max(2, c.frame.minY - h - 6), width: w, height: h)
        for (i, s) in items.enumerated() {
            let l = UILabel(frame: CGRect(x: CGFloat(i) * w / CGFloat(items.count), y: 0, width: w / CGFloat(items.count), height: h).insetBy(dx: 2, dy: 3))
            l.text = s; l.textAlignment = .center; l.font = .systemFont(ofSize: 28); l.textColor = dark ? .white : .black
            l.layer.cornerRadius = 8; l.clipsToBounds = true; bubble.addSubview(l); p.alts.append(l)
        }
        bubble.isHidden = false; bringSubviewToFront(bubble)
    }
    private func highlight(_ p: Press, _ i: Int) {
        p.pick = i
        for (k, l) in p.alts.enumerated() { l.backgroundColor = k == i ? UIColor(hex: 0x2f78b7) : .clear; l.textColor = k == i || dark ? .white : .black }
    }

    /// Used by the app's preview: presses a key the way a finger would.
    func simulate(_ s: String) {
        let k: KeyKind = s == " " ? .space : .char(s)
        guard let c = caps.flatMap({ $0 }).first(where: { $0.key.kind == k }) else { return }
        let p = Press(); p.cap = c; color(c, on: true); tellCat(c.center, down: true); tap(c); if k != .space { showBubble(p, [s]) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { self.finish(p); self.cat.lift() }
    }
}
