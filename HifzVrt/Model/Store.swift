import SwiftUI
import Combine

enum AppTheme: String, CaseIterable, Identifiable {
    case light, dark, system
    var id: String { rawValue }
    var label: String {
        switch self {
        case .light: return tr("Svijetli", "Light")
        case .dark: return tr("Tamni", "Dark")
        case .system: return tr("Kao telefon", "Like phone")
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}

struct Profile: Codable, Equatable {
    var name = ""
    /// Time zone identifier; empty = follow the phone
    var tz = ""
    var flower: FlowerType = .sakura
    var done = false
    var toured = false

    init() {}

    enum CodingKeys: String, CodingKey { case name, tz, flower, done, toured }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        tz = (try? c.decode(String.self, forKey: .tz)) ?? ""
        flower = (try? c.decode(FlowerType.self, forKey: .flower)) ?? .sakura
        done = (try? c.decode(Bool.self, forKey: .done)) ?? false
        toured = (try? c.decode(Bool.self, forKey: .toured)) ?? false
    }
}

struct DayPlan: Identifiable {
    let date: String
    let items: [PlanItem]
    var custom: [CustomTask] = []
    var id: String { date }
}

enum NoteKind { case daily, late, evening }

/// All state lives here. Only touched from the main thread (UI + main-actor tasks).
final class Store: ObservableObject {
    private enum Keys {
        static let profile = "hifz-vrt-profil"
        static let theme = "hifz-vrt-theme"
        static let language = "hifz-vrt-lang"
    }

