import UIKit

/// Not part of the app he installs. Another app with a text field, and a bench that presses the keyboard's own touch code.
@main
final class HostDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds); w.rootViewController = CommandLine.arguments.contains("-bench") ? BenchController() : FieldController(); w.makeKeyAndVisible(); window = w; return true
    }
}

final class FieldController: UIViewController {
    final class Field: UITextField {
        static func id(_ m: UITextInputMode) -> String { m.responds(to: NSSelectorFromString("identifier")) ? (m.value(forKey: "identifier") as? String ?? "?") : "?" }
        override var textInputMode: UITextInputMode? { UITextInputMode.activeInputModes.first { Field.id($0).contains(CommandLine.arguments.contains("-control") ? "testhost.control" : "catkeyboard") } ?? super.textInputMode }
    }
    private let field = Field(), info = UILabel()
    override func viewDidLoad() {
        super.viewDidLoad(); view.backgroundColor = .systemBackground
        field.frame = CGRect(x: 20, y: 90, width: 340, height: 44); field.borderStyle = .roundedRect; field.accessibilityIdentifier = "field"; view.addSubview(field)
        info.frame = CGRect(x: 20, y: 150, width: 340, height: 30); info.accessibilityIdentifier = "kb"; info.text = "none"; view.addSubview(info)
        NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in self?.info.text = "none" }
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in self?.field.resignFirstResponder(); self?.info.text = "none" }
        for n in [UIResponder.keyboardDidShowNotification, UIResponder.keyboardDidChangeFrameNotification] {
            NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { [weak self] x in
                guard let r = x.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                self?.info.text = "\(Int(r.minY.rounded())) \(Int(r.height.rounded())) \(Int(r.width.rounded()))"
            }
        }
    }
}

final class FakeTouch: UITouch { var p = CGPoint.zero, stamp = 0.0; override var timestamp: TimeInterval { stamp }; override func location(in v: UIView?) -> CGPoint { p } }

final class BenchController: UIViewController, BoardDelegate {
    private let b = BoardView(), out = UITextView()
    private var text = "" { didSet { if !typing { b.reread() } } }
    private var typing = false, lag = 0.0, reads = 0
    private var moves = 0, lines: [String] = [], bad = 0, link: CADisplayLink?, lastTick = 0.0, gap = 0.0, worst = 0.0, spent = 0.0, count = 0, slowest = ""
    func insert(_ s: String) { typing = true; text += s; typing = false }
    func deleteBackward() { typing = true; _ = text.popLast(); typing = false }
    func moveCursor(_ n: Int) { moves += n }
    func nextKeyboard() {}
    func hideKeyboard() {}
    var textBefore: String { reads += 1; if lag > 0 { Thread.sleep(forTimeInterval: lag) }; return text }

