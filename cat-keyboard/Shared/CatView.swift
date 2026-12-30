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
    private struct Coat {
        let fur, soft, line, eye, inner, nose, rim, hi, eye2, lid: UIColor; let striped: Bool
        init(_ c: [UInt32], striped: Bool = false) {
            fur = UIColor(hex: c[0]); soft = UIColor(hex: c[1]); line = UIColor(hex: c[2]); eye = UIColor(hex: c[3]); inner = UIColor(hex: c[4])
            nose = UIColor(hex: c[5]); rim = UIColor(hex: c[6]); hi = UIColor(hex: c[7]); eye2 = UIColor(hex: c[8]); lid = UIColor(hex: c[9]); self.striped = striped
        }
    }
    /// Black, white, orange. Long-press the cat to change.
    private static let coats = [Coat([0x141217, 0x2a2630, 0x7d7786, 0xd3df7c, 0x6b5350, 0x6a616f, 0x141217, 0x322e39, 0x93a63f, 0xd3df7c]),
                                Coat([0xf4efe6, 0xfffdf9, 0x978da0, 0x7cc8ee, 0xf0aaa0, 0xe08a85, 0xa49cab, 0xffffff, 0x2e7fb8, 0x6b6273]),
                                Coat([0xe98a38, 0xfff0d9, 0x9a4a17, 0xc3e07c, 0xf7b9a0, 0xb5523c, 0xb5561b, 0xf8b267, 0x6a9a3c, 0x7a3510], striped: true)]

    private struct Art {
        let tail = svgPath("M262 360C312 380 334 350 338 318C341 292 360 282 372 296")
        let body = svgPath("M200 212C156 212 134 240 126 288C116 326 104 352 116 374C124 388 276 388 284 374C296 352 284 326 272 288C266 240 244 212 200 212Z")
        let haunch = svgPath("M137 368C116 346 126 312 156 312M263 368C284 346 274 312 244 312")
        let feet = svgPath("M126 372C124 356 142 350 158 352C174 354 178 364 174 374ZM274 372C276 356 258 350 242 352C226 354 222 364 226 374Z")
        let tieShade = svgPath("M190 264L210 264L230 326Q218 344 200 356Q182 344 170 326Z")
        let tie = svgPath("M191 262H209L229 324Q216 342 200 354Q184 342 171 324Z")
        let knot = svgPath("M184 238H216Q219 252 210 266H190Q181 252 184 238Z")
        let fold = svgPath("M190 266Q200 270 210 266")
        let collar = svgPath("M136 222Q138 256 152 280Q176 268 193 243Q170 236 150 220ZM264 222Q262 256 248 280Q224 268 207 243Q230 236 250 220Z")
        let ears = svgPath("M102 134C84 98 78 54 86 28C89 19 97 17 105 21C134 34 160 54 178 84ZM298 134C316 98 322 54 314 28C311 19 303 17 295 21C266 34 240 54 222 84Z")
        let innerEars = svgPath("M110 108C98 84 94 58 98 40C120 50 140 66 152 84ZM290 108C302 84 306 58 302 40C280 50 260 66 248 84Z")
        let earFluff = svgPath("M118 108Q112 86 104 74M130 98Q124 80 114 66M282 108Q288 86 296 74M270 98Q276 80 286 66")
        let head = svgPath("M200 66C252 66 292 90 303 134C308 154 312 164 308 180C302 214 262 239 200 239S98 214 92 180C88 164 92 154 97 134C108 90 148 66 200 66Z")
        let stripes = svgPath("M200 76V102M177 80Q180 92 183 100M223 80Q220 92 217 100M97 160Q110 168 124 166M100 184Q114 189 128 184M303 160Q290 168 276 166M300 184Q286 189 272 184")
        let muzzle = svgPath("M200 186C190 180 166 184 166 204C166 220 188 224 200 214C212 224 234 220 234 204C234 184 210 180 200 186Z")
        let nose = svgPath("M188 180Q200 175 212 180Q211 190 200 195Q189 190 188 180Z")
        let shine = svgPath("M193 181Q198 179 203 180")
        let mouth = svgPath("M200 195V203M200 203Q191 213 180 208M200 203Q209 213 220 208")
        let whiskers = svgPath("M158 198Q112 182 66 186M157 206Q110 202 64 212M160 214Q118 220 78 238M242 198Q288 182 334 186M243 206Q290 202 336 212M240 214Q282 220 322 238")
        let mat = svgPath("M20 382H104Q112 382 113 390L116 434Q116 444 106 444H12Q2 444 3 434L10 390Q11 382 20 382Z")
        let caseSide = svgPath("M142 370H372Q380 370 382 378L394 438Q395 450 384 450H130Q119 450 120 438L132 378Q134 370 142 370Z")
        let caseTop = svgPath("M142 366H372Q380 366 382 374L394 431Q395 442 384 442H130Q119 442 120 431L132 374Q134 366 142 366Z")
        let button = svgPath("M0 -24V-4M-17 -4H17")
    }
    private static let cord = svgPath("M0 -22C2 -38 -8 -44 -4 -56")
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
    private var paws = [Paw(), Paw()], flies: [Fly] = [], miniKeys: [[CGPoint]] = [], lit: [Int: Double] = [:]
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
        for r in 0..<3 { for c in 0..<11 { miniKeys.append(CatView.quad(r, CGFloat(c) / 11, 1.0 / 11)) } }
        miniKeys += [CatView.quad(3, 0, 0.17), CatView.quad(3, 0.17, 0.51), CatView.quad(3, 0.68, 0.1), CatView.quad(3, 0.78, 0.22)]
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
        addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(held(_:))))
    }
    required init?(coder: NSCoder) { fatalError() }

    private static func quad(_ row: Int, _ u: CGFloat, _ w: CGFloat) -> [CGPoint] {
        let tops: [CGFloat] = [374, 389.5, 405.5, 422], ends: [CGFloat] = [387, 403, 419.5, 436.5], y = tops[row], b = ends[row], g: CGFloat = 0.006
        func x(_ u: CGFloat, _ y: CGFloat) -> CGFloat { 257 + (u - 0.5) * (230 + (y - 370) * 0.42) }
        return [CGPoint(x: x(u + g, y), y: y), CGPoint(x: x(u + w - g, y), y: y), CGPoint(x: x(u + w - g, b), y: b), CGPoint(x: x(u + g, b), y: b)]
    }
    /// A quad with softened corners, shifted down by `dy` and shortened by `cut`.
    private static func keyPath(_ q: [CGPoint], dy: CGFloat, cut: CGFloat) -> CGPath {
        let p = q.enumerated().map { CGPoint(x: $1.x, y: $1.y + dy - ($0 > 1 ? cut : 0)) }, path = CGMutablePath()
        path.move(to: CGPoint(x: (p[0].x + p[1].x) / 2, y: p[0].y))
        for i in [1, 2, 3, 0] { path.addArc(tangent1End: p[i], tangent2End: p[(i + 1) % 4], radius: 2.2) }
        path.closeSubpath(); return path
    }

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
        let k = miniKeys[i], r = CGRect(x: k[0].x, y: k[0].y, width: k[1].x - k[0].x, height: k[3].y - k[0].y), t = CACurrentMediaTime()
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
            let rest = i == 1 ? CGPoint(x: 292, y: 374) : CGPoint(x: mouse.x + 1, y: mouse.y - 12)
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

        let rgb = CGColorSpaceCreateDeviceRGB()
        func radial(_ p: CGPath, _ inner: UIColor, _ outer: UIColor, _ at: CGPoint, _ r: CGFloat) {
            c.saveGState(); c.addPath(p); c.clip()
            if let g = CGGradient(colorsSpace: rgb, colors: [inner.cgColor, outer.cgColor] as CFArray, locations: [0, 1]) { c.drawRadialGradient(g, startCenter: at, startRadius: 0, endCenter: at, endRadius: r, options: [.drawsAfterEndLocation]) }
            c.restoreGState()
        }
        func linear(_ p: CGPath, _ a: UIColor, _ b: UIColor, _ from: CGPoint, _ to: CGPoint) {
            c.saveGState(); c.addPath(p); c.clip()
            if let g = CGGradient(colorsSpace: rgb, colors: [a.cgColor, b.cgColor] as CFArray, locations: [0, 1]) { c.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]) }
            c.restoreGState()
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), transform: nil) }
        let ct = coat, ink = UIColor(hex: 0x1d1a20), chest = CGPoint(x: 165, y: 265)
        fill(oval(215, 444, 185, 8), ink.withAlphaComponent(0.16))
        // tail
        c.saveGState(); c.translateBy(x: 270, y: 365); c.rotate(by: CGFloat(sin(now * 1.96)) * 0.06); c.translateBy(x: -270, y: -365)
        stroke(art.tail, ct.rim, 28); stroke(art.tail, fur, 24); c.restoreGState()
        // body and tie, breathing
        c.saveGState(); c.translateBy(x: 0, y: 400); c.scaleBy(x: 1, y: 1 + 0.009 * CGFloat(sin(now * 1.75) + 1)); c.translateBy(x: 0, y: -400)
        radial(art.body, ct.hi, fur, chest, 165); stroke(art.body, ct.rim, 2.5); stroke(art.haunch, line.withAlphaComponent(0.7), 2.2); fill(art.feet, fur); stroke(art.feet, line, 2.2)
        c.saveGState(); c.translateBy(x: 4, y: 5); fill(art.tieShade, UIColor(white: 0, alpha: 0.22)); c.restoreGState()
        for p in [art.tie, art.knot] {
            fill(p, UIColor(hex: 0xf6f2ea)); c.saveGState(); c.addPath(p); c.clip(); c.rotate(by: -50 * .pi / 180); c.setFillColor(UIColor(hex: CatView.ties[min(max(tie, 0), 3)]).cgColor)
            for i in -35..<35 { c.fill(CGRect(x: CGFloat(i) * 17, y: -700, width: 9, height: 1400)) }
            c.restoreGState(); linear(p, UIColor(white: 0, alpha: 0), UIColor(white: 0, alpha: 0.28), CGPoint(x: 197, y: 0), CGPoint(x: 229, y: 0))
        }
        stroke(art.fold, ink.withAlphaComponent(0.45), 3); c.restoreGState()
        // mouse
        fill(art.mat, ink.withAlphaComponent(0.13)); let mp = mouse
        c.saveGState(); c.translateBy(x: mp.x, y: mp.y); stroke(CatView.cord, ink, 2.5); fill(oval(0, 6, 21, 24), ink.withAlphaComponent(0.22))
        let mr = round(CGRect(x: -18, y: -25, width: 36, height: 49), 18); linear(mr, UIColor(hex: 0xfffefb), UIColor(hex: 0xd9d5cd), CGPoint(x: 0, y: -25), CGPoint(x: 0, y: 24))
        if clicking { c.saveGState(); c.addPath(mr); c.clip(); c.setFillColor(hot.cgColor); c.fill(CGRect(x: -18, y: -25, width: 18, height: 21)); c.restoreGState() }
        stroke(mr, ink, 2); stroke(art.button, ink.withAlphaComponent(0.5), 1.5); fill(round(CGRect(x: -2.5, y: -18, width: 5, height: 10), 2.5), hot); c.restoreGState()
        // keyboard
        fill(art.caseSide, UIColor(hex: 0x0c0a0f)); fill(art.caseTop, UIColor(hex: 0x34303b))
        for (i, q) in miniKeys.enumerated() {
            let warm = i == 32 || i == 36, on = lit[i] != nil
            fill(CatView.keyPath(q, dy: 1.5, cut: 0), UIColor(hex: warm ? 0xa8641a : 0x8f8a94))
            fill(CatView.keyPath(q, dy: on ? 1.5 : 0, cut: 1.5), on ? UIColor(hex: 0x8fc4ea) : warm ? hot : [11, 22, 33, 35].contains(i) ? UIColor(hex: 0xcfccc6) : cream)
        }
        // arms: tapered along a curve, shaded like the chest so the shoulder melts in
        for i in 0..<2 {
            let p = paws[i].p, a = CGPoint(x: i == 1 ? 250 : 150, y: 296), q = CGPoint(x: (a.x + p.x) / 2 + (i == 1 ? 16 : -16), y: (a.y + p.y) / 2 - 4)
            var l: [CGPoint] = [], r: [CGPoint] = []
            for n in 0...14 {
                let u = CGFloat(n) / 14, v = 1 - u
                let x = v * v * a.x + 2 * v * u * q.x + u * u * p.x, y = v * v * a.y + 2 * v * u * q.y + u * u * p.y
                let dx = 2 * v * (q.x - a.x) + 2 * u * (p.x - q.x), dy = 2 * v * (q.y - a.y) + 2 * u * (p.y - q.y)
                let len = max(0.001, hypot(dx, dy)), w: CGFloat = 19 - 5 * u
                l.append(CGPoint(x: x - dy / len * w, y: y + dx / len * w)); r.append(CGPoint(x: x + dy / len * w, y: y - dx / len * w))
            }
            let arm = CGMutablePath(), edge = CGMutablePath()
            arm.addLines(between: l + Array(r.reversed())); arm.closeSubpath()
            edge.addLines(between: Array(l.dropFirst(4))); edge.addLines(between: Array(r.dropFirst(4)))
            fill(oval(p.x + 2, p.y + 11, 20, 10), UIColor(white: 0, alpha: 0.2)); radial(circle(a.x, a.y, 19), ct.hi, fur, chest, 165); stroke(edge, line, 4)
            let pad = CGMutablePath(); pad.move(to: CGPoint(x: p.x - 20, y: p.y + 2))
            pad.addCurve(to: CGPoint(x: p.x + 20, y: p.y + 2), control1: CGPoint(x: p.x - 22, y: p.y - 16), control2: CGPoint(x: p.x + 22, y: p.y - 16))
            pad.addCurve(to: CGPoint(x: p.x - 20, y: p.y + 2), control1: CGPoint(x: p.x + 20, y: p.y + 17), control2: CGPoint(x: p.x - 20, y: p.y + 17)); pad.closeSubpath()
            fill(pad, fur); stroke(pad, line, 2.2); radial(arm, ct.hi, fur, chest, 165)
            let toes = CGMutablePath()
            for d in [-7, 7] as [CGFloat] { toes.move(to: CGPoint(x: p.x + d, y: p.y + 5)); toes.addLine(to: CGPoint(x: p.x + d * 0.9, y: p.y + 12)) }
            stroke(toes, line, 2)
        }
        fill(art.collar, UIColor(hex: 0xfffdf6)); stroke(art.collar, UIColor(hex: 0xcfc8b9), 2)
        // head
        c.saveGState(); c.translateBy(x: h.x * 9 + 200, y: h.y * 8 + 220); c.rotate(by: (h.x * 5 + (asleep ? 6 : 0)) * .pi / 180); c.translateBy(x: -200, y: -220)
        fill(art.ears, fur); stroke(art.ears, ct.rim, 2.5); fill(art.innerEars, ct.inner); stroke(art.earFluff, fur, 5)
        radial(art.head, ct.hi, fur, CGPoint(x: 165, y: 98), 165); stroke(art.head, ct.rim, 2.5)
        if ct.striped { stroke(art.stripes, ct.rim, 8) }
        fill(art.muzzle, ct.soft)
        let glad = now < happyUntil, black = UIColor(hex: 0x0b0a0d)
        for x in [152, 248] as [CGFloat] {
            if asleep || glad || now < blinkUntil {
                let p = CGMutablePath(); p.move(to: CGPoint(x: x - 22, y: 148)); p.addQuadCurve(to: CGPoint(x: x + 22, y: 148), control: CGPoint(x: x, y: glad ? 124 : 164)); stroke(p, ct.lid, 5.5)
            } else {
                let dx = e.x * 9, dy = e.y * 7
                fill(circle(x, 146, 27.5), black); radial(circle(x, 146, 25), eye, ct.eye2, CGPoint(x: x, y: 158), 38)
                fill(oval(x + dx, 146 + dy, 15.5, 17.5), black); fill(circle(x - 7 + dx, 138 + dy, 5.5), .white); fill(circle(x + 6 + dx, 154 + dy, 2.6), UIColor(white: 1, alpha: 0.8))
            }
        }
        fill(art.nose, ct.nose); stroke(art.shine, UIColor(white: 1, alpha: 0.5), 2); stroke(art.mouth, line, 2.8); stroke(art.whiskers, line, 1.9); c.restoreGState()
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
