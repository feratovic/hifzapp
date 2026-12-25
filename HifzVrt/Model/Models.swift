import Foundation

enum SurahStatus: String, Codable {
    case ne, uci, naucen
}

enum Rating: String, Codable, CaseIterable {
    case cvrsto, greske, slabo

    /// Full label ("uz par grešaka")
    var label: String {
        switch self {
        case .cvrsto: return tr("čvrsto", "solid")
        case .greske: return tr("uz par grešaka", "a few mistakes")
        case .slabo: return tr("slabo", "weak")
        }
    }
    var short: String {
        switch self {
        case .cvrsto: return tr("čvrsto", "solid")
        case .greske: return tr("greške", "mistakes")
        case .slabo: return tr("slabo", "weak")
        }
    }
    var emoji: String {
        switch self {
        case .cvrsto: return "🌸"
        case .greske: return "🌼"
        case .slabo: return "🥀"
        }
    }
    /// Sort weight: weaker first
    var weight: Int {
        switch self {
        case .slabo: return 0
        case .greske: return 1
        case .cvrsto: return 2
        }
    }
    /// Share of a full cycle before the surah returns
    var factor: Double {
        switch self {
        case .cvrsto: return 1
        case .greske: return 0.55
        case .slabo: return 0.3
        }
    }
}

struct SurahState: Codable, Equatable {
    var status: SurahStatus = .ne
    var last: String? = nil
    var rating: Rating? = nil
    var count: Int = 0
    var learnedAt: String? = nil
    var partNext: Int = 1
    var upto: Int = 0
    var note: String = ""

    init() {}

    enum CodingKeys: String, CodingKey {
        case status, last, rating, count, learnedAt, partNext, upto, note
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = (try? c.decode(SurahStatus.self, forKey: .status)) ?? .ne
        last = try? c.decodeIfPresent(String.self, forKey: .last)
        rating = try? c.decodeIfPresent(Rating.self, forKey: .rating)
        count = Int((try? c.decodeIfPresent(Double.self, forKey: .count)) ?? 0)
        learnedAt = try? c.decodeIfPresent(String.self, forKey: .learnedAt)
        partNext = max(1, Int((try? c.decodeIfPresent(Double.self, forKey: .partNext)) ?? 1))
        upto = Int((try? c.decodeIfPresent(Double.self, forKey: .upto)) ?? 0)
        note = ((try? c.decodeIfPresent(String.self, forKey: .note)) ?? nil) ?? ""
    }
}

struct PlanItem: Codable, Equatable, Identifiable {
    var s: Int
    /// 0 when the surah is revised whole
    var part: Int = 0
    var parts: Int = 0
    var done: Rating? = nil

    var id: String { "\(s)-\(part)" }
}

struct Plan: Codable, Equatable {
    var date: String
    var items: [PlanItem]
}

struct NotifSettings: Codable, Equatable {
    var daily = true
    var time = "06:30"
    var late = true
    var evening = true
    var eveTime = "20:30"
}

enum BudgetUnit: String, Codable, CaseIterable, Identifiable {
    case pages, surahs, ayahs

    var id: String { rawValue }

    var label: String {
        switch self {
        case .pages: return tr("Stranice", "Pages")
        case .surahs: return tr("Sure", "Surahs")
        case .ayahs: return tr("Ajeti", "Ayahs")
        }
    }
    var defaultValue: Int {
        switch self {
        case .pages: return 10
        case .surahs: return 3
        case .ayahs: return 100
        }
    }
    var minValue: Int { self == .ayahs ? 5 : 1 }
    var maxValue: Int {
        switch self {
        case .pages: return 60
        case .surahs: return 40
        case .ayahs: return 1000
        }
    }
    var step: Int { self == .ayahs ? 5 : 1 }
    var quick: [Int] {
        switch self {
        case .pages: return [5, 10, 20, 40]
        case .surahs: return [1, 3, 5, 10]
        case .ayahs: return [20, 50, 100, 200]
        }
    }
    func quickLabel(_ v: Int) -> String {
        switch self {
        case .pages: return "\(v) " + tr("str.", "p.")
        case .surahs: return "\(v) \(BS.sura(Double(v)))"
        case .ayahs: return "\(v) " + tr("aj.", "ay.")
        }
    }
    /// "oko 12 stranica" / "about 12 pages". Callers shorten "oko"/"about" to "~" via `approx`.
    func amount(_ n: Double) -> String {
        switch self {
        case .pages: return BudgetUnit.about + "\(max(1, Int(n.rounded()))) \(BS.str(n))"
        case .surahs: return "\(Int(n.rounded())) \(BS.sura(n))"
        case .ayahs: return BudgetUnit.about + "\(max(1, Int(n.rounded()))) \(BS.ajet(n))"
        }
    }
    /// "~12 stranica"
    func approx(_ n: Double) -> String { amount(n).replacingOccurrences(of: BudgetUnit.about, with: "~") }
    static var about: String { tr("oko ", "about ") }
    func short(_ n: Int) -> String {
        switch self {
        case .pages: return "\(n) " + tr("str.", "p.")
        case .surahs: return "\(n) \(BS.sura(Double(n)))"
        case .ayahs: return "\(n) " + tr("aj.", "ay.")
        }
    }
    func perDay(_ v: Int) -> String {
        let per = tr(" dnevno", " a day")
        switch self {
        case .pages: return BS.str(Double(v)) + per
        case .surahs: return BS.sura(Double(v)) + per
        case .ayahs: return BS.ajet(Double(v)) + per
        }
    }
}