    override func viewDidLoad() {
        super.viewDidLoad(); view.backgroundColor = UIColor(white: 0.82, alpha: 1)
        out.frame = CGRect(x: 8, y: 60, width: view.bounds.width - 16, height: 330); out.isEditable = false; out.font = .systemFont(ofSize: 11); out.accessibilityIdentifier = "bench"; view.addSubview(out)
        UserDefaults.standard.set(true, forKey: "arabic"); UserDefaults.standard.removeObject(forKey: "catX"); UserDefaults.standard.removeObject(forKey: "catY")
        b.delegate = self; view.addSubview(b); size(2, cat: 0); b.mini.start()
        link = CADisplayLink(target: self, selector: #selector(tick)); link?.add(to: .main, forMode: .common)
        Task { @MainActor in if CommandLine.arguments.contains("-rage") { await rage() } else { await run() } }
    }
    @objc private func tick() { let n = CACurrentMediaTime(); if lastTick > 0 { gap = max(gap, n - lastTick) }; lastTick = n }
    private var wild = false
    private func size(_ n: Int, cat: Int) {
        let s = Settings(cat: cat, color: cat, size: n, wild: wild); b.use(s); let h = BoardView.height(width: view.bounds.width, s)
        b.frame = CGRect(x: 0, y: view.bounds.height - 40 - h, width: view.bounds.width, height: h); b.layoutIfNeeded()
    }
    private func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
    private var doing = ""
    private func timed(_ f: () -> Void) { let t = CACurrentMediaTime(); f(); let d = CACurrentMediaTime() - t; if d > worst { slowest = doing }; worst = max(worst, d); spent += d; count += 1 }
    private func down(_ k: KeyKind) -> FakeTouch { doing = "\(k)"; let t = FakeTouch(); guard let p = b.point(of: k) else { check("key \(k) exists", false); return t }; t.p = p; timed { b.touchesBegan([t], with: nil) }; return t }
    private func up(_ t: FakeTouch, after: Double = 0.05) { t.stamp += after; timed { b.touchesEnded([t], with: nil) } }
    private func kind(_ c: Character) -> KeyKind { c == " " ? .space : .char(String(c)) }
    private func press(_ k: KeyKind, hold: Double = 0.03) async { let t = down(k); await wait(hold); up(t, after: hold) }
    private func check(_ n: String, _ ok: Bool, _ more: String = "") { if !ok { bad += 1 }; let l = "\(ok ? "PASS" : "FAIL") \(n) \(more)"; lines.append(l); print("BENCH " + l); out.text = lines.joined(separator: "\n") }
    private func reset() { gap = 0; worst = 0; spent = 0; count = 0; text = "" }
    private func speed(_ n: String) { let l = String(format: "INFO %@: key handling avg %.2f ms, worst %.1f ms (%@), longest frame gap %.0f ms", n, spent / Double(max(1, count)) * 1000, worst * 1000, slowest, gap * 1000); lines.append(l); print("BENCH " + l) }

    private func megabytes() -> Double {
        var i = task_vm_info_data_t(), c = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(c)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &c) } }
        return r == KERN_SUCCESS ? Double(i.phys_footprint) / 1_048_576 : 0
    }
    /// Opens and closes the keyboard many times; nothing may stay behind.
    @MainActor private func openAndClose() async {
        var left = 0, start = 0.0; weak var old: BoardView?
        for n in 1...40 {
            autoreleasepool {
                let k = BoardView(frame: CGRect(x: 0, y: 400, width: view.bounds.width, height: 339)); k.delegate = self; k.use(Settings(cat: n % 2, color: n % 5, size: 2)); view.addSubview(k)
                k.open(for: .default); k.layoutIfNeeded(); k.mini.start(); old = k
            }
            await wait(0.35); autoreleasepool { old?.mini.stop(); old?.removeFromSuperview() }
            await wait(0.15); if old != nil { left += 1 }; if n == 10 { start = megabytes() }
        }
        await wait(1); check("nothing stays after closing", left < 3 && old == nil, "\(left) of 40 slow to go"); check("memory steady", megabytes() - start < 8, String(format: "%.1f MB after 10 openings, %.1f MB after 40", start, megabytes()))
    }
    /// Types until he rages, photographs it, and looks at what happened to the text.
    @MainActor private func rage() async {
        await wait(3); var shots: [UIImage] = []
        func snap() { let f = UIGraphicsImageRendererFormat(); f.scale = 1.5; let moving = b.settings.cat == 0      // layers drawn directly are quick but show no animations; only Murhaf's blow has those
            shots.append(UIGraphicsImageRenderer(bounds: b.bounds, format: f).image { c in if moving { b.drawHierarchy(in: b.bounds, afterScreenUpdates: false) } else { b.layer.render(in: c.cgContext) } }) }
        func type(_ n: Int) async { for c in "السلام عليكم كيف حالك اليوم انا بخير ".prefix(n) { await press(kind(c)); await wait(0.07) } }
        for (cat, name) in [(0, "murhaf"), (1, "tota")] {
            wild = true; size(2, cat: cat); reset(); await type(9); await wait(0.35); check("\(name) angry first", b.mini.brain.shown.hasPrefix("mad") && !b.mini.brain.raging, b.mini.brain.shown); await wait(0.65)
            await type(6); check("\(name) rages the second time", b.mini.brain.raging); let mine = text, t0 = CACurrentMediaTime()
            for at in cat == 0 ? [0.3, 0.5, 1.4] : [0.3, 0.8, 1.05, 1.25, 1.55, 2.0, 2.6, 3.1, 3.6] { let w = at - (CACurrentMediaTime() - t0); if w > 0 { await wait(w) }; snap() }
            await wait(2.5); check("\(name) leaves letters, mine stay", text.hasPrefix(mine) && (4...30).contains(text.count - mine.count), "'\(mine)' then '\(text.dropFirst(mine.count))'")
            let now = text; await wait(1); check("\(name) stops by himself", text == now); for _ in 0..<25 { await press(.delete); await wait(0.03) }; check("\(name) deleting does not anger", !b.mini.brain.raging && !b.mini.brain.shown.hasPrefix("mad"), b.mini.brain.shown)
            await wait(5); wild = false; size(2, cat: cat); reset(); await type(30); await wait(4); check("\(name) switched off", text == String("السلام عليكم كيف حالك اليوم انا بخير ".prefix(30)), text)
        }
        b.use(Settings(wild: true)); b.open(for: .emailAddress); reset(); for _ in 0..<30 { await press(.char(b.point(of: .char("a")) != nil ? "a" : "A")); await wait(0.05) }; await wait(1); check("never in an e-mail field", !b.mini.brain.raging && text.lowercased() == "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", text)
        out.text = (["DONE \(bad) failed"] + lines).joined(separator: "\n")
        let w = view.bounds.width / 3 - 4, h = w * b.bounds.height / b.bounds.width; b.removeFromSuperview(); out.frame.size.height = 150
        for (i, s) in shots.enumerated() { let v = UIImageView(image: s); v.frame = CGRect(x: 4 + CGFloat(i % 3) * (w + 2), y: 214 + CGFloat(i / 3) * (h + 2), width: w, height: h); view.addSubview(v) }
    }
    @MainActor private func run() async {
        await wait(3); await openAndClose()
        var right = true
        for c in Settings.codes { let t = Note.tag(c, c + 3) + "مرحبا hello", m = "ab" + Note.message(c); if Note.tag(in: t).map({ $0 & 255 }) != c || Note.clean(t) != "مرحبا hello" || Note.message(in: m) != c || Note.clean(m) != "ab" { right = false } }
        check("notes between app and keyboard", right && Note.tag(in: "hello") == nil)
        for (t, ar, w) in [("انا", true, "أنا"), ("السل", true, "السلام"), ("hel", false, "help"), ("Wor", false, "Work")] {
            let t0 = CACurrentMediaTime(), l = Words.starting(with: t, arabic: ar); check("words for \(t)", l.contains(w), "\(l) in \(Int((CACurrentMediaTime() - t0) * 1000)) ms")
        }
        let ar = "السلام عليكم كيف حالك اليوم انا بخير "
        for round in 1...3 {
            reset(); for c in ar + ar { await press(kind(c)); await wait(0.03) }
            check("fast arabic \(round)", text == ar + ar, text == ar + ar ? "" : text); speed("arabic \(round)")
            reset(); var held: FakeTouch?                                    // the next finger lands before the last one lifts
            for c in ar + ar { let t = down(kind(c)); await wait(0.02); if let h = held { up(h) }; held = t; await wait(0.03) }
            if let h = held { up(h) }
            check("overlapping fingers \(round)", text == ar + ar, text == ar + ar ? "" : text)
            reset(); var want = ""
            for (h, dx) in [(0.05, 0.0), (0.3, 0), (0.45, 0), (0.7, 0), (0.1, 30), (0.1, 60), (0.2, -80)] as [(Double, CGFloat)] {
                await press(.char("ا")); let t = down(.space); await wait(h / 2); t.p.x += dx; b.touchesMoved([t], with: nil); await wait(h / 2); up(t); want += "ا "; await wait(0.5)
            }
            check("space held or smudged \(round)", text == want, "'\(text)'")
            reset(); reads = 0; lag = 0.25                                  // an app that answers slowly
            for c in ar + ar { await press(kind(c)); await wait(0.03) }
            check("slow app, no key waits \(round)", text == ar + ar && reads == 0 && worst < 0.1, String(format: "%d questions, worst %.0f ms", reads, worst * 1000)); lag = 0
            text = ""; await press(.char("ا")); let sp = down(.space); check("space is there at once \(round)", text == "ا ", "'\(text)'"); up(sp); await wait(0.5)
            for (a, w) in [("كيف ", "حالك"), ("صباح ", "الخير"), ("ان ", "شاء")] { text = a; await wait(0.5); check("after \(a)\(round)", b.words.first == w && b.words.count >= 2, "\(b.words)") }
            text = "قلم "; await wait(0.5); let g1 = b.words; text = "جبل "; await wait(0.5); check("not always the same words \(round)", g1 != b.words, "\(g1) \(b.words)")
            text = "السل"; await wait(0.5); let g2 = b.words; text = "ذنبر"; await wait(0.5); check("two words while typing \(round)", g2.count >= 2 && !g2.contains("") && b.words.count >= 2 && !b.words.contains(""), "\(g2) \(b.words)")
            text = "نبربنبينبرب"; await wait(0.9); check("two words even for nonsense \(round)", b.words.count == 2 && !b.words.contains(""), "\(b.words)")
            text = "كيف "; await wait(0.5); let g3 = b.words; typing = true; text = "السل"; typing = false; b.reread(marked: true); await wait(0.4); check("marking text leaves the words \(round)", b.words == g3, "\(b.words)"); await wait(0.2)
            text = ""; for k in [KeyKind.space, .char("ا"), .space] { let t = down(k); await wait(0.05); timed { b.touchesCancelled([t], with: nil) }; await wait(0.5) }
            check("taps iOS takes away \(round)", text == " ا ", "'\(text)'")
            text = ""; let gone = down(.space); gone.p.y -= 160; b.touchesCancelled([gone], with: nil); check("a swipe away types nothing \(round)", text.isEmpty, "'\(text)'"); text = want
            moves = 0; let t = down(.space); await wait(0.65); b.touchesMoved([t], with: nil); for _ in 0..<5 { t.p.x += 12; b.touchesMoved([t], with: nil); await wait(0.02) }; up(t)
            check("space slides cursor \(round)", moves != 0 && text == want, "\(moves)")
            reset(); await press(.language)
            for c in "hello world i am here" { let k: KeyKind = b.point(of: kind(c)) != nil ? kind(c) : .char(String(c).uppercased()); await press(k); await wait(0.03) }
            check("english \(round)", text == "Hello world i am here", text); speed("english \(round)")
            await press(.shift); await press(.char("K")); check("shift \(round)", text.hasSuffix("K"), text)
            await press(.language); check("back to arabic \(round)", b.point(of: .char("ض")) != nil)
            let n = text.count; await press(.delete, hold: 1.2); check("delete repeats \(round)", text.count < n - 3, "\(n) to \(text.count)")
            text = ""; await press(.char("ا"), hold: 1.2); check("long press gives the other letters \(round)", text == "أ", text)
            text = ""; let slow = down(.char("ا")); Thread.sleep(forTimeInterval: 0.5); await wait(0.1); up(slow, after: 0.06); check("busy phone, short tap \(round)", text == "ا", text)
            text = ""; let one = down(.char("ي")); Thread.sleep(forTimeInterval: 0.5); await wait(0.1); let next = down(.char("و")); up(one); up(next); check("busy phone, two fingers \(round)", text == "يو", text)
            await press(.numbers); await press(.char("٥")); await press(.space); check("numbers, then letters again \(round)", text.hasSuffix("٥ ") && b.point(of: .char("ض")) != nil, text)
            if BoardView.isPad {
                text = ""; await press(.char("٣")); await press(.shift); await press(.char("٣")); await press(.char("٣")); await press(.tab); await press(.char("،")); check("digits and signs \(round)", text == "٣#٣\t،", text); text = ""; for (k, _) in [("د", 0), ("ي", 0), ("ض", 0)] { await press(.shift); await press(.char(k)) }; await press(.char("د")); check("shift in arabic \(round)", text == "ءى\u{64E}د", text)
                text = ""; await press(.language); await press(.char("1")); await press(.char(".")); check("a digit at the start stays a digit \(round)", text == "1.", text); await press(.language); text = "٥ "
            }
            await press(.emoji); await wait(0.4)
            let tp = FakeTouch(); if let c = b.point(of: .tabs) { tp.p = c; b.touchesBegan([tp], with: nil); b.touchesEnded([tp], with: nil) }; await wait(0.2); check("emoji groups \(round)", b.emojiTab == 4, "\(b.emojiTab)"); await press(.letters); check("emoji and back \(round)", b.point(of: .char("ض")) != nil)
            for (z, h) in [(0, 262), (1, 298), (2, 339)] as [(Int, CGFloat)] {
                size(z, cat: round % 2); let first = b.point(of: .char(BoardView.isPad ? "١" : "ض"))?.y ?? 0, m = b.mini.frame
                check("size \(z) \(round)", (BoardView.isPad || b.bounds.height == h) && m.size == (BoardView.isPad ? Settings.padSizes : Settings.sizes)[z] && m.maxY <= first - 21, "\(b.bounds.height) \(m)")
            }
            for x in [0.0, 0.35, 0.5, 0.65, 1.0] { for z in 0...2 { UserDefaults.standard.set(x, forKey: "catX"); size(z, cat: 0); b.setNeedsLayout(); let p = b.wordPlaces, c = b.mini.frame, l = p.filter { $0.midX < c.midX }.count, want = x == 0 ? 0 : x == 1 ? 2 : l; check("words clear of the cat \(x) \(z)", b.wordsClearOfCat && p.count == 2 && l == want && (x != 0.5 || l == 1) && !p.contains { $0.width < 44 }, "\(l) of \(p.count) on his left \(p.map { Int($0.width) })") } }
            UserDefaults.standard.removeObject(forKey: "catX"); size(2, cat: 0)
            b.toggleChoices(); check("choices open \(round)", b.isChoosing); await wait(0.2); b.toggleChoices(); check("choices close \(round)", !b.isChoosing && b.point(of: .char("ض")) != nil)
            for (cat, name) in [(0, "sleep"), (1, "knit")] {
                size(2, cat: cat); await press(.char("ا")); await wait(3.5); let early = b.mini.brain.shown; await wait(1.0); let late = b.mini.brain.shown
                check("cat \(cat) rests after 4 s \(round)", !early.hasPrefix(name) && late.hasPrefix(name), "\(early) then \(late)")
                await wait(2); let t = down(.char("ا")); await wait(0.03); up(t); await wait(0.09); check("no z when awake \(cat) \(round)", b.mini.snoring == 0); check("cat \(cat) back to typing \(round)", !b.mini.brain.shown.hasPrefix(name), b.mini.brain.shown)
            }
        }
        if BoardView.isPad {      // the other iPads' widths
            for w in [1194, 1133, 834, 744] as [CGFloat] where w <= view.bounds.width {
                let s = Settings(cat: 0, size: 1), h = BoardView.height(width: w, s); b.use(s); b.frame = CGRect(x: 0, y: view.bounds.height - 40 - h, width: w, height: h); b.layoutIfNeeded()
                let f = b.subviews.compactMap { $0 as? KeyCap }.map(\.frame); var clash = 0; for i in f.indices { for j in f.indices where j > i && f[i].intersects(f[j]) { clash += 1 } }
                check("fits \(Int(w))", clash == 0 && f.allSatisfy { b.bounds.contains($0) } && f.count > 50, "\(f.count) keys, height \(h), letters \(f.map { Int($0.width) }.min() ?? 0) wide")
            }
        }
        out.text = (["DONE \(bad) failed"] + lines).joined(separator: "\n"); print("BENCH DONE \(bad) failed")
    }
}
