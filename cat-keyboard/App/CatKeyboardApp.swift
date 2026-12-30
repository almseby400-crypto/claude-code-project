import SwiftUI
import UIKit

@main
struct CatKeyboardApp: App {
    var body: some Scene { WindowGroup { if CommandLine.arguments.contains("-demo") { DemoScreen() } else { HomeScreen() } } }
}

struct Cat: UIViewRepresentable {
    func makeUIView(context: Context) -> CatView { let v = CatView(); v.showsPanel = false; v.start(); return v }
    func updateUIView(_ v: CatView, context: Context) {}
}

struct HomeScreen: View {
    @State private var text = ""
    @FocusState private var focused: Bool
    private let ink = Color(red: 0.11, green: 0.1, blue: 0.13)
    private let steps = ["اضغط الزر تحت وافتح \"لوحات المفاتيح\" (Keyboards).", "شغّل \"مرهف وتوته\". ما يحتاج الوصول الكامل، فما يرسل كتابتك لأي مكان.", "ارجع هنا، المس مربع التجربة، واضغط زر الكرة الأرضية مطوّل واختر \"مرهف وتوته\"."]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Cat().frame(height: 220).frame(maxWidth: .infinity)
                Text("مرهف وتوته").font(.system(size: 34, weight: .black))
                TextField("جرب الكتابة هنا", text: $text).focused($focused).padding(14).background(Color.white).cornerRadius(14)
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(i + 1)").bold().frame(width: 30, height: 30).background(Color(red: 0.97, green: 0.66, blue: 0.24)).clipShape(Circle())
                        Text(s).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: {
                    Text("افتح الإعدادات").bold().frame(maxWidth: .infinity).padding(14).background(ink).foregroundColor(.white).cornerRadius(14)
                }
                Text("تبدل بين مرهف وتوته من الزر البرتقالي يمين الشريط، أو بضغطة مطوّلة على القط. امسح عليه ينبسط، واكتب بسرعة يزعل.").font(.subheadline)
                Text("رسم القطط وحركاتها من مشروع KuroCat المفتوح المصدر برخصة MIT، معدّلة.").font(.footnote)
            }.foregroundColor(ink).padding(20)
        }
        .background(LinearGradient(colors: [Color(red: 0.99, green: 0.91, blue: 0.84), Color(red: 0.87, green: 0.92, blue: 0.96)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft).preferredColorScheme(.light)
        .onAppear { if CommandLine.arguments.contains("-focus") { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { focused = true } } }
    }
}

/// Build-time check: shows the board itself and types on it.
struct DemoScreen: View {
    var body: some View { VStack { Spacer(); Demo().frame(height: BoardView.height(landscape: false)) }.background(Color(white: CommandLine.arguments.contains("-dark") ? 0.12 : 0.82).ignoresSafeArea()) }
}
struct Demo: UIViewRepresentable {
    final class Sink: BoardDelegate {
        var s = ""
        func insert(_ t: String) { s += t; print("TEXT", s) }
        func deleteBackward() { _ = s.popLast() }
        func moveCursor(_ n: Int) {}
        func nextKeyboard() {}
        var textBefore: String { s }
    }
    func makeCoordinator() -> Sink { Sink() }
    func makeUIView(context: Context) -> BoardView {
        let b = BoardView(); b.delegate = context.coordinator; b.setDark(CommandLine.arguments.contains("-dark")); if let i = CommandLine.arguments.firstIndex(of: "-kind"), let k = Int(CommandLine.arguments[i + 1]) { b.cat.setKind(k) }
        b.cat.start()
        let word = Array("السلام عليكم "); var i = 0
        Timer.scheduledTimer(withTimeInterval: 0.16, repeats: true) { _ in b.simulate(String(word[i % word.count])); i += 1 }
        return b
    }
    func updateUIView(_ v: BoardView, context: Context) {}
}
