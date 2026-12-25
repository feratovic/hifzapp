import Foundation

/// Calendar days are stored as "yyyy-MM-dd" strings (same as the web version),
/// so backups stay compatible and day math is independent of the device clock zone.
enum Day {
    static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    static func key(_ date: Date, tz: TimeZone) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz
        return key(date, calendar: c)
    }

    static func key(_ date: Date, calendar: Calendar) -> String {
        let d = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", d.year ?? 2000, d.month ?? 1, d.day ?? 1)
    }

    static func parts(_ s: String) -> (y: Int, m: Int, d: Int) {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return (2000, 1, 1) }
        return (p[0], p[1], p[2])
    }

    static func date(_ s: String) -> Date {
        let p = parts(s)
        return utc.date(from: DateComponents(year: p.y, month: p.m, day: p.d, hour: 12)) ?? Date()
    }

    static func add(_ s: String, _ n: Int) -> String {
        let base = date(s)
        return key(utc.date(byAdding: .day, value: n, to: base) ?? base, calendar: utc)
    }

    static func between(_ a: String, _ b: String) -> Int {
        Int((date(b).timeIntervalSince(date(a)) / 86400).rounded())
    }

    /// 0 = Sunday … 6 = Saturday
    static func weekday(_ s: String) -> Int { utc.component(.weekday, from: date(s)) - 1 }
    static func dayOfMonth(_ s: String) -> Int { parts(s).d }
    /// 0-based month
    static func month(_ s: String) -> Int { parts(s).m - 1 }
}

// MARK: app language

/// The language the app is shown in. Picked in Settings (and on the first screen),
/// independent of the phone's language.
enum AppLanguage: String, CaseIterable, Identifiable {
    case bs, en
    var id: String { rawValue }
    /// Each language is named in itself.
    var label: String { self == .bs ? "Bosanski" : "English" }
}

enum Lang {
    /// Set by `Store` whenever the language changes; read while views render.
    static var current: AppLanguage = .bs
    static var isEN: Bool { current == .en }
    static var locale: Locale { Locale(identifier: isEN ? "en_GB" : "bs_BA") }

    /// Default for a fresh install: Bosnian for BCS phones, English otherwise.
    static var deviceDefault: AppLanguage {
        let code = (Locale.preferredLanguages.first ?? "bs").lowercased()
        return ["bs", "hr", "sr", "sh", "cnr"].contains(where: { code.hasPrefix($0) }) ? .bs : .en
    }
}

/// Picks the Bosnian or English text for the current language.
func tr(_ bs: String, _ en: String) -> String { Lang.isEN ? en : bs }

/// Words, dates and plural forms in the current language (Bosnian or English).
enum BS {
    private static let monthsBS = ["januara","februara","marta","aprila","maja","juna","jula","augusta","septembra","oktobra","novembra","decembra"]
    private static let monthsEN = ["January","February","March","April","May","June","July","August","September","October","November","December"]
    private static let weekdaysBS = ["Nedjelja","Ponedjeljak","Utorak","Srijeda","Četvrtak","Petak","Subota"]
    private static let weekdaysEN = ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]

    static var months: [String] { Lang.isEN ? monthsEN : monthsBS }
    static var weekdays: [String] { Lang.isEN ? weekdaysEN : weekdaysBS }
    /// Two- or three-letter weekday labels for calendar headers, Monday first.
    static var weekHeader: [String] { Lang.isEN ? ["M", "T", "W", "T", "F", "S", "S"] : ["P", "U", "S", "Č", "P", "S", "N"] }

    static func few(_ n: Int) -> Bool { n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14) }
    static func one(_ n: Int) -> Bool { n % 10 == 1 && n % 100 != 11 }

    static func dana(_ n: Int) -> String {
        if Lang.isEN { return n == 1 ? "day" : "days" }
        return one(n) ? "dan" : "dana"
    }
    static func str(_ x: Double) -> String {
        let n = Int(x.rounded())
        if Lang.isEN { return n == 1 ? "page" : "pages" }
        if one(n) { return "stranica" }
        return few(n) ? "stranice" : "stranica"
    }
    static func sura(_ x: Double) -> String {
        let n = Int(x.rounded())
        if Lang.isEN { return n == 1 ? "surah" : "surahs" }
        return few(n) ? "sure" : "sura"
    }
    static func ajet(_ x: Double) -> String {
        let n = Int(x.rounded())
        if Lang.isEN { return n == 1 ? "ayah" : "ayahs" }
        return one(n) ? "ajet" : "ajeta"
    }

    /// "petak, 25. decembra" / "Friday, 25 December"
    static func niceDate(_ s: String) -> String {
        if Lang.isEN { return "\(weekdays[Day.weekday(s)]), \(Day.dayOfMonth(s)) \(months[Day.month(s)])" }
        return "\(weekdays[Day.weekday(s)].lowercased()), \(Day.dayOfMonth(s)). \(months[Day.month(s)])"
    }

    /// "Fri, 25 Dec" / "pet, 25. dec"
    static func shortDate(_ s: String) -> String {
        let wd = String(weekdays[Day.weekday(s)].prefix(3))
        let m = String(months[Day.month(s)].prefix(3))
        return Lang.isEN ? "\(wd), \(Day.dayOfMonth(s)) \(m)" : "\(wd.lowercased()), \(Day.dayOfMonth(s)). \(m)"
    }

    /// Short month after a day number: "dec." / "Dec"
    static func shortMonth(_ s: String) -> String {
        let m = String(months[Day.month(s)].prefix(3))
        return Lang.isEN ? m : m + "."
    }

    /// "Merjem" -> "Merjemin", "Amina" -> "Aminin"; English: "Merjem's"
    static func possessive(_ name: String) -> String {
        let n = name.trimmingCharacters(in: .whitespaces)
        if n.isEmpty { return "" }
        if Lang.isEN { return n.lowercased().hasSuffix("s") ? n + "’" : n + "’s" }
        if n.lowercased().hasSuffix("a") { return String(n.dropLast()) + "in" }
        return n + "in"
    }

    /// "3. džuz" / "Juz 3"
    static func juz(_ j: Int) -> String { Lang.isEN ? "Juz \(j)" : "\(j). džuz" }
    /// "67. sura" / "Surah 67"
    static func surahNo(_ n: Int) -> String { Lang.isEN ? "Surah \(n)" : "\(n). sura" }
    /// Page prefix: "str." / "p."
    static var pg: String { Lang.isEN ? "p." : "str." }
}
