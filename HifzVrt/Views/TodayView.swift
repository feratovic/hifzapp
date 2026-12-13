import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal
    @State private var haptic = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SceneHeader()
                VStack(alignment: .leading, spacing: 12) {
                    titleBar
                    ReminderCard()
                    stats
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("Danas ponavljaš").font(.serif(22))
                        Text(todayMeta).font(.caption.weight(.semibold)).foregroundStyle(pal.muted)
                    }
                    .padding(.top, 6)
                    todayList
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .background(pal.bg.ignoresSafeArea())
        .foregroundStyle(pal.ink)
        .sensoryFeedback(.success, trigger: haptic)
    }

    private var todayMeta: String {
        guard !store.memorized.isEmpty else { return "" }
        return store.state.unit.amount(store.planItems.reduce(0.0) { $0 + store.itemCost($1) })
    }

    private var titleBar: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.gardenTitle).font(.serif(28))
                Text(store.dateLine).font(.footnote).foregroundStyle(pal.muted)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 5) {
                Text(store.healthText)
                    .font(.caption.weight(.bold))
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(pal.line)
                        Capsule()
                            .fill(LinearGradient(colors: [pal.rose, pal.sage], startPoint: .leading, endPoint: .trailing))
                            .frame(width: geo.size.width * CGFloat(store.memorized.isEmpty ? 0 : store.health))
                    }
                }
                .frame(width: 130, height: 7)
                .animation(.easeOut(duration: 1), value: store.health)
            }
            .frame(maxWidth: 190, alignment: .trailing)
        }
        .padding(.top, 4)
    }

    private var stats: some View {
        HStack(spacing: 8) {
            StatTile(value: "\(store.memorized.count)", label: "sura procvjetalo")
            StatTile(value: "\(store.streak)", label: "dana zaredom")
            StatTile(value: store.memorized.isEmpty ? "–" : "\(store.cycleDays)", label: "dana za puni krug")
        }
    }

    @ViewBuilder
    private var todayList: some View {
        let items = store.planItems
        if store.memorized.isEmpty {
            EmptyCard(text: "Vrt još čeka prve cvjetove. Otvori „Vrt“, dodirni džuz i označi sure koje znaš.")
        } else if items.isEmpty {
            EmptyCard(text: "Danas nema ništa na redu. Sve je svježe.")
        } else {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, it in
                    TodayRow(item: it) { r in
                        withAnimation(.spring(response: 0.35)) { store.rate(it, r) }
                        haptic += 1
                    }
                    if idx < items.count - 1 { Rectangle().fill(pal.line).frame(height: 1) }
                }
            }
            .padding(.horizontal, 12)
            .card()

            if items.filter({ $0.done == nil }).count > 1 {
                Button {
                    withAnimation(.spring(response: 0.35)) { store.allGood() }
                    haptic += 1
                } label: {
                    Text("Sve sam ponovila čvrsto 🌸")
                }
                .buttonStyle(FilledButtonStyle())
            }
            if items.allSatisfy({ $0.done != nil }) {
                Text("Mašallah, vrt je danas zaliven. Allah ti ukabulio.")
                    .font(.serif(19).italic())
                    .foregroundStyle(pal.sageDeep)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
        }
    }
}

// MARK: pieces

struct SceneHeader: View {
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let ph = store.phase, td = store.timeOfDay
        ZStack(alignment: .bottom) {
            LandscapeView(phase: ph, tod: td, dark: pal.dark)
            if !reduceMotion { ParticlesView(phase: ph) }
            PlantView(health: store.health, pages: store.memPages, flower: store.profile.flower)
                .frame(width: 260, height: 200)
                .padding(.bottom, 10)
                .accessibilityElement()
                .accessibilityLabel(store.healthText)
            HStack {
                Spacer()
                Text("\(ph.label) · \(td.emoji) \(td.name)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color(hex: "#55394A"))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Color.white.opacity(0.75)))
            }
            .padding(.trailing, 12)
            .padding(.bottom, 10)
        }
        .frame(height: 300)
        .frame(maxWidth: .infinity)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 32, bottomTrailingRadius: 32, style: .continuous))
    }
}

struct StatTile: View {
    let value: String
    let label: String
    @Environment(\.palette) private var pal

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.serif(26))
                .foregroundStyle(pal.roseDeep)
                .contentTransition(.numericText())
            Text(label)
                .font(.caption2)
                .foregroundStyle(pal.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .card(16)
    }
}

