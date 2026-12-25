import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal

    @State private var share: ShareItem?
    @State private var importing = false
    @State private var pendingImport: AppState?
    @State private var alertText: String?
    @State private var confirmReset = false
    @State private var notifDenied = false

    var body: some View {
        NavigationStack {
            Form {
                languageSection
                budgetSection
                orderSection
                notificationSection
                Section {
                    FlowerPicker(selection: Binding(get: { store.profile.flower }, set: { store.profile.flower = $0 }))
                        .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
                } header: {
                    Text(tr("Tvoj cvijet", "Your flower"))
                } footer: {
                    Text(tr("Cvijet u vrtu i boje aplikacije.", "The flower in your garden and the app’s colors."))
                }
                .listRowBackground(pal.card)
                aboutSection
                appearanceSection
                backupSection
                Section {
                    Button(role: .destructive) { confirmReset = true } label: {
                        Text(tr("Obriši sve i počni ispočetka", "Delete everything and start over"))
                    }
                } footer: {
                    Text(tr("Napredak se čuva samo na ovom telefonu.", "Your progress is stored only on this phone."))
                }
                .listRowBackground(pal.card)
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle(tr("Podešavanja", "Settings"))
            .tint(pal.roseDeep)
        }
        .sheet(item: $share) { item in
            ActivityView(url: item.url) { ok in
                if ok { store.markBackup() }
            }
            .presentationDetents([.medium, .large])
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            handleImport(result)
        }
        .alert(tr("Vratiti napredak iz ove kopije?", "Restore progress from this backup?"), isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } })) {
            Button(tr("Vrati", "Restore"), role: .destructive) {
                if let s = pendingImport { store.restore(s) }
                pendingImport = nil
                alertText = tr("Napredak je vraćen 🌸", "Progress restored 🌸")
            }
            Button(tr("Odustani", "Cancel"), role: .cancel) { pendingImport = nil }
        } message: {
            Text(tr("Trenutno stanje na telefonu će biti zamijenjeno.", "What’s on the phone now will be replaced."))
        }
        .alert(alertText ?? "", isPresented: Binding(get: { alertText != nil }, set: { if !$0 { alertText = nil } })) {
            Button(tr("U redu", "OK"), role: .cancel) { alertText = nil }
        }
        .confirmationDialog(tr("Obrisati sve (napredak, ime, cvijet, postavke) i početi ispočetka? Ovo se ne može vratiti.", "Delete everything (progress, name, flower, settings) and start over? This can’t be undone."),
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button(tr("Obriši sve", "Delete everything"), role: .destructive) { store.resetAll() }
            Button(tr("Odustani", "Cancel"), role: .cancel) {}
        }
        .task { await checkNotifications() }
    }

    // MARK: sections

    private var budgetSection: some View {
        let u = store.state.unit
        let bv = store.budgetValue
        return Section {
            Picker(tr("Mjera obnove", "Revision unit"), selection: Binding(get: { store.state.unit }, set: { store.setUnit($0) })) {
                ForEach(BudgetUnit.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            HStack {
                stepButton("−", label: tr("Manje", "Less")) { store.setBudget(bv - u.step) }
                Spacer()
                VStack(spacing: 2) {
                    Text("\(bv)")
                        .font(.serif(40))
                        .foregroundStyle(pal.roseDeep)
                        .contentTransition(.numericText())
                    Text(u.perDay(bv)).font(.footnote.weight(.bold))
                    Text(store.budgetEquivalent).font(.caption).foregroundStyle(pal.muted)
                }
                Spacer()
                stepButton("+", label: tr("Više", "More")) { store.setBudget(bv + u.step) }
            }

            HStack(spacing: 6) {
                ForEach(u.quick, id: \.self) { v in
                    let on = v == bv
                    Button { withAnimation { store.setBudget(v) } } label: {
                        Text(u.quickLabel(v))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(on ? Color.white : pal.muted)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 12).fill(on ? pal.rose : pal.bg2))
                    }
                    .buttonStyle(.borderless)
                }
            }
        } header: {
            Text(tr("Dnevna obnova", "Daily revision"))
        } footer: {
            Text(store.autoInfo.isEmpty
                 ? tr("Koliko dnevno obnavljaš. Izaberi da li mjeriš po stranicama, surama ili ajetima, a raspored se odmah sam prilagodi.",
                      "How much you revise each day. Measure it in pages, surahs or ayahs, and the plan adjusts right away.")
                 : store.autoInfo)
        }
        .listRowBackground(pal.card)
    }

    private var languageSection: some View {
        Section {
            Picker(tr("Jezik", "Language"), selection: $store.language) {
                ForEach(AppLanguage.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text(tr("Jezik", "Language"))
        } footer: {
            Text(tr("Cijela aplikacija i obavještenja se prikazuju na izabranom jeziku.", "The whole app and its notifications use the chosen language."))
        }
        .listRowBackground(pal.card)
    }

    private var orderSection: some View {
        Section {
            ForEach(RevisionOrder.allCases) { o in
                let on = store.state.order == o
                Button {
                    withAnimation(.spring(response: 0.35)) { store.setOrder(o) }
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().strokeBorder(on ? pal.roseDeep : pal.line, lineWidth: 2).frame(width: 22, height: 22)
                            if on { Circle().fill(pal.roseDeep).frame(width: 10, height: 10) }
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(o.title).font(.subheadline.weight(.bold)).foregroundStyle(pal.ink)
                            Text(o.detail).font(.caption).foregroundStyle(pal.muted)
                        }
                        Spacer(minLength: 6)
                        OrderGlyph(mixed: o == .mixed)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            if !store.memorized.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("Ovako izgleda tvoj plan", "This is how your plan looks")).font(.serif(17))
                    ForEach(Array(store.forecast(3).enumerated()), id: \.element.id) { i, f in
                        HStack(alignment: .top, spacing: 8) {
                            Text(i == 0 ? tr("Danas", "Today") : i == 1 ? tr("Sutra", "Tomorrow") : BS.weekdays[Day.weekday(f.date)])
                                .font(.caption.weight(.bold))
                                .frame(width: 70, alignment: .leading)
                                .padding(.top, 5)
                            JuzChips(surahs: (i == 0 ? store.planItems : f.items).map(\.s))
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text(tr("Redoslijed obnove", "Revision order"))
        } footer: {
            Text(tr("Sure koje kasne i slabe sure uvijek idu prve, bez obzira na redoslijed. Dnevna mjera ostaje ista.", "Overdue and weak surahs always come first, whatever the order. Your daily amount stays the same."))
        }
        .listRowBackground(pal.card)
    }

    private func stepButton(_ s: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: { withAnimation { action() } }) {
            Text(s)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(pal.roseDeep)
                .frame(width: 56, height: 56)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(pal.roseSoft))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }

    private var notificationSection: some View {
        Section {
            if notifDenied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                } label: {
                    Label(tr("Obavještenja su isključena u postavkama telefona. Dodirni da ih uključiš.", "Notifications are turned off in the phone’s settings. Tap to turn them on."), systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                }
            }
            Toggle(isOn: notifBinding(\.daily)) {
                rowLabel(tr("Jutarnji podsjetnik", "Morning reminder"), tr("Šta te danas čeka", "What’s waiting for you today"))
            }
            if store.state.notif.daily {
                DatePicker(tr("Vrijeme", "Time"), selection: timeBinding(\.time), displayedComponents: .hourAndMinute)
            }
            Toggle(isOn: notifBinding(\.late)) {
                rowLabel(tr("Kad nešto kasni", "When something is overdue"), tr("Ako neka sura dugo čeka obnovu (u 13:00)", "If a surah has waited too long for revision (at 13:00)"))
            }
            Toggle(isOn: notifBinding(\.evening)) {
                rowLabel(tr("Večernji podsjetnik", "Evening reminder"), tr("Samo ako nisi završila današnju obnovu", "Only if today’s revision isn’t finished"))
            }
            if store.state.notif.evening {
                DatePicker(tr("Vrijeme", "Time"), selection: timeBinding(\.eveTime), displayedComponents: .hourAndMinute)
            }
            HStack(spacing: 6) {
                previewButton(tr("☀️ Jutarnji", "☀️ Morning"), .daily)
                previewButton(tr("🔔 Kasni", "🔔 Overdue"), .late)
                previewButton(tr("🌙 Večernji", "🌙 Evening"), .evening)
            }
        } header: {
            Text(tr("Obavještenja", "Notifications"))
        } footer: {
            Text(tr("Dugmad iznad šalju primjer obavještenja za dvije sekunde.", "The buttons above send a sample notification in two seconds."))
        }
        .listRowBackground(pal.card)
    }

    private func rowLabel(_ title: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.subheadline.weight(.bold))
            Text(sub).font(.caption).foregroundStyle(pal.muted)
        }
    }

    private func previewButton(_ title: String, _ kind: NoteKind) -> some View {
        Button {
            let m = store.sample(kind)
            NotificationService.shared.sendPreview(title: m.0, body: m.1)
        } label: {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(pal.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 14).stroke(pal.line))
        }
        .buttonStyle(.borderless)
    }

    private var aboutSection: some View {
        Section {
            TextField(tr("Ime (npr. Merjem)", "Name (e.g. Maryam)"), text: Binding(get: { store.profile.name }, set: { store.profile.name = String($0.prefix(30)) }))
                .textContentType(.givenName)
            Picker(tr("Vremenska zona", "Time zone"), selection: Binding(get: { store.profile.tz }, set: { store.setTimeZone($0) })) {
                Text(tr("Automatski, kao telefon", "Automatic, like the phone") + " (\(deviceCity))")
                    .tag("")
                ForEach(placeOptions, id: \.0) { item in
                    Text(item.1).tag(item.0)
                }
            }
            .pickerStyle(.navigationLink)
        } header: {
            Text(tr("O tebi", "About you"))
        } footer: {
            Text(store.tzInfo)
        }
        .listRowBackground(pal.card)
    }

    private var deviceCity: String {
        let id = TimeZone.current.identifier
        let last = id.split(separator: "/").last.map(String.init) ?? id
        return last.replacingOccurrences(of: "_", with: " ")
    }

    private var placeOptions: [(String, String)] {
        var list = Season.places
        let device = TimeZone.current.identifier
        if !list.contains(where: { $0.0 == device }) {
            list.insert((device, deviceCity + tr(" (telefon)", " (phone)")), at: 0)
        }
        return list
    }

    private var appearanceSection: some View {
        Section {
            Picker(tr("Izgled", "Appearance"), selection: $store.theme) {
                ForEach(AppTheme.allCases) { Text($0.label).tag($0) }
            }
            Button {
                store.showIntro = true
            } label: {
                Label(tr("Pokaži uvod ponovo", "Show the intro again"), systemImage: "safari")
            }
        } header: {
            Text(tr("Izgled", "Appearance"))
        }
        .listRowBackground(pal.card)
    }

    private var backupSection: some View {
        Section {
            Button {
                do { share = ShareItem(url: try store.exportFile()) } catch { alertText = tr("Kopija nije sačuvana.", "The backup wasn’t saved.") }
            } label: {
                Label(tr("Sačuvaj kopiju", "Save a backup"), systemImage: "square.and.arrow.up")
            }
            Button {
                importing = true
            } label: {
                Label(tr("Vrati iz kopije", "Restore from a backup"), systemImage: "square.and.arrow.down")
            }
        } header: {
            Text(tr("Rezervna kopija", "Backup"))
        } footer: {
            Text(tr("Napredak se čuva samo na ovom telefonu. Jednom sedmično sačuvaj kopiju u Files ili je pošalji sebi. Radi i sa kopijama iz web verzije.", "Your progress is stored only on this phone. Once a week, save a backup to Files or send it to yourself. Backups from the web version work too.") + "\n" + store.backupInfo)
        }
        .listRowBackground(pal.card)
    }

    // MARK: helpers

    private func notifBinding(_ kp: WritableKeyPath<NotifSettings, Bool>) -> Binding<Bool> {
        Binding(
            get: { store.state.notif[keyPath: kp] },
            set: { v in
                store.updateNotif { $0[keyPath: kp] = v }
                if v {
                    Task { @MainActor in
                        _ = await NotificationService.shared.requestAuthorization()
                        await checkNotifications()
                    }
                }
            }
        )
    }

    private func timeBinding(_ kp: WritableKeyPath<NotifSettings, String>) -> Binding<Date> {
        Binding(
            get: {
                let p = store.state.notif[keyPath: kp].split(separator: ":").compactMap { Int($0) }
                return Calendar.current.date(bySettingHour: p.first ?? 6, minute: p.count > 1 ? p[1] : 30, second: 0, of: Date()) ?? Date()
            },
            set: { d in
                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                store.updateNotif { $0[keyPath: kp] = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0) }
            }
        )
    }

    @MainActor
    private func checkNotifications() async {
        let status = await NotificationService.shared.authorizationStatus()
        notifDenied = status == .denied
    }

    private func handleImport(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            pendingImport = try Store.decodeBackup(data)
        } catch {
            alertText = tr("Ovaj fajl nije ispravna kopija Hifz vrta.", "This file isn’t a valid Hifz Garden backup.")
        }
    }
}

