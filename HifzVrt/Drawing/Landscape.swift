import SwiftUI

/// Deterministic pseudo-random numbers so the scene looks the same on every redraw.
struct LCG {
    var seed: Int
    mutating func next() -> CGFloat {
        seed = (seed * 16807) % 2147483647
        return CGFloat(seed) / 2147483647
    }
}

struct ScenePalette {
    var sky: [String]
    var sun: (x: CGFloat, y: CGFloat, r: CGFloat, c: String, a: Double)
    var far: [String]
    var cap: CGFloat
    var mid: [String]
    var near: [String]
    var trees: [String]
    var grass: String
    var fg: [String]
    var baseFg: [String]
    var cloud: String
}

/// The seasonal landscape behind the plant, drawn in a 400 × 250 space
/// and scaled to fill (like SVG "xMidYMax slice").
enum Landscape {
    static func base(_ b: SeasonBase) -> ScenePalette {
        switch b {
        case .spring:
            let fg = ["#F3B3C5", "#F8CFDA", "#FFFFFF", "#E99AB0"]
            return ScenePalette(sky: ["#8EC1EA", "#CFE5F5", "#FBE4E8"], sun: (300, 62, 15, "#FFF6D2", 0.55), far: ["#9FB4CE", "#C8D5E5"], cap: 0.35,
                                mid: ["#A9CB8E", "#8DB673"], near: ["#9CCB7A", "#7FB15F"], trees: ["#6E9F5C", "#86B26C", "#F2B8C8", "#F7D3DD"],
                                grass: "#6A9C52", fg: fg, baseFg: fg, cloud: "#FFFFFF")
        case .summer:
            let fg = ["#4C8A3F", "#5E9C4C", "#3E7434", "#71AD5B"]
            return ScenePalette(sky: ["#4E9CDB", "#9ACCF0", "#E2F1FA"], sun: (96, 48, 19, "#FFF8DC", 0.8), far: ["#7E9DB8", "#A9C1D3"], cap: 0,
                                mid: ["#7CAF5E", "#5F9548"], near: ["#78B45A", "#5E9A44"], trees: ["#3F7A3A", "#4E8C43", "#5E9A4F", "#6FA85A"],
                                grass: "#4D8A3B", fg: fg, baseFg: fg, cloud: "#FFFFFF")
        case .autumn:
            let fg = ["#E07A3F", "#D95A2B", "#EDB246", "#C4552F"]
            return ScenePalette(sky: ["#6F9CC3", "#D9C3A8", "#F4D2AE"], sun: (312, 112, 17, "#FFD9A3", 0.7), far: ["#8C8DA5", "#B3ABB4"], cap: 0,
                                mid: ["#C89150", "#B07A3E"], near: ["#B98A4E", "#9E7340"], trees: ["#D9782F", "#C4552F", "#E3B13F", "#8E6A3A"],
                                grass: "#9A7A46", fg: fg, baseFg: fg, cloud: "#F7EDE4")
        case .winter:
            let fg = ["#4C8A3F"]
            return ScenePalette(sky: ["#8FA9C4", "#CCD9E6", "#EEF2F7"], sun: (290, 86, 13, "#FFFFFF", 0.6), far: ["#93A4B8", "#B9C6D4"], cap: 0.75,
                                mid: ["#B9C7B0", "#A6B59C"], near: ["#A9B79A", "#93A285"], trees: ["#2F4C42", "#3A5A4D", "#4A6A5C", "#2F4C42"],
                                grass: "#7F8F6A", fg: fg, baseFg: fg, cloud: "#E8EDF3")
        }
    }

    static func resolve(_ ph: Phase, _ td: TimeOfDay) -> ScenePalette {
        var P = base(ph.cfg.base)
        if let v = ph.cfg.sky { P.sky = v }
        if let v = ph.cfg.mid { P.mid = v }
        if let v = ph.cfg.near { P.near = v }
        if let v = ph.cfg.grass { P.grass = v }
        if let v = ph.cfg.fg { P.fg = v }
        if let v = ph.cfg.cloud { P.cloud = v }
        if let v = td.sky { P.sky = v }
        if let v = td.cloud { P.cloud = v }
        if let s = td.sun { P.sun.x = s.x; P.sun.y = s.y }
        if let c = td.sunC { P.sun.c = c }
        return P
    }

