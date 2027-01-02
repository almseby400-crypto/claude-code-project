import AVFoundation
import AVKit
import UIKit

/// Shows the cat in the app and, through Picture in Picture, in a window that floats over every other app.
final class FloatingCat: NSObject, ObservableObject, AVPictureInPictureControllerDelegate, AVPictureInPictureSampleBufferPlaybackDelegate {
    static let shared = FloatingCat()
    @Published var settings = Settings.load() { didSet { guard settings != oldValue else { return }; settings.save(); apply(); if !adopting { told = false; field.changed(); if TryTextField.ours != nil { field.becomeFirstResponder() } } } }
    /// True once the keyboard has answered that it has these choices.
    @Published var told = UserDefaults.standard.bool(forKey: "told") { didSet { UserDefaults.standard.set(told, forKey: "told") } }
    let field = TryTextField()
    private var adopting = false
    var kind: Int { get { settings.cat } set { settings.cat = newValue } }
    private func apply() {
        if brain.kind != settings.cat { brain.setKind(settings.cat) }
        brain.board = settings.color; brain.wild = settings.wild
        pip?.canStartPictureInPictureAutomaticallyFromInline = settings.style == .floating
        if settings.style == .small, let p = pip, p.isPictureInPictureActive { p.stopPictureInPicture() }
    }
    @Published var floating = false
    @Published var problem = ""

    let brain = CatBrain(), layer = AVSampleBufferDisplayLayer()
    private let size = CGSize(width: 660, height: 592), queue = DispatchQueue.main
    private var pip: AVPictureInPictureController?, timer: DispatchSourceTimer?, pool: CVPixelBufferPool?, format: CMVideoFormatDescription?, lastSent = 0.0

    private override init() {
        super.init()
        layer.videoGravity = .resizeAspect
        CVPixelBufferPoolCreate(nil, nil, [kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey: Int(size.width), kCVPixelBufferHeightKey: Int(size.height),
                                           kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary, kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary, &pool)
        listen(); tickForever()
    }

    /// Call once the layer is on screen.
    func prepare() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        guard pip == nil else { return }
        guard AVPictureInPictureController.isPictureInPictureSupported() else { problem = "هالجهاز ما يدعم النافذة العائمة"; return }
        let p = AVPictureInPictureController(contentSource: .init(sampleBufferDisplayLayer: layer, playbackDelegate: self))
        p.delegate = self; p.canStartPictureInPictureAutomaticallyFromInline = settings.style == .floating; pip = p
    }
    func toggle() {
        guard let p = pip else { prepare(); return }
        problem = ""
        if p.isPictureInPictureActive { p.stopPictureInPicture() }
        else if p.isPictureInPicturePossible { p.startPictureInPicture() }
        else { problem = "انتظر ثانية وجرب مرة ثانية" }
    }