struct FlowerPicker: View {
    @Binding var selection: FlowerType
    @Environment(\.palette) private var pal

    var body: some View {
        HStack(spacing: 6) {
            ForEach(FlowerType.allCases) { t in
                let on = selection == t
                let F = t.info
                Button {
                    withAnimation(.spring(response: 0.35)) { selection = t }
                } label: {
                    VStack(spacing: 4) {
                        FlowerIcon(kind: .bloom, type: t).frame(width: 42, height: 50)
                        Text(F.name)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(pal.ink)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                        HStack(spacing: 3) {
                            ForEach([F.A, F.B, F.light["roseSoft"] ?? F.B], id: \.self) { hex in
                                Circle().fill(Color(hex: hex)).frame(width: 9, height: 9)
                                    .overlay(Circle().stroke(Color.black.opacity(0.06)))
                            }
                        }
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 2)
                    .frame(maxWidth: .infinity, minHeight: 104)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(on ? pal.roseSoft : pal.card))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(on ? pal.rose : pal.line, lineWidth: 1.5))
                    .offset(y: on ? -2 : 0)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(F.name)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// 3×3 squares showing one juz after another, or juz taking turns.
struct OrderGlyph: View {
    let mixed: Bool
    private let colors = [Color(hex: "#8A72C4"), Color(hex: "#6A9A64"), Color(hex: "#D7728D")]

    var body: some View {
        let cells: [Int] = mixed ? [0, 1, 2, 0, 1, 2, 0, 1, 2] : [0, 0, 0, 0, 0, 0, 1, 1, 1]
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(10), spacing: 3), count: 3), spacing: 3) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, c in
                RoundedRectangle(cornerRadius: 3).fill(colors[c]).frame(width: 10, height: 10)
            }
        }
        .frame(width: 36)
        .accessibilityHidden(true)
    }
}