    static func fit(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let s = max(size.width / 400, size.height / 250)
        ctx.translateBy(x: (size.width - 400 * s) / 2, y: size.height - 250 * s)
        ctx.scaleBy(x: s, y: s)
    }

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func vgrad(_ a: Color, _ b: Color, _ y0: CGFloat, _ y1: CGFloat) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: [a, b]), startPoint: pt(0, y0), endPoint: pt(0, y1))
    }

    // MARK: sky, sun, moon, stars

    static func drawSky(_ ctx: GraphicsContext, _ P: ScenePalette, _ ph: Phase, _ td: TimeOfDay) {
        let full = Path(CGRect(x: 0, y: 0, width: 400, height: 250))
        let g = Gradient(stops: [
            .init(color: Color(hex: P.sky[0]), location: 0),
            .init(color: Color(hex: P.sky[1]), location: 0.6),
            .init(color: Color(hex: P.sky[2]), location: 1)
        ])
        ctx.fill(full, with: .linearGradient(g, startPoint: .zero, endPoint: pt(0, 250)))

        if td.stars > 0 {
            var q = LCG(seed: 11)
            for _ in 0..<40 {
                let x = q.next() * 400, y = q.next() * 120
                _ = q.next()
                let r = 0.4 + q.next() * 0.9
                let o = td.stars * Double(0.4 + q.next() * 0.6)
                ctx.fill(Art.circle(x, y, r), with: .color(.white.opacity(o)))
            }
        }

        if let m = td.moon {
            let moonC = Color(hex: "#F4F0DE")
            ctx.fill(Art.circle(m.x, m.y, 40), with: .radialGradient(Gradient(colors: [moonC.opacity(0.45), moonC.opacity(0)]), center: m, startRadius: 0, endRadius: 40))
            ctx.fill(Art.circle(m.x, m.y, 11), with: .color(moonC))
            ctx.fill(Art.circle(m.x - 3, m.y + 2, 2), with: .color(Color(hex: "#DDD6BE")))
            ctx.fill(Art.circle(m.x + 3, m.y - 4, 1.4), with: .color(Color(hex: "#DDD6BE")))
        }

        if td.sun != nil {
            let s = P.sun
            let a = s.a * (ph.cfg.sunK ?? 1)
            let col = Color(hex: s.c)
            let center = pt(s.x, s.y)
            let glow = Gradient(stops: [
                .init(color: col.opacity(a), location: 0),
                .init(color: col.opacity(a * 0.35), location: 0.35),
                .init(color: col.opacity(0), location: 1)
            ])
            ctx.fill(Art.circle(s.x, s.y, s.r * 5), with: .radialGradient(glow, center: center, startRadius: 0, endRadius: s.r * 5))
            ctx.fill(Art.circle(s.x, s.y, s.r), with: .color(col.opacity(ph.cfg.sunK.map { $0 + 0.2 } ?? 1)))
        }
    }

    // MARK: clouds (separate layer so they can drift)

    static func drawClouds(_ ctx: GraphicsContext, _ P: ScenePalette, _ ph: Phase) {
        let clouds: [(CGFloat, CGFloat, CGFloat)] = ph.key == "duboka"
            ? [(40, 46, 1.4), (150, 30, 1.2), (260, 50, 1.5), (370, 36, 1.2)]
            : [(60, 52, 1), (200, 34, 0.8), (340, 70, 0.65)]
        var c = ctx
        c.addFilter(.blur(radius: 2.6))
        c.opacity = 0.9
        let col = Color(hex: P.cloud)
        for (x, y, k) in clouds {
            c.fill(Art.ellipse(x, y, 34 * k, 9 * k), with: .color(col))
            c.fill(Art.ellipse(x - 14 * k, y - 6 * k, 16 * k, 10 * k), with: .color(col))
            c.fill(Art.ellipse(x + 10 * k, y - 9 * k, 20 * k, 13 * k), with: .color(col))
        }
    }

    // MARK: mountains, hills, trees, ground

    static func drawLand(_ ctx: GraphicsContext, _ P: ScenePalette, _ ph: Phase) {
        var R = LCG(seed: 7)
        let C = ph.cfg
        let key = ph.key
        let cover = CGFloat(ph.cover)
        let winter = C.base == .winter
        let autumn = C.base == .autumn
        let topi = key == "topi"
        let white = Color.white
        let mid = P.mid.map { RGB(hex: $0).mix(RGB(hex: "#EAF0F6"), Double(min(1, cover * 1.1))).color }
        let near = P.near.map { RGB(hex: $0).mix(RGB(hex: "#F4F7FB"), Double(cover >= 0.95 ? 1 : cover * 0.35)).color }

        // far mountains
        let far: [(CGFloat, CGFloat)] = [(0, 150), (28, 128), (52, 136), (84, 104), (108, 118), (132, 96), (160, 120), (186, 110), (214, 82),
                                         (240, 106), (262, 98), (292, 120), (318, 100), (344, 112), (372, 92), (400, 118), (400, 250), (0, 250)]
        ctx.fill(Art.poly(far), with: vgrad(Color(hex: P.far[0]), Color(hex: P.far[1]), 82, 250))
        let cap = max(P.cap, cover * 0.9)
        if cap > 0.05 {
            let peaks: [(CGFloat, CGFloat)] = [(84, 104), (132, 96), (214, 82), (318, 100), (372, 92)]
            for (x, y) in peaks {
                let w = 14 * cap + 6, hh = 12 * cap + 4
                ctx.fill(Art.poly([(x, y), (x - w, y + hh), (x - w * 0.4, y + hh - 3), (x, y + hh + 2), (x + w * 0.45, y + hh - 3), (x + w, y + hh)]),
                         with: .color(white.opacity(0.92)))
            }
        }
        let sky2 = Color(hex: P.sky[2])
        ctx.fill(Path(CGRect(x: 0, y: 90, width: 400, height: 80)), with: vgrad(sky2.opacity(0), sky2.opacity(0.75), 90, 170))

        // mid hills
        var mh = Path()
        mh.move(to: pt(0, 172))
        mh.addCurve(to: pt(140, 164), control1: pt(50, 150), control2: pt(95, 158))
        mh.addCurve(to: pt(280, 152), control1: pt(190, 170), control2: pt(230, 148))
        mh.addCurve(to: pt(400, 160), control1: pt(330, 156), control2: pt(365, 166))
        mh.addLine(to: pt(400, 250)); mh.addLine(to: pt(0, 250)); mh.closeSubpath()
        ctx.fill(mh, with: vgrad(mid[0], mid[1], 148, 250))

        // distant trees
        for i in 0..<46 {
            let x = R.next() * 400
            let base = 158 + sin(x / 40) * 6 + R.next() * 10
            let hh = 7 + R.next() * 8
            let pine = R.next() < 0.5 || winter || topi
            var c = P.trees[min(3, Int(R.next() * 4))]
            if winter || topi { c = P.trees[i % 2] }
            if topi { c = i % 2 == 1 ? "#3A5A4D" : "#6E7F5C" }
            if key == "kasnaJ" && !pine { c = ["#8E6A3A", "#A0774A", "#7A6550"][i % 3] }
            if pine {
                ctx.fill(Art.poly([(x, base - hh), (x - hh * 0.38, base), (x + hh * 0.38, base)]),
                         with: .color(Color(hex: winter ? P.trees[i % 2] : c).opacity(0.85)))
                if cover > 0.3 {
                    ctx.fill(Art.poly([(x, base - hh), (x - hh * 0.16, base - hh * 0.55), (x + hh * 0.16, base - hh * 0.55)]), with: .color(white))
                }
            } else {
                ctx.fill(Art.ellipse(x, base - hh * 0.45, hh * 0.42, hh * 0.55),
                         with: .color(Color(hex: c).opacity(key == "kasnaJ" ? 0.55 : 0.85)))
            }
        }
        ctx.fill(Path(CGRect(x: 0, y: 150, width: 400, height: 40)), with: vgrad(sky2.opacity(0), sky2.opacity(0.37), 150, 190))
        if C.fog {
            var f = ctx
            f.addFilter(.blur(radius: 2.6))
            f.fill(Path(CGRect(x: 0, y: 130, width: 400, height: 80)), with: .color(Color(hex: "#EEE9E3").opacity(0.45)))
        }

        // near ground
        var ng = Path()
        ng.move(to: pt(0, 214))
        ng.addCurve(to: pt(200, 206), control1: pt(60, 202), control2: pt(120, 208))
        ng.addCurve(to: pt(400, 204), control1: pt(280, 204), control2: pt(340, 210))
        ng.addLine(to: pt(400, 250)); ng.addLine(to: pt(0, 250)); ng.closeSubpath()
        ctx.fill(ng, with: vgrad(near[0], near[1], 202, 250))

        // snow: full blanket or melting patches
        if cover >= 0.95 {
            var sb = Path()
            sb.move(to: pt(0, 222))
            sb.addCurve(to: pt(130, 218), control1: pt(40, 214), control2: pt(90, 220))
            sb.addCurve(to: pt(250, 220), control1: pt(170, 216), control2: pt(200, 224))
            sb.addCurve(to: pt(400, 218), control1: pt(300, 216), control2: pt(350, 224))
            sb.addLine(to: pt(400, 250)); sb.addLine(to: pt(0, 250)); sb.closeSubpath()
            ctx.fill(sb, with: .color(white))
            for _ in 0..<10 {
                let x = R.next() * 400
                let cy = 230 + R.next() * 14
                let rx = 16 + R.next() * 20
                ctx.fill(Art.ellipse(x, cy, rx, 2.5), with: .color(Color(hex: "#D4DEEA").opacity(0.6)))
            }
        } else if cover > 0.02 {
            let n = Int((cover * 30).rounded())
            var b = ctx
            b.addFilter(.blur(radius: 0.8))
            for _ in 0..<n {
                let x = R.next() * 400
                let y = 176 + R.next() * 72
                let isFar = y < 205
                let rx = (isFar ? 6 : 12) + R.next() * (isFar ? 10 : 22) * cover
                let ry = (isFar ? 1.6 : 3) + R.next() * 2
                let o = 0.85 + R.next() * 0.15
                b.fill(Art.ellipse(x, y, rx, ry), with: .color(white.opacity(o)))
            }
        }

        // frozen pond
        if C.ice {
            let pond = Art.ellipse(262, 233, 62, 8)
            ctx.fill(pond, with: .linearGradient(Gradient(colors: [Color(hex: "#E4F2FB"), Color(hex: "#B9DAF0"), Color(hex: "#D6ECF8")]),
                                                 startPoint: pt(200, 225), endPoint: pt(324, 241)))
            ctx.stroke(pond, with: .color(white), lineWidth: 1.2)
            var cr = Path()
            cr.move(to: pt(220, 232)); cr.addLine(to: pt(238, 230))
            cr.move(to: pt(250, 236)); cr.addLine(to: pt(276, 233))
            cr.move(to: pt(286, 231)); cr.addLine(to: pt(300, 233))
            ctx.stroke(cr, with: .color(white.opacity(0.9)), lineWidth: 1)
        }
        if C.puddles {
            let pools: [(CGFloat, CGFloat, CGFloat)] = [(250, 236, 30), (112, 242, 20), (330, 229, 16)]
            for (x, y, w) in pools {
                ctx.fill(Art.ellipse(x, y, w, w * 0.12 + 1.5), with: .color(Color(hex: P.sky[1]).opacity(0.85)))
                ctx.fill(Art.ellipse(x - w * 0.2, y - 0.5, w * 0.4, 1), with: .color(white.opacity(0.6)))
            }
        }

        // foreground trees
        let snowy = cover > 0.3
        let fgCols = P.fg
        func tree(_ x: CGFloat, _ sc: CGFloat, _ flip: Bool) {
            var t = ctx
            t.translateBy(x: x, y: 214)
            t.scaleBy(x: flip ? -sc : sc, y: sc)
            let bark = Color(hex: "#6B5040")
            var trunk = Path()
            trunk.move(to: pt(-4, 0))
            trunk.addCurve(to: pt(-2, -74), control1: pt(-3, -30), control2: pt(-6, -52))
            trunk.addLine(to: pt(3, -74))
            trunk.addCurve(to: pt(5, 0), control1: pt(2, -52), control2: pt(6, -30))
            trunk.closeSubpath()
            t.fill(trunk, with: .color(bark))
            var b1 = Path()
            b1.move(to: pt(0, -50))
            b1.addCurve(to: pt(22, -78), control1: pt(10, -58), control2: pt(16, -66))
            t.stroke(b1, with: .color(bark), lineWidth: 3)
            var b2 = Path()
            b2.move(to: pt(-1, -60))
            b2.addCurve(to: pt(-20, -86), control1: pt(-10, -68), control2: pt(-16, -74))
            t.stroke(b2, with: .color(bark), lineWidth: 2.6)

            let nC = Int((34 * C.canopy).rounded())
            if nC < 34 {
                for _ in 0..<9 {
                    let a = -CGFloat.pi / 2 + (R.next() - 0.5) * 2.2
                    let l = 18 + R.next() * 22
                    let sx = (R.next() - 0.5) * 6
                    let sy = -60 - R.next() * 20
                    let ex = sx + cos(a) * l, ey = sy + sin(a) * l
                    var tw = Path()
                    tw.move(to: pt(sx, sy)); tw.addLine(to: pt(ex, ey))
                    t.stroke(tw, with: .color(Color(hex: "#5A4A42")), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    if snowy {
                        var sn = Path()
                        sn.move(to: pt(sx, sy - 1))
                        sn.addLine(to: pt(sx + (ex - sx) * 0.8, sy - 1 + (ey - sy) * 0.8))
                        t.stroke(sn, with: .color(white.opacity(0.95)), style: StrokeStyle(lineWidth: 1 + cover, lineCap: .round))
                    }
                    if C.ice {
                        for k in 1...2 {
                            let ix = sx + (ex - sx) * CGFloat(k) / 3, iy = sy + (ey - sy) * CGFloat(k) / 3
                            let len = 5 + R.next() * 4
                            t.fill(Art.poly([(ix - 1, iy), (ix, iy + len), (ix + 1, iy)]), with: .color(Color(hex: "#DDF0FB")))
                        }
                    }
                    if C.buds { t.fill(Art.circle(ex, ey, 1.6), with: .color(Color(hex: "#A9CF7E"))) }
                }
            }
            if nC > 0 {
                t.drawLayer { l in
                    l.addFilter(.blur(radius: 0.8))
                    for _ in 0..<nC {
                        let a = R.next() * 2 * .pi
                        let rr = sqrt(R.next()) * 30
                        let cx = cos(a) * rr * 1.25, cy = -86 + sin(a) * rr * 0.9
                        let rad = nC < 34 ? 5 + R.next() * 5 : 7 + R.next() * 7
                        let col = fgCols[min(fgCols.count - 1, Int(R.next() * CGFloat(fgCols.count)))]
                        let o = 0.75 + R.next() * 0.25
                        l.fill(Art.circle(cx, cy, rad), with: .color(Color(hex: col).opacity(o)))
                    }
                }
            }
        }
        func pine(_ x: CGFloat, _ sc: CGFloat) {
            var t = ctx
            t.translateBy(x: x, y: 216)
            t.scaleBy(x: sc, y: sc)
            t.fill(Path(CGRect(x: -3, y: -10, width: 6, height: 12)), with: .color(Color(hex: "#5A4436")))
            let col = Color(hex: autumn ? "#3F5E3A" : (winter || topi) ? "#2F4C42" : P.trees[0])
            for i in 0..<4 {
                let y = -10 - CGFloat(i) * 20, w = 28 - CGFloat(i) * 6
                t.fill(Art.poly([(0, y - 30), (-w, y), (w, y)]), with: .color(col))
                if snowy {
                    var s = Path()
                    s.move(to: pt(0, y - 30))
                    s.addLine(to: pt(-w * 0.55, y - 13))
                    s.addQuadCurve(to: pt(w * 0.55, y - 13), control: pt(0, y - 17))
                    s.closeSubpath()
                    t.fill(s, with: .color(white))
                }
                if C.ice {
                    for k in -2...2 {
                        let kx = CGFloat(k) * w * 0.4
                        t.fill(Art.poly([(kx - 1, y), (kx, y + 5), (kx + 1, y)]), with: .color(Color(hex: "#DDF0FB")))
                    }
                }
            }
        }
        tree(38, 1, false)
        pine(370, 0.95)
        pine(338, 0.6)
        if !winter && !topi { tree(318, 0.55, true) }

        // grass
        if cover < 0.6 {
            let n = Int((90 * (1 - cover)).rounded())
            let g = Color(hex: P.grass)
            for _ in 0..<n {
                let x = R.next() * 400
                let y = 218 + R.next() * 30
                let hh = 4 + R.next() * (autumn ? 5 : 9)
                let bend = (R.next() - 0.5) * 5
                var p = Path()
                p.move(to: pt(x, y))
                p.addQuadCurve(to: pt(x + bend * 1.6, y - hh), control: pt(x + bend, y - hh / 2))
                let o = 0.5 + R.next() * 0.4
                ctx.stroke(p, with: .color(g.opacity(o)), lineWidth: 1.1)
            }
        }

        // ground details
        if key == "cvat" || key == "ranoP" {
            let cols = ["#FFFFFF", "#F7C9D6", "#FFE68A"]
            for i in 0..<(key == "cvat" ? 22 : 9) {
                let x = R.next() * 400, y = 222 + R.next() * 24
                ctx.fill(Art.circle(x, y, 1.6), with: .color(Color(hex: cols[i % 3])))
            }
        }
        if topi {
            for _ in 0..<5 {
                let x = R.next() * 400, y = 224 + R.next() * 20
                ctx.fill(Art.circle(x, y, 1.5), with: .color(white))
                var s = Path()
                s.move(to: pt(x, y + 1)); s.addLine(to: pt(x, y + 5))
                ctx.stroke(s, with: .color(Color(hex: "#7FA65E")), lineWidth: 0.8)
            }
        }
        if C.base == .summer || key == "kasnoP" {
            let cols = ["#FFE068", "#FFFFFF", "#E8738B"]
            for i in 0..<14 {
                let x = R.next() * 400, y = 222 + R.next() * 24
                ctx.fill(Art.circle(x, y, 1.7), with: .color(Color(hex: cols[i % 3])))
            }
        }
        if autumn {
            let n = key == "kasnaJ" ? 70 : key == "ranaJ" ? 12 : 40
            let cols = key == "kasnaJ" ? ["#9C6A3A", "#B5793E", "#C98A3A"] : P.baseFg
            for i in 0..<n {
                let x = R.next() * 400, y = 218 + R.next() * 30
                let rot = Double(R.next() * 180)
                Art.fillRotEllipse(ctx, x, y, 2.6, 1.3, rot, Color(hex: cols[i % cols.count]).opacity(0.9))
            }
        }
        if C.ice {
            for _ in 0..<14 {
                let x = R.next() * 400, y = 200 + R.next() * 48
                ctx.fill(Art.circle(x, y, 0.9), with: .color(white))
            }
        }
    }
}

