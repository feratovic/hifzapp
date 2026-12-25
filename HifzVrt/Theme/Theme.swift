import SwiftUI

// MARK: colors

struct RGB {
    var r: Double, g: Double, b: Double

    init(r: Double, g: Double, b: Double) {
        self.r = r; self.g = g; self.b = b
    }

    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        let v = UInt64(s, radix: 16) ?? 0
        r = Double((v >> 16) & 0xFF) / 255
        g = Double((v >> 8) & 0xFF) / 255
        b = Double(v & 0xFF) / 255
    }

    func mix(_ o: RGB, _ t: Double) -> RGB {
        RGB(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t)
    }

    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: 1) }
}

extension Color {
    init(hex: String) {
        let c = RGB(hex: hex)
        self.init(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: 1)
    }
}

func mixHex(_ a: String, _ b: String, _ t: Double) -> Color {
    RGB(hex: a).mix(RGB(hex: b), max(0, min(1, t))).color
}

// MARK: flowers

enum FlowerType: String, Codable, CaseIterable, Identifiable {
    case sakura, ruza, lala, lavanda, suncokret
    var id: String { rawValue }
    var info: FlowerInfo { FlowerInfo.all[self]! }
}

struct FlowerInfo {
    let bsName: String
    let enName: String
    let emoji: String
    var name: String { tr(bsName, enName) }
    let A: String, B: String, C: String, S: String
    let light: [String: String]
    let dark: [String: String]

    var a: Color { Color(hex: A) }
    var b: Color { Color(hex: B) }
    var c: Color { Color(hex: C) }
    var s: Color { Color(hex: S) }

    static let all: [FlowerType: FlowerInfo] = [
        .sakura: FlowerInfo(bsName: "Trešnjin cvijet", enName: "Cherry blossom", emoji: "🌸", A: "#F0A4B7", B: "#F8CAD5", C: "#F2C46D", S: "#EB8FA6",
            light: ["bg": "#FFF7F8", "bg2": "#FDECEF", "ink": "#55394A", "muted": "#A08595", "line": "#F4DDE3", "rose": "#EBA3B5", "roseDeep": "#C96E88", "roseSoft": "#FDE6EB"],
            dark: ["rose": "#F0A4B7", "roseDeep": "#F7BFCD", "roseSoft": "#563C4E"]),
        .ruza: FlowerInfo(bsName: "Ruža", enName: "Rose", emoji: "🌹", A: "#D9475F", B: "#F08A9C", C: "#8E2236", S: "#B8344C",
            light: ["bg": "#FFF6F6", "bg2": "#FBE6E8", "ink": "#4A2A31", "muted": "#9C7A80", "line": "#F2D6DA", "rose": "#D25A6E", "roseDeep": "#A8344B", "roseSoft": "#FBE1E5"],
            dark: ["rose": "#E57C8E", "roseDeep": "#F2A3B0", "roseSoft": "#4D2A33"]),
        .lala: FlowerInfo(bsName: "Lala", enName: "Tulip", emoji: "🌷", A: "#F2735A", B: "#FBB08F", C: "#F5C24A", S: "#D85A42",
            light: ["bg": "#FFF8F3", "bg2": "#FDECE2", "ink": "#4D3128", "muted": "#A0806F", "line": "#F4DCCD", "rose": "#EE8263", "roseDeep": "#C4553A", "roseSoft": "#FDE6DB"],
            dark: ["rose": "#F29A80", "roseDeep": "#F8BBA6", "roseSoft": "#4D3128"]),
        .lavanda: FlowerInfo(bsName: "Lavanda", enName: "Lavender", emoji: "🪻", A: "#9478CC", B: "#C4B2EA", C: "#F2D57A", S: "#7A5FB5",
            light: ["bg": "#FAF7FD", "bg2": "#F0EAF8", "ink": "#3E3352", "muted": "#8F84A3", "line": "#E5DCF1", "rose": "#9D86D1", "roseDeep": "#6E57A8", "roseSoft": "#EDE6FA"],
            dark: ["rose": "#B6A2E3", "roseDeep": "#CDBDF0", "roseSoft": "#3A3150"]),
        .suncokret: FlowerInfo(bsName: "Suncokret", enName: "Sunflower", emoji: "🌻", A: "#F4C02E", B: "#E8A317", C: "#6B4423", S: "#D99A12",
            light: ["bg": "#FFFBF0", "bg2": "#FBF1D6", "ink": "#4A3A1E", "muted": "#9E8C66", "line": "#F1E3BD", "rose": "#E3A82B", "roseDeep": "#A8741A", "roseSoft": "#FCF0CF"],
            dark: ["rose": "#EBC060", "roseDeep": "#F2D38A", "roseSoft": "#4A3D22"])
    ]
}