/// How the automatic plan walks through the juz you know.
enum RevisionOrder: String, Codable, CaseIterable, Identifiable {
    /// One juz after another, surahs in mushaf order.
    case sequential
    /// One surah from each known juz in turn.
    case mixed

    var id: String { rawValue }
    var title: String {
        switch self {
        case .sequential: return tr("Redom, džuz po džuz", "In order, juz by juz")
        case .mixed: return tr("Naizmjenično iz svih džuzova", "Mixed across all juz")
        }
    }
    var detail: String {
        switch self {
        case .sequential: return tr("Prvo cijeli jedan džuz, pa sljedeći.", "One whole juz first, then the next.")
        case .mixed: return tr("Svaki dan po jedna sura iz svakog džuza koji znaš.", "Each day, one surah from every juz you know.")
        }
    }
}

/// What a task you add yourself covers.
enum CustomMode: String, Codable, CaseIterable, Identifiable {
    case whole, ayah, page
    var id: String { rawValue }
    var label: String {
        switch self {
        case .whole: return tr("Cijela sura", "Whole surah")
        case .ayah: return tr("Ajeti", "Ayahs")
        case .page: return tr("Stranice", "Pages")
        }
    }
}

/// A revision task the user adds for a given day, on top of the automatic plan.
struct CustomTask: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    var s: Int
    var mode: CustomMode = .whole
    /// Ayah or page range (inclusive); ignored for `.whole`.
    var from: Int = 1
    var to: Int = 1
    var done: Rating? = nil

    init(s: Int, mode: CustomMode = .whole, from: Int = 1, to: Int = 1) {
        self.s = s; self.mode = mode; self.from = from; self.to = to
    }

    enum CodingKeys: String, CodingKey { case id, s, mode, from, to, done }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        s = min(114, max(1, Int((try? c.decode(Double.self, forKey: .s)) ?? 1)))
        mode = (try? c.decode(CustomMode.self, forKey: .mode)) ?? .whole
        from = Int((try? c.decode(Double.self, forKey: .from)) ?? 1)
        to = max(from, Int((try? c.decode(Double.self, forKey: .to)) ?? Double(from)))
        done = try? c.decodeIfPresent(Rating.self, forKey: .done)
    }

    /// Whether this task revises the whole surah (counts as a real revision for the scheduler).
    var coversWholeSurah: Bool {
        switch mode {
        case .whole: return true
        case .ayah: return from <= 1 && to >= Quran.ayahs[s - 1]
        case .page:
            let first = Int(floor(Quran.pos[s - 1])), last = max(first, Int(ceil(Quran.pos[s])) - 1)
            return from <= first && to >= last
        }
    }

    /// Length in mushaf pages.
    var pages: Double {
        let p = Quran.pages[s - 1], ay = Double(Quran.ayahs[s - 1])
        switch mode {
        case .whole: return p
        case .ayah: return max(0.2, p * Double(to - from + 1) / ay)
        case .page: return Double(max(1, to - from + 1))
        }
    }

    /// Number of ayahs covered (approximate for page ranges).
    var ayahs: Double {
        let ay = Double(Quran.ayahs[s - 1])
        switch mode {
        case .whole: return ay
        case .ayah: return Double(to - from + 1)
        case .page: return min(ay, ay * pages / Quran.pages[s - 1])
        }
    }

    /// Cost in the user's daily unit.
    func cost(_ unit: BudgetUnit) -> Double {
        switch unit {
        case .pages: return pages
        case .ayahs: return ayahs
        case .surahs: return coversWholeSurah ? 1 : min(1, ayahs / Double(Quran.ayahs[s - 1]))
        }
    }

    /// "ajeti 40–60" / "str. 7–9" / "cijela sura"
    var rangeText: String {
        switch mode {
        case .whole: return tr("cijela sura", "whole surah")
        case .ayah: return from == to ? tr("\(from). ajet", "ayah \(from)") : tr("ajeti \(from)–\(to)", "ayahs \(from)–\(to)")
        case .page: return from == to ? "\(BS.pg) \(from)" : "\(BS.pg) \(from)–\(to)"
        }
    }

    /// "El-Bekare, ajeti 40–60"
    var label: String {
        mode == .whole ? Quran.name(s) : "\(Quran.name(s)), \(rangeText)"
    }

    /// Mushaf pages the task spans, for the subtitle.
    var pageSpan: String {
        let a = Quran.pos[s - 1], len = Quran.pages[s - 1], ay = Double(Quran.ayahs[s - 1])
        switch mode {
        case .page: return from == to ? "\(BS.pg) \(from)" : "\(BS.pg) \(from)–\(to)"
        case .whole:
            let f = Int(floor(a)), t = max(f, Int(ceil(a + len)) - 1)
            return f == t ? "\(BS.pg) \(f)" : "\(BS.pg) \(f)–\(t)"
        case .ayah:
            let f = Int(floor(a + len * Double(from - 1) / ay))
            let t = max(f, Int(ceil(a + len * Double(to) / ay)) - 1)
            return f == t ? "\(BS.pg) \(f)" : "\(BS.pg) \(f)–\(t)"
        }
    }
}