/// Sky + drifting clouds + land, with time-of-day tint and dark-mode veil.
struct LandscapeView: View {
    let phase: Phase
    let tod: TimeOfDay
    let dark: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        let P = Landscape.resolve(phase, tod)
        let ph = phase, td = tod
        ZStack {
            Canvas { ctx, size in
                Landscape.fit(&ctx, size)
                Landscape.drawSky(ctx, P, ph, td)
            }
            Canvas { ctx, size in
                Landscape.fit(&ctx, size)
                Landscape.drawClouds(ctx, P, ph)
            }
            .offset(x: drift ? 30 : -25)
            Canvas { ctx, size in
                Landscape.fit(&ctx, size)
                Landscape.drawLand(ctx, P, ph)
            }
            if let tint = td.tint {
                Rectangle().fill(Color(hex: tint.0)).opacity(tint.1).blendMode(.multiply)
            }
            if td.key == "noc" {
                Rectangle().fill(Color(hex: "#0B1030")).opacity(0.18)
            }
            if dark {
                Rectangle().fill(Color(hex: "#24182A")).opacity(0.5)
            }
        }
        .compositingGroup()
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 60).repeatForever(autoreverses: true)) { drift = true }
        }
        .accessibilityHidden(true)
    }
}

/// Falling snow / petals / leaves, rising summer motes, ice glints.
struct ParticlesView: View {
    let phase: Phase

