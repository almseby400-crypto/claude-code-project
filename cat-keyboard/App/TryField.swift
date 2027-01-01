import SwiftUI
import UIKit

/// The try-out field. It opens our keyboard by itself, and carries the choices to it (see Note).
final class TryTextField: UITextField {
    var code: () -> Int = { 0 }, heard: (Int) -> Void = { _ in }, typed: (String) -> Void = { _ in }
    private(set) var turn = UserDefaults.standard.integer(forKey: "turn")
    private var before = ""
    private let hint = UILabel()

    static func id(_ m: UITextInputMode) -> String { m.responds(to: NSSelectorFromString("identifier")) ? (m.value(forKey: "identifier") as? String ?? "") : "" }
    static var ours: UITextInputMode? { UITextInputMode.activeInputModes.first { id($0).lowercased().contains("catkeyboard") } }
    override var textInputMode: UITextInputMode? { TryTextField.ours ?? super.textInputMode }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .white; layer.cornerRadius = 14; layer.cornerCurve = .continuous; font = .systemFont(ofSize: 17); textColor = .black; textAlignment = .right; accessibilityIdentifier = "try"; autocorrectionType = .no
        hint.text = "جرب الكتابة هنا"; hint.textColor = UIColor(white: 0, alpha: 0.35); hint.font = font; hint.textAlignment = .right; hint.isAccessibilityElement = false; addSubview(hint)
        addTarget(self, action: #selector(edited), for: .editingChanged); addTarget(self, action: #selector(retag), for: [.editingDidBegin, .editingDidEnd])
        addTarget(self, action: #selector(done), for: .editingDidEndOnExit)          // the return key closes the keyboard
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in self?.resignFirstResponder() }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() { super.layoutSubviews(); hint.frame = bounds.insetBy(dx: 16, dy: 0) }
    override func textRect(forBounds b: CGRect) -> CGRect { b.insetBy(dx: 16, dy: 0) }
    override func editingRect(forBounds b: CGRect) -> CGRect { b.insetBy(dx: 16, dy: 0) }
    override func copy(_ s: Any?) { if let r = selectedTextRange, let t = text(in: r) { UIPasteboard.general.string = Note.clean(t) } }

    @objc private func done() {}
    /// The user chose something in the app.
    func changed() { turn = (turn + 1) & 255; UserDefaults.standard.set(turn, forKey: "turn"); retag() }
    @objc private func edited() {
        let raw = text ?? "", now = Note.clean(raw)
        if let c = Note.message(in: raw) { heard(c) }
        if now.count > before.count, let l = now.last { typed(String(l)) } else if now.count < before.count { typed("⌫") }
        before = now; retag()
    }
    @objc private func retag() {
        let clean = Note.clean(text ?? ""), want = (isFirstResponder ? Note.tag(code(), turn) : "") + clean
        hint.isHidden = !clean.isEmpty; before = clean
        guard Array((text ?? "").unicodeScalars) != Array(want.unicodeScalars) else { return }
        let back = selectedTextRange.map { offset(from: $0.end, to: endOfDocument) } ?? 0
        inputDelegate?.textWillChange(self); text = want
        if let p = position(from: endOfDocument, offset: -min(back, clean.utf16.count)) { selectedTextRange = textRange(from: p, to: p) }
        inputDelegate?.textDidChange(self)
    }
}

struct TryField: UIViewRepresentable {
    func makeUIView(context: Context) -> TryTextField { let f = FloatingCat.shared.field; f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal); return f }
    func updateUIView(_ v: TryTextField, context: Context) {}
}
