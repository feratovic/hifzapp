import SwiftUI

// MARK: seasonal phases (driven only by the date)

enum SeasonBase { case spring, summer, autumn, winter }
enum FallType { case snow, glint, drip, blossom, mote, leaf }

struct PhaseCfg {
    var base: SeasonBase
    var label: String
    var cover: (Double) -> Double = { _ in 0 }
    var fall: FallType
    var count: Int
    var size: ClosedRange<Double> = 3...5
    var canopy: Double = 0
    var sky: [String]? = nil
    var sunK: Double? = nil
    var cloud: String? = nil
    var ice = false
    var buds = false
    var puddles = false
    var grass: String? = nil
    var mid: [String]? = nil
    var near: [String]? = nil
    var fg: [String]? = nil
    var fog = false
}

struct Phase {
    let key: String
    let t: Double
    let cfg: PhaseCfg
    let cover: Double
    var label: String { Lang.isEN ? (Season.labelsEN[key] ?? cfg.label) : cfg.label }
}

struct TimeOfDay {
    var key: String
    var name: String
    var emoji: String
    /// Name in the current app language.
    var title: String { Lang.isEN ? (Season.todEN[key] ?? name) : name }
    var sky: [String]? = nil
    var tint: (String, Double)? = nil
    var cloud: String? = nil
    var stars: Double = 0
    var sunC: String? = nil
    var sun: CGPoint? = nil
    var moon: CGPoint? = nil
}

enum Season {
    static let phases: [(Int, String)] = [
        (101, "duboka"), (201, "led"), (221, "topi"), (311, "ranoP"), (411, "cvat"), (516, "kasnoP"),
        (601, "ljeto"), (716, "kasnoL"), (901, "ranaJ"), (1001, "jesen"), (1111, "kasnaJ"), (1201, "ranaZ"), (1221, "duboka")
    ]

    static let cfg: [String: PhaseCfg] = [
        "ranaZ": PhaseCfg(base: .winter, label: "❄️ Prvi snijeg", cover: { 0.3 + 0.45 * $0 }, fall: .snow, count: 9, size: 2.5...4.5, cloud: "#E3E8EE"),
        "duboka": PhaseCfg(base: .winter, label: "❄️ Duboka zima", cover: { _ in 1 }, fall: .snow, count: 30, size: 3.5...8,
                           sky: ["#97A7B9", "#C5CFDA", "#E3E8EE"], sunK: 0.5, cloud: "#D9DFE6"),
        "led": PhaseCfg(base: .winter, label: "🧊 Led", cover: { _ in 1 }, fall: .glint, count: 9,
                        sky: ["#79A3CC", "#C4D9EC", "#EEF4FA"], ice: true),
        "topi": PhaseCfg(base: .spring, label: "💧 Otopljavanje", cover: { 0.75 * (1 - $0) + 0.05 }, fall: .drip, count: 10,
                         sky: ["#9DBBD6", "#D3E0EA", "#EEF0EE"], buds: true, puddles: true, grass: "#7E9B5E",
                         mid: ["#9DB585", "#86A06E"], near: ["#93B474", "#7B9C5E"]),
        "ranoP": PhaseCfg(base: .spring, label: "🌱 Rano proljeće", fall: .blossom, count: 6, canopy: 0.5,
                          fg: ["#A8CF7E", "#BFDD94", "#F4C1CF", "#9CC873", "#FFFFFF"]),
        "cvat": PhaseCfg(base: .spring, label: "🌸 Puni cvat", fall: .blossom, count: 16, canopy: 1),
        "kasnoP": PhaseCfg(base: .spring, label: "🌿 Kasno proljeće", fall: .blossom, count: 4, canopy: 1,
                           fg: ["#6FA85A", "#86B86B", "#5E9A4F", "#F3C2CF"]),
        "ljeto": PhaseCfg(base: .summer, label: "☀️ Ljeto", fall: .mote, count: 10, canopy: 1),
        "kasnoL": PhaseCfg(base: .summer, label: "🌾 Kasno ljeto", fall: .mote, count: 10, canopy: 1,
                           sky: ["#78ACD8", "#C2DAEA", "#F3EBD8"], grass: "#9A8F3E", mid: ["#A9B262", "#8E9A4E"],
                           near: ["#BDBF6E", "#A3A858"], fg: ["#4C7F3A", "#6A9445", "#9AA448", "#5E8A40"]),
        "ranaJ": PhaseCfg(base: .autumn, label: "🍂 Rana jesen", fall: .leaf, count: 6, canopy: 1,
                          mid: ["#ABA85A", "#958F4A"], near: ["#A9A15A", "#90864A"], fg: ["#9CB44E", "#D9B13F", "#C98A3A", "#7FA24A"]),
        "jesen": PhaseCfg(base: .autumn, label: "🍁 Puna jesen", fall: .leaf, count: 16, canopy: 1),
        "kasnaJ": PhaseCfg(base: .autumn, label: "🍂 Kasna jesen", fall: .leaf, count: 7, canopy: 0.28,
                           sky: ["#95A0AC", "#C8C6C3", "#DED6CC"], sunK: 0.6, cloud: "#E6E2DD",
                           fg: ["#9C6A3A", "#B5793E", "#7E5A3A"], fog: true)
    ]