    var body: some View {
        let ph = phase
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { tl in
            Canvas { ctx, size in
                Particles.draw(ctx, size: size, phase: ph, t: tl.date.timeIntervalSinceReferenceDate)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

enum Particles {
    static func frac(_ x: Double) -> Double { x - floor(x) }

    static func draw(_ ctx: GraphicsContext, size: CGSize, phase: Phase, t: Double) {
        var R = LCG(seed: 4242)
        let cfg = phase.cfg
        let W = size.width, H = size.height
        let deep = phase.key == "duboka"
        let leafCols: [String] = phase.key == "kasnaJ" ? ["#9C6A3A", "#B5793E", "#C98A3A"]
            : phase.key == "ranaJ" ? ["#D9B13F", "#9CB44E", "#C98A3A"]
            : ["#E07A3F", "#D9A23A", "#C4552F", "#E8B04A"]
        for i in 0..<cfg.count {
            let left = R.next(), del = Double(R.next()) * 9
            let a = Double(R.next()), b = R.next(), c = R.next()
            switch cfg.fall {
            case .mote:
                let p = frac((t + del) / (5 + a * 4))
                let pc = CGFloat(p)
                let x = W * (0.1 + left * 0.8) + (b - 0.5) * 60 * pc
                let y = H - 30 - 170 * pc
                let op = p < 0.3 ? p / 0.3 * 0.9 : 0.9 * (1 - (p - 0.3) / 0.7)
                let gold = Color(hex: "#FFD66E")
                ctx.fill(Art.circle(x, y, 6), with: .color(gold.opacity(op * 0.3)))
                ctx.fill(Art.circle(x, y, 3), with: .color(gold.opacity(op)))
            case .glint:
                let p = frac((t + del) / (2 + a * 2.5))
                let op = sin(p * .pi)
                let x = W * left, y = H * (0.45 + b * 0.5)
                ctx.fill(Art.sparkle(x, y, 4 * (0.4 + 0.6 * op)), with: .color(.white.opacity(op)))
            case .snow, .leaf, .blossom, .drip:
                let isDrip = cfg.fall == .drip, isSnow = cfg.fall == .snow
                let dur: Double = isDrip ? 1.4 + a * 1.2 : isSnow ? (deep ? 5 : 8) + a * 5 : 8 + a * 6
                let dx: CGFloat = isDrip ? 0 : (b - 0.5) * (isSnow ? (deep ? 90 : 40) : 110)
                let rot: Double = (isSnow || isDrip) ? 0 : (c > 0.5 ? 1 : -1) * (200 + Double(c) * 300)
                let p = frac((t + del) / dur)
                let op: Double = p < 0.08 ? p / 0.08 * 0.95 : p < 0.9 ? 0.95 - (p - 0.08) / 0.82 * 0.15 : 0.8 * (1 - (p - 0.9) / 0.1)
                let pc = CGFloat(p)
                let x = W * left + dx * pc
                let y = -14 + (H + 20) * pc
                var g = ctx
                g.translateBy(x: x, y: y)
                g.rotate(by: .degrees(rot * p))
                g.opacity = op
                switch cfg.fall {
                case .snow:
                    let w = cfg.size.lowerBound + a * (cfg.size.upperBound - cfg.size.lowerBound)
                    g.fill(Art.circle(0, 0, w / 2), with: .color(.white))
                case .leaf:
                    g.fill(Art.ellipse(0, 0, 6, 3), with: .color(Color(hex: leafCols[i % leafCols.count])))
                case .blossom:
                    g.fill(Art.ellipse(0, 0, 5, 3.5), with: .color(Color(hex: "#F6B8C8")))
                default:
                    g.fill(Path(roundedRect: CGRect(x: -1, y: -5, width: 2, height: 10), cornerRadius: 1),
                           with: .color(Color(red: 110 / 255, green: 150 / 255, blue: 195 / 255).opacity(0.75)))
                }
            }
        }
    }
}
