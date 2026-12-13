import SwiftUI

/// The living flower on the "Danas" screen. It grows with memorized pages,
/// droops and loses petals when revision falls behind. Drawn in a 260 × 200 space.
enum PlantArt {
    static func draw(_ ctx: GraphicsContext, h hIn: Double, pages: Double, type T: FlowerType, t: Double) {
        let h = CGFloat(hIn)
        let G: CGFloat = 190, cx: CGFloat = 130
        let pt = Art.pt

        guard pages > 0 else {
            ctx.fill(Art.ellipse(cx, G - 2, 18, 5), with: .color(Color(hex: "#B9906F").opacity(0.7)))
            var p = Path()
            p.move(to: pt(cx, G - 4))
            p.addQuadCurve(to: pt(cx + 6, G - 26), control: pt(cx - 2, G - 18))
            ctx.stroke(p, with: .color(Color(hex: "#8FB384")), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            Art.fillRotEllipse(ctx, cx + 9, G - 28, 7, 3.5, -30, Color(hex: "#9DBB97"))
            return
        }

        // gentle sway of the whole plant
        var c = ctx
        let sway = sin(t * 2 * .pi / 7) * 1.6
        c.translateBy(x: cx, y: G)
        c.rotate(by: .degrees(sway))
        c.translateBy(x: -cx, y: -G)

        let g = CGFloat(sqrt(min(1, pages / 604)))
        let stemH = 62 + 64 * g, r = 11 + 15 * g
        let dz = max(0, (0.82 - h) / 0.82), droop = dz * 78, d = droop * .pi / 180
        let tx = cx + stemH * 0.5 * sin(d)
        let ty = G - stemH + stemH * 0.45 * (1 - cos(d))
        let healthy = h >= 0.6, dead = h < 0.12
        let F = T.info
        let wiltT = Double(min(1, (0.6 - h) / 0.5))
        let dryT = Double(min(1, (0.4 - h) / 0.35))
        let petalA = healthy ? F.a : mixHex("#E9B6A6", "#A88474", wiltT)
        let petalB = healthy ? F.b : mixHex("#F1D2C7", "#B89584", wiltT)
        let stemC = h > 0.4 ? Color(hex: "#4F8A47") : mixHex("#A9B58C", "#9C8576", dryT)
        let leafC = h > 0.4 ? Color(hex: "#5F9E55") : mixHex("#C2BB8F", "#A88B78", dryT)
        let centerC = dead ? Color(hex: "#8E6E5E") : F.c

        // side blooms grow with learned pages
        let side = min(6, Int(pages / 25))
        for i in 0..<side {
            let sgn: CGFloat = i % 2 == 1 ? 1 : -1
            let k = CGFloat(i / 2)
            let x = cx + sgn * (46 + k * 30)
            let sh = 22 + CGFloat((i * 13) % 18) + g * 14
            let sr = 5 + g * 3
            var s = c
            let bob = sin(t * 2 * .pi / 5 + Double(i) * 0.7) * 3
            s.translateBy(x: x, y: G)
            s.rotate(by: .degrees(bob))
            s.translateBy(x: -x, y: -G)
            var st = Path()
            st.move(to: pt(x, G))
            st.addQuadCurve(to: pt(x, G - sh), control: pt(x + sgn * 3, G - sh / 2))
            s.stroke(st, with: .color(stemC), lineWidth: 2)
            Art.fillRotEllipse(s, x - sgn * 5, G - sh * 0.45, 5, 2.2, Double(sgn * -30), leafC)
            if h < 0.25 {
                s.fill(Art.ellipse(x, G - sh, 3, 4), with: .color(petalA))
            } else {
                Art.headAt(s, T, x: x, y: G - sh, r: sr * 1.8, A: petalA, B: petalB, C: centerC)
            }
        }

        // main stem + leaves
        var stem = Path()
        stem.move(to: pt(cx, G))
        stem.addQuadCurve(to: pt(tx, ty), control: pt(cx - 4, G - stemH * 0.55))
        c.stroke(stem, with: .color(stemC), style: StrokeStyle(lineWidth: 3 + 2 * g, lineCap: .round))
        let leaves = 2 + Int(g * 3)
        for i in 0..<leaves {
            let tt = 0.22 + CGFloat(i) * (0.55 / CGFloat(leaves))
            let y = G - stemH * tt * (1 - dz * 0.2)
            let x = cx - 2 + (tx - cx) * tt * tt
            let sgn: CGFloat = i % 2 == 1 ? 1 : -1
            let ang = Double(sgn * (-28 - dz * 40))
            Art.fillRotEllipse(c, x + sgn * 12, y, 12 + 6 * g, 4.5 + 2 * g, ang, leafC)
        }

        // flower head
        var hd = c
        hd.translateBy(x: tx, y: ty)
        hd.rotate(by: .degrees(Double(droop * 1.25)))
        if healthy {
            let b = 1 + 0.025 * sin(t * 2 * .pi / 4)
            hd.scaleBy(x: b, y: b)
        }
        let keep = dead ? 0 : max(0, min(1, (h - 0.08) / 0.6))
        if T != .sakura {
            let mult: CGFloat = (T == .lavanda || T == .lala) ? 1.45 : T == .suncokret ? 1.7 : 1.6
            Art.headAt(hd, T, x: 0, y: 0, r: r * mult, A: petalA, B: petalB, C: centerC, keep: keep, stroke: h > 0.6 ? F.s : nil)
        } else {
            if !dead {
                let layers = 1 + (g > 0.28 ? 1 : 0) + (g > 0.55 ? 1 : 0)
                for L in stride(from: layers - 1, through: 0, by: -1) {
                    let n = 6 + L * 2
                    let rr = r * (1 - CGFloat(L) * 0.22)
                    let col = L == 1 ? petalB : petalA
                    let vis = Int((CGFloat(n) * keep).rounded())
                    for q in 0..<max(0, vis) {
                        var pc = hd
                        pc.rotate(by: .degrees(Double(q) * 360 / Double(n) + Double(L) * 17))
                        let petal = Art.ellipse(0, -rr * 0.85, rr * 0.52, rr * 0.95)
                        pc.fill(petal, with: .color(col))
                        if h > 0.6 { pc.stroke(petal, with: .color(F.s), lineWidth: 0.6) }
                    }
                }
            }
            hd.fill(Art.circle(0, 0, r * 0.42), with: .color(dead ? Color(hex: "#8E6E5E") : Color(hex: "#F2C46D")))
            if !dead {
                for q in 0..<6 {
                    let a = CGFloat(q) * 60 * .pi / 180
                    hd.fill(Art.circle(cos(a) * r * 0.2, sin(a) * r * 0.2, 1.2), with: .color(Color(hex: "#D9963F")))
                }
            }
        }

        // sparkles when thriving
        if h > 0.85 {
            for i in 0..<4 {
                let a = CGFloat(i * 90 + 30) * .pi / 180
                let sx = tx + cos(a) * r * 2.1, sy = ty + sin(a) * r * 1.9
                let op = max(0, sin((t / 2.6 + Double(i) * 0.23) * 2 * .pi))
                c.fill(Art.sparkle(sx, sy, 5 * (0.4 + 0.6 * op)), with: .color(Color(hex: "#F2C46D").opacity(op)))
            }
        }

        // falling + fallen petals when wilting
        if h < 0.6 && !dead {
            for i in 0..<2 {
                let p = Particles.frac(t / 5 + Double(i) * 0.5)
                let op = p < 0.1 ? p * 9 : 0.9 * (1 - p)
                let pc = CGFloat(p)
                var dp = c
                dp.translateBy(x: tx + (i == 1 ? 6 : -6) + 14 * pc, y: ty + 4 + 90 * pc)
                dp.rotate(by: .degrees(200 * p))
                dp.opacity = op
                dp.fill(Art.ellipse(0, 0, 3.5, 5.5), with: .color(petalA))
            }
        }
        if h < 0.6 {
            let fallen = Int(((0.6 - h) * 12).rounded())
            for i in 0..<fallen {
                let fx = cx - 50 + CGFloat((i * 37) % 100)
                Art.fillRotEllipse(c, fx, G - 1, 4, 2, Double((i * 47) % 180), petalB)
            }
        }
    }
}

struct PlantView: View {
    let health: Double
    let pages: Double
    let flower: FlowerType

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let h = health, p = pages, f = flower, still = reduceMotion
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { tl in
            Canvas { ctx, size in
                let s = min(size.width / 260, size.height / 200)
                ctx.translateBy(x: (size.width - 260 * s) / 2, y: size.height - 200 * s)
                ctx.scaleBy(x: s, y: s)
                PlantArt.draw(ctx, h: h, pages: p, type: f, t: still ? 0 : tl.date.timeIntervalSinceReferenceDate)
            }
        }
    }
}