/// Surah names as chips, tinted by the juz they start in.
struct JuzChips: View {
    let surahs: [Int]
    @Environment(\.palette) private var pal
    private static let tints: [(String, String)] = [("#EDE6FA", "#5E4A96"), ("#E5F0E1", "#3F6B3D"), ("#FDE6EB", "#A8445F"), ("#FBF0DA", "#7A5612"), ("#E3EEF7", "#35597A")]

    var body: some View {
        if surahs.isEmpty {
            Text(tr("slobodan dan", "free day")).font(.caption.italic()).foregroundStyle(pal.muted).padding(.top, 5)
        } else {
            FlowRow(spacing: 5) {
                ForEach(surahs, id: \.self) { n in
                    let j = Engine.juzOf[n - 1]
                    let t = JuzChips.tints[j % JuzChips.tints.count]
                    Text(Quran.name(n) + " · " + (Lang.isEN ? "J\(j)" : "\(j)."))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(hex: t.1))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color(hex: t.0)))
                }
            }
        }
    }
}

/// Minimal wrapping row layout.
struct FlowRow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > maxW { y += rowH + spacing; x = 0; rowH = 0 }
            x += s.width + spacing
            rowH = max(rowH, s.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { y += rowH + spacing; x = bounds.minX; rowH = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
    }
}
