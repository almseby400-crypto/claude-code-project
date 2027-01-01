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
        Share.begin(app: false) { [weak self] s in self?.board?.use(s); self?.fitHeight() }
        let h = view.heightAnchor.constraint(equalToConstant: BoardView.height(landscape: false, Settings.load()) - 1); h.priority = UILayoutPriority(999); h.isActive = true; height = h
    }
    /// iOS keeps old keyboard controllers in memory after they close. So the keys and the cat are made when the keyboard opens and let go
    /// when it closes; otherwise every opening would cost memory until iOS shuts the keyboard down.
    private func open() -> BoardView {
        if let b = board { return b }
        let b = BoardView(); board = b
        b.use(Settings.load()); b.changed = { [weak self] s in Share.publish(s); self?.fitHeight() }
        b.delegate = self; b.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(b)
        NSLayoutConstraint.activate([b.leftAnchor.constraint(equalTo: view.leftAnchor), b.rightAnchor.constraint(equalTo: view.rightAnchor),
                                     b.topAnchor.constraint(equalTo: view.topAnchor), b.bottomAnchor.constraint(equalTo: view.bottomAnchor)])
        return b
    }
    override func viewWillAppear(_ a: Bool) {
        super.viewWillAppear(a); Share.check(); let b = open(); b.use(Settings.load()); CatLink.post("hello"); fitHeight(); refresh()
        b.open(for: textDocumentProxy.keyboardType ?? .default); b.mini.start()
    }
    override func viewDidAppear(_ a: Bool) {
        super.viewDidAppear(a); settled = true; fitHeight()
        // iOS holds back touches near the screen's edges to look for its own swipes, which makes the outer and bottom keys feel stuck
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false; $0.delaysTouchesEnded = false }
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
    }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { [.left, .right, .bottom] }
    override func viewDidDisappear(_ a: Bool) { super.viewDidDisappear(a); board?.mini.stop(); board?.removeFromSuperview(); board = nil; settled = false; fitHeight() }
    override func didReceiveMemoryWarning() { super.didReceiveMemoryWarning(); board?.mini.brain.forgetPictures() }
    override func viewWillLayoutSubviews() { super.viewWillLayoutSubviews(); fitHeight(); board?.showsGlobe = needsInputModeSwitchKey }
    private func fitHeight() {
        let want = BoardView.height(landscape: view.bounds.width > 500, board?.settings ?? Settings.load()) - (settled ? 0 : 1)
        if let h = height, h.constant != want { h.constant = want; view.superview?.setNeedsLayout() }
    }
    override func traitCollectionDidChange(_ p: UITraitCollection?) { super.traitCollectionDidChange(p); refresh() }
    override func textDidChange(_ t: UITextInput?) { refresh(); board?.refreshSuggestions() }
    private func refresh() { board?.setDark(textDocumentProxy.keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark) }

    func insert(_ s: String) { textDocumentProxy.insertText(s) }
    func deleteBackward() { textDocumentProxy.deleteBackward() }
    func moveCursor(_ n: Int) { textDocumentProxy.adjustTextPosition(byCharacterOffset: n) }
    func nextKeyboard() { advanceToNextInputMode() }
    var textBefore: String { textDocumentProxy.documentContextBeforeInput ?? "" }
}
