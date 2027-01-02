import UIKit

/// The small frameless cat that lives on the keyboard. Stroke or tap it, tap twice to swap Murhaf and Tota,
/// hold and drag to move it, hold and let go for its choices. Everything it shows is a ready-made layer, so it costs typing nothing.
final class MiniCat: UIView {
    var size = Settings.sizes[1] { didSet { if size != oldValue { fit() } } }
    let brain = CatBrain(pixels: 285, cached: 24)
    var moved: (() -> Void)?, dragging: (() -> Void)?, held: (() -> Void)?, swapped: (() -> Void)?
    var dark = false { didSet { brain.rim = dark } }
    private let pic = CALayer()
    private var link: CADisplayLink?, at = CGPoint.zero, rubbed: CGFloat = 0, grab = CGPoint.zero, from = CGPoint.zero, plates: [String: CGImage] = [:], flying = 0

    private final class Ticker: NSObject {
        weak var v: MiniCat?
        init(_ v: MiniCat) { self.v = v }
        @objc func tick(_ l: CADisplayLink) { if let v = v { v.tick() } else { l.invalidate() } }
    }
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear; isAccessibilityElement = true; accessibilityLabel = "القط"
        pic.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]; layer.addSublayer(pic); fit()
        brain.onPop = { [weak self] t, path in self?.fly(t, path) }
        let two = UITapGestureRecognizer(target: self, action: #selector(swap)); two.numberOfTapsRequired = 2
        let one = UITapGestureRecognizer(target: self, action: #selector(tap(_:))); one.require(toFail: two)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(drag(_:))); hold.minimumPressDuration = 0.3
        [two, one, hold].forEach(addGestureRecognizer)
    }
    required init?(coder: NSCoder) { fatalError() }
    private func fit() { brain.pixels = size.width * (BoardView.isPad ? 2 : 3); plates = [:]; pic.frame = CGRect(origin: .zero, size: size) }

    func start() {
        guard link == nil else { return }
        let l = CADisplayLink(target: Ticker(self), selector: #selector(Ticker.tick(_:))); l.preferredFramesPerSecond = 24; l.add(to: .main, forMode: .common); link = l
        brain.greet()
    }
    func stop() { link?.invalidate(); link = nil; brain.forgetPictures(); plates = [:] }
    private func tick() { if !zs.isEmpty, !brain.shown.hasPrefix("sleep") { zs.forEach { $0.removeFromSuperlayer() }; zs = [] }; if !isHidden, brain.shown.hasPrefix("sleep"), CACurrentMediaTime() - lastZ > 1.4 { lastZ = CACurrentMediaTime(); snore() }; if !isHidden, brain.step(), let i = brain.picture()?.cgImage { pic.contents = i } }

    private var lastZ = 0.0, zs: [CALayer] = []
    /// For the tests.
    var snoring: Int { zs.count }
    /// A clear z that grows as it floats up from his ear.
    private func snore() {
        let id = dark ? "zd" : "zl", u = size.height * 0.24
        if plates[id] == nil {
            let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: u, weight: .heavy), .foregroundColor: dark ? UIColor.white : UIColor(hex: 0x1d1a20)], f = UIGraphicsImageRendererFormat(); f.scale = 3; f.preferredRange = .standard
            let t = "z" as NSString, s = t.size(withAttributes: a); plates[id] = UIGraphicsImageRenderer(size: s, format: f).image { _ in t.draw(at: .zero, withAttributes: a) }.cgImage
        }
        guard let i = plates[id] else { return }
        let l = CALayer(); l.contents = i; l.bounds = CGRect(x: 0, y: 0, width: CGFloat(i.width) / 3, height: CGFloat(i.height) / 3); l.opacity = 0
        let go = CABasicAnimation(keyPath: "position"); go.fromValue = CGPoint(x: size.width * 0.62, y: size.height * 0.26); go.toValue = CGPoint(x: size.width * 0.78, y: size.height * 0.1)
        let grow = CABasicAnimation(keyPath: "transform.scale"); grow.fromValue = 0.5; grow.toValue = 1
        let fade = CAKeyframeAnimation(keyPath: "opacity"); fade.values = [0, 1, 1, 0]; fade.keyTimes = [0, 0.2, 0.7, 1]
        let all = CAAnimationGroup(); all.animations = [go, grow, fade]; all.duration = 2.2; layer.addSublayer(l); zs.append(l)
        CATransaction.begin(); CATransaction.setCompletionBlock { [weak self] in l.removeFromSuperlayer(); self?.zs.removeAll { $0 === l } }; l.add(all, forKey: "z"); CATransaction.commit()
    }
    private func plate(_ t: String) -> CGImage? {
        if let i = plates[t] { return i }
        let u = size.height / 100, ink = UIColor(hex: 0x1d1a20), attr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 11 * u, weight: .bold), .foregroundColor: ink]
        let ts = (t as NSString).size(withAttributes: attr), w = max(16 * u, ts.width + 6 * u), h = 15.5 * u, f = UIGraphicsImageRendererFormat(); f.scale = 3; f.preferredRange = .standard
        let i = UIGraphicsImageRenderer(size: CGSize(width: w + 2 * u, height: h + 3 * u), format: f).image { _ in
            ink.setFill(); UIBezierPath(roundedRect: CGRect(x: u, y: 2.5 * u, width: w, height: h), cornerRadius: 4 * u).fill()
            let p = UIBezierPath(roundedRect: CGRect(x: u, y: u, width: w, height: h), cornerRadius: 4 * u); UIColor(hex: 0xfffdf8).setFill(); p.fill(); ink.setStroke(); p.lineWidth = 0.8 * u; p.stroke()
            (t as NSString).draw(at: CGPoint(x: u + (w - ts.width) / 2, y: u + (h - ts.height) / 2), withAttributes: attr)
        }.cgImage
        if plates.count > 60 { plates = [:] }
        plates[t] = i; return i
    }
    private func fly(_ t: String, _ a: CatBrain.Path) {
        guard !isHidden, link != nil, flying < 8, let i = plate(t) else { return }
        let l = CALayer(), w = CGFloat(i.width) / 3, h = CGFloat(i.height) / 3; l.contents = i; l.bounds = CGRect(x: 0, y: 0, width: w, height: h); l.opacity = 0
        func p(_ k: CGFloat) -> CGPoint { CGPoint(x: min(max((a.x + (a.toX - a.x) * k) * size.width, w / 2 - min(5, frame.minX)), size.width - w / 2 + 5), y: (a.y + (a.toY - a.y) * k) * size.height) }
        let go = CABasicAnimation(keyPath: "position"); go.fromValue = p(0); go.toValue = p(1); go.timingFunction = CAMediaTimingFunction(name: .linear)      // even speed keeps the letters apart
        let spin = CABasicAnimation(keyPath: "transform.rotation.z"); spin.fromValue = 0; spin.toValue = a.turn; spin.timingFunction = go.timingFunction
        let grow = CAKeyframeAnimation(keyPath: "transform.scale"); grow.values = [0.5, 1, 1]; grow.keyTimes = [0, 0.1, 1]
        let fade = CAKeyframeAnimation(keyPath: "opacity"); fade.values = [1, 1, 0]; fade.keyTimes = [0, 0.6, 1]
        let all = CAAnimationGroup(); all.animations = [go, spin, grow, fade]; all.duration = flying > 2 ? 0.7 : 0.9
        flying += 1; layer.addSublayer(l)
        CATransaction.begin(); CATransaction.setCompletionBlock { [weak self] in l.removeFromSuperlayer(); self?.flying -= 1 }; l.add(all, forKey: "fly"); CATransaction.commit()
    }

    @objc private func swap() { swapped?(); brain.pet() }
    @objc private func tap(_ g: UITapGestureRecognizer) {
        let p = g.location(in: self), nose = CGPoint(x: bounds.width * 0.42, y: bounds.height * 0.34)
        if hypot(p.x - nose.x, p.y - nose.y) < bounds.width * 0.14 { brain.boop() } else { brain.pet() }
    }
    @objc private func drag(_ g: UILongPressGestureRecognizer) {
        guard let s = superview else { return }
        let p = g.location(in: s)
        switch g.state {
        case .began: from = p; grab = CGPoint(x: center.x - p.x, y: center.y - p.y); UIView.animate(withDuration: 0.15) { self.transform = CGAffineTransform(scaleX: 1.12, y: 1.12) }
        case .changed: center = CGPoint(x: p.x + grab.x, y: p.y + grab.y); dragging?()
        default:
            UIView.animate(withDuration: 0.15) { self.transform = .identity }
            if hypot(p.x - from.x, p.y - from.y) < 8 { moved?(); if g.state == .ended { held?() }; return }
            UserDefaults.standard.set(Double(center.x / max(1, s.bounds.width)), forKey: "catX"); UserDefaults.standard.set(Double(center.y / max(1, s.bounds.height)), forKey: "catY"); moved?()
        }
    }
    /// Puts the cat where it was last left; first time, on the left of the suggestion row.
    func settle(in b: CGRect, above keys: CGFloat?) {
        let d = UserDefaults.standard, w = size.width / 2, h = size.height / 2
        let x = d.object(forKey: "catX") as? Double ?? 0, y = d.object(forKey: "catY") as? Double ?? 0
        transform = .identity; bounds = CGRect(origin: .zero, size: size)
        center = CGPoint(x: min(max(CGFloat(x) * b.width, w + 5), max(w + 5, b.width - w - 5)), y: min(max(CGFloat(y) * b.height, h + 1), max(h + 1, b.height - h - 1)))
        if let k = keys, center.y < k + h * 0.4 { center.y = max(h + 1, k - h - 1) }      // left near the words: he sits beside them, never half on the keys
    }
    override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) { rubbed = 0; at = t.first?.location(in: self) ?? .zero }
    override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) {
        guard let p = t.first?.location(in: self) else { return }
        rubbed += hypot(p.x - at.x, p.y - at.y); at = p; if rubbed > 24 { rubbed = 0; brain.pet() }
    }
    override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) {}
    override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) {}
}

