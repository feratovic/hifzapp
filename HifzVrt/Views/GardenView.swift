import SwiftUI

struct JuzRef: Identifiable {
    let id: Int
}

struct GardenView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal
    @State private var openJuz: JuzRef?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 6)
    private var legend: [(FlowerKind, String)] { [
        (.seed, tr("Sjeme", "Seed")), (.bud, tr("Pupoljak: učim", "Bud: learning")), (.bloom, tr("Cvijet: svjež", "Flower: fresh")),
        (.fade, tr("Blijedi: za obnovu", "Fading: needs revision")), (.wilt, tr("Klonuo: slaba sura", "Wilted: weak surah"))
    ] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("Tvojih 30 džuzova", "Your 30 juz")).font(.serif(30))
                Text(tr("Svaki džuz je cvijet. Dodirni ga i označi koje sure iz njega znaš.", "Each juz is a flower. Tap it and mark which of its surahs you know."))
                    .font(.subheadline)
                    .foregroundStyle(pal.muted)
                    .padding(.bottom, 6)

                VStack(spacing: 4) {
                    LazyVGrid(columns: columns, spacing: 2) {
                        ForEach(1...30, id: \.self) { j in
                            JuzCell(j: j) { openJuz = JuzRef(id: j) }
                        }
                    }
                    Capsule()
                        .fill(LinearGradient(colors: [.clear, pal.sageSoft, .clear], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 5)
                        .padding(.horizontal, 6)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(LinearGradient(colors: [pal.card, pal.bg2], startPoint: .top, endPoint: .bottom))
                        .shadow(color: pal.roseDeep.opacity(pal.dark ? 0 : 0.1), radius: 12, y: 6)
                )

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), alignment: .leading)], spacing: 6) {
                    ForEach(legend, id: \.1) { item in
                        HStack(spacing: 4) {
                            FlowerIcon(kind: item.0).frame(width: 18, height: 21)
                            Text(item.1).font(.caption).foregroundStyle(pal.muted)
                        }
                    }
                }
                .padding(.top, 8)
            }
            .padding(16)
        }
        .background(pal.bg.ignoresSafeArea())
        .foregroundStyle(pal.ink)
        .sheet(item: $openJuz) { ref in
            JuzSheet(j: ref.id)
                .environmentObject(store)
                .environment(\.palette, pal)
        }
    }
}

struct JuzCell: View {
    let j: Int
    let action: () -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal

    var body: some View {
        let kind = store.juzKind(j)
        let cap = store.juzCaption(j)
        Button(action: action) {
            VStack(spacing: 1) {
                FlowerIcon(kind: kind, sway: kind == .bloom || kind == .bud)
                    .frame(width: 38, height: 43)
                Text("\(j)").font(.system(size: 12, weight: .bold)).foregroundStyle(pal.ink)
                Text(cap.text.isEmpty ? " " : cap.text)
                    .font(.system(size: 9, weight: cap.late ? .bold : .regular))
                    .foregroundStyle(cap.late ? pal.roseDeep : pal.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 74)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(BS.juz(j) + (cap.text.isEmpty ? "" : ", \(cap.text)"))
    }
}

// MARK: juz sheet with its surahs

struct JuzSheet: View {
    let j: Int
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Int?
    @State private var burst = 0

    var body: some View {
        let ss = Quran.juzSurahs[j - 1]
        let allKnown = ss.allSatisfy { store.state.su[$0 - 1].status == .naucen }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 12) {
                        FlowerIcon(kind: store.juzKind(j)).frame(width: 54, height: 60)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(BS.juz(j)).font(.serif(28))
                            Text("\(BS.pg) \(Quran.juzPage[j - 1])–\(Quran.juzPage[j] - 1) · \(ss.count) " + BS.sura(Double(ss.count)))
                                .font(.subheadline).foregroundStyle(pal.muted)
                        }
                    }
                    .padding(.bottom, 10)

                    ForEach(ss, id: \.self) { n in
                        SurahBlock(n: n, j: j, focus: $focus, onKnown: { burst += 1 })
                        Rectangle().fill(pal.line).frame(height: 1)
                    }

                    Button {
                        if store.toggleJuz(j) { burst += 1 }
                    } label: {
                        Text(allKnown ? tr("Poništi cijeli džuz", "Clear the whole juz") : tr("Znam cijeli džuz", "I know the whole juz"))
                            .font(.body.weight(.bold))
                            .foregroundStyle(pal.roseDeep)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(pal.rose, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 14)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(pal.card.ignoresSafeArea())
            .foregroundStyle(pal.ink)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Zatvori", "Close")) { dismiss() }.tint(pal.roseDeep)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(tr("Gotovo", "Done")) { focus = nil }.tint(pal.roseDeep)
                }
            }
            .toolbarBackground(pal.card, for: .navigationBar)
        }
        .sensoryFeedback(.success, trigger: burst)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

struct SurahBlock: View {
    let n: Int
    let j: Int
    var focus: FocusState<Int?>.Binding
    let onKnown: () -> Void

    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal
    @State private var noteOpen = false
    @State private var noteText = ""
    @State private var uptoText = ""

