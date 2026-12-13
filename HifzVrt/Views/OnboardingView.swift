import SwiftUI

/// First run: name + time zone, then pick a flower.
struct OnboardingView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal
    @State private var step = 1
    @State private var name = ""
    @State private var tz = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if step == 1 { stepOne } else { stepTwo }
                }
                .padding(24)
                .animation(.easeInOut(duration: 0.25), value: step)
            }
            .background(pal.bg.ignoresSafeArea())
            .foregroundStyle(pal.ink)
            .tint(pal.roseDeep)
        }
        .interactiveDismissDisabled()
        .onAppear {
            name = store.profile.name
            tz = store.profile.tz
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { nameFocused = true }
        }
    }

    private var stepOne: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepLabel("Korak 1 od 2")
            Text("Esselamu alejkum 🌸").font(.serif(32))
            Text("Prije nego posadiš svoj vrt, reci mi kako se zoveš i gdje živiš, da dani i godišnja doba budu tačni.")
                .font(.subheadline).foregroundStyle(pal.muted)

            fieldLabel("Ime")
            TextField("npr. Merjem", text: $name)
                .textContentType(.givenName)
                .focused($nameFocused)
                .submitLabel(.next)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16).fill(pal.card))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(pal.line))

            fieldLabel("Vremenska zona")
            Picker("Vremenska zona", selection: $tz) {
                Text("Automatski, kao telefon").tag("")
                ForEach(Season.places, id: \.0) { item in Text(item.1).tag(item.0) }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 16).fill(pal.card))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(pal.line))

            Button("Dalje") {
                nameFocused = false
                step = 2
            }
            .buttonStyle(FilledButtonStyle())
            .padding(.top, 14)
        }
    }

    private var stepTwo: some View {
        let n = name.trimmingCharacters(in: .whitespaces)
        let F = store.profile.flower.info
        return VStack(alignment: .leading, spacing: 10) {
            stepLabel("Korak 2 od 2")
            Text(n.isEmpty ? "Izaberi svoj cvijet" : "\(n), izaberi svoj cvijet").font(.serif(30))
            Text("Tvoj cvijet raste dok učiš, a boje cijele aplikacije prate cvijet koji izabereš. Možeš ga kasnije promijeniti.")
                .font(.subheadline).foregroundStyle(pal.muted)
            FlowerPicker(selection: Binding(get: { store.profile.flower }, set: { store.profile.flower = $0 }))
                .padding(.top, 8)
            Text("\(F.emoji) \(F.name)")
                .font(.serif(21))
                .foregroundStyle(pal.roseDeep)
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
            Button("Uđi u vrt") {
                store.finishOnboarding(name: name, tz: tz)
            }
            .buttonStyle(FilledButtonStyle())
            .padding(.top, 10)
            Button("Nazad") { step = 1 }
                .font(.footnote)
                .foregroundStyle(pal.muted)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
    }

    private func stepLabel(_ s: String) -> some View {
        Text(s.uppercased())
            .font(.caption.weight(.bold))
            .tracking(1)
            .foregroundStyle(pal.roseDeep)
    }

    private func fieldLabel(_ s: String) -> some View {
        Text(s).font(.footnote.weight(.bold)).foregroundStyle(pal.muted).padding(.top, 8)
    }
}

/// Short paged introduction (replaces the web version's spotlight tour).
struct IntroView: View {
    let onFinish: () -> Void
    @Environment(\.palette) private var pal
    @State private var page = 0

    private let pages: [(String, String, String)] = [
        ("🌸", "Dobro došla u svoj vrt", "Za minut ću ti pokazati kako radi. Ništa se ne može pokvariti."),
        ("🌷", "Ovo je tvoj cvijet", "Raste i cvjeta kad učiš nove sure. Ako dugo ne obnavljaš, vene, a svaka obnova ga vraća. Pozadina prati godišnje doba i doba dana."),
        ("🪴", "Tvoj vrt", "U „Vrtu“ je svih 30 džuzova. Dodirni džuz i za svaku suru izaberi Ne, Učim ili Znam. Kod „Učim“ upiši do kojeg ajeta znaš."),
        ("📝", "Bilješke o greškama", "Zapiši gdje zapinješ ili šta miješaš. Bilješka se pojavi baš kad ta sura dođe na red."),
        ("☀️", "Tvoj dan", "Na „Danas“ svaki dan dobiješ plan obnove. Kad ponoviš suru, izaberi čvrsto, greške ili slabo. Slabe sure se vraćaju češće, čvrste rjeđe."),
        ("🔔", "Podsjetnik i podešavanja", "Vidi šta te čeka narednih 7 dana i koliko si bila istrajna. U „Više“ biraš koliko dnevno obnavljaš, obavještenja i rezervnu kopiju.")
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Preskoči", action: onFinish)
                    .font(.footnote)
                    .foregroundStyle(pal.muted)
            }
            .padding()