struct EmptyCard: View {
    let text: String
    @Environment(\.palette) private var pal

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(pal.muted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(16)
            .card()
    }
}

struct ReminderCard: View {
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal

    var body: some View {
        let c = content
        HStack(alignment: .top, spacing: 12) {
            Text(c.icon).font(.title2)
            VStack(alignment: .leading, spacing: 3) {
                Text(c.title).font(.subheadline.weight(.bold))
                if !c.text.isEmpty {
                    Text(c.text).font(.footnote).foregroundStyle(pal.muted)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .card()
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(c.late ? pal.rose : pal.roseSoft, lineWidth: 1.5))
        .accessibilityElement(children: .combine)
    }

    private var content: (icon: String, title: String, text: String, late: Bool) {
        let late = store.lateList
        let left = store.planItems.filter { $0.done == nil }
        if store.memorized.isEmpty {
            let nm = store.profile.name.trimmingCharacters(in: .whitespaces)
            return ("🌱", "Dobro došla u svoj vrt" + (nm.isEmpty ? "" : ", \(nm)"),
                    "U „Vrtu“ označi sure koje znaš napamet. Raspored obnove će se napraviti sam.", false)
        }
        if !late.isEmpty {
            let title = late.count == 1 ? "\(Quran.name(late[0])) čeka obnovu" : "\(late.count) sura čeka obnovu"
            let list = late.prefix(3).map { n -> String in
                let d = -store.dueIn(n)
                return "\(Quran.name(n)) (\(d) \(BS.dana(d)))"
            }.joined(separator: ", ")
            return ("🔔", title, "Najduže čeka: \(list). Raspored ih je već stavio naprijed.", true)
        }
        if !left.isEmpty {
            return ("🌷", "Danas: " + left.map { store.itemLabel($0) }.joined(separator: ", "), "Sve ostalo je svježe i čeka svoj dan.", false)
        }
        let tomorrow = store.forecast(2).last?.items ?? []
        let text = tomorrow.isEmpty ? "" : "Sutra: " + tomorrow.map { store.itemLabel($0) }.joined(separator: ", ") + "."
        return ("🌸", "Za danas je sve obnovljeno", text, false)
    }
}

struct TodayRow: View {
    let item: PlanItem
    let onRate: (Rating) -> Void

    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal

    var body: some View {
        let note = store.state.su[item.s - 1].note
        HStack(spacing: 10) {
            Text(Quran.arabicNumber(item.s))
                .font(.system(size: 18))
                .foregroundStyle(pal.roseDeep)
                .frame(width: 38, height: 38)
                .background(Circle().fill(pal.roseSoft))
            VStack(alignment: .leading, spacing: 2) {
                Text(store.itemLabel(item))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(item.done != nil ? pal.muted : pal.ink)
                    .lineLimit(1)
                Text(store.itemPages(item) + " · " + (item.done.map { "🌸 " + $0.label } ?? store.dueText(item.s)))
                    .font(.caption)
                    .foregroundStyle(pal.muted)
                if !note.isEmpty {
                    Text("📝 " + note).font(.caption.italic()).foregroundStyle(pal.gold)
                }
            }
            Spacer(minLength: 4)
            if item.done != nil {
                Button {
                    withAnimation { store.undo(item) }
                } label: {
                    Text("Poništi").font(.caption).underline().foregroundStyle(pal.muted)
                }
                .frame(minHeight: 40)
            } else {
                HStack(spacing: 4) {
                    ForEach(Rating.allCases, id: \.self) { r in
                        RateButton(rating: r) { onRate(r) }
                    }
                }
            }
        }
        .padding(.vertical, 9)
    }
}

struct RateButton: View {
    let rating: Rating
    let action: () -> Void
    @Environment(\.palette) private var pal

    private var colors: (bg: Color, fg: Color) {
        switch rating {
        case .cvrsto: return (pal.sageSoft, pal.sageDeep)
        case .greske: return (pal.goldSoft, pal.gold)
        case .slabo: return (pal.roseSoft, pal.roseDeep)
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(rating.emoji).font(.system(size: 16))
                Text(rating.short).font(.system(size: 9, weight: .bold))
            }
            .foregroundStyle(colors.fg)
            .frame(width: 46, height: 46)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(colors.bg))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(rating.label.capitalized)
    }
}
