import SwiftUI
import UIKit

@main
struct CatKeyboardApp: App {
    var body: some Scene { WindowGroup { if CommandLine.arguments.contains("-demo") { DemoScreen() } else if CommandLine.arguments.contains("-keys") { KeysScreen() } else { HomeScreen() } } }
}

struct CatStage: UIViewRepresentable {
    func makeUIView(context: Context) -> CatStageView { CatStageView() }
    func updateUIView(_ v: CatStageView, context: Context) {}
}

struct HomeScreen: View {
    @ObservedObject private var cat = FloatingCat.shared
    @State private var text = ""
    @FocusState private var focused: Bool
    private let ink = Color(red: 0.11, green: 0.1, blue: 0.13), hot = Color(red: 0.97, green: 0.66, blue: 0.24)
    private let steps = ["اضغط \"افتح الإعدادات\"، ثم لوحات المفاتيح، وشغّل \"CatKeyboard\". ما يحتاج الوصول الكامل.", "المس مربع التجربة هنا، واضغط الكرة الأرضية مطوّل واختر \"CatKeyboard\". كذا الكيبورد يحفظ اختياراتك.", "كل ما غيرت شي هنا، افتح الكيبورد في مربع التجربة مرة وحدة عشان يوصله التغيير."]
    private func title(_ t: String) -> some View { Text(t).font(.headline) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Group {
                CatStage().aspectRatio(660.0 / 592, contentMode: .fit).frame(maxWidth: 420).frame(maxWidth: .infinity)
                title("القط")
                Picker("القط", selection: $cat.settings.cat) { ForEach(0..<2, id: \.self) { Text(CatBrain.names[$0]).tag($0) } }.pickerStyle(.segmented)
                title("مكانه")
                Picker("مكانه", selection: $cat.settings.style) { Text("بالكيبورد").tag(Settings.Style.small); Text("نافذة عائمة").tag(Settings.Style.floating) }.pickerStyle(.segmented)
                if cat.settings.style == .floating {
                    Button { cat.toggle() } label: { Text(cat.floating ? "رجّع القط للتطبيق" : "شغّل القط العائم").bold().frame(maxWidth: .infinity).padding(15).background(hot).foregroundColor(ink).cornerRadius(14) }
                    Text("اسحبه وين ما تبي وكبّره وصغّره بإصبعين. زر التشغيل في النافذة يمسح عليه، وأزرار التقديم تبدّل القط.").font(.subheadline)
                } else {
                    title("حجمه")
                    Picker("حجمه", selection: $cat.settings.size) { Text("صغير").tag(0); Text("وسط").tag(1); Text("كبير").tag(2) }.pickerStyle(.segmented)
                    Text("يجلس فوق الحروف. امسح عليه، اضغطه مرتين يتبدل القط، واضغط مطوّل واسحبه يتحرك.").font(.subheadline)
                }
                }
                Group {
                title("لون كيبورد القط")
                HStack(spacing: 0) {
                    ForEach(Theme.all.indices, id: \.self) { i in
                        Button { cat.settings.color = i } label: {
                            VStack(spacing: 5) {
                                Circle().fill(Color(Theme.all[i].swatch)).frame(width: 42, height: 42)
                                    .overlay(Circle().stroke(ink, lineWidth: cat.settings.color == i ? 3 : 0).padding(-4))
                                Text(Theme.all[i].name).font(.footnote)
                            }.frame(maxWidth: .infinity)
                        }.accessibilityAddTraits(cat.settings.color == i ? .isSelected : [])
                    }
                }.padding(.vertical, 4)
                }
                Group {
                if cat.settings.style == .floating, !cat.problem.isEmpty { Text(cat.problem).font(.subheadline) }
                TextField("جرب الكتابة هنا", text: $text).focused($focused).padding(14).background(Color.white).cornerRadius(14)
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(i + 1)").bold().frame(width: 30, height: 30).background(hot).clipShape(Circle())
                        Text(s).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: { Text("افتح الإعدادات").bold().frame(maxWidth: .infinity).padding(14).background(ink).foregroundColor(.white).cornerRadius(14) }
                Text("هنا في التطبيق: امسح على القط ينبسط، والمس خشمه، واتركه ينام.").font(.subheadline)
                Text("رسم القطط وحركاتها من مشروع KuroCat المفتوح المصدر برخصة MIT، معدّلة.").font(.footnote)
                }
            }.foregroundColor(ink).padding(20)
        }
        .background(Color(red: 0.94, green: 0.91, blue: 0.87).ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft).preferredColorScheme(.light)
        .onAppear {
            if CommandLine.arguments.contains("-focus") { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { focused = true } }
            if CommandLine.arguments.contains("-tota") { cat.settings.cat = 1 }
        }
    }
}

/// Build-time check: opens the installed keyboard extension in a real text field and lists the keyboards iOS offers.
struct KeysScreen: UIViewRepresentable {
    final class Field: UITextField {
        static func id(_ m: UITextInputMode) -> String { m.responds(to: NSSelectorFromString("identifier")) ? (m.value(forKey: "identifier") as? String ?? "?") : "?" }
        override var textInputMode: UITextInputMode? { UITextInputMode.activeInputModes.first { Field.id($0).contains("catkeyboard") } ?? super.textInputMode }
    }
    func makeUIView(context: Context) -> UIView {
        let v = UIView(), f = Field(frame: CGRect(x: 20, y: 90, width: 340, height: 44)), l = UILabel(frame: CGRect(x: 20, y: 150, width: 340, height: 200))
        v.backgroundColor = .systemBackground; f.borderStyle = .roundedRect; f.text = "مرحبا "; l.numberOfLines = 0; l.font = .systemFont(ofSize: 13); v.addSubview(f); v.addSubview(l)
        var s = FloatingCat.shared.settings; s.cat = 1; s.color = 1; s.size = 2; FloatingCat.shared.settings = s
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            l.text = UITextInputMode.activeInputModes.map { Field.id($0) }.joined(separator: "\n"); f.becomeFirstResponder()
        }
        return v
    }
    func updateUIView(_ v: UIView, context: Context) {}
}

/// Build-time check: shows the keyboard itself and types on it.
struct DemoScreen: View {
    var body: some View { VStack { Spacer(); Demo().frame(height: BoardView.height(landscape: false, Demo.choice)); Color.clear.frame(height: 40) }.background(Color(white: CommandLine.arguments.contains("-dark") ? 0.1 : 0.82).ignoresSafeArea()) }
}
struct Demo: UIViewRepresentable {
    static let choice = Settings(cat: CommandLine.arguments.contains("-tota") ? 1 : 0, style: .small, color: CommandLine.arguments.contains("-pink") ? 1 : 0, size: CommandLine.arguments.contains("-tota") ? 1 : 2)
    final class Sink: BoardDelegate {
        var s = ""
        func insert(_ t: String) { s += t }
        func deleteBackward() { _ = s.popLast() }
        func moveCursor(_ n: Int) {}
        func nextKeyboard() {}
        var textBefore: String { s }
    }
    func makeCoordinator() -> Sink { Sink() }
    func makeUIView(context: Context) -> BoardView {
        let b = BoardView(); b.delegate = context.coordinator; b.setDark(CommandLine.arguments.contains("-dark"))
        b.use(Demo.choice); b.mini.start()
        let word = Array("السلام عليكم "); var i = 0
        Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in b.simulate(String(word[i % word.count])); i += 1 }
        return b
    }
    func updateUIView(_ v: BoardView, context: Context) {}
}