    // MARK: frames
    private func tickForever() {
        let t = DispatchSource.makeTimerSource(queue: queue); t.schedule(deadline: .now(), repeating: 1.0 / 24, leeway: .milliseconds(8))
        t.setEventHandler { [weak self] in self?.tick() }; t.resume(); timer = t
    }
    private func tick() {
        let now = CACurrentMediaTime(), changed = brain.step()
        guard changed || now - lastSent > 1 else { return }
        if layer.status == .failed { layer.flush() }
        guard layer.isReadyForMoreMediaData, let b = frame() else { return }
        lastSent = now; layer.enqueue(b)
    }
    private func frame() -> CMSampleBuffer? {
        guard let pool = pool else { return nil }
        var out: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, pool, &out)
        guard let px = out else { return nil }
        CVPixelBufferLockBaseAddress(px, [])
        if let c = CGContext(data: CVPixelBufferGetBaseAddress(px), width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(px),
                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
            c.translateBy(x: 0, y: size.height); c.scaleBy(x: 1, y: -1); UIGraphicsPushContext(c); brain.draw(in: size); UIGraphicsPopContext()
        }
        CVPixelBufferUnlockBaseAddress(px, [])
        if format == nil { CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: px, formatDescriptionOut: &format) }
        guard let f = format else { return nil }
        var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), decodeTimeStamp: .invalid), s: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: px, formatDescription: f, sampleTiming: &timing, sampleBufferOut: &s)
        if let s = s, let a = CMSampleBufferGetSampleAttachmentsArray(s, createIfNecessary: true) as? [NSMutableDictionary] { a.first?[kCMSampleAttachmentKey_DisplayImmediately] = true }
        return s
    }

    // MARK: signals from the keyboard
    private func listen() {
        CatLink.listen(CatLink.allNames) { [weak self] n in self?.heard(n) }
        field.code = { [weak self] in self?.settings.code ?? 0 }
        field.heard = { [weak self] c in guard let self = self else { return }; self.adopting = true; self.settings = Settings(code: c); self.adopting = false; self.told = true }
        field.typed = { [weak self] s in if let k = CatLink.table[CatLink.name(for: s)] { self?.brain.press(slot: k.slot, label: k.label) } }
    }
    private func heard(_ n: String) {
        if field.isFirstResponder { return }          // typing here is seen directly
        if let k = CatLink.table[n] { brain.press(slot: k.slot, label: k.label) }
        else if n.hasPrefix("m"), let c = Int(n.dropFirst()) { brain.finger(c) }
    }

    // MARK: Picture in Picture. iOS keeps touches on the window to itself, so its own buttons are put to use:
    // play/pause strokes the cat, forward and back swap Murhaf and Tota.
    func pictureInPictureController(_ c: AVPictureInPictureController, setPlaying playing: Bool) { brain.pet(); c.invalidatePlaybackState() }
    func pictureInPictureControllerTimeRangeForPlayback(_ c: AVPictureInPictureController) -> CMTimeRange { CMTimeRange(start: .negativeInfinity, duration: .positiveInfinity) }
    func pictureInPictureControllerIsPlaybackPaused(_ c: AVPictureInPictureController) -> Bool { false }
    func pictureInPictureController(_ c: AVPictureInPictureController, didTransitionToRenderSize s: CMVideoDimensions) {}
    func pictureInPictureController(_ c: AVPictureInPictureController, skipByInterval i: CMTime, completion done: @escaping () -> Void) { kind = 1 - kind; done() }
    func pictureInPictureControllerDidStartPictureInPicture(_ c: AVPictureInPictureController) { floating = true }
    func pictureInPictureControllerDidStopPictureInPicture(_ c: AVPictureInPictureController) { floating = false }
    func pictureInPictureController(_ c: AVPictureInPictureController, failedToStartPictureInPictureWithError e: Error) { problem = "ما اشتغلت النافذة: \(e.localizedDescription)" }
    func pictureInPictureController(_ c: AVPictureInPictureController, restoreUserInterfaceForPictureInPictureStopWithCompletionHandler done: @escaping (Bool) -> Void) { done(true) }
}

/// The cat inside the app, where touches do reach it.
final class CatStageView: UIView {
    private let cat = FloatingCat.shared
    private var travelled: CGFloat = 0, sinceStroke: CGFloat = 0, at = CGPoint.zero
    override init(frame: CGRect) {
        super.init(frame: frame); layer.addSublayer(cat.layer); layer.cornerRadius = 24; layer.cornerCurve = .continuous; clipsToBounds = true
        isAccessibilityElement = true; accessibilityLabel = "القط"
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() { super.layoutSubviews(); CATransaction.begin(); CATransaction.setDisableActions(true); cat.layer.frame = bounds; CATransaction.commit() }
    override func didMoveToWindow() { super.didMoveToWindow(); if window != nil { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.cat.prepare() } } }
    override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) { travelled = 0; sinceStroke = 0; at = t.first?.location(in: self) ?? .zero }
    override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) {
        guard let p = t.first?.location(in: self), bounds.width > 0 else { return }
        let d = hypot(p.x - at.x, p.y - at.y); travelled += d; sinceStroke += d; at = p
        let body = CGRect(x: bounds.width * 0.2, y: 0, width: bounds.width * 0.5, height: bounds.height * 0.72)
        if body.contains(p) { if sinceStroke > 60 { sinceStroke = 0; cat.brain.pet() } }
        else { cat.brain.finger(min(2, max(0, Int(p.y / bounds.height * 3))) * 5 + min(4, max(0, Int(p.x / bounds.width * 5)))) }
    }
    override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) {
        guard travelled < 12, bounds.width > 0 else { return }
        let nose = CGPoint(x: bounds.width * 0.42, y: bounds.height * 0.34)
        if hypot(at.x - nose.x, at.y - nose.y) < bounds.width * 0.09 { cat.brain.boop() } else { cat.brain.pet() }
    }
}
