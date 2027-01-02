import UIKit

/// Key clicks, on the view iOS itself makes for a keyboard. A view of our own here made iOS misjudge the keyboard's height now and then.
extension UIInputView: UIInputViewAudioFeedback { public var enableInputClicksWhenVisible: Bool { true } }

final class KeyboardViewController: UIInputViewController, BoardDelegate {
    private var board: BoardView?
    private var height: NSLayoutConstraint?
    /// False until the keyboard is fully up. Till then it is one point shorter: iOS tells apps the right height only when it changes once the
    /// keyboard is on screen, and otherwise can leave them with a far too tall one and an empty gap above the keys.
    private var settled = false

    override func viewDidLoad() {
        super.viewDidLoad()
        let h = view.heightAnchor.constraint(equalToConstant: BoardView.height(width: BoardView.isPad ? UIScreen.main.bounds.width : 390, Settings.load()) - 1); h.priority = UILayoutPriority(999); h.isActive = true; height = h
    }
    /// iOS keeps old keyboard controllers in memory after they close. So the keys and the cat are made when the keyboard opens and let go
    /// when it closes; otherwise every opening would cost memory until iOS shuts the keyboard down.
    private func open() -> BoardView {
        if let b = board { return b }
        let b = BoardView(); board = b
        b.use(Settings.load()); b.changed = { [weak self] s in s.save(); self?.fitHeight(); self?.sync() }
        b.delegate = self; b.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(b)
        NSLayoutConstraint.activate([b.leftAnchor.constraint(equalTo: view.leftAnchor), b.rightAnchor.constraint(equalTo: view.rightAnchor),
                                     b.topAnchor.constraint(equalTo: view.topAnchor), b.bottomAnchor.constraint(equalTo: view.bottomAnchor)])
        return b
    }
    override func viewWillAppear(_ a: Bool) {
        super.viewWillAppear(a); CatLink.allowed = hasFullAccess; answered = -1; let b = open(); b.use(Settings.load()); fitHeight(); refresh()
        b.open(for: textDocumentProxy.keyboardType ?? .default); b.mini.start()
    }
    override func viewDidAppear(_ a: Bool) {
        super.viewDidAppear(a); settled = true; fitHeight(); sync()
        // iOS holds back touches near the screen's edges to look for its own swipes, which makes the outer and bottom keys feel stuck
        var v: UIView? = view; while let u = v { u.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false; $0.delaysTouchesEnded = false }; v = u.superview }
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false; $0.delaysTouchesEnded = false }
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
    }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { [.left, .right, .bottom] }
    override func viewDidDisappear(_ a: Bool) { super.viewDidDisappear(a); board?.mini.stop(); board?.removeFromSuperview(); board = nil; settled = false; fitHeight() }
    override func didReceiveMemoryWarning() { super.didReceiveMemoryWarning(); board?.mini.brain.forgetPictures() }
    override func viewWillLayoutSubviews() { super.viewWillLayoutSubviews(); fitHeight(); board?.showsGlobe = needsInputModeSwitchKey }
    private func fitHeight() {
        let want = BoardView.height(width: BoardView.isPad && view.bounds.width < 300 ? UIScreen.main.bounds.width : view.bounds.width, board?.settings ?? Settings.load()) - (settled ? 0 : 1)
        if let h = height, h.constant != want { h.constant = want; view.superview?.setNeedsLayout() }
    }
    override func traitCollectionDidChange(_ p: UITraitCollection?) { super.traitCollectionDidChange(p); refresh() }
    override func textDidChange(_ t: UITextInput?) { refresh(); readLater() }
    override func selectionDidChange(_ t: UITextInput?) { readLater() }
    private var reading: DispatchWorkItem?
    /// Asks the app for its text only once typing pauses: the answer can be slow, and keys must never wait for it.
    private func readLater() {
        reading?.cancel(); let w = DispatchWorkItem { [weak self] in guard let self = self, let b = self.board else { return }; b.reread(marked: !(self.textDocumentProxy.selectedText ?? "").isEmpty); self.sync() }
        reading = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: w)
    }
    private var answered = -1
    /// In the app's own field: take over what was chosen there, or tell it what was chosen here. Everywhere else this does nothing.
    private func sync() {
        guard let b = board, let n = Note.tag(in: textDocumentProxy.documentContextBeforeInput ?? "") else { return }
        let d = UserDefaults.standard
        if d.object(forKey: "seen") as? Int != n { d.set(n, forKey: "seen"); let s = Settings(code: n & 127); s.save(); b.use(s); fitHeight() }
        let mine = Settings.load().code, now = n << 7 | mine
        if now != answered { answered = now; DispatchQueue.main.async { [weak self] in self?.textDocumentProxy.insertText(Note.message(mine)) } }
    }
    private func refresh() { board?.setDark(textDocumentProxy.keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark) }

    func insert(_ s: String) { textDocumentProxy.insertText(s); readLater() }
    func deleteBackward() { textDocumentProxy.deleteBackward(); readLater() }
    func moveCursor(_ n: Int) { textDocumentProxy.adjustTextPosition(byCharacterOffset: n); readLater() }
    func nextKeyboard() { advanceToNextInputMode() }
    func hideKeyboard() { dismissKeyboard() }
    var textBefore: String { Note.clean(textDocumentProxy.documentContextBeforeInput ?? "") }
}
