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

/// Bosnian words and plural forms.
enum BS {
    static let months = ["januara","februara","marta","aprila","maja","juna","jula","augusta","septembra","oktobra","novembra","decembra"]
    static let weekdays = ["Nedjelja","Ponedjeljak","Utorak","Srijeda","Četvrtak","Petak","Subota"]

    static func few(_ n: Int) -> Bool { n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14) }
    static func one(_ n: Int) -> Bool { n % 10 == 1 && n % 100 != 11 }

    static func dana(_ n: Int) -> String { one(n) ? "dan" : "dana" }
    static func str(_ x: Double) -> String {
        let n = Int(x.rounded())
        if one(n) { return "stranica" }
        return few(n) ? "stranice" : "stranica"
    }
    static func sura(_ x: Double) -> String { few(Int(x.rounded())) ? "sure" : "sura" }
    static func ajet(_ x: Double) -> String { one(Int(x.rounded())) ? "ajet" : "ajeta" }

    static func niceDate(_ s: String) -> String {
        "\(weekdays[Day.weekday(s)].lowercased()), \(Day.dayOfMonth(s)). \(months[Day.month(s)])"
    }

    /// "Merjem" -> "Merjemin", "Amina" -> "Aminin"
    static func possessive(_ name: String) -> String {
        let n = name.trimmingCharacters(in: .whitespaces)
        if n.isEmpty { return "" }
        if n.lowercased().hasSuffix("a") { return String(n.dropLast()) + "in" }
        return n + "in"
    }
}