    @Published var state: AppState
    @Published var profile: Profile {
        didSet { if profile != oldValue { saveProfile() } }
    }
    @Published var theme: AppTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: Keys.theme) }
    }
    /// Ticks every minute so the date, season and time of day stay current.
    @Published private(set) var now = Date()
    /// Increments when a whole day's revision is finished (petal rain).
    @Published private(set) var celebrate = 0
    @Published var showIntro = false
    /// App language (Bosnian / English). Changing it rebuilds the UI and the notification texts.
    @Published var language: AppLanguage {
        didSet {
            Lang.current = language
            UserDefaults.standard.set(language.rawValue, forKey: Keys.language)
            if language != oldValue { rescheduleNotifications() }
        }
    }

    private var saveTask: Task<Void, Never>?
    private var clock: AnyCancellable?

    init() {
        let d = UserDefaults.standard
        var p = Profile()
        if let data = d.data(forKey: Keys.profile), let v = try? JSONDecoder().decode(Profile.self, from: data) { p = v }
        profile = p
        theme = AppTheme(rawValue: d.string(forKey: Keys.theme) ?? "") ?? .light
        // Existing users keep Bosnian; fresh installs follow the phone's language.
        let lang = AppLanguage(rawValue: d.string(forKey: Keys.language) ?? "") ?? (p.done ? .bs : Lang.deviceDefault)
        language = lang
        Lang.current = lang
        state = Store.loadState() ?? AppState()
        ensurePlan()
        clock = Timer.publish(every: 60, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.tick() }
    }

    // MARK: persistence

    private static var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("hifz-state.json")
    }

    private static func loadState() -> AppState? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(AppState.self, from: data)
    }

    private func saveProfile() {
        if let data = try? JSONEncoder().encode(profile) { UserDefaults.standard.set(data, forKey: Keys.profile) }
    }

    private func commit(replan: Bool = false) {
        ensurePlan(force: replan)
        state.updatedAt = Date().timeIntervalSince1970 * 1000
        scheduleSave()
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled, let self else { return }
            self.saveNow()
        }
    }

    func saveNow() {
        let enc = JSONEncoder()
        if let data = try? enc.encode(state) {
            try? data.write(to: Store.fileURL, options: .atomic)
        }
        rescheduleNotifications()
    }

    // MARK: clock

    var tz: TimeZone {
        profile.tz.isEmpty ? .current : (TimeZone(identifier: profile.tz) ?? .current)
    }
    var tzID: String { profile.tz.isEmpty ? TimeZone.current.identifier : profile.tz }
    var southern: Bool { Season.isSouthern(tzID) }
    var today: String { Day.key(Date(), tz: tz) }

    func tick() {
        now = Date()
        let before = state.plan?.date
        ensurePlan()
        if state.plan?.date != before { scheduleSave() }
    }

    /// Called when the app comes to the foreground.
    func refresh() {
        tick()
        rescheduleNotifications()
    }

    var phase: Phase { Season.phase(at: now, tz: tz, southern: southern) }
    var timeOfDay: TimeOfDay { Season.timeOfDay(now: now, tz: tz, southern: southern) }

    // MARK: schedule

    var budgetValue: Int {
        switch state.unit {
        case .pages: return state.budget
        case .surahs: return state.bS ?? BudgetUnit.surahs.defaultValue
        case .ayahs: return state.bA ?? BudgetUnit.ayahs.defaultValue
        }
    }

    var engine: Engine { Engine(unit: state.unit, budget: Double(budgetValue), order: state.order) }

    /// Builds today's automatic plan. `force` rebuilds it after a change
    /// (status, budget, order, own tasks) but keeps what was already revised today.
    func ensurePlan(force: Bool = false) {
        let t = today
        let mem = Set(memorized)
        if !force, let p = state.plan, p.date == t {
            let kept = p.items.filter { mem.contains($0.s) }
            if kept != p.items { state.plan?.items = kept }
            return
        }
        let doneToday = state.plan?.date == t ? (state.plan?.items.filter { $0.done != nil && mem.contains($0.s) } ?? []) : []
        let reserved = customCost(t) + doneToday.reduce(0.0) { $0 + itemCost($1) }
        let doneSurahs = Set(doneToday.map(\.s))
        let fresh = engine.plan(state.su, t, reserved: reserved).filter { !doneSurahs.contains($0.s) }
        state.plan = Plan(date: t, items: doneToday + fresh)
    }

    var planItems: [PlanItem] { state.plan?.items ?? [] }
    /// Today's own tasks.
    var customToday: [CustomTask] { state.custom[today] ?? [] }
    func custom(on date: String) -> [CustomTask] { state.custom[date] ?? [] }
    /// Budget the user's own tasks take on a day, in the current unit.
    func customCost(_ date: String) -> Double {
        custom(on: date).reduce(0.0) { $0 + $1.cost(state.unit) }
    }
    var leftCount: Int { planItems.filter { $0.done == nil }.count + customToday.filter { $0.done == nil }.count }
    /// Everything for today (automatic and own) is rated.
    var dayFinished: Bool {
        let any = !planItems.isEmpty || !customToday.isEmpty
        return any && planItems.allSatisfy { $0.done != nil } && customToday.allSatisfy { $0.done != nil }
    }
    var memorized: [Int] { Engine.memorized(state.su) }
    var memPages: Double { Engine.memPages(state.su) }
    var memAyahs: Int { Engine.memAyahs(state.su) }
    var cycleDays: Int { engine.cycleDays(state.su) }

    func dueIn(_ n: Int) -> Int { engine.dueIn(state.su, n, today) }
    func dueDate(_ n: Int) -> String { engine.dueDate(state.su, n, today) }

    var lateList: [Int] {
        let su = state.su, eng = engine, t = today, cycle = eng.cycleDays(su)
        return memorized
            .filter { su[$0 - 1].last != nil }
            .map { ($0, eng.dueIn(su, $0, t, cycle: cycle)) }
            .filter { $0.1 < 0 }
            .sorted { $0.1 < $1.1 }
            .map { $0.0 }
    }

    func forecast(_ days: Int) -> [DayPlan] {
        var su = state.su
        let eng = engine, t = today
        var out: [DayPlan] = []
        for i in 0..<days {
            let date = Day.add(t, i)
            let own = custom(on: date)
            let items = i == 0 ? planItems.filter { $0.done == nil } : eng.plan(su, date, reserved: customCost(date))
            out.append(DayPlan(date: date, items: items, custom: i == 0 ? own.filter { $0.done == nil } : own))
            for x in items { Engine.revise(&su, x.s, su[x.s - 1].rating ?? .cvrsto, x, date) }
            for c in own where c.coversWholeSurah && su[c.s - 1].status != .ne {
                Engine.revise(&su, c.s, su[c.s - 1].rating ?? .cvrsto, nil, date)
            }
        }
        return out
    }

    var streak: Int {
        let t = today
        var d = t
        if (state.log[t] ?? []).isEmpty { d = Day.add(d, -1) }
        var c = 0
        while !(state.log[d] ?? []).isEmpty {
            c += 1
            d = Day.add(d, -1)
        }
        return c
    }

    /// 0…1 — drives how healthy the plant looks.
    var health: Double {
        let mem = memorized
        if mem.isEmpty { return 1 }
        let total = max(0.01, memPages)
        var late = 0.0
        for n in mem where state.su[n - 1].last != nil {
            let d = dueIn(n)
            if d < 0 { late += Engine.pages(state.su, n) * min(1, Double(-d) / 10) }
        }
        let days = state.log.filter { !$0.value.isEmpty }.keys.sorted()
        let gap = days.last.map { Day.between($0, today) } ?? 0
        let decay = min(1, Double(max(0, gap - 1)) / 14)
        var h = 1 - 0.5 * (late / total) - 0.5 * decay
        if dayFinished { h += 0.08 }
        return max(0.03, min(1, h))
    }

    var healthText: String {
        let h = health
        if memorized.isEmpty { return tr("Posadi prvo sjeme: označi sure u Vrtu 🌱", "Plant your first seed: mark surahs in the Garden 🌱") }
        if h >= 0.85 { return tr("Cvijet je zdrav i cvjeta ", "Your flower is healthy and blooming ") + profile.flower.info.emoji }
        if h >= 0.6 { return tr("Cvijet je dobro, zalij ga obnovom 💧", "Your flower is fine, water it with revision 💧") }
        if h >= 0.35 { return tr("Cvijet vene, obnovi sure koje kasne 🥀", "Your flower is wilting, revise the overdue surahs 🥀") }
        if h >= 0.12 { return tr("Cvijet izumire, vrati mu se polahko", "Your flower is fading, come back to it gently") }
        return tr("Cvijet je uvenuo. Svaka obnova ga vraća 🌱", "Your flower has wilted. Every revision brings it back 🌱")
    }

    // MARK: garden

    func juzKind(_ j: Int) -> FlowerKind {
        let ss = Quran.juzSurahs[j - 1]
        let known = ss.filter { state.su[$0 - 1].status == .naucen }
        if known.isEmpty { return ss.contains { state.su[$0 - 1].status == .uci } ? .bud : .seed }
        if known.count < ss.count { return .bud }
        if known.contains(where: { state.su[$0 - 1].rating == .slabo }) { return .wilt }
        if ss.contains(where: { state.su[$0 - 1].last == nil || dueIn($0) < 0 }) { return .fade }
        return .bloom
    }

    func surahKind(_ n: Int) -> FlowerKind {
        let t = state.su[n - 1]
        if t.status == .ne { return .seed }
        if t.status == .uci { return .bud }
        if t.rating == .slabo { return .wilt }
        if t.last == nil || dueIn(n) < 0 { return .fade }
        return .bloom
    }

    /// Small caption under each juz in the garden; `late` paints it red.
    func juzCaption(_ j: Int) -> (text: String, late: Bool) {
        let ss = Quran.juzSurahs[j - 1]
        let known = ss.filter { state.su[$0 - 1].status == .naucen }
        if !known.isEmpty {
            let m = known.map { state.su[$0 - 1].last != nil ? dueIn($0) : -1 }.min() ?? 0
            var text: String
            let late = m < 0
            if m < 0 { text = tr("obnovi", "revise") } else if m == 0 { text = tr("danas", "today") } else if m == 1 { text = tr("sutra", "tomorrow") } else { text = tr("za \(m) d.", "in \(m) d") }
            if known.count < ss.count { text = "\(known.count)/\(ss.count) " + tr("sura", "surahs") }
            return (text, late)
        }
        if ss.contains(where: { state.su[$0 - 1].status == .uci }) { return (tr("učim", "learning"), false) }
        return ("", false)
    }

    func surahNote(_ n: Int) -> String {
        let t = state.su[n - 1]
        if t.status == .naucen {
            guard t.last != nil else { return tr("obnovi čim stigneš", "revise when you can") }
            let d = dueIn(n)
            if d < 0 { return tr("kasni \(-d) \(BS.dana(-d))", "\(-d) \(BS.dana(-d)) overdue") }
            if d == 0 { return tr("na redu danas", "due today") }
            if d == 1 { return tr("na redu sutra", "due tomorrow") }
            return tr("na redu ", "due ") + BS.niceDate(dueDate(n))
        }
        if t.status == .uci { return t.upto > 0 ? tr("u obnovi: 1–\(t.upto). ajet", "in revision: ayahs 1–\(t.upto)") : tr("učiš je sada", "learning now") }
        return ""
    }

    // MARK: labels

    func partText(_ n: Int) -> String {
        Engine.isPartial(state.su, n) ? tr(" (1–\(state.su[n - 1].upto). ajet)", " (ayahs 1–\(state.su[n - 1].upto))") : ""
    }

    func itemLabel(_ it: PlanItem) -> String {
        (it.parts > 0 ? "\(Quran.name(it.s)), " + tr("dio", "part") + " \(it.part)/\(it.parts)" : Quran.name(it.s)) + partText(it.s)
    }

    func shortLabel(_ it: PlanItem) -> String {
        (it.parts > 0 ? "\(Quran.name(it.s)) (\(it.part)/\(it.parts))" : Quran.name(it.s))
            + (Engine.isPartial(state.su, it.s) ? tr(" (do \(state.su[it.s - 1].upto). aj.)", " (to ayah \(state.su[it.s - 1].upto))") : "")
    }

    func itemPages(_ it: PlanItem) -> String {
        let a = Quran.pos[it.s - 1], len = Engine.pages(state.su, it.s)
        if it.parts == 0 {
            let from = Int(floor(a)), to = max(from, Int(ceil(a + len)) - 1)
            return from == to ? "\(BS.pg) \(from)" : "\(BS.pg) \(from)–\(to)"
        }
        let pp = len / Double(it.parts)
        let from = Int(floor(a + pp * Double(it.part - 1)))
        let to = max(from, Int(ceil(a + pp * Double(it.part))) - 1)
        return "\(BS.pg) \(from)–\(to)"
    }

    func itemCost(_ it: PlanItem) -> Double {
        engine.cost(state.su, it.s) / Double(max(1, it.parts))
    }

    func dueText(_ n: Int) -> String {
        guard state.su[n - 1].last != nil else { return tr("prvi put", "first time") }
        let d = dueIn(n)
        if d < 0 { return tr("kasni \(-d) \(BS.dana(-d))", "\(-d) \(BS.dana(-d)) overdue") }
        if d == 0 { return tr("danas na redu", "due today") }
        return tr("unaprijed", "ahead")
    }

    var gardenTitle: String {
        let p = BS.possessive(profile.name)
        if Lang.isEN { return p.isEmpty ? "Hifz Garden" : p + " garden" }
        return p.isEmpty ? "Hifz vrt" : p + " vrt"
    }

    var dateLine: String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let c = cal.dateComponents([.year, .month, .day, .weekday], from: now)
        let wd = BS.weekdays[(c.weekday ?? 1) - 1], m = BS.months[(c.month ?? 1) - 1]
        if Lang.isEN { return "\(wd), \(c.day ?? 1) \(m) \(c.year ?? 2026)" }
        return "\(wd), \(c.day ?? 1). \(m) \(c.year ?? 2026)."
    }

    var tzInfo: String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let c = cal.dateComponents([.hour, .minute], from: now)
        let time = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        return tr("Kod tebe je sada \(time) · " + (southern ? "južna" : "sjeverna") + " polulopta, godišnja doba se ravnaju po tome.",
                  "It is \(time) where you are · " + (southern ? "southern" : "northern") + " hemisphere, the seasons follow it.")
    }

    var budgetEquivalent: String {
        let bv = Double(budgetValue)
        switch state.unit {
        case .pages:
            let eq = bv / 20
            if eq >= 1 {
                let s = eq == eq.rounded() ? String(Int(eq)) : String(format: "%.1f", eq).replacingOccurrences(of: ".", with: Lang.isEN ? "." : ",")
                return tr("oko \(s) džuza", "about \(s) juz")
            }
            if eq == 0.5 { return tr("pola džuza", "half a juz") }
            return tr("oko \(Int((eq * 100).rounded()))% džuza", "about \(Int((eq * 100).rounded()))% of a juz")
        case .surahs:
            let mn = memorized.count
            let avg = max(1, Int((memPages / Double(mn > 0 ? mn : 1)).rounded()))
            return mn > 0 ? tr("prosječno ~\(avg) str. po suri", "on average ~\(avg) p. per surah") : ""
        case .ayahs:
            let ma = memAyahs
            let ppa = ma > 0 ? memPages / Double(ma) : 604.0 / 6236
            let pg = bv * ppa
            return pg < 1 ? tr("oko pola stranice", "about half a page") : BudgetUnit.about + "\(Int(pg.rounded())) \(BS.str(pg))"
        }
    }

    var autoInfo: String {
        let n = memorized.count
        guard n > 0 else { return "" }
        let mp = memPages, ma = memAyahs, c = cycleDays
        let known = "\(n) \(BS.sura(Double(n))), " + BudgetUnit.about + "\(Int(mp.rounded())) \(BS.str(mp)) (\(ma) \(BS.ajet(Double(ma))))"
        return tr("Znaš \(known). Uz ovaj tempo cijelo naučeno obnoviš za \(c) \(BS.dana(c)).",
                  "You know \(known). At this pace you revise everything in \(c) \(BS.dana(c)).")
    }

    var backupInfo: String {
        guard let lb = state.lastBackup else { return tr("Još nisi sačuvala nijednu kopiju.", "You haven’t saved a backup yet.") }
        return tr("Zadnja kopija: ", "Last backup: ") + BS.niceDate(lb) + (Day.between(lb, today) > 7 ? tr(" · vrijeme je za novu", " · time for a new one") : "")
    }

    // MARK: actions — today

    func rate(_ item: PlanItem, _ r: Rating) {
        guard var plan = state.plan, let i = plan.items.firstIndex(where: { $0.id == item.id }) else { return }
        plan.items[i].done = r
        state.plan = plan
        markRevised(plan.items[i], r)
        commit()
        if dayFinished { celebrate += 1 }
    }

    func undo(_ item: PlanItem) {
        guard let i = state.plan?.items.firstIndex(where: { $0.id == item.id }) else { return }
        state.plan?.items[i].done = nil
        commit()
    }

    func allGood() {
        guard var plan = state.plan else { return }
        for i in plan.items.indices where plan.items[i].done == nil {
            plan.items[i].done = .cvrsto
            markRevised(plan.items[i], .cvrsto)
        }
        state.plan = plan
        for i in (state.custom[today] ?? []).indices where state.custom[today]?[i].done == nil {
            state.custom[today]?[i].done = .cvrsto
            if let c = state.custom[today]?[i] { applyCustom(c, .cvrsto) }
        }
        commit()
        celebrate += 1
    }

    // MARK: actions — own tasks

    /// Adds tasks to a day. Today's automatic plan shrinks so the daily budget stays the same.
    func addCustom(_ tasks: [CustomTask], on date: String) {
        guard !tasks.isEmpty else { return }
        state.custom[date, default: []].append(contentsOf: tasks)
        commit(replan: date == today)
    }

    func removeCustom(_ id: String, on date: String) {
        guard var list = state.custom[date], let i = list.firstIndex(where: { $0.id == id }) else { return }
        list.remove(at: i)
        state.custom[date] = list.isEmpty ? nil : list
        commit(replan: date == today)
    }

    func rateCustom(_ task: CustomTask, _ r: Rating) {
        let t = today
        guard let i = state.custom[t]?.firstIndex(where: { $0.id == task.id }) else { return }
        state.custom[t]?[i].done = r
        applyCustom(task, r)
        commit()
        if dayFinished { celebrate += 1 }
    }

    func undoCustom(_ task: CustomTask) {
        let t = today
        guard let i = state.custom[t]?.firstIndex(where: { $0.id == task.id }) else { return }
        state.custom[t]?[i].done = nil
        commit()
    }

    /// A whole surah counts as a real revision. A part goes into the log (streak)
    /// and only a "slabo" rating changes the schedule, bringing the surah back sooner.
    private func applyCustom(_ c: CustomTask, _ r: Rating) {
        let t = today
        if c.coversWholeSurah && state.su[c.s - 1].status != .ne {
            Engine.revise(&state.su, c.s, r, nil, t)
        } else if r == .slabo && state.su[c.s - 1].status != .ne {
            state.su[c.s - 1].rating = .slabo
        }
        var l = state.log[t] ?? []
        if !l.contains(c.s) { l.append(c.s) }
        state.log[t] = l
    }

    func setOrder(_ o: RevisionOrder) {
        guard state.order != o else { return }
        state.order = o
        commit(replan: true)
    }

    private func markRevised(_ it: PlanItem, _ r: Rating) {
        let t = today
        Engine.revise(&state.su, it.s, r, it, t)
        var l = state.log[t] ?? []
        if !l.contains(it.s) { l.append(it.s) }
        state.log[t] = l
    }

    // MARK: actions — garden

    func setStatus(_ n: Int, _ v: SurahStatus, save: Bool = true) {
        var t = state.su[n - 1]
        guard t.status != v else { return }
        if v == .naucen {
            if t.status == .uci {
                t.learnedAt = today
                t.last = today
            }
        } else {
            t.learnedAt = nil
        }
        t.status = v
        state.su[n - 1] = t
        if save { commit(replan: true) }
    }

    func setUpto(_ n: Int, _ value: Int) {
        let ay = Quran.ayahs[n - 1]
        let v = max(0, min(ay, value))
        let old = state.su[n - 1].upto
        if v == ay {
            setStatus(n, .naucen, save: false)
            state.su[n - 1].upto = 0
        } else {
            state.su[n - 1].upto = v
            if v > old {
                state.su[n - 1].learnedAt = today
                if old == 0 { state.su[n - 1].last = today }
            }
        }
        commit(replan: true)
    }

    func setNote(_ n: Int, _ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard state.su[n - 1].note != t else { return }
        state.su[n - 1].note = t
        commit()
    }

    /// Marks the whole juz as known, or clears it if it already is. Returns true when it was marked known.
    @discardableResult
    func toggleJuz(_ j: Int) -> Bool {
        let ss = Quran.juzSurahs[j - 1]
        let allKnown = ss.allSatisfy { state.su[$0 - 1].status == .naucen }
        for n in ss { setStatus(n, allKnown ? .ne : .naucen, save: false) }
        commit(replan: true)
        return !allKnown
    }

    // MARK: actions — settings

    func setUnit(_ u: BudgetUnit) {
        guard state.unit != u else { return }
        state.unit = u
        commit(replan: true)
    }

    func setBudget(_ v: Int) {
        let u = state.unit
        let c = max(u.minValue, min(u.maxValue, v))
        switch u {
        case .pages: state.budget = c
        case .surahs: state.bS = c
        case .ayahs: state.bA = c
        }
        commit(replan: true)
    }

    func updateNotif(_ change: (inout NotifSettings) -> Void) {
        change(&state.notif)
        commit()
    }

    func finishOnboarding(name: String, tz: String) {
        profile.name = name.trimmingCharacters(in: .whitespaces)
        profile.tz = tz
        profile.done = true
        commit(replan: true)
        Task { @MainActor in
            _ = await NotificationService.shared.requestAuthorization()
            self.rescheduleNotifications()
            try? await Task.sleep(nanoseconds: 500_000_000)
            if !self.profile.toured { self.showIntro = true }
        }
    }

    func finishIntro() {
        profile.toured = true
        showIntro = false
        celebrate += 1
    }

    func setTimeZone(_ id: String) {
        profile.tz = id
        now = Date()
        commit(replan: true)
    }

    func markBackup() {
        state.lastBackup = today
        commit()
    }

    func exportFile() throws -> URL {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try enc.encode(state)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("hifz-vrt-kopija-\(today).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    static func decodeBackup(_ data: Data) throws -> AppState {
        try JSONDecoder().decode(AppState.self, from: data)
    }

    func restore(_ s: AppState) {
        state = s
        commit(replan: true)
    }

    func resetAll() {
        try? FileManager.default.removeItem(at: Store.fileURL)
        UserDefaults.standard.removeObject(forKey: Keys.profile)
        UserDefaults.standard.removeObject(forKey: Keys.theme)
        state = AppState()
        profile = Profile()
        theme = .light
        ensurePlan()
        NotificationService.shared.replace([])
    }

    // MARK: notifications

    private func fireDate(_ day: String, _ hm: String) -> Date? {
        let p = Day.parts(day)
        let t = hm.split(separator: ":").compactMap { Int($0) }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        guard t.count == 2,
              let d = cal.date(from: DateComponents(year: p.y, month: p.m, day: p.d, hour: t[0], minute: t[1])),
              d > Date() else { return nil }
        return d
    }

    private func nameList(_ a: [PlanItem], _ own: [CustomTask] = []) -> String {
        let names = own.map(\.label) + a.map { Quran.name($0.s) }
        if names.count > 3 { return names.prefix(3).joined(separator: ", ") + tr(" i još \(names.count - 3)", " and \(names.count - 3) more") }
        return names.joined(separator: tr(" i ", " and "))
    }

    private func amountText(_ items: [PlanItem], _ own: [CustomTask] = []) -> String {
        let total = items.reduce(0.0) { $0 + itemCost($1) } + own.reduce(0.0) { $0 + $1.cost(state.unit) }
        return state.unit.approx(total)
    }

    func message(_ kind: NoteKind, items: [PlanItem], own: [CustomTask] = [], late: [Int], date: String) -> (String, String) {
        let emoji = profile.flower.info.emoji
        let nm = profile.name.trimmingCharacters(in: .whitespaces)
        if memorized.isEmpty && own.isEmpty {
            return ("\(emoji) " + tr("Tvoj vrt čeka prvo sjeme", "Your garden is waiting for its first seed"),
                    tr("Označi sure koje znaš i raspored obnove će se napraviti sam.", "Mark the surahs you know and your revision plan will build itself."))
        }
        switch kind {
        case .daily:
            if items.isEmpty && own.isEmpty { return ("\(emoji) " + tr("Danas je slobodan dan", "A free day today"), tr("Sve sure su svježe. Uživaj u danu 🌿", "All surahs are fresh. Enjoy your day 🌿")) }
            return ("\(emoji) " + (nm.isEmpty ? tr("Dobro jutro", "Good morning") : tr("\(nm), dobro jutro", "Good morning, \(nm)")),
                    tr("Danas te čeka ", "Today: ") + "\(nameList(items, own)) (\(amountText(items, own))).")
        case .late:
            let L = late.count
            let first = late.first ?? items.first?.s
            let d = late.first.map { -engine.dueIn(state.su, $0, date) } ?? 3
            if Lang.isEN {
                let head = L > 1 ? "\(L) surahs are waiting" : "A surah is waiting"
                return ("🔔 \(head) for revision", "\(first.map { Quran.name($0) } ?? "A surah") has been waiting \(d) \(BS.dana(d)). Your flower needs you 💧")
            }
            let head = L > 1 ? "\(L) " + (BS.few(L) ? "sure čekaju" : "sura čeka") : "Jedna sura čeka"
            return ("🔔 \(head) obnovu", "\(first.map { Quran.name($0) } ?? "Sura") čeka već \(d) \(BS.dana(d)). Tvoj cvijet te treba 💧")
        case .evening:
            if items.isEmpty && own.isEmpty { return ("🌸 " + tr("Mašallah, današnja obnova je gotova", "Mashallah, today’s revision is done"), tr("Ova poruka se ne šalje kad završiš, ovo je samo primjer.", "This message isn’t sent once you finish; it’s only a sample.")) }
            return ("🌙 " + (nm.isEmpty ? tr("Još malo za danas", "A little more for today") : tr("\(nm), još malo za danas", "\(nm), a little more for today")),
                    tr("Ostalo ti je ", "Left: ") + "\(nameList(items, own)) (\(amountText(items, own))). " + tr("Par minuta i vrt je zaliven.", "A few minutes and your garden is watered."))
        }
    }

    /// A preview of each notification, as it would look right now.
    func sample(_ kind: NoteKind) -> (String, String) {
        let t = today
        switch kind {
        case .daily: return message(.daily, items: planItems, own: customToday, late: [], date: t)
        case .late: return message(.late, items: planItems, late: lateList, date: t)
        case .evening: return message(.evening, items: planItems.filter { $0.done == nil }, own: customToday.filter { $0.done == nil }, late: [], date: t)
        }
    }

    /// Schedules the next 7 days of reminders. Each future day assumes nothing
    /// is revised until then (which is exactly when the reminder matters);
    /// opening the app and revising re-plans everything.
    func rescheduleNotifications() {
        guard profile.done else { return }
        let N = state.notif
        let su = state.su, eng = engine, t = today, mem = memorized
        let cycle = eng.cycleDays(su)
        var out: [NotificationService.Item] = []
        for i in 0..<7 {
            let date = Day.add(t, i)
            let own = custom(on: date)
            let items = i == 0 ? planItems : eng.plan(su, date, reserved: customCost(date))
            let left = i == 0 ? items.filter { $0.done == nil } : items
            let ownLeft = own.filter { $0.done == nil }
            if N.daily, let at = fireDate(date, N.time) {
                let m = message(.daily, items: items, own: own, late: [], date: date)
                out.append(.init(id: "hifz-daily-\(date)", date: at, title: m.0, body: m.1))
            }
            if N.evening, !(left.isEmpty && ownLeft.isEmpty), let at = fireDate(date, N.eveTime) {
                let m = message(.evening, items: left, own: ownLeft, late: [], date: date)
                out.append(.init(id: "hifz-eve-\(date)", date: at, title: m.0, body: m.1))
            }
            if N.late, !mem.isEmpty {
                let late = mem
                    .filter { su[$0 - 1].last != nil }
                    .map { ($0, eng.dueIn(su, $0, date, cycle: cycle)) }
                    .filter { $0.1 < 0 }
                    .sorted { $0.1 < $1.1 }
                    .map { $0.0 }
                if !late.isEmpty, let at = fireDate(date, "13:00") {
                    let m = message(.late, items: items, late: late, date: date)
                    out.append(.init(id: "hifz-late-\(date)", date: at, title: m.0, body: m.1))
                }
            }
        }
        NotificationService.shared.replace(out)
    }
}