/// Whole app state. The JSON shape matches the web version's backup (v: 2),
/// so a backup made in the browser can be restored here and vice versa.
struct AppState: Equatable {
    var v = 2
    var notif = NotifSettings()
    var su: [SurahState] = Array(repeating: SurahState(), count: 114)
    var budget = 10
    var bS: Int? = nil
    var bA: Int? = nil
    var unit: BudgetUnit = .pages
    var log: [String: [Int]] = [:]
    var plan: Plan? = nil
    var newNote = ""
    var updatedAt: Double = 0
    var lastBackup: String? = nil
    /// New installs revise across all known juz; older data keeps the original order.
    var order: RevisionOrder = .mixed
    /// Tasks the user added, keyed by day ("yyyy-MM-dd").
    var custom: [String: [CustomTask]] = [:]
}

extension AppState: Codable {
    enum CodingKeys: String, CodingKey {
        case v, notif, su, budget, bS, bA, unit, log, plan, newNote, updatedAt, lastBackup, order, custom
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let version = Int((try? c.decode(Double.self, forKey: .v)) ?? 0)
        guard version == 2 else {
            throw DecodingError.dataCorruptedError(forKey: .v, in: c, debugDescription: "Nepodržana verzija kopije")
        }
        self.init()
        if let n = try? c.decode(NotifSettings.self, forKey: .notif) { notif = n }
        let dict = try c.decode([String: SurahState].self, forKey: .su)
        for (k, val) in dict {
            if let i = Int(k), (1...114).contains(i) { su[i - 1] = val }
        }
        if let b = try? c.decode(Double.self, forKey: .budget) { budget = Int(b.rounded()) }
        if let b = try? c.decode(Double.self, forKey: .bS) { bS = Int(b.rounded()) }
        if let b = try? c.decode(Double.self, forKey: .bA) { bA = Int(b.rounded()) }
        if let u = try? c.decode(BudgetUnit.self, forKey: .unit) { unit = u }
        if let raw = try? c.decode([String: LenientInts].self, forKey: .log) { log = raw.mapValues { $0.values } }
        plan = try? c.decode(Plan.self, forKey: .plan)
        newNote = (try? c.decode(String.self, forKey: .newNote)) ?? ""
        updatedAt = (try? c.decode(Double.self, forKey: .updatedAt)) ?? 0
        lastBackup = try? c.decode(String.self, forKey: .lastBackup)
        order = (try? c.decode(RevisionOrder.self, forKey: .order)) ?? .sequential
        custom = (try? c.decode([String: [CustomTask]].self, forKey: .custom)) ?? [:]
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(v, forKey: .v)
        try c.encode(notif, forKey: .notif)
        var dict: [String: SurahState] = [:]
        for (i, s) in su.enumerated() { dict[String(i + 1)] = s }
        try c.encode(dict, forKey: .su)
        try c.encode(budget, forKey: .budget)
        try c.encodeIfPresent(bS, forKey: .bS)
        try c.encodeIfPresent(bA, forKey: .bA)
        try c.encode(unit, forKey: .unit)
        try c.encode(log, forKey: .log)
        try c.encodeIfPresent(plan, forKey: .plan)
        try c.encode(newNote, forKey: .newNote)
        try c.encode(updatedAt, forKey: .updatedAt)
        try c.encodeIfPresent(lastBackup, forKey: .lastBackup)
        try c.encode(order, forKey: .order)
        if !custom.isEmpty { try c.encode(custom, forKey: .custom) }
    }
}

/// Log entries migrated in the web app can contain "j" markers instead of surah numbers.
private struct LenientInts: Decodable {
    var values: [Int] = []
    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        while !c.isAtEnd {
            if let i = try? c.decode(Int.self) {
                values.append(i)
            } else if (try? c.decode(String.self)) != nil {
                values.append(0)
            } else if (try? c.decodeNil()) == true {
                continue
            } else {
                break
            }
        }
    }
}