    static func phase(at now: Date, tz: TimeZone, southern: Bool) -> Phase {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        var d = now
        if southern { d = cal.date(byAdding: .month, value: 6, to: d) ?? d }
        let c = cal.dateComponents([.year, .month, .day], from: d)
        let md = (c.month ?? 1) * 100 + (c.day ?? 1)
        var i = phases.count - 1
        while i > 0 && phases[i].0 > md { i -= 1 }
        let y = c.year ?? 2026
        let ref = d
        func mk(_ mmdd: Int, _ yy: Int) -> Date {
            cal.date(from: DateComponents(year: yy, month: mmdd / 100, day: mmdd % 100)) ?? ref
        }
        let start = mk(phases[i].0, y)
        let next = i < phases.count - 1 ? mk(phases[i + 1].0, y) : mk(101, y + 1)
        let span = max(1, next.timeIntervalSince(start))
        let t = max(0, min(1, d.timeIntervalSince(start) / span))
        let conf = cfg[phases[i].1]!
        return Phase(key: phases[i].1, t: t, cfg: conf, cover: conf.cover(t))
    }

    // MARK: time of day — real sunrise/sunset for the chosen place

    static let todTable: [String: TimeOfDay] = [
        "noc": TimeOfDay(key: "noc", name: "Noć", emoji: "🌙", sky: ["#141B36", "#26305A", "#3E4572"], tint: ("#0B1030", 0.5), cloud: "#4A5170", stars: 1),
        "zora": TimeOfDay(key: "zora", name: "Zora", emoji: "🌌", sky: ["#2B3768", "#7E6A9C", "#E5A9A6"], tint: ("#2A2550", 0.32), cloud: "#9C8BB0", stars: 0.5),
        "izlazak": TimeOfDay(key: "izlazak", name: "Izlazak sunca", emoji: "🌅", sky: ["#6E8FC4", "#F2B9A2", "#FFD9A8"], tint: ("#E79A6A", 0.1), cloud: "#FBD9CF", sunC: "#FFD08A"),
        "jutro": TimeOfDay(key: "jutro", name: "Jutro", emoji: "🌤️"),
        "podne": TimeOfDay(key: "podne", name: "Podne", emoji: "☀️"),
        "popodne": TimeOfDay(key: "popodne", name: "Popodne", emoji: "🌤️", tint: ("#F2B66A", 0.05)),
        "zalazak": TimeOfDay(key: "zalazak", name: "Zalazak sunca", emoji: "🌇", sky: ["#5B6AA6", "#EE9C7A", "#FFCF8E"], tint: ("#E4703A", 0.14), cloud: "#F6B49A", sunC: "#FFB067"),
        "sumrak": TimeOfDay(key: "sumrak", name: "Sumrak", emoji: "🌆", sky: ["#252C58", "#6A4F86", "#D9826E"], tint: ("#2A1D46", 0.36), cloud: "#7D6690", stars: 0.4)
    ]

