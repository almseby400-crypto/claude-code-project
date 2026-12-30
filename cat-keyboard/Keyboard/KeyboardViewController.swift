import UIKit

final class ClickInputView: UIInputView, UIInputViewAudioFeedback { var enableInputClicksWhenVisible: Bool { true } }

final class KeyboardViewController: UIInputViewController, BoardDelegate {
    private let board = BoardView()
    private var height: NSLayoutConstraint?

    override func loadView() { let v = ClickInputView(frame: .zero, inputViewStyle: .keyboard); v.allowsSelfSizing = true; inputView = v; view = v }

    override func viewDidLoad() {
        super.viewDidLoad()
        board.delegate = self; board.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(board)
        NSLayoutConstraint.activate([board.leftAnchor.constraint(equalTo: view.leftAnchor), board.rightAnchor.constraint(equalTo: view.rightAnchor),
                                     board.topAnchor.constraint(equalTo: view.topAnchor), board.bottomAnchor.constraint(equalTo: view.bottomAnchor)])
        let h = view.heightAnchor.constraint(equalToConstant: BoardView.height(landscape: false)); h.priority = UILayoutPriority(999); h.isActive = true; height = h
    }
    override func viewWillAppear(_ a: Bool) { super.viewWillAppear(a); refresh(); board.cat.start(); board.autoShift() }
    override func viewDidDisappear(_ a: Bool) { super.viewDidDisappear(a); board.cat.stop() }
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let want = BoardView.height(landscape: view.bounds.width > 500)
        if view.bounds.width > 0, height?.constant != want { height?.constant = want }
        board.showsGlobe = needsInputModeSwitchKey
    }
    override func traitCollectionDidChange(_ p: UITraitCollection?) { super.traitCollectionDidChange(p); refresh() }
    override func textDidChange(_ t: UITextInput?) { refresh() }
    private func refresh() { board.setDark(textDocumentProxy.keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark) }

    func insert(_ s: String) { textDocumentProxy.insertText(s) }
    func deleteBackward() { textDocumentProxy.deleteBackward() }
    func moveCursor(_ n: Int) { textDocumentProxy.adjustTextPosition(byCharacterOffset: n) }
    func nextKeyboard() { advanceToNextInputMode() }
    var textBefore: String { textDocumentProxy.documentContextBeforeInput ?? "" }
}
