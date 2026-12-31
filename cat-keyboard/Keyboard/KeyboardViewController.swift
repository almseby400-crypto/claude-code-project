import UIKit

final class ClickInputView: UIInputView, UIInputViewAudioFeedback { var enableInputClicksWhenVisible: Bool { true } }

final class KeyboardViewController: UIInputViewController, BoardDelegate {
    private let board = BoardView()
    private var height: NSLayoutConstraint?

    override func loadView() { let v = ClickInputView(frame: .zero, inputViewStyle: .keyboard); v.allowsSelfSizing = true; inputView = v; view = v }

    override func viewDidLoad() {
        super.viewDidLoad()
        board.use(Settings.load())
        board.changed = { [weak self] s in Share.publish(s); self?.fitHeight() }
        Share.begin(app: false) { [weak self] s in self?.board.use(s); self?.fitHeight() }
        board.delegate = self; board.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(board)
        NSLayoutConstraint.activate([board.leftAnchor.constraint(equalTo: view.leftAnchor), board.rightAnchor.constraint(equalTo: view.rightAnchor),
                                     board.topAnchor.constraint(equalTo: view.topAnchor), board.bottomAnchor.constraint(equalTo: view.bottomAnchor)])
        let h = view.heightAnchor.constraint(equalToConstant: BoardView.height(landscape: false, board.settings)); h.priority = UILayoutPriority(999); h.isActive = true; height = h
    }
    override func viewWillAppear(_ a: Bool) {
        super.viewWillAppear(a); Share.check(); board.use(Settings.load()); CatLink.post("hello"); fitHeight(); refresh()
        board.open(for: textDocumentProxy.keyboardType ?? .default); board.mini.start()
    }
    override func viewDidAppear(_ a: Bool) {
        super.viewDidAppear(a)
        // iOS holds back touches near the screen's edges to look for its own swipes, which makes the outer and bottom keys feel stuck
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false; $0.delaysTouchesEnded = false }
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
    }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { [.left, .right, .bottom] }
    override func viewDidDisappear(_ a: Bool) { super.viewDidDisappear(a); board.mini.stop() }
    override func didReceiveMemoryWarning() { super.didReceiveMemoryWarning(); board.mini.brain.forgetPictures() }
    override func viewWillLayoutSubviews() { super.viewWillLayoutSubviews(); fitHeight(); board.showsGlobe = needsInputModeSwitchKey }
    private func fitHeight() {
        let want = BoardView.height(landscape: view.bounds.width > 500, board.settings)
        if let h = height, h.constant != want { h.constant = want; view.superview?.setNeedsLayout() }
    }
    override func traitCollectionDidChange(_ p: UITraitCollection?) { super.traitCollectionDidChange(p); refresh() }
    override func textDidChange(_ t: UITextInput?) { refresh(); board.refreshSuggestions() }
    private func refresh() { board.setDark(textDocumentProxy.keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark) }

    func insert(_ s: String) { textDocumentProxy.insertText(s) }
    func deleteBackward() { textDocumentProxy.deleteBackward() }
    func moveCursor(_ n: Int) { textDocumentProxy.adjustTextPosition(byCharacterOffset: n) }
    func nextKeyboard() { advanceToNextInputMode() }
    var textBefore: String { textDocumentProxy.documentContextBeforeInput ?? "" }
}
