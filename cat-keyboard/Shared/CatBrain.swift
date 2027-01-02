import ImageIO
import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
}

/// All the pictures in one file (cats.pack), looked up by name. One file opens at once, where thousands made the keyboard slow to start.
/// Layout: count, start of the pictures, then for each a length-prefixed name, offset and size.
enum Pictures {
    private static let all: (data: Data, start: Int, index: [String: (Int, Int)]) = {
        guard let u = Bundle.main.url(forResource: "cats", withExtension: "pack"), let d = try? Data(contentsOf: u, options: .alwaysMapped), d.count > 8 else { return (Data(), 0, [:]) }
        func n(_ i: Int) -> Int { Int(d[i]) | Int(d[i + 1]) << 8 | Int(d[i + 2]) << 16 | Int(d[i + 3]) << 24 }
        var at = 8, index: [String: (Int, Int)] = [:]
        for _ in 0..<n(0) { let l = Int(d[at]); index[String(decoding: d[(at + 1)..<(at + 1 + l)], as: UTF8.self)] = (n(at + 1 + l), n(at + 5 + l)); at += 9 + l }
        return (d, n(4), index)
    }()
    /// Never call this on the main thread.
    static func get(_ name: String) -> Data? { all.index[name].map { all.data.subdata(in: (all.start + $0.0)..<(all.start + $0.0 + $0.1)) } }
}

/// Decides what the cat is doing and draws it. Poses are pictures rendered from the KuroCat 3D engine (LICENSE-KuroCat.txt).
final class CatBrain {
    static let names = ["مرهف", "توته"]
    private static let files = ["murhaf", "tota"]
    private struct Pop { var text: String, path: Path, born: Double }
    /// Where a letter starts and ends, in parts of the picture, and how far it tilts.
    struct Path: Equatable { var x, y, toX, toY, turn: CGFloat }
    /// A letter always rises from its own key on the cat's little keyboard, always along the same line. Keys at the sides lead outwards
    /// past his ears; those in the middle stop below his face.
    static func path(_ key: Int) -> Path {
        let c = CGFloat(key % 11), x: CGFloat, y: CGFloat
        switch key {
        case 33: (x, y) = (0.59, 0.755)
        case 34: (x, y) = (0.23, 0.875)
        case 35: (x, y) = (0.225, 0.815)
        case ..<11: (x, y) = (0.83 - 0.0497 * c, 0.855)
        case ..<22: (x, y) = (0.82 - 0.049 * c, 0.82)
        default: (x, y) = (0.787 - 0.0475 * c, 0.795)
        }
        return Path(x: x, y: y, toX: min(0.95, max(0.06, 0.5 + (x - 0.5) * 1.7)), toY: 0.47 - 0.31 * min(1, abs(x - 0.5) / 0.3), turn: (x - 0.5) * 0.6)
    }
    private struct Clip { var name: String, frames: Int, fps: Double, from: Double, order: [String] = [] }

    private(set) var kind = min(1, max(0, UserDefaults.standard.integer(forKey: "cat")))
    private let cache = NSCache<NSString, UIImage>()
    private var pops: [Pop] = [], hits: [Double] = [], clip: Clip?, now = CACurrentMediaTime(), last = CACurrentMediaTime()
    private var key = 0, keyUntil = 0.0, mouse = 7, mouseUntil = 0.0, blinkFrom = -100.0, nextBlink = 0.0, restFrom = 0.0, strokes = 0
    private(set) var shown = "", dirty = true
    /// Seconds without typing or touch before Murhaf falls asleep and Tota takes up her knitting.
    static let restAfter = 4.0
    /// When set, flying letters are handed over instead of being drawn here.
    var onPop: ((String, Path) -> Void)?
    /// Bakes a thin light rim into the pictures so that the black cat shows on a dark keyboard.
    var rim = false { didSet { if rim != oldValue { forgetPictures() } } }
    private let loader = DispatchQueue(label: "cat.pictures", qos: .userInitiated)
    private var loading = Set<String>(), missing = Set<String>(), batch = 0, current: UIImage?

    /// Colour of the cat's little keyboard, an index into Theme.all.
    var board = min(4, max(0, UserDefaults.standard.integer(forKey: "color"))) { didSet { if board != oldValue { forgetPictures() } } }
    var pixels: CGFloat { didSet { if pixels != oldValue { forgetPictures() } } }
    /// `pixels` is the longest side pictures are decoded at; the keyboard has little memory, so it asks for small ones.
    init(pixels: CGFloat = 660, cached: Int = 48) { self.pixels = pixels; cache.countLimit = cached }
    func forgetPictures() { cache.removeAllObjects(); loading = []; batch += 1; dirty = true }

