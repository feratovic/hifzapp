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
                budgetSection
                notificationSection
                Section {
                    FlowerPicker(selection: Binding(get: { store.profile.flower }, set: { store.profile.flower = $0 }))
                        .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
                } header: {
                    Text("Tvoj cvijet")
                } footer: {
                    Text("Cvijet u vrtu i boje aplikacije.")
                }
                .listRowBackground(pal.card)
                aboutSection
                appearanceSection
                backupSection
                Section {
                    Button(role: .destructive) { confirmReset = true } label: {
                        Text("Obriši sve i počni ispočetka")
                    }
                } footer: {
                    Text("Napredak se čuva samo na ovom telefonu.")
                }
                .listRowBackground(pal.card)
            }
            .scrollContentBackground(.hidden)
            .background(pal.bg.ignoresSafeArea())
            .navigationTitle("Podešavanja")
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
        .alert("Vratiti napredak iz ove kopije?", isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } })) {
            Button("Vrati", role: .destructive) {
                if let s = pendingImport { store.restore(s) }
                pendingImport = nil
                alertText = "Napredak je vraćen 🌸"
            }
            Button("Odustani", role: .cancel) { pendingImport = nil }
        } message: {
            Text("Trenutno stanje na telefonu će biti zamijenjeno.")
        }
        .alert(alertText ?? "", isPresented: Binding(get: { alertText != nil }, set: { if !$0 { alertText = nil } })) {
            Button("U redu", role: .cancel) { alertText = nil }
        }
        .confirmationDialog("Obrisati sve (napredak, ime, cvijet, postavke) i početi ispočetka? Ovo se ne može vratiti.",
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Obriši sve", role: .destructive) { store.resetAll() }
            Button("Odustani", role: .cancel) {}
        }
        .task { await checkNotifications() }
    }

    // MARK: sections

    private var budgetSection: some View {
        let u = store.state.unit
        let bv = store.budgetValue
        return Section {
            Picker("Mjera obnove", selection: Binding(get: { store.state.unit }, set: { store.setUnit($0) })) {
                ForEach(BudgetUnit.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            HStack {
                stepButton("−", label: "Manje") { store.setBudget(bv - u.step) }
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
                stepButton("+", label: "Više") { store.setBudget(bv + u.step) }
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
            Text("Dnevna obnova")
        } footer: {
            Text(store.autoInfo.isEmpty
                 ? "Koliko dnevno obnavljaš. Izaberi da li mjeriš po stranicama, surama ili ajetima, a raspored se odmah sam prilagodi."
                 : store.autoInfo)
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
                    Label("Obavještenja su isključena u postavkama telefona. Dodirni da ih uključiš.", systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                }
            }
            Toggle(isOn: notifBinding(\.daily)) {
                rowLabel("Jutarnji podsjetnik", "Šta te danas čeka")
            }
            if store.state.notif.daily {
                DatePicker("Vrijeme", selection: timeBinding(\.time), displayedComponents: .hourAndMinute)
            }
            Toggle(isOn: notifBinding(\.late)) {
                rowLabel("Kad nešto kasni", "Ako neka sura dugo čeka obnovu (u 13:00)")
            }
            Toggle(isOn: notifBinding(\.evening)) {
                rowLabel("Večernji podsjetnik", "Samo ako nisi završila današnju obnovu")
            }
            if store.state.notif.evening {
                DatePicker("Vrijeme", selection: timeBinding(\.eveTime), displayedComponents: .hourAndMinute)
            }
            HStack(spacing: 6) {
                previewButton("☀️ Jutarnji", .daily)
                previewButton("🔔 Kasni", .late)
                previewButton("🌙 Večernji", .evening)
            }
        } header: {
            Text("Obavještenja")
        } footer: {
            Text("Dugmad iznad šalju primjer obavještenja za dvije sekunde.")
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
            TextField("Ime (npr. Merjem)", text: Binding(get: { store.profile.name }, set: { store.profile.name = String($0.prefix(30)) }))
                .textContentType(.givenName)
            Picker("Vremenska zona", selection: Binding(get: { store.profile.tz }, set: { store.setTimeZone($0) })) {
                Text("Automatski, kao telefon (\(deviceCity))")
                    .tag("")
                ForEach(placeOptions, id: \.0) { item in
                    Text(item.1).tag(item.0)
                }
            }
            .pickerStyle(.navigationLink)
        } header: {
            Text("O tebi")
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
            list.insert((device, deviceCity + " (telefon)"), at: 0)
        }
        return list
    }

    private var appearanceSection: some View {
        Section {
            Picker("Izgled", selection: $store.theme) {
                ForEach(AppTheme.allCases) { Text($0.label).tag($0) }
            }
            Button {
                store.showIntro = true
            } label: {
                Label("Pokaži uvod ponovo", systemImage: "safari")
            }
        } header: {
            Text("Izgled")
        }
        .listRowBackground(pal.card)
    }

    private var backupSection: some View {
        Section {
            Button {
                do { share = ShareItem(url: try store.exportFile()) } catch { alertText = "Kopija nije sačuvana." }
            } label: {
                Label("Sačuvaj kopiju", systemImage: "square.and.arrow.up")
            }
            Button {
                importing = true
            } label: {
                Label("Vrati iz kopije", systemImage: "square.and.arrow.down")
            }
        } header: {
            Text("Rezervna kopija")
        } footer: {
            Text("Napredak se čuva samo na ovom telefonu. Jednom sedmično sačuvaj kopiju u Files ili je pošalji sebi. Radi i sa kopijama iz web verzije.\n" + store.backupInfo)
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
            alertText = "Ovaj fajl nije ispravna kopija Hifz vrta."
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
