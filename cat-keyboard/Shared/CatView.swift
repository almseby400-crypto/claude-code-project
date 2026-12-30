import UIKit

/// Builds a CGPath from the small set of absolute SVG commands the drawing uses.
func svgPath(_ s: String) -> CGPath {
    let p = CGMutablePath()
    var cmd: Character = "M", nums: [CGFloat] = [], cur = "", lastCtrl: CGPoint? = nil
    func pushNumber() { if let v = Double(cur) { nums.append(CGFloat(v)) }; cur = "" }
    func run() {
        func pt(_ i: Int) -> CGPoint { CGPoint(x: nums[i], y: nums[i + 1]) }
        var i = 0
        func need(_ n: Int) -> Bool { i + n <= nums.count }
        switch cmd {
        case "M": if need(2) { p.move(to: pt(0)); i = 2 }; while need(2) { p.addLine(to: pt(i)); i += 2 }; lastCtrl = nil
        case "L": while need(2) { p.addLine(to: pt(i)); i += 2 }; lastCtrl = nil
        case "H": while need(1) { p.addLine(to: CGPoint(x: nums[i], y: p.currentPoint.y)); i += 1 }; lastCtrl = nil
        case "V": while need(1) { p.addLine(to: CGPoint(x: p.currentPoint.x, y: nums[i])); i += 1 }; lastCtrl = nil
        case "C": while need(6) { p.addCurve(to: pt(i + 4), control1: pt(i), control2: pt(i + 2)); lastCtrl = pt(i + 2); i += 6 }
        case "S":
            while need(4) {
                let c = p.currentPoint, l = lastCtrl ?? c
                p.addCurve(to: pt(i + 2), control1: CGPoint(x: 2 * c.x - l.x, y: 2 * c.y - l.y), control2: pt(i))
                lastCtrl = pt(i); i += 4
            }
        case "Q": while need(4) { p.addQuadCurve(to: pt(i + 2), control: pt(i)); i += 4 }; lastCtrl = nil
        case "Z": p.closeSubpath(); lastCtrl = nil
        default: break
        }
        nums = []
    }
    var started = false
    for ch in s {
        if ch.isLetter { pushNumber(); if started { run() }; cmd = ch; started = true }
        else if ch == " " || ch == "," { pushNumber() }
        else if ch == "-" { pushNumber(); cur = "-" }
        else { cur.append(ch) }
    }
    pushNumber(); if started { run() }
    return p
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
}

/// The cat with its own little keyboard and mouse. Drawn in a 400 x 452 space.
final class CatView: UIView {
    static let ties: [UInt32] = [0x2f78b7, 0xc93a35, 0xe98a1f, 0x2f8a5b]
    private static let tieKey = "tie", kindKey = "kind"
    private struct Coat { let fur, soft, line, eye, inner, nose, rim: UIColor; let striped: Bool
        init(_ c: [UInt32], striped: Bool = false) { fur = UIColor(hex: c[0]); soft = UIColor(hex: c[1]); line = UIColor(hex: c[2]); eye = UIColor(hex: c[3]); inner = UIColor(hex: c[4]); nose = UIColor(hex: c[5]); rim = UIColor(hex: c[6]); self.striped = striped } }
    /// Black, white, orange. Long-press the cat to change.
    private static let coats = [Coat([0x17151a, 0x25222a, 0x77717f, 0xcbd77f, 0x6b5350, 0x5d5562, 0x17151a]),
                                Coat([0xfbf8f2, 0xefe8dc, 0x8d8693, 0x4aa3d8, 0xf0aaa0, 0xe08a85, 0xa49cab]),
                                Coat([0xee9444, 0xfbe3c4, 0x9a4a17, 0x8fbf5a, 0xf7b9a0, 0xb5523c, 0xb5561b], striped: true)]

