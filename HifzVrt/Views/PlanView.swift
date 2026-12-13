import SwiftUI

struct PlanView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal
    @State private var openDays: Set<String> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Raspored").font(.serif(30))
                Text("Pravi se sam, prema tome koliko dobro znaš svaku suru. Dodirni dan da vidiš sve sure.")
                    .font(.subheadline)
                    .foregroundStyle(pal.muted)

                if store.memorized.isEmpty {
                    EmptyCard(text: "Raspored će se pojaviti kad u „Vrtu“ označiš naučene sure.")
                        .padding(.top, 6)
                } else {
                    summary
                    timeline
                }

                Text("Tvoja istrajnost").font(.serif(22)).padding(.top, 14)
                StreakCalendar()
            }
            .padding(16)
        }
        .background(pal.bg.ignoresSafeArea())
        .foregroundStyle(pal.ink)
    }

    private var summary: some View {
        let c = store.cycleDays
        return (Text("Krug od ") + Text("\(c) \(BS.dana(c))").bold().foregroundStyle(pal.ink)
                + Text(" · ") + Text(store.state.unit.short(store.budgetValue)).bold().foregroundStyle(pal.ink)
                + Text(" dnevno · ") + Text("\(store.memorized.count)").bold().foregroundStyle(pal.ink) + Text(" sura"))
            .font(.subheadline)
            .foregroundStyle(pal.muted)
            .padding(.bottom, 6)
    }

    private var timeline: some View {
        let days = store.forecast(7)
        return VStack(spacing: 0) {
            Rectangle().fill(pal.line).frame(height: 1)
            ForEach(Array(days.enumerated()), id: \.element.id) { i, f in
                let items = i == 0 ? store.planItems : f.items
                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        if openDays.contains(f.date) { openDays.remove(f.date) } else { openDays.insert(f.date) }
                    }
                } label: {
                    DayRow(index: i, date: f.date, items: items, open: openDays.contains(f.date))
                }
                .buttonStyle(.plain)
                Rectangle().fill(pal.line).frame(height: 1)
            }
        }
    }
}

struct DayRow: View {
    let index: Int
    let date: String
    let items: [PlanItem]
    let open: Bool

    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal

    private let limit = 4

    var body: some View {
        let isToday = index == 0
        let label = index == 0 ? "Danas" : index == 1 ? "Sutra" : BS.weekdays[Day.weekday(date)]
        let amount = items.reduce(0.0) { $0 + store.itemCost($1) }
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Day.dayOfMonth(date))")
                    .font(.serif(30))
                    .foregroundStyle(isToday ? pal.roseDeep : pal.ink)
                Text(String(BS.months[Day.month(date)].prefix(3)) + ".")
                    .font(.caption2)
                    .foregroundStyle(pal.muted)
            }
            .frame(width: 46, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(label).font(.subheadline.weight(.bold)).foregroundStyle(isToday ? pal.roseDeep : pal.ink)
                    Spacer()
                    if !items.isEmpty {
                        Text(store.state.unit.amount(amount).replacingOccurrences(of: "oko ", with: "~"))
                            .font(.caption).foregroundStyle(pal.muted)
                    }
                }
                names.font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 3)
        .contentShape(Rectangle())
        .accessibilityHint(open ? "Sakrij sure" : "Prikaži sve sure")
    }

    private var names: Text {
        if items.isEmpty { return Text("slobodan dan").italic().foregroundStyle(pal.muted) }
        let shown = open ? items : Array(items.prefix(limit))
        var t = Text("")
        for (k, x) in shown.enumerated() {
            if k > 0 { t = t + Text("  ·  ").foregroundStyle(pal.muted) }
            let s = Text(store.shortLabel(x))
            if x.done != nil {
                t = t + s.strikethrough().foregroundStyle(pal.muted)
            } else if store.state.su[x.s - 1].rating == .slabo {
                t = t + s.foregroundStyle(pal.gold)
            } else {
                t = t + s.foregroundStyle(pal.ink)
            }
        }
        if !open && items.count > limit {
            t = t + Text("  ·  ").foregroundStyle(pal.muted) + Text("još \(items.count - limit)").bold().foregroundStyle(pal.roseDeep)
        }
        return t
    }
}

/// Last four weeks, Monday first.
struct StreakCalendar: View {
    @EnvironmentObject private var store: Store
    @Environment(\.palette) private var pal

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        let today = store.today
        let wd = (Day.weekday(today) + 6) % 7
        let start = Day.add(today, -wd - 21)
        let days = (0..<28).map { Day.add(start, $0) }
        let active = days.filter { $0 <= today && !(store.state.log[$0] ?? []).isEmpty }.count
        let streak = store.streak

        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(active) \(BS.dana(active)) obnove").font(.subheadline.weight(.bold))
                Spacer()
                Text(streak > 0 ? "niz: \(streak) \(BS.dana(streak)) zaredom 🔥" : "zadnje 4 sedmice")
                    .font(.caption).foregroundStyle(pal.muted)
            }
            LazyVGrid(columns: columns, spacing: 7) {
                ForEach(Array(["P", "U", "S", "Č", "P", "S", "N"].enumerated()), id: \.offset) { _, w in
                    Text(w).font(.system(size: 10, weight: .bold)).foregroundStyle(pal.muted)
                }
                ForEach(days, id: \.self) { k in
                    let future = k > today
                    let on = !future && !(store.state.log[k] ?? []).isEmpty
                    Text("\(Day.dayOfMonth(k))")
                        .font(.system(size: 12, weight: on ? .bold : .regular))
                        .foregroundStyle(on ? pal.onAccent : future ? pal.muted : pal.ink)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(on ? pal.roseDeep : future ? Color.clear : pal.bg2))
                        .overlay(Circle().stroke(k == today ? pal.gold : .clear, lineWidth: 2).padding(-3))
                        .opacity(future ? 0.45 : 1)
                }
            }
            HStack(spacing: 14) {
                legend(pal.roseDeep, "obnovljeno")
                HStack(spacing: 4) {
                    Circle().stroke(pal.gold, lineWidth: 2).frame(width: 10, height: 10)
                    Text("danas")
                }
                legend(pal.bg2, "bez obnove")
            }
            .font(.caption2)
            .foregroundStyle(pal.muted)
        }
        .padding(14)
        .card()
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(c).frame(width: 10, height: 10)
            Text(t)
        }
    }
}