/// The cat's choices, right on the keyboard: which cat, how big, and the colour of its little keyboard.
final class CatPanel: UIView {
    private let change: (Settings) -> Void, close: () -> Void
    private var now: Settings, dots: [UIButton] = []
    private let who = UISegmentedControl(items: CatBrain.names), size = UISegmentedControl(items: ["صغير", "وسط", "كبير"]), rows = UIStackView(), temper = UISwitch()
    init(_ s: Settings, dark: Bool, change: @escaping (Settings) -> Void, close: @escaping () -> Void) {
        now = s; self.change = change; self.close = close; super.init(frame: .zero)
        overrideUserInterfaceStyle = dark ? .dark : .light
        who.selectedSegmentIndex = s.cat; size.selectedSegmentIndex = s.size
        [who, size].forEach { $0.semanticContentAttribute = .forceRightToLeft; $0.addTarget(self, action: #selector(picked), for: .valueChanged) }
        let colors = UIStackView(); colors.distribution = .equalSpacing; colors.alignment = .center; colors.semanticContentAttribute = .forceRightToLeft
        for (i, t) in Theme.all.enumerated() {
            let b = UIButton(type: .custom); b.tag = i; b.backgroundColor = t.swatch; b.layer.cornerRadius = 17; b.layer.borderColor = UIColor.systemBlue.cgColor; b.accessibilityLabel = t.name
            b.widthAnchor.constraint(equalToConstant: 34).isActive = true; b.heightAnchor.constraint(equalToConstant: 34).isActive = true
            b.addTarget(self, action: #selector(paint(_:)), for: .touchUpInside); colors.addArrangedSubview(b); dots.append(b)
        }
        let done = UIButton(type: .system); done.setTitle("تم", for: .normal); done.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold); done.addTarget(self, action: #selector(finish), for: .touchUpInside)
        rows.axis = .vertical; rows.distribution = .equalSpacing; 
        let say = UILabel(); say.text = "عصبيته تلخبط الكتابة"; say.font = .systemFont(ofSize: 16); say.textColor = .label; say.textAlignment = .right; say.adjustsFontSizeToFitWidth = true
        temper.isOn = s.wild; temper.accessibilityLabel = say.text; temper.addTarget(self, action: #selector(picked), for: .valueChanged)
        let last = UIStackView(arrangedSubviews: [say, temper, UIView(), done]); last.spacing = 10; last.alignment = .center; last.semanticContentAttribute = .forceRightToLeft
        [who, size, colors, last].forEach(rows.addArrangedSubview); addSubview(rows); mark()
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() { super.layoutSubviews(); rows.frame = bounds.insetBy(dx: max(18, (bounds.width - 520) / 2), dy: max(8, (bounds.height - 280) / 2)) }
    private func mark() { for b in dots { b.layer.borderWidth = b.tag == now.color ? 3 : 0 } }
    @objc private func picked() { now.cat = who.selectedSegmentIndex; now.size = size.selectedSegmentIndex; now.wild = temper.isOn; change(now) }
    @objc private func paint(_ b: UIButton) { now.color = b.tag; mark(); change(now) }
    @objc private func finish() { close() }
}