    private var uptoFocusID: Int { n }
    private var noteFocusID: Int { 1000 + n }

    var body: some View {
        let t = store.state.su[n - 1]
        let note = store.surahNote(n)
        let wholeOther = Quran.pos[n - 1] < Double(Quran.juzPage[j - 1]) || Quran.pos[n] > Double(Quran.juzPage[j])

        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                FlowerIcon(kind: store.surahKind(n)).frame(width: 28, height: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(Quran.name(n)).font(.subheadline.weight(.bold))
                    Text("\(BS.surahNo(n)) · \(Quran.ayahs[n - 1]) \(BS.ajet(Double(Quran.ayahs[n - 1])))" + (wholeOther ? tr(" · cijela sura", " · whole surah") : ""))
                        .font(.caption2).foregroundStyle(pal.muted)
                    if !note.isEmpty {
                        Text("🔔 " + note).font(.caption2.weight(.semibold)).foregroundStyle(pal.roseDeep)
                    }
                }
                Spacer(minLength: 4)
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { noteOpen.toggle() }
                    if noteOpen {
                        noteText = t.note
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { focus.wrappedValue = noteFocusID }
                    }
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(t.note.isEmpty ? pal.muted : pal.gold)
                        .frame(width: 36, height: 36)
                        .background(RoundedRectangle(cornerRadius: 11).fill(t.note.isEmpty ? pal.card : pal.goldSoft))
                        .overlay(RoundedRectangle(cornerRadius: 11).stroke(t.note.isEmpty ? pal.line : pal.gold, lineWidth: 1.5))
                        .overlay(alignment: .topTrailing) {
                            if !t.note.isEmpty {
                                Circle().fill(pal.gold).frame(width: 9, height: 9).offset(x: 3, y: -3)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel((t.note.isEmpty ? tr("Dodaj bilješku za ", "Add a note for ") : tr("Uredi bilješku za ", "Edit the note for ")) + Quran.name(n))

                StatusSwitch(status: t.status) { v in
                    withAnimation(.spring(response: 0.3)) { store.setStatus(n, v) }
                    if v == .naucen { onKnown() }
                    if v == .uci { uptoText = t.upto > 0 ? "\(t.upto)" : "" }
                }
                .accessibilityLabel(tr("Status sure ", "Status of ") + Quran.name(n))
            }

            if t.status == .uci {
                HStack(spacing: 8) {
                    Text(tr("Znam napamet do ajeta", "I know it up to ayah"))
                    TextField("0", text: $uptoText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .frame(width: 64)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 10).fill(pal.card))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(pal.line))
                        .focused(focus, equals: uptoFocusID)
                    Text(tr("od \(Quran.ayahs[n - 1])", "of \(Quran.ayahs[n - 1])"))
                }
                .font(.caption)
                .foregroundStyle(pal.muted)
                .padding(.leading, 36)
                .onAppear { uptoText = t.upto > 0 ? "\(t.upto)" : "" }
                .onDisappear {
                    // sheet closed while typing
                    if (Int(uptoText) ?? 0) != store.state.su[n - 1].upto { commitUpto() }
                }
            }

            if noteOpen {
                TextField(tr("npr. miješam 12. ajet sa sličnim u En-Nisa", "e.g. I mix up ayah 12 with a similar one in An-Nisa"), text: $noteText, axis: .vertical)
                    .lineLimit(2...4)
                    .font(.subheadline)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(pal.card))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(pal.line))
                    .focused(focus, equals: noteFocusID)
                    .padding(.leading, 36)
                    .onChange(of: noteText) { _, v in
                        store.setNote(n, String(v.prefix(200)))
                    }
            } else if !t.note.isEmpty {
                Text("📝 " + t.note)
                    .font(.caption.italic())
                    .foregroundStyle(pal.gold)
                    .padding(.leading, 36)
            }
        }
        .padding(.vertical, 9)
        .onChange(of: focus.wrappedValue) { old, new in
            if old == uptoFocusID && new != uptoFocusID { commitUpto() }
        }
    }

    private func commitUpto() {
        guard store.state.su[n - 1].status == .uci else { return }
        let v = Int(uptoText.filter(\.isNumber)) ?? 0
        let reachedEnd = v >= Quran.ayahs[n - 1]
        withAnimation { store.setUpto(n, v) }
        if reachedEnd { onKnown() }
    }
}

/// Ne / Učim / Znam
struct StatusSwitch: View {
    let status: SurahStatus
    let onChange: (SurahStatus) -> Void
    @Environment(\.palette) private var pal

    private var options: [(SurahStatus, String)] { [(.ne, tr("Ne", "No")), (.uci, tr("Učim", "Learning")), (.naucen, tr("Znam", "Know"))] }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.1) { option in
                let v = option.0
                let on = status == v
                Button { onChange(v) } label: {
                    Text(option.1)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(on ? Color.white : pal.muted)
                        .frame(minWidth: 40, minHeight: 36)
                        .padding(.horizontal, 3)
                        .background(RoundedRectangle(cornerRadius: 9).fill(on ? pal.rose : .clear))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 12).fill(pal.bg2))
    }
}
