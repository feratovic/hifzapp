import Foundation

/// The automatic revision scheduler (a direct port of the web app's logic).
///
/// - A strong surah waits one full cycle (all memorized material / daily budget).
/// - Weaker ones return sooner (0.55 or 0.3 of a cycle).
/// - Freshly learned surahs come back every 1–3 days for their first month.
/// - Surahs larger than the daily budget are split into parts.
struct Engine {
    var unit: BudgetUnit
    var budget: Double

    // MARK: size of things

    static func memorized(_ su: [SurahState]) -> [Int] {
        (1...114).filter { su[$0 - 1].status == .naucen || (su[$0 - 1].status == .uci && su[$0 - 1].upto > 0) }
    }

    static func isPartial(_ su: [SurahState], _ n: Int) -> Bool {
        su[n - 1].status == .uci && su[n - 1].upto > 0
    }

    static func pages(_ su: [SurahState], _ n: Int) -> Double {
        let t = su[n - 1]
        if t.status == .naucen { return Quran.pages[n - 1] }
        if t.status == .uci && t.upto > 0 {
            return max(0.2, Quran.pages[n - 1] * min(1, Double(t.upto) / Double(Quran.ayahs[n - 1])))
        }
        return 0
    }

    static func memPages(_ su: [SurahState]) -> Double {
        memorized(su).reduce(0.0) { $0 + pages(su, $1) }
    }

    static func memAyahs(_ su: [SurahState]) -> Int {
        memorized(su).reduce(0) { $0 + (su[$1 - 1].status == .naucen ? Quran.ayahs[$1 - 1] : su[$1 - 1].upto) }
    }

    /// Cost of one surah in the current unit.
    func cost(_ su: [SurahState], _ n: Int) -> Double {
        if unit == .pages { return Engine.pages(su, n) }
        let t = su[n - 1]
        let known = t.status == .naucen
        let part = t.status == .uci && t.upto > 0
        if !known && !part { return 0 }
        if unit == .surahs { return 1 }
        return known ? Double(Quran.ayahs[n - 1]) : Double(min(Quran.ayahs[n - 1], t.upto))
    }

    func memCost(_ su: [SurahState]) -> Double {
        Engine.memorized(su).reduce(0.0) { $0 + cost(su, $1) }
    }

    func cycleDays(_ su: [SurahState]) -> Int {
        max(1, Int(ceil(memCost(su) / max(1, budget))))
    }

    // MARK: due dates

    func interval(_ su: [SurahState], _ n: Int, _ date: String, cycle: Int? = nil) -> Int {
        let t = su[n - 1]
        let c = cycle ?? cycleDays(su)
        var iv = max(1, Int((Double(c) * (t.rating?.factor ?? 1)).rounded()))
        if let learned = t.learnedAt, Day.between(learned, date) < 30 {
            iv = min(iv, t.rating == .slabo ? 1 : t.rating == .greske ? 2 : 3)
        }
        return iv
    }

    func dueDate(_ su: [SurahState], _ n: Int, _ date: String, cycle: Int? = nil) -> String {
        guard let last = su[n - 1].last else { return date }
        return Day.add(last, interval(su, n, date, cycle: cycle))
    }

    func dueIn(_ su: [SurahState], _ n: Int, _ date: String, cycle: Int? = nil) -> Int {
        Day.between(date, dueDate(su, n, date, cycle: cycle))
    }

    // MARK: plan for one day

    func plan(_ su: [SurahState], _ date: String) -> [PlanItem] {
        let cycle = cycleDays(su)
        var due: [Int: Int] = [:]
        let mem = Engine.memorized(su)
        for n in mem { due[n] = dueIn(su, n, date, cycle: cycle) }
        let sorted = mem.sorted { a, b in
            let da = due[a] ?? 0, db = due[b] ?? 0
            if da != db { return da < db }
            let wa = su[a - 1].rating?.weight ?? -1, wb = su[b - 1].rating?.weight ?? -1
            if wa != wb { return wa < wb }
            return a < b
        }
        var items: [PlanItem] = []
        var used = 0.0
        let B = max(1, budget)
        let canSplit = unit != .surahs
        for n in sorted {
            if used >= B * 0.85 { break }
            let d = due[n] ?? 0
            if d > 0 && used > 0 && d > 2 { break }          // only pull ahead what is due soon
            let p = cost(su, n)
            if canSplit && p > B * 1.15 {
                let parts = Int(ceil(p / B))
                let part = min(max(1, su[n - 1].partNext), parts)
                let pp = p / Double(parts)
                if used > 0 && used + pp > B * 1.15 { continue }
                items.append(PlanItem(s: n, part: part, parts: parts))
                used += pp
            } else {
                if used > 0 && used + p > B * 1.15 { continue }
                items.append(PlanItem(s: n))
                used += p
            }
        }
        return items
    }

    /// Records a revision. For split surahs only the last part moves the due date.
    static func revise(_ su: inout [SurahState], _ n: Int, _ rating: Rating?, _ item: PlanItem?, _ date: String) {
        if let item, item.parts > 0, item.part < item.parts {
            su[n - 1].partNext = item.part + 1
        } else {
            su[n - 1].last = date
            su[n - 1].count += 1
            su[n - 1].partNext = 1
        }
        if let rating { su[n - 1].rating = rating }
    }
}
