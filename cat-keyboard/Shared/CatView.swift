import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
}

/// Murhaf and Tota with their own little keyboard and mouse.
/// Their poses are pictures rendered from the KuroCat 3D engine (see LICENSE-KuroCat.txt), so the keyboard stays light on memory.
final class CatView: UIView {
    static let names = ["مرهف", "توته"]
    private static let files = ["murhaf", "tota"]
    private static let kindKey = "cat"
    private struct Pop { var text: String, x: CGFloat, y: CGFloat, born: Double, dx: CGFloat, turn: CGFloat }

    private(set) var kind = min(1, max(0, UserDefaults.standard.integer(forKey: CatView.kindKey)))
    var showsPanel = true
    var onSwitch: (() -> Void)?

    private let cache = NSCache<NSString, UIImage>()
    private var link: CADisplayLink?, current = "", pops: [Pop] = [], hits: [Double] = []
    private var now = CACurrentMediaTime(), last = CACurrentMediaTime()
    private var key = 0, keyUntil = 0.0, mouse = 7, mouseUntil = 0.0, madFrom = -100.0, happyFrom = -100.0, blinkFrom = -100.0, nextBlink = 0.0, sleepFrom = 0.0
    private var rubbed: CGFloat = 0, rubLast = CGPoint.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw; cache.countLimit = 36
        isAccessibilityElement = true; accessibilityLabel = CatView.names[kind]
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
        addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(held(_:))))
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: driving it
    private final class Ticker: NSObject {
        weak var view: CatView?
        init(_ v: CatView) { view = v }
        @objc func tick(_ l: CADisplayLink) { if let v = view { v.step() } else { l.invalidate() } }
    }
    func start() {
        guard link == nil else { return }
        last = CACurrentMediaTime(); sleepFrom = 0
        let l = CADisplayLink(target: Ticker(self), selector: #selector(Ticker.tick(_:)))
        l.preferredFramesPerSecond = 30; l.add(to: .main, forMode: .common); link = l
    }
    func stop() { link?.invalidate(); link = nil; cache.removeAllObjects() }
    private func wake() { last = CACurrentMediaTime(); sleepFrom = 0 }

    func setKind(_ k: Int) {
        kind = min(1, max(0, k)); UserDefaults.standard.set(kind, forKey: CatView.kindKey)
        cache.removeAllObjects(); current = ""; accessibilityLabel = CatView.names[kind]; wake(); setNeedsDisplay(); onSwitch?()
    }
    func toggleKind() { setKind(1 - kind) }

    /// Presses the key at the same spot on the cat's keyboard. `row` 0-3, `x` 0-1.
    func press(row: Int, x: CGFloat, label: String) {
        wake()
        let t = CACurrentMediaTime()
        if label == "⌫" { key = 34 } else if label == "↵" { key = 35 } else if row >= 3 { key = 33 } else { key = row * 11 + min(10, max(0, Int(x * 11))) }
        keyUntil = t + 0.16
        hits.append(t); hits.removeAll { t - $0 > 1 }
        if hits.count > 10 { madFrom = t; hits = [] }
        // the cat faces us, so its keyboard is seen from the other side
        let px = key >= 33 ? 0.5 : 0.86 - 0.62 * CGFloat(key % 11) / 10
        pops.append(Pop(text: label, x: px, y: 0.72, born: t, dx: .random(in: -0.12...0.12), turn: .random(in: -0.3...0.3)))
        if pops.count > 6 { pops.removeFirst() }
    }
    /// Finger position over the whole keyboard, both axes 0-1.
    func finger(_ p: CGPoint, down: Bool) {
        wake()
        mouse = min(2, max(0, Int(p.y * 3))) * 5 + min(4, max(0, Int(p.x * 5))); mouseUntil = CACurrentMediaTime() + 0.7
    }
    func lift() {}

    @objc private func tapped() { wake(); happyFrom = CACurrentMediaTime(); madFrom = -100 }
    @objc private func held(_ g: UILongPressGestureRecognizer) { if g.state == .began { toggleKind() } }
    override func touchesBegan(_ t: Set<UITouch>, with event: UIEvent?) { rubbed = 0; rubLast = t.first?.location(in: self) ?? .zero; wake() }
    override func touchesMoved(_ t: Set<UITouch>, with event: UIEvent?) {
        guard let p = t.first?.location(in: self) else { return }
        rubbed += hypot(p.x - rubLast.x, p.y - rubLast.y); rubLast = p; wake()
        if rubbed > 40 { rubbed = 0; if CACurrentMediaTime() - happyFrom > 1.2 { happyFrom = CACurrentMediaTime() }; madFrom = -100 }
    }

    // MARK: choosing the picture
    private func pick() -> String {
        if now < keyUntil { return "key\(key)" }
        let h = now - happyFrom; if h < 2 { return "happy\(min(9, Int(h * 5)))" }
        let m = now - madFrom; if m < 2.4 { return "mad\(min(9, Int(m * 4.2)))" }
        if now < mouseUntil { return "mouse\(mouse)" }
        if now - last > 25 {
            if sleepFrom == 0 { sleepFrom = now }
            let k = Int((now - sleepFrom) * 3) % 22; return "sleep\(k < 12 ? k : 22 - k)"
        }
        if now > nextBlink { blinkFrom = now; nextBlink = now + .random(in: 3...6.5) }
        let b = now - blinkFrom; if b < 0.18 { return "blink2" }
        let k = Int(now * 7) % 30; return "idle\(k < 16 ? k : 30 - k)"
    }
    private func step() {
        now = CACurrentMediaTime()
        let had = !pops.isEmpty; pops.removeAll { now - $0.born > 0.95 }
        let n = pick()
        if n != current || had { current = n; setNeedsDisplay() }
    }
    private func picture(_ n: String) -> UIImage? {
        let id = "\(CatView.files[kind])_\(n)"
        if let i = cache.object(forKey: id as NSString) { return i }
        guard let path = Bundle(for: CatView.self).path(forResource: id, ofType: "png"), let i = UIImage(contentsOfFile: path) else { return nil }
        cache.setObject(i, forKey: id as NSString); return i
    }

    // MARK: drawing
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        if showsPanel {
            c.saveGState(); c.addPath(CGPath(roundedRect: bounds, cornerWidth: 16, cornerHeight: 16, transform: nil)); c.clip()
            let cols = [UIColor(hex: 0xfde7d6).cgColor, UIColor(hex: 0xdfeaf4).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 1]) { c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: bounds.height), options: []) }
            c.restoreGState()
        }
        if current.isEmpty { current = "idle0" }
        let s = min(bounds.width / 330, bounds.height / 296), box = CGRect(x: (bounds.width - 330 * s) / 2, y: bounds.height - 296 * s, width: 330 * s, height: 296 * s)
        picture(current)?.draw(in: box)

        // letters hop off the little keyboard
        let ink = UIColor(hex: 0x1d1a20), u = box.height / 100
        for p in pops {
            let k = CGFloat((now - p.born) / 0.95), up = 1 - (1 - k) * (1 - k)
            let attr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 13 * u, weight: .bold), .foregroundColor: ink]
            let text = p.text as NSString, size = text.size(withAttributes: attr), w = max(20 * u, size.width + 8 * u), h = 19 * u
            c.saveGState(); c.setAlpha(min(1, (1 - k) * 2.6))
            c.translateBy(x: min(max(box.minX + (p.x + p.dx * up) * box.width, w / 2 + 1), bounds.width - w / 2 - 1), y: box.minY + (p.y - 0.5 * up) * box.height); c.rotate(by: p.turn * up)
            let grow = min(1, 0.5 + k * 5); c.scaleBy(x: grow, y: grow)
            c.setFillColor(ink.cgColor); c.addPath(CGPath(roundedRect: CGRect(x: -w / 2, y: -h / 2 + 2 * u, width: w, height: h), cornerWidth: 5 * u, cornerHeight: 5 * u, transform: nil)); c.fillPath()
            let face = CGPath(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerWidth: 5 * u, cornerHeight: 5 * u, transform: nil)
            c.setFillColor(UIColor(hex: 0xfffdf8).cgColor); c.addPath(face); c.fillPath()
            c.setStrokeColor(ink.cgColor); c.setLineWidth(1.1 * u); c.addPath(face); c.strokePath()
            text.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2), withAttributes: attr); c.restoreGState()
        }
    }
}