    static let coords: [String: (Double, Double)] = [
        "Europe/Podgorica": (42.44, 19.26), "Europe/Sarajevo": (43.86, 18.41), "Europe/Belgrade": (44.79, 20.45),
        "Europe/Zagreb": (45.81, 15.98), "Europe/Skopje": (42.0, 21.43), "Europe/Tirane": (41.33, 19.82),
        "Europe/Istanbul": (41.01, 28.98), "Europe/Vienna": (48.21, 16.37), "Europe/Berlin": (52.52, 13.4),
        "Europe/Zurich": (47.37, 8.54), "Europe/Stockholm": (59.33, 18.07), "Europe/Paris": (48.86, 2.35),
        "Europe/London": (51.51, -0.13), "Asia/Riyadh": (21.42, 39.83), "Asia/Dubai": (25.2, 55.27),
        "Asia/Qatar": (25.29, 51.53), "Asia/Kuala_Lumpur": (3.14, 101.69), "Asia/Makassar": (-8.65, 115.22),
        "Indian/Maldives": (4.17, 73.51), "America/New_York": (40.71, -74.0), "America/Chicago": (41.88, -87.63),
        "America/Los_Angeles": (34.05, -118.24), "America/Toronto": (43.65, -79.38), "Australia/Sydney": (-33.87, 151.21)
    ]