    // MARK: what happens to it
    private func play(_ n: String, _ frames: Int, _ fps: Double = 6.5) { clip = Clip(name: n, frames: frames, fps: fps, from: CACurrentMediaTime()) }
    /// The switch "his temper scrambles the typing". On: he loses his temper much sooner, and the second time right after the first is a rage.
    /// Off: only the plain anger at very fast typing, which never touches the text.
    var wild = !UserDefaults.standard.bool(forKey: "calm") { didSet { if wild != oldValue { hits = []; madAt = 0 } } }
    /// Told when a rage starts: 0 Murhaf beats the keyboard, 1 Tota throws her yarn.
    var onRage: ((Int) -> Void)?
    private var madAt = 0.0, rageUntil = 0.0, calmUntil = 0.0
    var raging: Bool { CACurrentMediaTime() < rageUntil }
    private static let slam = [0, 1, 2, 2, 3, 4, 5, 1, 2, 3, 4, 5, 1, 2, 3, 4, 5, 1, 2, 2, 2, 3, 4, 4, 5, 5], toss = [0, 0, 1, 2, 3, 3, 2, 3, 3, 4, 5, 6, 6, 6]
    /// Seconds after the start of a rage: when his paws land, and when the yarn leaves her paw.
    static let blows = slam.indices.filter { slam[$0] == 4 && slam[$0 - 1] == 3 }.map { Double($0) / 11 }, release = 10.0 / 9
    private func anger(_ t: Double) {
        if raging { return }
        guard wild else {
            hits.append(t); hits.removeAll { t - $0 > 1 }
            if hits.count > 10 { hits = []; play("mad", 10, 4.5) }
            return
        }
        guard key != 34, t > calmUntil else { return }      // wiping the mess away does not anger him again
        if madAt > 0, t - madAt > 9 { madAt = 0; hits = [] }
        hits.append(t)
        if madAt == 0 { hits.removeAll { t - $0 > 2 }; if hits.count >= 8 { hits = []; madAt = t; play("mad", 10, 4.5) } }
        else { hits.removeAll { t - $0 > 3 }; if hits.count >= 6, t - madAt > 0.9 { rage(t) } }
    }
    private func rage(_ t: Double) {
        hits = []; madAt = 0
        let after = (0..<20).map { "mad\($0 / 2)" }, fps = kind == 0 ? 11.0 : 9, order = kind == 0 ? CatBrain.slam.map { "slam\($0)" } + after : CatBrain.toss.map { "throw\($0)" } + after
        clip = Clip(name: "rage", frames: order.count, fps: fps, from: t, order: order); rageUntil = t + (kind == 0 ? 2.4 : 4); calmUntil = rageUntil + 4; onRage?(kind)
    }
    private func wake() {
        last = CACurrentMediaTime()
        if restFrom > 0 { restFrom = 0; if kind == 0 { play("wake", 8, 8) } }
    }
    func setKind(_ k: Int) { let n = min(1, max(0, k)); if n != kind { kind = n; forgetPictures() }; restFrom = 0; clip = nil; hits = []; madAt = 0; rageUntil = 0; last = CACurrentMediaTime() }
    /// The keyboard has just come up.
    func greet() { restFrom = 0; last = CACurrentMediaTime(); play(["stretch", "yawn", "groom"].randomElement()!, 12, 5) }

    func press(slot: Int, label: String) {
        wake(); if clip?.name != "mad" && clip?.name != "rage" { clip = nil }; let t = CACurrentMediaTime()
        key = min(35, max(0, slot)); keyUntil = t + 0.17
        anger(t)
        guard !label.isEmpty else { return }
        let p = Pop(text: label, path: CatBrain.path(key), born: t)
        if let f = onPop { f(p.text, p.path); return }
        pops.append(p); if pops.count > 6 { pops.removeFirst() }
    }
    func finger(_ cell: Int) { wake(); mouse = min(14, max(0, cell)); mouseUntil = CACurrentMediaTime() + 0.8 }
    /// Stroke, or a tap away from the nose.
    func pet() {
        if raging { return }
        let busy = clip?.name == "happy" || clip?.name == "knead"; wake()
        if !busy { strokes += 1; if strokes % 4 == 0 { play("knead", 12, 5) } else { play("happy", 10, 5) } }
    }
    func boop() { if raging { return }; wake(); play("boop", 8, 5) }

