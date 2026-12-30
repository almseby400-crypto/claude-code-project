import SwiftUI
import UIKit

@main
struct CatKeyboardApp: App {
    var body: some Scene { WindowGroup { if CommandLine.arguments.contains("-demo") { DemoScreen() } else { HomeScreen() } } }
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
    private let steps = ["اضغط \"افتح الإعدادات\"، ثم لوحات المفاتيح، وشغّل \"مرهف وتوته\". ما يحتاج الوصول الكامل.", "وأنت تكتب في أي تطبيق، اضغط الكرة الأرضية مطوّل واختر \"مرهف وتوته\".", "شغّل القط العائم من فوق، واطلع لأي تطبيق. اسحبه بإصبعك وين ما تبي، وكبّره وصغّره بإصبعين."]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CatStage().aspectRatio(660.0 / 592, contentMode: .fit).frame(maxWidth: 420).frame(maxWidth: .infinity)
                Picker("القط", selection: $cat.kind) { ForEach(0..<2, id: \.self) { Text(CatBrain.names[$0]).tag($0) } }.pickerStyle(.segmented)
                Button { cat.toggle() } label: { Text(cat.floating ? "رجّع القط للتطبيق" : "شغّل القط العائم").bold().frame(maxWidth: .infinity).padding(15).background(hot).foregroundColor(ink).cornerRadius(14) }
                if !cat.problem.isEmpty { Text(cat.problem).font(.subheadline) }
                TextField("جرب الكتابة هنا", text: $text).focused($focused).padding(14).background(Color.white).cornerRadius(14)
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(i + 1)").bold().frame(width: 30, height: 30).background(hot).clipShape(Circle())
                        Text(s).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: { Text("افتح الإعدادات").bold().frame(maxWidth: .infinity).padding(14).background(ink).foregroundColor(.white).cornerRadius(14) }
                Text("هنا في التطبيق: امسح عليه ينبسط، والمس خشمه، واتركه ينام. في النافذة العائمة: المسها ويطلع زر التشغيل، هذا يمسح عليه، وأزرار التقديم تبدّل بين مرهف وتوته.").font(.subheadline)
                Text("رسم القطط وحركاتها من مشروع KuroCat المفتوح المصدر برخصة MIT، معدّلة.").font(.footnote)
            }.foregroundColor(ink).padding(20)
        }
        .background(Color(red: 0.94, green: 0.91, blue: 0.87).ignoresSafeArea())
        .environment(\.layoutDirection, .rightToLeft).preferredColorScheme(.light)
        .onAppear {
            if CommandLine.arguments.contains("-focus") { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { focused = true } }
            if CommandLine.arguments.contains("-tota") { cat.kind = 1 }
        }
    }
}

/// Build-time check: shows the keyboard itself and types on it.
struct DemoScreen: View {
    var body: some View { VStack { Spacer(); Demo().frame(height: BoardView.height(landscape: false)); Color.clear.frame(height: 40) }.background(Color(white: CommandLine.arguments.contains("-dark") ? 0.1 : 0.82).ignoresSafeArea()) }
}
struct Demo: UIViewRepresentable {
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
        let word = Array("السلام عليكم "); var i = 0
        Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in b.simulate(String(word[i % word.count])); i += 1 }
        return b
    }
    func updateUIView(_ v: BoardView, context: Context) {}
}
