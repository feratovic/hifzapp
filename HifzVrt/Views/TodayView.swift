import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal
    @State private var haptic = 0
    @State private var adding = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SceneHeader()
                VStack(alignment: .leading, spacing: 12) {
                    titleBar
                    ReminderCard()
                    stats
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(tr("Danas ponavljaš", "Today’s revision")).font(.serif(22))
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
        .sheet(isPresented: $adding) {
            AddRevisionSheet()
                .environmentObject(store)
                .environment(\.palette, pal)
                .presentationDetents([.large])
                .presentationCornerRadius(28)
        }
    }

    private var todayMeta: String {
        guard !store.memorized.isEmpty || !store.customToday.isEmpty else { return "" }
        let total = store.planItems.reduce(0.0) { $0 + store.itemCost($1) } + store.customCost(store.today)
        return store.state.unit.amount(total)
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
            StatTile(value: "\(store.memorized.count)", label: tr("sura procvjetalo", "surahs in bloom"))
            StatTile(value: "\(store.streak)", label: tr("dana zaredom", "days in a row"))
            StatTile(value: store.memorized.isEmpty ? "–" : "\(store.cycleDays)", label: tr("dana za puni krug", "days per full round"))
        }
    }

    @ViewBuilder
    private var todayList: some View {
        let items = store.planItems
        let own = store.customToday
        let undone = items.filter { $0.done == nil }.count + own.filter { $0.done == nil }.count
        if store.memorized.isEmpty && own.isEmpty {
            EmptyCard(text: tr("Vrt još čeka prve cvjetove. Otvori „Vrt“, dodirni džuz i označi sure koje znaš.", "Your garden is waiting for its first flowers. Open “Garden”, tap a juz and mark the surahs you know."))
        } else if items.isEmpty && own.isEmpty {
            EmptyCard(text: tr("Danas nema ništa na redu. Sve je svježe.", "Nothing is due today. Everything is fresh."))
        } else {
            VStack(spacing: 0) {
                ForEach(Array(own.enumerated()), id: \.element.id) { idx, t in
                    CustomRow(task: t) { r in
                        withAnimation(.spring(response: 0.35)) { store.rateCustom(t, r) }
                        haptic += 1
                    }
                    if idx < own.count - 1 || !items.isEmpty { Rectangle().fill(pal.line).frame(height: 1) }
                }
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
        }

        addButton

        if !own.isEmpty && !store.memorized.isEmpty {
            Text(tr("Tvoji taskovi su uračunati u dnevnu mjeru (\(store.state.unit.short(store.budgetValue))), pa je automatski plan za danas kraći.", "Your own tasks count toward your daily amount (\(store.state.unit.short(store.budgetValue))), so today’s automatic plan is shorter."))
                .font(.caption)
                .foregroundStyle(pal.muted)
                .padding(.horizontal, 4)
        }

        if undone > 1 {
            Button {
                withAnimation(.spring(response: 0.35)) { store.allGood() }
                haptic += 1
            } label: {
                Text(tr("Sve sam ponovila čvrsto 🌸", "I revised everything solidly 🌸"))
            }
            .buttonStyle(FilledButtonStyle())
        }
        if store.dayFinished {
            Text(tr("Mašallah, vrt je danas zaliven. Allah ti ukabulio.", "Mashallah, your garden is watered today. May Allah accept it from you."))
                .font(.serif(19).italic())
                .foregroundStyle(pal.sageDeep)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
    }

    private var addButton: some View {
        Button { adding = true } label: {
            Label(tr("Dodaj obnovu", "Add revision"), systemImage: "plus")
                .font(.body.weight(.heavy))
                .foregroundStyle(pal.roseDeep)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(pal.card))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(pal.roseDeep.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
        }
        .buttonStyle(.plain)
        .accessibilityHint(tr("Dodaj suru ili dio sure koji želiš ponoviti", "Add a surah or part of a surah you want to revise"))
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
                Text("\(ph.label) · \(td.emoji) \(td.title)")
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
        let ownLeft = store.customToday.filter { $0.done == nil }
        if store.memorized.isEmpty && ownLeft.isEmpty {
            let nm = store.profile.name.trimmingCharacters(in: .whitespaces)
            return ("🌱", tr("Dobro došla u svoj vrt", "Welcome to your garden") + (nm.isEmpty ? "" : ", \(nm)"),
                    tr("U „Vrtu“ označi sure koje znaš napamet. Raspored obnove će se napraviti sam.", "In “Garden”, mark the surahs you know by heart. Your revision plan will build itself."), false)
        }
        if !late.isEmpty {
            let title = late.count == 1 ? tr("\(Quran.name(late[0])) čeka obnovu", "\(Quran.name(late[0])) is waiting for revision") : tr("\(late.count) sura čeka obnovu", "\(late.count) surahs are waiting for revision")
            let list = late.prefix(3).map { n -> String in
                let d = -store.dueIn(n)
                return "\(Quran.name(n)) (\(d) \(BS.dana(d)))"
            }.joined(separator: ", ")
            return ("🔔", title, tr("Najduže čeka: \(list). Raspored ih je već stavio naprijed.", "Waiting longest: \(list). Your plan has already moved them up."), true)
        }
        if !left.isEmpty || !ownLeft.isEmpty {
            let names = ownLeft.map(\.label) + left.map { store.itemLabel($0) }
            return ("🌷", tr("Danas: ", "Today: ") + names.joined(separator: ", "), tr("Sve ostalo je svježe i čeka svoj dan.", "Everything else is fresh and waiting for its day."), false)
        }
        let tomorrow = store.forecast(2).last?.items ?? []
        let text = tomorrow.isEmpty ? "" : tr("Sutra: ", "Tomorrow: ") + tomorrow.map { store.itemLabel($0) }.joined(separator: ", ") + "."
        return ("🌸", tr("Za danas je sve obnovljeno", "Everything is revised for today"), text, false)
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
                    Text(tr("Poništi", "Undo")).font(.caption).underline().foregroundStyle(pal.muted)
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

// MARK: own tasks

/// Premium "moje" badge marking tasks the user added herself.
struct MojeBadge: View {
    @Environment(\.palette) private var pal

    var body: some View {
        let base = pal.flower.info.light["roseDeep"] ?? "#C96E88"
        HStack(spacing: 4) {
            MiniBlossom().frame(width: 11, height: 11)
            Text(tr("moje", "mine"))
                .font(.system(size: 14, weight: .semibold, design: .serif).italic())
                .foregroundStyle(Color(hex: "#FFF8EC"))
        }
        .padding(.leading, 6)
        .padding(.trailing, 9)
        .padding(.vertical, 2)
        .background(Capsule().fill(mixHex(base, "#2A0F1C", pal.dark ? 0.45 : 0.32)))
        .overlay(Capsule().strokeBorder(Color(hex: "#E7C27A"), lineWidth: 1))
        .shadow(color: Color(hex: "#9E3B57").opacity(0.28), radius: 3, y: 2)
        .fixedSize()
        .accessibilityLabel(tr("moj task", "my task"))
    }
}

/// Small gold five-petal flower used in the badge.
struct MiniBlossom: View {
    var body: some View {
        GeometryReader { g in
            let w = min(g.size.width, g.size.height), r = w * 0.2, c = CGPoint(x: g.size.width / 2, y: g.size.height / 2)
            ZStack {
                ForEach(0..<5, id: \.self) { i in
                    let a = (Double(i) * 72 - 90) * .pi / 180
                    Circle().fill(Color(hex: "#F2C46D"))
                        .frame(width: r * 2, height: r * 2)
                        .position(x: c.x + cos(a) * w * 0.27, y: c.y + sin(a) * w * 0.27)
                }
                Circle().fill(Color(hex: "#FFF3D1")).frame(width: r * 1.3, height: r * 1.3).position(c)
            }
        }
        .accessibilityHidden(true)
    }
}

/// One of today's own tasks, rated like any other surah. Long-press to delete.
struct CustomRow: View {
    let task: CustomTask
    let onRate: (Rating) -> Void

    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal

    var body: some View {
        let note = store.state.su[task.s - 1].note
        let kind = task.coversWholeSurah ? tr("cijela sura", "whole surah") : tr("dio sure", "part of surah")
        HStack(spacing: 10) {
            Text(Quran.arabicNumber(task.s))
                .font(.system(size: 18))
                .foregroundStyle(pal.roseDeep)
                .frame(width: 38, height: 38)
                .background(Circle().fill(pal.roseSoft))
                .overlay(Circle().strokeBorder(Color(hex: "#E7C27A"), lineWidth: 1.5))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(Quran.name(task.s))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(task.done != nil ? pal.muted : pal.ink)
                        .lineLimit(1)
                        .layoutPriority(-1)
                    MojeBadge()
                }
                Text((task.mode == .whole ? "" : task.rangeText + " · ") + task.pageSpan + " · "
                     + (task.done.map { "🌸 " + $0.label } ?? kind))
                    .font(.caption)
                    .foregroundStyle(pal.muted)
                if !note.isEmpty {
                    Text("📝 " + note).font(.caption.italic()).foregroundStyle(pal.gold)
                }
            }
            Spacer(minLength: 4)
            if task.done != nil {
                Button {
                    withAnimation { store.undoCustom(task) }
                } label: {
                    Text(tr("Poništi", "Undo")).font(.caption).underline().foregroundStyle(pal.muted)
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
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive) {
                withAnimation { store.removeCustom(task.id, on: store.today) }
            } label: {
                Label(tr("Obriši task", "Delete task"), systemImage: "trash")
            }
        }
        .accessibilityAction(named: Text(tr("Obriši task", "Delete task"))) { store.removeCustom(task.id, on: store.today) }
    }
}

/// Drawer for adding one or more of your own revision tasks.
struct AddRevisionSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal
    @Environment(\.dismiss) private var dismiss

    /// 0 = today, 1 = tomorrow, 2 = picked date
    @State private var day = 0
    @State private var picked = Date().addingTimeInterval(2 * 86400)
    @State private var showCalendar = false
    @State private var surah = 0
    @State private var search = ""
    @State private var mode: CustomMode = .whole
    @State private var from = 1
    @State private var to = 1
    @State private var added: [String] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    label(tr("Dan", "Day"))
                    dayChips
                    if showCalendar { calendar }
                    label(tr("Sura", "Surah"))
                    surahPicker
                    if surah > 0 {
                        label(tr("Šta ponavljaš", "What you revise"))
                        Picker(tr("Šta ponavljaš", "What you revise"), selection: $mode) {
                            ForEach(CustomMode.allCases) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        if mode != .whole { rangeFields }
                        preview
                    }
                    if !added.isEmpty { addedList }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }
            .safeAreaInset(edge: .bottom) { buttons }
            .background(pal.card.ignoresSafeArea())
            .foregroundStyle(pal.ink)
            .navigationTitle(tr("Dodaj obnovu", "Add revision"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Zatvori", "Close")) { dismiss() }
                }
            }
            .tint(pal.roseDeep)
        }
        .onChange(of: surah) { _, _ in resetRange() }
        .onChange(of: mode) { _, _ in resetRange() }
        .onAppear { if surah == 0 { surah = suggestions.first ?? 0 } }
    }

    // MARK: day

    private var dateKey: String {
        switch day {
        case 0: return store.today
        case 1: return Day.add(store.today, 1)
        default: return Day.key(picked, tz: .current)
        }
    }

    private var dayChips: some View {
        let t = store.today
        let subs = [short(t), short(Day.add(t, 1)), day == 2 ? short(Day.key(picked, tz: .current)) : tr("izaberi", "choose")]
        return HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                let on = i == 2 ? (day == 2 || showCalendar) : (day == i && !showCalendar)
                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        if i == 2 { showCalendar.toggle() } else { day = i; showCalendar = false }
                    }
                } label: {
                    VStack(spacing: 2) {
                        HStack(spacing: 5) {
                            if i == 2 { Image(systemName: "calendar").font(.footnote.weight(.bold)) }
                            Text(i == 0 ? tr("Danas", "Today") : i == 1 ? tr("Sutra", "Tomorrow") : tr("Datum", "Date")).font(.subheadline.weight(.heavy))
                        }
                        Text(subs[i]).font(.caption.weight(.semibold)).opacity(0.85)
                    }
                    .foregroundStyle(on ? pal.onAccent : pal.ink)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(on ? pal.roseDeep : pal.card))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(on ? pal.roseDeep : pal.line, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private var calendar: some View {
        let start = Day.date(store.today)
        return DatePicker(tr("Datum", "Date"), selection: Binding(get: { picked }, set: { d in
            picked = d
            let k = Day.key(d, tz: .current)
            withAnimation(.easeOut(duration: 0.2)) {
                day = k == store.today ? 0 : k == Day.add(store.today, 1) ? 1 : 2
                showCalendar = false
            }
        }), in: start.addingTimeInterval(-43200)...start.addingTimeInterval(120 * 86400), displayedComponents: .date)
            .datePickerStyle(.graphical)
            .environment(\.locale, Lang.locale)
            .environment(\.calendar, { var c = Calendar(identifier: .gregorian); c.firstWeekday = 2; return c }())
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(pal.line, lineWidth: 1.5))
    }

    private func label(_ s: String) -> some View {
        Text(s).font(.footnote.weight(.bold)).foregroundStyle(pal.muted).padding(.top, 6)
    }

    private func short(_ key: String) -> String {
        BS.shortDate(key)
    }

    // MARK: surah

    /// Surahs you know or are learning first, then the rest; filtered by the search text.
    private var suggestions: [Int] {
        let q = search.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .replacingOccurrences(of: "-", with: "").replacingOccurrences(of: "’", with: "")
        let all = Array(1...114)
        let matches = all.filter { n in
            guard !q.isEmpty else { return true }
            let name = Quran.name(n).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                .replacingOccurrences(of: "-", with: "").replacingOccurrences(of: "’", with: "")
            return name.contains(q) || String(n) == q
        }
        let known = matches.filter { store.state.su[$0 - 1].status != .ne }
        let rest = matches.filter { store.state.su[$0 - 1].status == .ne }
        return Array((known + rest).prefix(q.isEmpty ? 12 : 30))
    }

    private var surahPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(pal.muted)
                TextField(tr("Traži suru po imenu ili broju", "Search a surah by name or number"), text: $search)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(pal.line, lineWidth: 1.5))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(suggestions, id: \.self) { n in
                        let on = n == surah
                        Button { surah = n } label: {
                            Text(Quran.name(n))
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(on ? pal.onAccent : pal.ink)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 36)
                                .background(Capsule().fill(on ? pal.roseDeep : pal.roseSoft))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            if suggestions.isEmpty {
                Text(tr("Nema sure s tim imenom.", "No surah with that name.")).font(.caption).foregroundStyle(pal.muted)
            }
        }
    }

    // MARK: range

    private var bounds: ClosedRange<Int> {
        guard surah > 0 else { return 1...1 }
        if mode == .page {
            let first = Int(floor(Quran.pos[surah - 1])), last = max(first, Int(ceil(Quran.pos[surah])) - 1)
            return first...last
        }
        return 1...Quran.ayahs[surah - 1]
    }

    private func resetRange() {
        let b = bounds
        from = b.lowerBound
        to = mode == .ayah ? min(b.upperBound, b.lowerBound + 9) : b.upperBound
    }

    private var rangeFields: some View {
        // Ranges are clamped so they stay valid for the frame before resetRange() runs.
        let lo = bounds.lowerBound, hi = bounds.upperBound
        let f = min(max(from, lo), hi), t = min(max(to, f), hi)
        return HStack(spacing: 8) {
            rangeBox(mode == .ayah ? tr("od ajeta", "from ayah") : tr("od str.", "from p."), value: $from, range: lo...t)
            rangeBox(mode == .ayah ? tr("do ajeta", "to ayah") : tr("do str.", "to p."), value: $to, range: f...hi)
        }
    }

    private func rangeBox(_ title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack(spacing: 4) {
            stepBtn("minus") { value.wrappedValue = max(range.lowerBound, value.wrappedValue - 1) }
            VStack(spacing: 0) {
                Text(title.uppercased()).font(.system(size: 10, weight: .heavy)).foregroundStyle(pal.muted)
                TextField("", value: Binding(get: { value.wrappedValue }, set: { value.wrappedValue = min(range.upperBound, max(range.lowerBound, $0)) }),
                          format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .font(.title3.weight(.heavy))
            }
            stepBtn("plus") { value.wrappedValue = min(range.upperBound, value.wrappedValue + 1) }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(pal.line, lineWidth: 1.5))
    }

    private func stepBtn(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(pal.roseDeep)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(pal.roseSoft))
        }
        .buttonStyle(.plain)
    }

    // MARK: preview & add

    private var draft: CustomTask? {
        guard surah > 0 else { return nil }
        return CustomTask(s: surah, mode: mode, from: min(from, to), to: max(from, to))
    }

    private var preview: some View {
        Group {
            if let d = draft {
                (Text(d.label).bold() + Text(" · " + d.pageSpan + " · " + store.state.unit.amount(d.cost(store.state.unit)).replacingOccurrences(of: BudgetUnit.about, with: "≈ ")))
                    .font(.footnote)
                    .foregroundStyle(pal.ink)
                    .padding(.top, 2)
            }
        }
    }

    private var addedList: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(added, id: \.self) { t in
                Label(t, systemImage: "checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(pal.sageDeep)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(pal.sageSoft))
            }
        }
        .padding(.top, 4)
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button { addCurrent() } label: {
                Text(tr("Dodaj još", "Add another"))
                    .font(.body.weight(.bold))
                    .foregroundStyle(pal.roseDeep)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(pal.roseDeep, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
            .disabled(draft == nil)
            Button {
                if added.isEmpty { addCurrent() }
                dismiss()
            } label: {
                Text(added.isEmpty ? tr("Dodaj", "Add") : tr("Gotovo", "Done"))
            }
            .buttonStyle(FilledButtonStyle())
            .disabled(draft == nil && added.isEmpty)
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(pal.card)
    }

    private func addCurrent() {
        guard let d = draft else { return }
        store.addCustom([d], on: dateKey)
        let when = day == 0 ? tr("danas", "today") : day == 1 ? tr("sutra", "tomorrow") : short(dateKey)
        withAnimation { added.append("\(d.label) · \(when)") }
    }
}