    private struct Art {
        let tail = svgPath("M278 366C330 376 340 330 366 326C382 324 388 336 384 346")
        let body = svgPath("M106 400C92 330 112 212 200 212S308 330 294 400Z")
        let tie = svgPath("M200 236L182 252L190 268L168 342L204 378L236 340L210 268L218 252Z")
        let collar = svgPath("M128 222L146 288L196 246ZM272 222L254 288L204 246Z")
        let collarShade = svgPath("M146 288L196 246L190 240ZM254 288L204 246L210 240Z")
        let ears = svgPath("M98 122C74 78 66 36 76 10C112 20 148 48 168 78ZM302 122C326 78 334 36 324 10C288 20 252 48 232 78Z")
        let innerEars = svgPath("M106 100C92 72 86 48 88 30C112 42 134 60 146 78ZM294 100C308 72 314 48 312 30C288 42 266 60 254 78Z")
        let head = svgPath("M200 62C262 62 298 92 304 140C324 166 318 206 282 224C256 238 228 242 200 242S144 238 118 224C82 206 76 166 96 140C102 92 138 62 200 62Z")
        let muzzle = svgPath("M164 200C164 178 184 172 200 172S236 178 236 200S220 228 200 228S164 222 164 200Z")
        let nose = svgPath("M186 176Q200 170 214 176Q212 190 200 193Q188 190 186 176Z")
        let mouth = svgPath("M200 193V203M200 203Q190 214 177 208M200 203Q210 214 223 208")
        let stripes = svgPath("M200 74V100M176 78L181 98M224 78L219 98M92 160Q106 166 118 163M94 182Q108 186 120 181M308 160Q294 166 282 163M306 182Q292 186 280 181")
        let whiskers = svgPath("M150 190L62 176M150 200L58 204M152 210L70 230M250 190L338 176M250 200L342 204M248 210L330 230")
    }
    private let art = Art()
    private var kind = UserDefaults.standard.integer(forKey: CatView.kindKey)
    private var coat: Coat { CatView.coats[min(max(kind, 0), CatView.coats.count - 1)] }
    private var fur: UIColor { coat.fur }
    private var line: UIColor { coat.line }
    private var eye: UIColor { coat.eye }
    private struct Pop { var text: String, p: CGPoint, born: Double, dx: CGFloat, turn: CGFloat }
    private var pops: [Pop] = []
    private let cream = UIColor(hex: 0xfffdf8), hot = UIColor(hex: 0xf7a83e)

