import UIKit

/// The small frameless cat that lives on the keyboard. Stroke or tap it, tap twice to swap Murhaf and Tota, hold and drag to move it.
final class MiniCat: UIView {
    var size = Settings.sizes[1] { didSet { if size != oldValue { brain.pixels = size.width > 100 ? 495 : 330; setNeedsDisplay() } } }
    let brain = CatBrain(pixels: 330, cached: 18)
    var moved: (() -> Void)?
    var dark = false { didSet { if dark != oldValue { setNeedsDisplay() } } }
    private var link: CADisplayLink?, at = CGPoint.zero, rubbed: CGFloat = 0, grab = CGPoint.zero

    private final class Ticker: NSObject {
        weak var v: MiniCat?
        init(_ v: MiniCat) { self.v = v }
        @objc func tick(_ l: CADisplayLink) { if let v = v { if v.brain.step() { v.setNeedsDisplay() } } else { l.invalidate() } }
    }
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isAccessibilityElement = true; accessibilityLabel = "القط"
        let two = UITapGestureRecognizer(target: self, action: #selector(swap)); two.numberOfTapsRequired = 2
        let one = UITapGestureRecognizer(target: self, action: #selector(tap(_:))); one.require(toFail: two)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(drag(_:))); hold.minimumPressDuration = 0.3
        [two, one, hold].forEach(addGestureRecognizer)
    }
    required init?(coder: NSCoder) { fatalError() }

    func start() {
        guard link == nil else { return }
        let l = CADisplayLink(target: Ticker(self), selector: #selector(Ticker.tick(_:))); l.preferredFramesPerSecond = 24; l.add(to: .main, forMode: .common); link = l
    }
    func stop() { link?.invalidate(); link = nil; brain.forgetPictures() }

    @objc private func swap() { brain.setKind(1 - brain.kind); brain.pet() }
    @objc private func tap(_ g: UITapGestureRecognizer) {
        let p = g.location(in: self), nose = CGPoint(x: bounds.width * 0.42, y: bounds.height * 0.34)
        if hypot(p.x - nose.x, p.y - nose.y) < bounds.width * 0.14 { brain.boop() } else { brain.pet() }
    }
    @objc private func drag(_ g: UILongPressGestureRecognizer) {
        guard let s = superview else { return }
        let p = g.location(in: s)
        switch g.state {
        case .began: grab = CGPoint(x: center.x - p.x, y: center.y - p.y); UIView.animate(withDuration: 0.15) { self.transform = CGAffineTransform(scaleX: 1.2, y: 1.2) }
        case .changed: center = CGPoint(x: p.x + grab.x, y: p.y + grab.y)
        default:
            UIView.animate(withDuration: 0.15) { self.transform = .identity }
            UserDefaults.standard.set(Double(center.x / max(1, s.bounds.width)), forKey: "catX"); UserDefaults.standard.set(Double(center.y / max(1, s.bounds.height)), forKey: "catY"); moved?()
        }
    }
    /// Puts the cat where it was last left; first time, on the left of the suggestion row.
    func settle(in b: CGRect) {
        let d = UserDefaults.standard, w = size.width / 2, h = size.height / 2
        let x = d.object(forKey: "catX") as? Double ?? 0, y = d.object(forKey: "catY") as? Double ?? 0
        transform = .identity; bounds = CGRect(origin: .zero, size: size)
        center = CGPoint(x: min(max(CGFloat(x) * b.width, w + 5), b.width - w - 5), y: min(max(CGFloat(y) * b.height, h + 1), b.height - h - 1))
    }
    override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) { rubbed = 0; at = t.first?.location(in: self) ?? .zero }
    override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) {
        guard let p = t.first?.location(in: self) else { return }
        rubbed += hypot(p.x - at.x, p.y - at.y); at = p; if rubbed > 24 { rubbed = 0; brain.pet() }
    }
    override func draw(_ rect: CGRect) {
        // a thin light rim keeps the black cat visible on a dark keyboard
        if dark, let c = UIGraphicsGetCurrentContext() { c.setShadow(offset: .zero, blur: 2, color: UIColor(white: 1, alpha: 0.7).cgColor); c.beginTransparencyLayer(auxiliaryInfo: nil); brain.draw(in: bounds.size, panel: false); c.endTransparencyLayer() }
        else { brain.draw(in: bounds.size, panel: false) }
    }
}