    // MARK: choosing the picture
    private func pick() -> String {
        if let c = clip, now >= keyUntil || (c.name == "rage" ? now < rageUntil : c.name != "mad") {
            let k = Int((now - c.from) * c.fps); if k >= 0, k < c.order.count { return c.order[k] }; if k < c.frames, c.order.isEmpty { return "\(c.name)\(max(0, k))" }; clip = nil
        }
        if now < keyUntil { return "key\(key)" }
        if now < mouseUntil { return "mouse\(mouse)" }
        if now - last >= CatBrain.restAfter {
            if restFrom == 0 { restFrom = now }
            let k = Int((now - restFrom) * (kind == 0 ? 3 : 7)) % 22, f = k < 12 ? k : 22 - k
            return kind == 0 ? "sleep\(f)" : "knit\(f)"
        }
        if now > nextBlink { blinkFrom = now; nextBlink = now + .random(in: 3...6.5) }
        if now - blinkFrom < 0.18 { return "blink4" }
        let k = Int(now * 5) % 30; return "idle\(k < 16 ? k : 30 - k)"
    }
    /// Advances time; true when the picture changed.
    func step() -> Bool {
        now = CACurrentMediaTime()
        let had = !pops.isEmpty; pops.removeAll { now - $0.born > 0.95 }
        let n = pick(), changed = n != shown || had || dirty; shown = n; dirty = false; return changed
    }
    /// The picture to show now. Decoding happens on another thread; until it is ready the last picture stays, so typing never waits.
    func picture() -> UIImage? {
        let id = "\(CatBrain.files[kind])_\(shown.isEmpty ? "idle0" : shown)"
        if let i = cache.object(forKey: id as NSString) { current = i; return i }
        if loading.contains(id) || missing.contains(id) { return current }
        guard loading.count < 3 else { dirty = true; return current }
        loading.insert(id); let b = batch, color = board, px = pixels, r = rim
        loader.async { [weak self] in
            let i = autoreleasepool { CatBrain.load(id, color, px, r) }
            DispatchQueue.main.async {
                guard let self = self, self.batch == b else { return }
                self.loading.remove(id); self.dirty = true
                if let i = i { self.cache.setObject(i, forKey: id as NSString) } else { self.missing.insert(id) }
            }
        }
        return current
    }
    private static func load(_ id: String, _ board: Int, _ pixels: CGFloat, _ rim: Bool) -> UIImage? {
        let how = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: pixels] as CFDictionary
        func read(_ n: String) -> CGImage? {
            guard let d = Pictures.get(n), let src = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
            return CGImageSourceCreateThumbnailAtIndex(src, 0, how)
        }
        guard let cg = read(id) else { return nil }
        let base = UIImage(cgImage: cg), s = base.size, patch = board > 0 ? read("\(id)_c\(board)") : nil
        if patch == nil && !rim { return base }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        // the coloured keyboard is a patch rendered from the very same moment; it replaces that part of the picture
        let whole = patch.map { p in UIGraphicsImageRenderer(size: s, format: f).image { _ in
            base.draw(at: .zero)
            UIImage(cgImage: p).draw(in: CGRect(x: s.width * 100 / 660, y: s.height * 432 / 592, width: s.width * 540 / 660, height: s.height * 152 / 592), blendMode: .copy, alpha: 1)
        } } ?? base
        if !rim { return whole }
        return UIGraphicsImageRenderer(size: s, format: f).image { c in
            c.cgContext.setShadow(offset: .zero, blur: 6, color: UIColor(white: 1, alpha: 0.7).cgColor); whole.draw(at: .zero)
        }
    }

    // MARK: drawing, in a UIKit context (origin top left)
    func draw(in size: CGSize, panel: Bool = true) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let cols = [UIColor(hex: 0xfde7d6).cgColor, UIColor(hex: 0xdfeaf4).cgColor] as CFArray
        if panel, let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 1]) { c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: []) }
        let s = min(size.width / 660, size.height / 592), box = CGRect(x: (size.width - 660 * s) / 2, y: size.height - 592 * s, width: 660 * s, height: 592 * s)
        picture()?.draw(in: box)
        let ink = UIColor(hex: 0x1d1a20), u = box.height / 100
        for p in pops {
            let k = CGFloat(max(0, now - p.born) / 0.95), up = k
            let attr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10 * u, weight: .bold), .foregroundColor: ink]
            let t = p.text as NSString, ts = t.size(withAttributes: attr), w = max(15 * u, ts.width + 6 * u), h = 14.5 * u
            c.saveGState(); c.setAlpha(min(1, (1 - k) * 2.6))
            c.translateBy(x: min(max(box.minX + (p.path.x + (p.path.toX - p.path.x) * up) * box.width, w / 2 + 2), size.width - w / 2 - 2), y: box.minY + (p.path.y + (p.path.toY - p.path.y) * up) * box.height); c.rotate(by: p.path.turn * up)
            let grow = min(1, 0.5 + k * 5); c.scaleBy(x: grow, y: grow)
            func plate(_ dy: CGFloat) -> CGPath { CGPath(roundedRect: CGRect(x: -w / 2, y: -h / 2 + dy, width: w, height: h), cornerWidth: 4 * u, cornerHeight: 4 * u, transform: nil) }
            c.setFillColor(ink.cgColor); c.addPath(plate(1.5 * u)); c.fillPath()
            c.setFillColor(UIColor(hex: 0xfffdf8).cgColor); c.addPath(plate(0)); c.fillPath()
            c.setStrokeColor(ink.cgColor); c.setLineWidth(0.8 * u); c.addPath(plate(0)); c.strokePath()
            t.draw(at: CGPoint(x: -ts.width / 2, y: -ts.height / 2), withAttributes: attr); c.restoreGState()
        }
    }
}