    private struct Paw { var p = CGPoint.zero, target = CGPoint.zero, until = 0.0, ready = false }
    private struct Fly { var text: String, p: CGPoint, born: Double, dx: CGFloat }
    private var paws = [Paw(), Paw()], flies: [Fly] = [], miniKeys: [CGRect] = [], lit: [Int: Double] = [:]
    private var link: CADisplayLink?, now = CACurrentMediaTime(), last = CACurrentMediaTime()
    private var look: CGPoint?, lookUntil = 0.0, happyUntil = 0.0, blinkUntil = 0.0, nextBlink = 0.0, nextZ = 0.0
    private var asleep = false, clicking = false, turn = 0, petted: CGFloat = 0, petLast = CGPoint.zero
    private var e = CGPoint.zero, h = CGPoint.zero, m = CGPoint.zero, mt = CGPoint.zero
    private var tie = UserDefaults.standard.integer(forKey: CatView.tieKey)
    var showsPanel = true

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw
        isAccessibilityElement = true; accessibilityLabel = "القط"
        for r in 0..<3 { for c in 0..<11 { miniKeys.append(CGRect(x: 127 + CGFloat(c) * 23.4, y: 382 + CGFloat(r) * 15, width: 20.5, height: 12.5)) } }
        for (x, w) in [(127, 43.9), (173.8, 137.5), (314.2, 20.5), (337.6, 43.9)] as [(CGFloat, CGFloat)] { miniKeys.append(CGRect(x: x, y: 427, width: w, height: 12.5)) }
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
        addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(held(_:))))
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: driving it
    func start() {
        guard link == nil else { return }
        last = CACurrentMediaTime()
        let l = CADisplayLink(target: Ticker(self), selector: #selector(Ticker.tick)); l.preferredFramesPerSecond = 30
        l.add(to: .main, forMode: .common); link = l
    }
    func stop() { link?.invalidate(); link = nil }
    private final class Ticker: NSObject {
        weak var v: CatView?; init(_ v: CatView) { self.v = v }
        @objc func tick(_ l: CADisplayLink) { if let v = v { v.step() } else { l.invalidate() } }
    }
    private func wake() { last = CACurrentMediaTime(); asleep = false; link?.preferredFramesPerSecond = 30 }

    /// Taps the mini key at the same spot as the real one. `row` 0-3, `x` 0-1.
    func press(row: Int, x: CGFloat, label: String) {
        wake()
        var i = 34
        if row < 3 { i = row * 11 + min(10, max(0, Int(x * 11))) }
        else { i = x < 0.17 ? 33 : x < 0.68 ? 34 : x < 0.78 ? 35 : 36 }
        let r = miniKeys[i], t = CACurrentMediaTime()
        var a = r.midX < 235 ? 0 : 1
        if i == 34 { turn ^= 1; a = turn }
        paws[a].target = CGPoint(x: r.midX, y: r.midY - 4); paws[a].until = t + 0.15
        pops.append(Pop(text: label, p: CGPoint(x: r.midX, y: r.minY), born: t, dx: .random(in: -45...45), turn: .random(in: -0.3...0.3)))
        if pops.count > 8 { pops.removeFirst() }
        lit[i] = t + 0.15; look = nil; lookUntil = t + 0.7
    }
    /// Finger position over the whole keyboard, both axes 0-1.
    func finger(_ p: CGPoint, down: Bool) {
        wake()
        mt = CGPoint(x: min(1, max(-1, p.x * 2 - 1)), y: min(1, max(-1, p.y * 2 - 1)))
        look = p; lookUntil = CACurrentMediaTime() + 1.5; clicking = down
    }
    func lift() { clicking = false }

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        wake()
        if toArt(g.location(in: self)).y > 235 { tie = (tie + 1) % CatView.ties.count; UserDefaults.standard.set(tie, forKey: CatView.tieKey) }
        else { cheer(at: toArt(g.location(in: self))) }
    }
    @objc private func held(_ g: UILongPressGestureRecognizer) { if g.state == .began { setKind((kind + 1) % CatView.coats.count) } }
    func setKind(_ k: Int) { wake(); kind = k; UserDefaults.standard.set(k, forKey: CatView.kindKey); happyUntil = CACurrentMediaTime() + 1; setNeedsDisplay() }
    private func cheer(at p: CGPoint) {
        happyUntil = CACurrentMediaTime() + 1.6
        flies.append(Fly(text: "♥", p: p, born: CACurrentMediaTime(), dx: .random(in: -40...40)))
    }
    override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) { petted = 0; petLast = t.first?.location(in: self) ?? .zero; wake() }
    override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) {
        guard let p = t.first?.location(in: self) else { return }
        petted += hypot(p.x - petLast.x, p.y - petLast.y); petLast = p; wake()
        if petted > 35 { petted = 0; cheer(at: toArt(p)) }
    }

    // MARK: animation
    private var fit: (s: CGFloat, x: CGFloat, y: CGFloat) {
        let pad: CGFloat = showsPanel ? 3 : 0
        let s = min((bounds.width - 2 * pad) / 404, (bounds.height - 2 * pad) / 454)
        return (s, (bounds.width - 400 * s) / 2, bounds.height - pad - 452 * s)
    }
    private func toArt(_ p: CGPoint) -> CGPoint { let f = fit; return CGPoint(x: (p.x - f.x) / f.s, y: (p.y - f.y) / f.s) }
    private var mouse: CGPoint { CGPoint(x: 60 + m.x * 30, y: 411 + m.y * 11) }

    private func step() {
        now = CACurrentMediaTime()
        if !asleep && now - last > 20 { asleep = true; link?.preferredFramesPerSecond = 15 }
        var g = CGPoint.zero
        if now < lookUntil && !asleep { if let l = look { g = CGPoint(x: min(1, max(-1, l.x * 2.4 - 0.5)), y: min(1, max(-1, l.y * 2 - 0.5))) } else { g = CGPoint(x: 0.25, y: 1) } }
        func ease(_ a: inout CGPoint, _ b: CGPoint, _ k: CGFloat) { a.x += (b.x - a.x) * k; a.y += (b.y - a.y) * k }
        ease(&e, g, 0.36); ease(&h, CGPoint(x: g.x, y: asleep ? 2.6 : g.y), 0.15); ease(&m, mt, 0.5)
        if now > nextBlink { blinkUntil = now + 0.13; nextBlink = now + .random(in: 2.2...5.7) }
        if asleep && now > nextZ { nextZ = now + 1.7; flies.append(Fly(text: "z", p: CGPoint(x: 300, y: 90), born: now, dx: 30)) }
        flies.removeAll { now - $0.born > 1.5 }; pops.removeAll { now - $0.born > 1 }; lit = lit.filter { $0.value > now }
        for i in 0..<2 {
            let go = now < paws[i].until
            let rest = i == 1 ? CGPoint(x: 292, y: 378) : CGPoint(x: mouse.x + 1, y: mouse.y - 13)
            let t = go ? paws[i].target : rest
            if !paws[i].ready { paws[i].p = t; paws[i].ready = true }
            let near = i == 0 && !go && hypot(t.x - paws[i].p.x, t.y - paws[i].p.y) < 18
            ease(&paws[i].p, t, go ? 0.82 : near ? 0.9 : 0.45)
        }
        setNeedsDisplay()
    }

    // MARK: drawing
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        func fill(_ p: CGPath, _ col: UIColor) { c.addPath(p); c.setFillColor(col.cgColor); c.fillPath() }
        func stroke(_ p: CGPath, _ col: UIColor, _ w: CGFloat) { c.addPath(p); c.setStrokeColor(col.cgColor); c.setLineWidth(w); c.setLineCap(.round); c.strokePath() }
        func round(_ r: CGRect, _ rad: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil) }
        func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), transform: nil) }

        if showsPanel {
            c.saveGState(); c.addPath(round(bounds, 16)); c.clip()
            let cols = [UIColor(hex: 0xfde7d6).cgColor, UIColor(hex: 0xdfeaf4).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 1]) { c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: bounds.height), options: []) }
            c.restoreGState()
        }
        let f = fit
        c.translateBy(x: f.x, y: f.y); c.scaleBy(x: f.s, y: f.s)

        // tail
        c.saveGState(); c.translateBy(x: 290, y: 360); c.rotate(by: CGFloat(sin(now * 1.96)) * 0.06); c.translateBy(x: -290, y: -360); stroke(art.tail, coat.rim, 30); stroke(art.tail, fur, 25); c.restoreGState()
        // body and tie, breathing
        c.saveGState(); c.translateBy(x: 0, y: 400); c.scaleBy(x: 1, y: 1 + 0.009 * CGFloat(sin(now * 1.75) + 1)); c.translateBy(x: 0, y: -400)
        stroke(art.body, coat.rim, 4); fill(art.body, fur); fill(art.tie, UIColor(hex: 0xf6f2ea))
        c.saveGState(); c.addPath(art.tie); c.clip(); c.rotate(by: -52 * .pi / 180); c.setFillColor(UIColor(hex: CatView.ties[min(max(tie, 0), 3)]).cgColor)
        for i in -30..<30 { c.fill(CGRect(x: CGFloat(i) * 20, y: -700, width: 11, height: 1400)) }
        c.restoreGState()
        fill(art.collar, UIColor(hex: 0xfffdf6)); fill(art.collarShade, UIColor(hex: 0xd9d3c6)); c.restoreGState()
        // head
        c.saveGState(); c.translateBy(x: h.x * 9 + 200, y: h.y * 8 + 220); c.rotate(by: (h.x * 5 + (asleep ? 6 : 0)) * .pi / 180); c.translateBy(x: -200, y: -220)
        stroke(art.ears, coat.rim, 4); fill(art.ears, fur); fill(art.innerEars, coat.inner); stroke(art.head, coat.rim, 4); fill(art.head, fur); fill(art.muzzle, coat.soft)
        if coat.striped { stroke(art.stripes, coat.rim, 9) }
        let glad = now < happyUntil
        for x in [150, 250] as [CGFloat] {
            if asleep || glad || now < blinkUntil {
                let p = CGMutablePath(); p.move(to: CGPoint(x: x - 24, y: 142)); p.addQuadCurve(to: CGPoint(x: x + 24, y: 142), control: CGPoint(x: x, y: glad ? 118 : 158)); stroke(p, eye, 7)
            } else {
                fill(circle(x, 140, 25), eye); let dx = e.x * 9, dy = e.y * 7
                fill(circle(x + dx, 140 + dy, 16), UIColor(hex: 0x0b0a0d)); fill(circle(x - 6 + dx, 133 + dy, 5), .white)
            }
        }
        fill(art.nose, coat.nose); stroke(art.mouth, line, 4); stroke(art.whiskers, line, 2.6); c.restoreGState()
        // mouse
        fill(round(CGRect(x: 8, y: 374, width: 104, height: 72), 14), UIColor(hex: 0x1d1a20, alpha: 0.12))
        let mp = mouse, ink = UIColor(hex: 0x1d1a20)
        c.saveGState(); c.translateBy(x: mp.x, y: mp.y)
        stroke(svgPath("M0 -22C2 -40 -8 -46 -4 -60"), ink, 3)
        let mr = round(CGRect(x: -19, y: -25, width: 38, height: 50), 19); fill(mr, cream)
        if clicking { c.saveGState(); c.addPath(mr); c.clip(); c.setFillColor(hot.cgColor); c.fill(CGRect(x: -19, y: -25, width: 19, height: 21)); c.restoreGState() }
        stroke(mr, ink, 3); stroke(svgPath("M0 -24V-4M-18 -4H18"), ink, 2.5); c.restoreGState()
        // keyboard
        fill(round(CGRect(x: 118, y: 380, width: 274, height: 70), 12), UIColor(hex: 0x0f0d12)); fill(round(CGRect(x: 118, y: 375, width: 274, height: 70), 12), UIColor(hex: 0x3a3642))
        for (i, r) in miniKeys.enumerated() {
            let col = lit[i] != nil ? UIColor(hex: 0x8fc4ea) : i == 32 || i == 36 ? hot : [11, 22, 33, 35].contains(i) ? UIColor(hex: 0xcfccc6) : cream
            fill(round(r, 3), col)
        }
        // arms
        for i in 0..<2 {
            let s = CGPoint(x: i == 1 ? 272 : 128, y: 290), p = paws[i].p, a = CGMutablePath()
            a.move(to: s); a.addQuadCurve(to: p, control: CGPoint(x: (s.x + p.x) / 2 + (i == 1 ? 14 : -14), y: (s.y + p.y) / 2))
            c.saveGState(); c.addPath(a.copy(strokingWithWidth: 39, lineCap: .round, lineJoin: .round, miterLimit: 1)); c.clip()
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [line.withAlphaComponent(0).cgColor, line.cgColor] as CFArray, locations: [0.15, 0.7]) { c.drawLinearGradient(g, start: s, end: p, options: [.drawsAfterEndLocation]) }
            c.restoreGState()
            let pad = CGPath(ellipseIn: CGRect(x: p.x - 22, y: p.y - 17, width: 44, height: 34), transform: nil)
            stroke(pad, line, 5); fill(pad, fur); stroke(a, fur, 34)
            let toes = CGMutablePath()
            for d in [-7, 7] as [CGFloat] { toes.move(to: CGPoint(x: p.x + d, y: p.y + 4)); toes.addLine(to: CGPoint(x: p.x + d, y: p.y + 13)) }
            stroke(toes, line, 2.5)
        }
        // letters popping off the little keyboard
        for v in pops {
            let k = CGFloat(now - v.born), up = 1 - (1 - k) * (1 - k), big = min(1, 0.5 + k * 4), fade = min(1, (1 - k) * 2.5)
            let text = v.text as NSString, attr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 46, weight: .bold), .foregroundColor: ink]
            let size = text.size(withAttributes: attr), w = max(70, size.width + 26), x = min(max(v.p.x + v.dx * up, w / 2), 400 - w / 2)
            c.saveGState(); c.setAlpha(fade); c.translateBy(x: x, y: v.p.y - 30 - 210 * up); c.rotate(by: v.turn * up); c.scaleBy(x: big, y: big)
            fill(round(CGRect(x: -w / 2, y: -26, width: w, height: 64), 16), ink)
            let face = round(CGRect(x: -w / 2, y: -33, width: w, height: 64), 16); fill(face, cream); stroke(face, ink, 4)
            text.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2 - 1), withAttributes: attr); c.restoreGState()
        }
        // hearts and z
        for v in flies {
            let k = CGFloat((now - v.born) / 1.5), col = v.text == "z" ? UIColor(hex: 0x4a4552) : UIColor(hex: 0xd9482b)
            (v.text as NSString).draw(at: CGPoint(x: v.p.x + v.dx * k - 20, y: max(0, v.p.y - 40 - 90 * k)), withAttributes: [.font: UIFont.systemFont(ofSize: 62, weight: .black), .foregroundColor: col.withAlphaComponent(1 - k)])
        }
    }
}