    static func sunTimes(now: Date, tz: TimeZone, southern: Bool) -> (sr: Double, ss: Double, noon: Double, now: Double) {
        let off = Double(tz.secondsFromGMT(for: now)) / 60
        let id = tz.identifier
        let fallbackLat: Double = id.hasPrefix("Europe/") ? 44 : (southern ? -30 : 30)
        let c = coords[id] ?? (fallbackLat, off / 4)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let N = Double(cal.ordinality(of: .day, in: .year, for: now) ?? 1)
        let g: Double = 2 * Double.pi / 365 * (N - 1)
        let rad: Double = Double.pi / 180
        let e1: Double = 0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g)
        let e2: Double = -0.014615 * cos(2 * g) - 0.040849 * sin(2 * g)
        let eq: Double = 229.18 * (e1 + e2)
        let d1: Double = 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g)
        let d2: Double = -0.006758 * cos(2 * g) + 0.000907 * sin(2 * g)
        let d3: Double = -0.002697 * cos(3 * g) + 0.00148 * sin(3 * g)
        let dec: Double = d1 + d2 + d3
        let lat: Double = c.0 * rad
        var x: Double = cos(90.833 * rad) / (cos(lat) * cos(dec)) - tan(lat) * tan(dec)
        x = max(-1, min(1, x))
        let ha: Double = acos(x) / rad
        let sr: Double = 720 - 4 * (c.1 + ha) - eq + off
        let ss: Double = 720 - 4 * (c.1 - ha) - eq + off
        let hm = cal.dateComponents([.hour, .minute], from: now)
        let m = Double((hm.hour ?? 12) * 60 + (hm.minute ?? 0))
        return (sr, ss, (sr + ss) / 2, m)
    }

    static func timeOfDay(now: Date, tz: TimeZone, southern: Bool) -> TimeOfDay {
        let t = sunTimes(now: now, tz: tz, southern: southern)
        let m = t.now
        let k: String
        if m < t.sr - 75 || m > t.ss + 70 { k = "noc" }
        else if m < t.sr - 15 { k = "zora" }
        else if m < t.sr + 55 { k = "izlazak" }
        else if m < t.noon - 90 { k = "jutro" }
        else if m <= t.noon + 90 { k = "podne" }
        else if m < t.ss - 75 { k = "popodne" }
        else if m <= t.ss + 10 { k = "zalazak" }
        else { k = "sumrak" }
        var o = todTable[k]!
        let day = max(0, min(1, (m - t.sr) / max(1, t.ss - t.sr)))
        if m >= t.sr - 20 && m <= t.ss + 20 {
            let arc = sin(day * Double.pi) * 126
            o.sun = CGPoint(x: 30 + day * 340, y: 168 - arc)
        }
        if k == "noc" || k == "sumrak" || k == "zora" {
            let len = max(1, 1440 - (t.ss - t.sr))
            let q = (m - t.ss + 1440).truncatingRemainder(dividingBy: 1440) / len
            let qc = max(0, min(1, q))
            o.moon = CGPoint(x: 40 + q * 320, y: 150 - sin(qc * Double.pi) * 110)
        }
        return o
    }

    // MARK: places

    static let southPattern = "^(Australia/|Antarctica/|Pacific/(Auckland|Chatham|Fiji|Tongatapu|Apia|Noumea|Efate)|America/(Argentina|Santiago|Sao_Paulo|Montevideo|Asuncion|La_Paz|Lima|Bahia|Recife|Fortaleza|Belem|Maceio|Cuiaba|Campo_Grande|Porto_Velho|Manaus|Punta_Arenas)|Africa/(Johannesburg|Maputo|Harare|Lusaka|Windhoek|Gaborone|Maseru|Mbabane|Blantyre|Lubumbashi|Dar_es_Salaam|Antananarivo)|Indian/(Mauritius|Reunion|Antananarivo)|Atlantic/Stanley)"

    static func isSouthern(_ tzID: String) -> Bool {
        tzID.range(of: southPattern, options: .regularExpression) != nil
    }

    static let labelsEN: [String: String] = [
        "ranaZ": "❄️ First snow", "duboka": "❄️ Deep winter", "led": "🧊 Ice", "topi": "💧 Thaw",
        "ranoP": "🌱 Early spring", "cvat": "🌸 Full bloom", "kasnoP": "🌿 Late spring", "ljeto": "☀️ Summer",
        "kasnoL": "🌾 Late summer", "ranaJ": "🍂 Early autumn", "jesen": "🍁 Full autumn", "kasnaJ": "🍂 Late autumn"
    ]

    static let todEN: [String: String] = [
        "noc": "Night", "zora": "Dawn", "izlazak": "Sunrise", "jutro": "Morning",
        "podne": "Noon", "popodne": "Afternoon", "zalazak": "Sunset", "sumrak": "Dusk"
    ]

    /// Cities offered for the time zone, named in the current language.
    static var places: [(String, String)] { Lang.isEN ? placesEN : placesBS }

    static let placesEN: [(String, String)] = [
        ("Europe/Podgorica", "Podgorica, Montenegro"), ("Europe/Sarajevo", "Sarajevo, Bosnia and Herzegovina"), ("Europe/Belgrade", "Belgrade, Serbia"),
        ("Europe/Zagreb", "Zagreb, Croatia"), ("Europe/Skopje", "Skopje, North Macedonia"), ("Europe/Tirane", "Tirana, Albania"),
        ("Europe/Istanbul", "Istanbul, Türkiye"), ("Europe/Vienna", "Vienna, Austria"), ("Europe/Berlin", "Berlin, Germany"),
        ("Europe/Zurich", "Zurich, Switzerland"), ("Europe/Stockholm", "Stockholm, Sweden"), ("Europe/Paris", "Paris, France"),
        ("Europe/London", "London, UK"), ("Asia/Riyadh", "Riyadh / Makkah, Saudi Arabia"), ("Asia/Dubai", "Dubai, UAE"),
        ("Asia/Qatar", "Doha, Qatar"), ("Asia/Kuala_Lumpur", "Kuala Lumpur, Malaysia"), ("Asia/Makassar", "Bali, Indonesia"),
        ("Indian/Maldives", "Malé, Maldives"), ("America/New_York", "New York, USA"), ("America/Chicago", "Chicago, USA"),
        ("America/Los_Angeles", "Los Angeles, USA"), ("America/Toronto", "Toronto, Canada"), ("Australia/Sydney", "Sydney, Australia")
    ]

    static let placesBS: [(String, String)] = [
        ("Europe/Podgorica", "Podgorica, Crna Gora"), ("Europe/Sarajevo", "Sarajevo, BiH"), ("Europe/Belgrade", "Beograd, Srbija"),
        ("Europe/Zagreb", "Zagreb, Hrvatska"), ("Europe/Skopje", "Skoplje, S. Makedonija"), ("Europe/Tirane", "Tirana, Albanija"),
        ("Europe/Istanbul", "Istanbul, Turska"), ("Europe/Vienna", "Beč, Austrija"), ("Europe/Berlin", "Berlin, Njemačka"),
        ("Europe/Zurich", "Cirih, Švicarska"), ("Europe/Stockholm", "Stockholm, Švedska"), ("Europe/Paris", "Pariz, Francuska"),
        ("Europe/London", "London, UK"), ("Asia/Riyadh", "Rijad / Mekka, S. Arabija"), ("Asia/Dubai", "Dubai, UAE"),
        ("Asia/Qatar", "Doha, Katar"), ("Asia/Kuala_Lumpur", "Kuala Lumpur, Malezija"), ("Asia/Makassar", "Bali, Indonezija"),
        ("Indian/Maldives", "Male, Maldivi"), ("America/New_York", "New York, SAD"), ("America/Chicago", "Chicago, SAD"),
        ("America/Los_Angeles", "Los Angeles, SAD"), ("America/Toronto", "Toronto, Kanada"), ("Australia/Sydney", "Sydney, Australija")
    ]
}