// MARK: palette (the web app's CSS variables)

struct Palette {
    var flower: FlowerType = .sakura
    var dark = false
    var bg = Color(hex: "#FFF7F8")
    var bg2 = Color(hex: "#FDECEF")
    var card = Color.white
    var ink = Color(hex: "#55394A")
    var muted = Color(hex: "#A08595")
    var line = Color(hex: "#F4DDE3")
    var rose = Color(hex: "#EBA3B5")
    var roseDeep = Color(hex: "#C96E88")
    var roseSoft = Color(hex: "#FDE6EB")
    var sage = Color(hex: "#9DBB97")
    var sageDeep = Color(hex: "#6A9068")
    var sageSoft = Color(hex: "#EAF3E6")
    var gold = Color(hex: "#D1A659")
    var goldSoft = Color(hex: "#FBF0DA")
    var wilt = Color(hex: "#D4B5A6")
    var stem = Color(hex: "#9DBB97")

    /// Text color on top of `roseDeep`
    var onAccent: Color { dark ? Color(hex: "#2B2030") : .white }

    static func make(_ f: FlowerType, dark: Bool) -> Palette {
        var p = Palette()
        p.flower = f
        p.dark = dark
        if dark {
            p.bg = Color(hex: "#2B2030"); p.bg2 = Color(hex: "#352839"); p.card = Color(hex: "#3B2D3F")
            p.ink = Color(hex: "#FBEFF3"); p.muted = Color(hex: "#D2B7C4"); p.line = Color(hex: "#4E3C52")
            p.sage = Color(hex: "#B3D1AC"); p.sageDeep = Color(hex: "#C8E2C1"); p.sageSoft = Color(hex: "#3A4738")
            p.gold = Color(hex: "#EBC98A"); p.goldSoft = Color(hex: "#54452D"); p.wilt = Color(hex: "#AE9184")
            p.stem = Color(hex: "#A3C29D")
        }
        p.apply(dark ? f.info.dark : f.info.light)
        return p
    }

    private mutating func apply(_ d: [String: String]) {
        if let v = d["bg"] { bg = Color(hex: v) }
        if let v = d["bg2"] { bg2 = Color(hex: v) }
        if let v = d["ink"] { ink = Color(hex: v) }
        if let v = d["muted"] { muted = Color(hex: v) }
        if let v = d["line"] { line = Color(hex: v) }
        if let v = d["rose"] { rose = Color(hex: v) }
        if let v = d["roseDeep"] { roseDeep = Color(hex: v) }
        if let v = d["roseSoft"] { roseSoft = Color(hex: v) }
    }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette()
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

// MARK: shared styling

extension Font {
    static func serif(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

struct CardBackground: ViewModifier {
    @Environment(\.palette) private var pal
    var radius: CGFloat = 20

    func body(content: Content) -> some View {
        content.background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(pal.card)
                .shadow(color: pal.dark ? .black.opacity(0.22) : pal.roseDeep.opacity(0.10), radius: 12, y: 6)
        )
    }
}

extension View {
    func card(_ radius: CGFloat = 20) -> some View { modifier(CardBackground(radius: radius)) }
}

struct FilledButtonStyle: ButtonStyle {
    @Environment(\.palette) private var pal
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.bold))
            .foregroundStyle(pal.onAccent)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(pal.roseDeep))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25), value: configuration.isPressed)
    }
}