            TabView(selection: $page) {
                ForEach(Array(pages.enumerated()), id: \.offset) { i, p in
                    VStack(spacing: 14) {
                        Text(p.0).font(.system(size: 64))
                        Text(p.1).font(.serif(28)).multilineTextAlignment(.center)
                        Text(p.2)
                            .font(.body)
                            .foregroundStyle(pal.muted)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 28)
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: 4) {
                ForEach(pages.indices, id: \.self) { i in
                    Capsule().fill(i <= page ? pal.roseDeep : pal.line).frame(height: 4)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 14)

            Button(page == pages.count - 1 ? "Završi" : "Dalje") {
                if page == pages.count - 1 { onFinish() } else { withAnimation { page += 1 } }
            }
            .buttonStyle(FilledButtonStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
        .background(pal.bg.ignoresSafeArea())
        .foregroundStyle(pal.ink)
        .presentationDetents([.large])
    }
}

struct SplashView: View {
    @Environment(\.palette) private var pal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grow = false
    @State private var showText = false

    var body: some View {
        ZStack {
            RadialGradient(colors: [pal.roseSoft, pal.bg], center: UnitPoint(x: 0.5, y: 0.42), startRadius: 10, endRadius: 420)
                .ignoresSafeArea()
            VStack(spacing: 8) {
                FlowerIcon(kind: .bloom)
                    .frame(width: 150, height: 180)
                    .scaleEffect(grow ? 1 : 0.2, anchor: .bottom)
                    .opacity(grow ? 1 : 0)
                Text("Hifz vrt")
                    .font(.serif(44))
                    .foregroundStyle(pal.ink)
                    .opacity(showText ? 1 : 0)
                    .offset(y: showText ? 0 : 14)
                Text("Svaki dan, malo po malo")
                    .font(.subheadline)
                    .tracking(1.2)
                    .foregroundStyle(pal.muted)
                    .opacity(showText ? 1 : 0)
            }
            .padding(.bottom, 40)
        }
        .onAppear {
            if reduceMotion {
                grow = true
                showText = true
                return
            }
            withAnimation(.spring(response: 0.9, dampingFraction: 0.6).delay(0.2)) { grow = true }
            withAnimation(.easeOut(duration: 0.7).delay(0.9)) { showText = true }
        }
        .accessibilityHidden(true)
    }
}

/// Petals raining down when the day's revision is complete.
struct PetalRain: View {
    let trigger: Int
    @Environment(\.palette) private var pal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date?

    var body: some View {
        ZStack {
            if let s = start {
                let a = pal.flower.info.a, b = pal.flower.info.b
                TimelineView(.animation) { tl in
                    Canvas { ctx, size in
                        let el = tl.date.timeIntervalSince(s)
                        var R = LCG(seed: 31)
                        for i in 0..<36 {
                            let x = R.next() * size.width
                            let dx = (R.next() - 0.5) * 120
                            let dur = 2.6 + Double(R.next()) * 2
                            let del = Double(R.next()) * 1.2
                            let p = (el - del) / dur
                            guard p > 0 && p < 1 else { continue }
                            let pc = CGFloat(p)
                            var g = ctx
                            g.translateBy(x: x + dx * pc, y: -30 + (size.height + 60) * pc)
                            g.rotate(by: .degrees(540 * p))
                            g.opacity = p < 0.1 ? p * 9 : 1 - p
                            g.fill(Art.ellipse(0, 0, 6, 4), with: .color(i % 3 == 0 ? b : a))
                        }
                    }
                }
            }
        }
        .onChange(of: trigger) { _, _ in
            guard !reduceMotion else { return }
            start = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.2) { start = nil }
        }
    }
}
