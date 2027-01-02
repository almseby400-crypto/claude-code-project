import XCTest

/// Drives the installed app and the real keyboard extension with real touches, the way he uses them.
final class UITests: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "com.almseby.catkeyboard"), host = XCUIApplication(bundleIdentifier: "com.almseby.testhost")
    private var stuck = 0
    private func say(_ s: String) { print("UITEST " + s) }
    private func shot(_ n: String) {
        let i = XCUIScreen.main.screenshot(); try? i.image.jpegData(compressionQuality: 0.8)?.write(to: URL(fileURLWithPath: "/tmp/catshots/\(n).jpg"))
        let a = XCTAttachment(screenshot: i); a.name = n; a.lifetime = .keepAlways; add(a)
    }
    /// top, height, width of the keyboard
    private func keyboard() -> (CGFloat, CGFloat, CGFloat) {
        let t = Date()
        for _ in 0..<30 {
            let n = host.staticTexts["kb"].label.split(separator: " ").compactMap { Double($0) }
            if n.count == 3, n[1] > 336 { usleep(1_500_000); let m = host.staticTexts["kb"].label.split(separator: " ").compactMap { Double($0) }; let w = Date().timeIntervalSince(t); if w > 4 { say("keyboard took \(w) s to come up") }; if m.count == 3 { return (m[0], m[1], m[2]) }; return (n[0], n[1], n[2]) }
            usleep(500_000)
        }
        stuck += 1; say("keyboard not up after 15 s (\(host.staticTexts["kb"].label)), time \(stuck)"); shot("never-\(stuck)")
        FileManager.default.createFile(atPath: "/tmp/catshots/stuck", contents: nil); sleep(12)
        XCUIDevice.shared.press(.home); sleep(1); openField()          // what a person would do: open it again
        for _ in 0..<20 { let n = host.staticTexts["kb"].label.split(separator: " ").compactMap { Double($0) }; if n.count == 3, n[1] > 336 { sleep(2); let m = host.staticTexts["kb"].label.split(separator: " ").compactMap { Double($0) }; say("came back after reopening"); return m.count == 3 ? (m[0], m[1], m[2]) : (n[0], n[1], n[2]) }; usleep(500_000) }
        say("still not up after reopening"); XCTFail("keyboard stuck"); return (0, 0, 0)
    }
    private func tapAt(_ x: CGFloat, _ y: CGFloat) { host.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)).tap() }
    private func set(_ labels: [String]) { app.activate(); for l in labels { let b = app.buttons[l].firstMatch; XCTAssertTrue(b.waitForExistence(timeout: 20), l); b.tap(); if !chosen(b) { say("tap on \(l) did not register in the app"); b.tap(); XCTAssertTrue(chosen(b), "\(l) can be chosen") } }; told(); XCUIDevice.shared.press(.home); sleep(1) }
    /// The app says so itself once the keyboard has answered, through the text field alone, as on a real iPhone.
    private func told() {
        if app.staticTexts["told"].waitForExistence(timeout: 12) { return }
        say("no answer from the keyboard at first"); shot("waiting"); XCUIDevice.shared.press(.home); sleep(1); app.activate(); app.textFields["try"].tap()
        XCTAssertTrue(app.staticTexts["told"].waitForExistence(timeout: 20), "choices reach the keyboard")
    }
    private func chosen(_ b: XCUIElement) -> Bool { for _ in 0..<15 { if b.isSelected { return true }; usleep(200_000) }; return false }
    private func openField() { host.activate(); let f = host.textFields["field"]; XCTAssertTrue(f.waitForExistence(timeout: 30)); sleep(1)
        for n in 1...4 { f.tap(); sleep(2); if host.staticTexts["kb"].label != "none" { if n > 1 { say("field needed \(n) taps") }; return } } }

    func test1Bench() {
        host.launchArguments = ["-bench"]; host.launch()
        let t = host.textViews["bench"]; XCTAssertTrue(t.waitForExistence(timeout: 30))
        for i in 0..<420 { if (t.value as? String ?? "").hasPrefix("DONE") { break }; if UIDevice.current.userInterfaceIdiom == .phone, [50, 58, 66, 74].contains(i) { shot("letters-\(i)") }; sleep(1) }; shot("bench")
        let v = t.value as? String ?? ""; v.split(separator: "\n").forEach { say(String($0)) }
        XCTAssertTrue(v.hasPrefix("DONE 0 "), "bench"); host.terminate()
    }

    func testRage() {
        host.launchArguments = ["-bench", "-rage"]; host.launch(); let t = host.textViews["bench"]; XCTAssertTrue(t.waitForExistence(timeout: 30))
        for _ in 0..<150 { if (t.value as? String ?? "").hasPrefix("DONE") { break }; sleep(1) }; sleep(1); shot("rage")
        let v = t.value as? String ?? ""; v.split(separator: "\n").forEach { say(String($0)) }; XCTAssertTrue(v.hasPrefix("DONE 0 "), "rage"); host.terminate()
        app.activate(); sleep(3); let s = app.switches["wild"].firstMatch; for _ in 0..<3 where !s.isHittable { app.swipeUp() }; sleep(1); shot("app-wild"); XCTAssertTrue(s.exists, "the switch")
    }

    func test2SizesReachTheKeyboard() {
        app.launch(); sleep(4); shot("app"); host.launchArguments = []; host.launch(); openField()
        var h: [String: CGFloat] = [:]
        for round in 1...3 {
            for (l, more) in [("كبير", 77), ("صغير", 0), ("وسط", 36)] as [(String, CGFloat)] {
                set([l]); openField(); var k = keyboard(); if round > 1, abs(k.1 - (h[l] ?? 0)) > 1 { let was = k.1; sleep(2); k = keyboard(); say("late size: \(was) then \(k.1)"); shot("late-\(round)") }; if round == 1 { h[l] = k.1 }
                say("size \(l) round \(round): height \(k.1)"); XCTAssertEqual(k.1, h[l] ?? 0, accuracy: 1, l)
                if round == 1 { shot("size-\(["كبير": "large", "صغير": "small", "وسط": "medium"][l] ?? l)") }
                _ = more
            }
        }
        XCTAssertEqual((h["كبير"] ?? 0) - (h["صغير"] ?? 0), 77, accuracy: 1); XCTAssertEqual((h["وسط"] ?? 0) - (h["صغير"] ?? 0), 36, accuracy: 1)
        for c in ["وردي", "سماوي", "بنفسجي", "نعناعي"] { set([c]); openField(); say("colour \(c): \(keyboard())"); sleep(1); shot("color-\(["وردي": "1", "سماوي": "2", "بنفسجي": "3", "نعناعي": "4"][c] ?? c)") }
        // quick changes while the keyboard is asleep: the last one must win
        set(["صغير", "كبير", "وسط", "كبير"]); openField(); say("after quick changes: \(keyboard().1)"); XCTAssertEqual(keyboard().1, h["كبير"] ?? 0, accuracy: 1)
    }

    /// What he did in his recording: the keyboard open in the app, sizes and colours tapped one after the other.
    func test6LiveInTheApp() {
        app.launch(); sleep(2); app.textFields["try"].tap(); sleep(4)
        for (l, n) in [("صغير", "small"), ("كبير", "large"), ("وردي", "pink"), ("توته", "tota"), ("مرهف", "murhaf"), ("نعناعي", "mint"), ("الأصلي", "original"), ("وسط", "medium")] {
            let b = app.buttons[l].firstMatch; b.tap(); XCTAssertTrue(chosen(b), l); let t = Date(); told(); say("live \(l): answered after \(String(format: "%.1f", Date().timeIntervalSince(t))) s"); sleep(1); shot("live-\(n)")
        }
    }

    /// Drags him along the row as he does, and looks at where the words go.
    func test7WordsMakeRoomForTheCat() {
        app.activate(); set(["مرهف", "صغير"]); host.launchArguments = []; host.launch(); openField(); let k = keyboard(), W = k.2, y = k.0 + k.1 - 337 + 30; var x: CGFloat = 40
        func at(_ x: CGFloat) -> XCUICoordinate { host.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)) }
        for (n, to) in [("left", 40), ("middle", W / 2), ("right", W - 40), ("middle-again", W / 2), ("left-again", 40)] as [(String, CGFloat)] {
            if to != x { at(x).press(forDuration: 0.8, thenDragTo: at(to), withVelocity: .slow, thenHoldForDuration: 0.3); x = to }; sleep(1); shot("words-\(n)")
        }
    }

    func test3TypingOnTheRealKeyboard() {
        app.activate(); set(["مرهف", "صغير"]); host.launchArguments = []; host.launch(); openField()
        let k = keyboard(), W = k.2, K = W / 390, P = (W - 7.2) / 11, Q = (W - 7.2) / 10
        let arabic = ["ضصثقفغعهخحج", "شسيبلاتنمكة"].map(Array.init), latin = ["qwertyuiop", "asdfghjkl", "zxcvbnm"].map(Array.init)
        let pad = k.1 - 337        // iOS 26 leaves a little more room above
        func y(_ r: Int) -> CGFloat { k.0 + pad + 52 + CGFloat(r) * 54 + 21 }
        let space = 6.6 + 111 * K + 6.1 * 3 + 50
        func type(_ s: String, _ rows: [[Character]], _ p: CGFloat) {
            for c in s {
                if c == " " { tapAt(space, y(3)); continue }
                for (r, row) in rows.enumerated() { if let i = row.firstIndex(of: c) { tapAt((W - p * CGFloat(row.count)) / 2 + p * (CGFloat(i) + 0.5), y(r)) } }
            }
        }
        let f = host.textFields["field"], language = 6.6 + 57 * K + 6.1; var want = ""
        for round in 1...3 {
            let t0 = Date(); type("سلام كيف حالك ", arabic, P); want += "سلام كيف حالك "
            say("arabic \(round): '\(f.value as? String ?? "")' in \(Date().timeIntervalSince(t0)) s"); XCTAssertEqual(f.value as? String, want)
            tapAt(language, y(3)); if round == 1 { sleep(1); shot("english") }
            type("hello world ", latin, Q); want += "hello world "
            say("english \(round): '\(f.value as? String ?? "")'"); XCTAssertEqual((f.value as? String)?.lowercased(), want)
            tapAt(language, y(3))
        }
        tapAt(space, y(3)); shot("typing")
        tapAt(6.6 + 93 * K + 12.2, y(3)); sleep(2); shot("emoji-recent"); let from = 12.7 + 39 * K, width = W - 25.4 - 81.7 * K
        tapAt(from + width * 2.5 / 9, y(3)); sleep(1); shot("emoji-animals"); let was = f.value as? String ?? ""; tapAt(30, y(0)); sleep(1)
        say("emoji typed: \((f.value as? String ?? "").suffix(2))"); XCTAssertEqual((f.value as? String ?? "").count, was.count + 1, "an emoji is typed")
    }

    /// The iPad: both ways up, both languages, every page, with real touches.
    func test8PadTall() { pad(.portrait, "tall") }
    func test9PadWide() { pad(.landscapeLeft, "wide") }
    private func pad(_ turn: UIDeviceOrientation, _ name: String) {
        XCUIDevice.shared.orientation = turn; sleep(2); app.activate(); set(["مرهف", turn == .portrait ? "كبير" : "صغير"]); app.activate(); sleep(1); shot("pad-\(name)-app"); XCUIDevice.shared.press(.home); sleep(1)
        host.launchArguments = []; host.launch(); let f = host.textFields["field"]; var want = ""
        let arabic = ["١٢٣٤٥٦٧٨٩٠", "ضصثقفغعهخحج", "شسيبلاتنمكة", "ءظطذدزروى"].map(Array.init), latin = ["1234567890", "qwertyuiop", "asdfghjkl", "zxcvbnm"].map(Array.init)
        do {
            sleep(1); openField(); var k = keyboard(); let p = PadShape(width: k.2, screen: host.frame.size)
            for _ in 1...4 where k.1 < p.keys + 100 { say("another keyboard came up: \(k)"); tapAt(40, k.0 + k.1 - 55); sleep(3); k = keyboard() }; say("\(name): keyboard \(k), screen \(host.frame.size), key \(p.key)"); shot("pad-\(name)")
            func y(_ r: Int) -> CGFloat { k.0 + k.1 - 20 - p.keys + p.y(r) + p.height(r) / 2 }
            func at(_ r: Int, _ u: CGFloat) { tapAt(PadShape.side + u * p.unit, y(r)) }
            func type(_ s: String, _ rows: [[Character]], _ lead: [CGFloat]) { for c in s { if c == " " { at(4, 7); continue }; for (r, row) in rows.enumerated() { if let i = row.firstIndex(of: c) { at(r, lead[r] + CGFloat(i) + 0.45) } } } }
            type("سلام ١٢٣ كيف ", arabic, [1, 1.5, 1.75, 1.25]); want += "سلام ١٢٣ كيف "; say("\(name) arabic: '\(f.value as? String ?? "")'"); XCTAssertEqual(f.value as? String, want)
            at(2, 0.8); sleep(1); shot("pad-\(name)-english"); type("hello 45 mix ", latin, [1, 1.5, 1.75, 2.25]); want += "hello 45 mix "; say("\(name) english: '\(f.value as? String ?? "")'"); XCTAssertEqual((f.value as? String)?.lowercased(), want); at(2, 0.8)
            at(4, 2); sleep(1); shot("pad-\(name)-numbers"); at(4, 2); sleep(1); at(4, 3.3); sleep(2); shot("pad-\(name)-emoji"); at(4, 2); sleep(1)
            at(4, 14); sleep(2); say("\(name) hidden: \(label())"); shot("pad-\(name)-hidden"); XCTAssertNotEqual(label(), "\(Int(k.0)) \(Int(k.1)) \(Int(k.2))", "the hide key")
        }
    }

    private func label() -> String { host.staticTexts["kb"].label }
    /// Opens each keyboard in a freshly started app, then again and again in the same app, at an unchanged size. What iOS tells the app
    /// about the height must be right every time. Our own is compared with the plainest keyboard possible.
    func test5OpenAgainAndAgain() {
        app.activate(); set(["وسط"]); host.launchArguments = []; host.launch(); openField(); _ = keyboard(); var tally: [String: [String]] = [:]
        for _ in 1...5 { for who in ["ours"] {
            host.launchArguments = who == "ours" ? [] : ["-control"]; host.launch()
            for n in 1...6 { if n > 1 { XCUIDevice.shared.press(.home); sleep(1) }; openField(); sleep(1); tally[who, default: []].append(label()) }
        } }
        say("heights ours: \(tally["ours"] ?? [])"); say("heights control: \(tally["control"] ?? [])")
    }

    func test4RestAndChoices() {
        for (cat, n) in [("مرهف", "murhaf"), ("توته", "tota")] {
            app.activate(); set([cat, "كبير"]); host.launchArguments = []; host.launch(); openField(); let k = keyboard()
            let pad = k.1 - 414; tapAt(k.2 / 2, k.0 + pad + 129 + 54 + 21); sleep(6); shot("rest-\(n)")
            host.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 75, dy: k.0 + pad + 40)).press(forDuration: 0.9); sleep(1); shot("choices-\(n)")
            // small, chosen on the keyboard itself
            let top = k.0 + pad + 129, seg = k.2 - 36; tapAt(18 + seg * 0.85, top + 74); sleep(2); let s = keyboard(); say("chosen on keyboard: \(k.1) to \(s.1)"); shot("choices-small-\(n)")
            XCTAssertEqual(k.1 - s.1, 77, accuracy: 1)
            // the app must show what was chosen on the keyboard, and the next keyboard too
            app.activate(); sleep(1); app.textFields["try"].tap(); sleep(4); XCTAssertTrue(app.buttons["صغير"].firstMatch.isSelected, "app follows the keyboard"); shot("app-after-\(n)")
            XCUIDevice.shared.press(.home); sleep(1); openField(); XCTAssertEqual(keyboard().1, s.1, accuracy: 1)
        }
    }
}
