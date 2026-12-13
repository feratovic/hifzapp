import Foundation

enum SurahStatus: String, Codable {
    case ne, uci, naucen
}

enum Rating: String, Codable, CaseIterable {
    case cvrsto, greske, slabo

    /// Full label ("uz par grešaka")
    var label: String {
        switch self {
        case .cvrsto: return "čvrsto"
        case .greske: return "uz par grešaka"
        case .slabo: return "slabo"
        }
    }
    var short: String {
        switch self {
        case .cvrsto: return "čvrsto"
        case .greske: return "greške"
        case .slabo: return "slabo"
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
        case .pages: return "Stranice"
        case .surahs: return "Sure"
        case .ayahs: return "Ajeti"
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
        case .pages: return "\(v) str."
        case .surahs: return "\(v) \(BS.sura(Double(v)))"
        case .ayahs: return "\(v) aj."
        }
    }
    /// "oko 12 stranica"
    func amount(_ n: Double) -> String {
        switch self {
        case .pages: return "oko \(max(1, Int(n.rounded()))) \(BS.str(n))"
        case .surahs: return "\(Int(n.rounded())) \(BS.sura(n))"
        case .ayahs: return "oko \(max(1, Int(n.rounded()))) \(BS.ajet(n))"
        }
    }
    func short(_ n: Int) -> String {
        switch self {
        case .pages: return "\(n) str."
        case .surahs: return "\(n) \(BS.sura(Double(n)))"
        case .ayahs: return "\(n) aj."
        }
    }
    func perDay(_ v: Int) -> String {
        switch self {
        case .pages: return BS.str(Double(v)) + " dnevno"
        case .surahs: return BS.sura(Double(v)) + " dnevno"
        case .ayahs: return BS.ajet(Double(v)) + " dnevno"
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
}

extension AppState: Codable {
    enum CodingKeys: String, CodingKey {
        case v, notif, su, budget, bS, bA, unit, log, plan, newNote, updatedAt, lastBackup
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
