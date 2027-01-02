import SwiftUI
import UIKit

@main
struct CatKeyboardApp: App {
    var body: some Scene { WindowGroup { HomeScreen() } }
}

struct CatStage: UIViewRepresentable {
    func makeUIView(context: Context) -> CatStageView { CatStageView() }
    func updateUIView(_ v: CatStageView, context: Context) {}
}

struct HomeScreen: View {
    @ObservedObject private var cat = FloatingCat.shared
    @State private var installed = TryTextField.ours != nil
    private let ink = Color(red: 0.11, green: 0.1, blue: 0.13), hot = Color(red: 0.97, green: 0.66, blue: 0.24)
    private let steps = ["اضغط \"افتح الإعدادات\"، ثم لوحات المفاتيح، وشغّل \"CatKeyboard\".", "المس مربع التجربة هنا، واضغط الكرة الأرضية مطوّل واختر \"CatKeyboard\".", "تقدر تغير القط وحجمه ولونه من الكيبورد نفسه: اضغط على القط ثانية واترك إصبعك.", "للإنجليزي اضغط زر EN جنب زر الأرقام، وللعربي زر ع."]
    private func title(_ t: String) -> some View { Text(t).font(.headline) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Group {
                CatStage().aspectRatio(660.0 / 592, contentMode: .fit).frame(maxWidth: 270).frame(maxWidth: .infinity)
                title("القط")
                Picker("القط", selection: $cat.settings.cat) { ForEach(0..<2, id: \.self) { Text(CatBrain.names[$0]).tag($0) } }.pickerStyle(.segmented)
                title("مكانه")
                Picker("مكانه", selection: $cat.settings.style) { Text("بالكيبورد").tag(Settings.Style.small); Text("نافذة عائمة").tag(Settings.Style.floating) }.pickerStyle(.segmented)
                if cat.settings.style == .floating {
                    Button { cat.toggle() } label: { Text(cat.floating ? "رجّع القط للتطبيق" : "شغّل القط العائم").bold().frame(maxWidth: .infinity).padding(15).background(hot).foregroundColor(ink).cornerRadius(14) }
                    Text("اسحبه وين ما تبي وكبّره وصغّره بإصبعين. زر التشغيل في النافذة يمسح عليه، وأزرار التقديم تبدّل القط.").font(.subheadline)
                    Text("عشان يتحرك مع كتابتك في التطبيقات الثانية: افتح الإعدادات، لوحات المفاتيح، وشغّل السماح بالوصول الكامل. الكيبورد ما يرسل ولا يحفظ اللي تكتبه. والقط اللي بالكيبورد ما يحتاجه.").font(.subheadline)
                } else {
                    title("حجمه")
                    Picker("حجمه", selection: $cat.settings.size) { Text("صغير").tag(0); Text("وسط").tag(1); Text("كبير").tag(2) }.pickerStyle(.segmented)
                    Text("يجلس فوق الحروف. امسح عليه، اضغطه مرتين يتبدل القط، واضغط مطوّل واسحبه يتحرك، أو اضغط مطوّل واتركه تطلع خياراته.").font(.subheadline)
                }
                }
                Group {
                Toggle(isOn: $cat.settings.wild) { Text("عصبيته تلخبط الكتابة").font(.headline) }.tint(hot).accessibilityIdentifier("wild")
                Text("اكتب بسرعة يعصب، وإذا عصب مرتين ورا بعض مرهف يضرب الكيبورد وتوته ترمي الصوف، وتنكتب حروف ملخبطة زيادة على كلامك. طفّه وقت الجد.").font(.subheadline)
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
                if installed {
                    Text(cat.told ? "✓ الكيبورد عليه نفس اختياراتك" : "المس مربع التجربة تحت عشان يوصل اختيارك للكيبورد").font(.subheadline.bold()).accessibilityIdentifier(cat.told ? "told" : "waiting")
                }
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .top, spacing: 10) {
                        Text("\(i + 1)").bold().frame(width: 30, height: 30).background(hot).clipShape(Circle())
                        Text(s).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: { Text("افتح الإعدادات").bold().frame(maxWidth: .infinity).padding(14).background(ink).foregroundColor(.white).cornerRadius(14) }
                Text("هنا في التطبيق: امسح على القط ينبسط، والمس خشمه، وإذا تركت الكتابة 4 ثواني مرهف ينام وتوته تخيط.").font(.subheadline)
                Text("رسم القطط وحركاتها من مشروع KuroCat المفتوح المصدر برخصة MIT، معدّلة. قوائم الكلمات من wordfreq برخصة CC BY-SA 4.0.").font(.footnote)
                }
            }.foregroundColor(ink).padding(20).frame(maxWidth: 640).frame(maxWidth: .infinity)      // on an iPad: a column in the middle
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TryField().frame(height: 50).frame(maxWidth: 600).frame(maxWidth: .infinity).padding(.horizontal, 20).padding(.vertical, 10).background(Color(red: 0.89, green: 0.85, blue: 0.8).ignoresSafeArea(edges: .bottom))
        }
        .background(Color(red: 0.94, green: 0.91, blue: 0.87).ignoresSafeArea())
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in installed = TryTextField.ours != nil }
        .environment(\.layoutDirection, .rightToLeft).preferredColorScheme(.light)
    }
}
