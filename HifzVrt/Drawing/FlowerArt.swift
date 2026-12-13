import SwiftUI

enum FlowerKind: String {
    case seed, bud, bloom, fade, wilt
}

/// Shape helpers and the five flower heads, drawn with Canvas.
enum Art {
    static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
    }

    static func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> Path { ellipse(cx, cy, r, r) }

    static func poly(_ pts: [(CGFloat, CGFloat)]) -> Path {
        var p = Path()
        guard let first = pts.first else { return p }
        p.move(to: pt(first.0, first.1))
        for q in pts.dropFirst() { p.addLine(to: pt(q.0, q.1)) }
        p.closeSubpath()
        return p
    }

    static func fillRotEllipse(_ ctx: GraphicsContext, _ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ deg: Double, _ color: Color) {
        var c = ctx
        c.translateBy(x: cx, y: cy)
        c.rotate(by: .degrees(deg))
        c.fill(ellipse(0, 0, rx, ry), with: .color(color))
    }

    /// Four-point sparkle
    static func sparkle(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) -> Path {
        let k = s * 0.24
        return poly([(x, y - s), (x + k, y - k), (x + s, y), (x + k, y + k), (x, y + s), (x - k, y + k), (x - s, y), (x - k, y - k)])
    }

    // MARK: flower heads (centered at the context origin)

    static func head(_ ctx: GraphicsContext, _ type: FlowerType, r: CGFloat, A: Color, B: Color, C: Color, keep: CGFloat = 1, stroke S: Color? = nil) {
        let keep = max(0, min(1, keep))
        switch type {
        case .ruza:
            let n = 7
            let vis = Int((CGFloat(n) * keep).rounded())
            for q in 0..<vis {
                var c = ctx
                c.rotate(by: .degrees(Double(q) * 360 / Double(n)))
                let p = ellipse(0, -r * 0.5, r * 0.55, r * 0.62)
                c.fill(p, with: .color(A))
                if let S { c.stroke(p, with: .color(S), lineWidth: 0.5) }
            }
            if keep > 0.3 {
                for q in 0..<5 {
                    var c = ctx
                    c.rotate(by: .degrees(Double(q * 72 + 20)))
                    c.fill(ellipse(0, -r * 0.26, r * 0.4, r * 0.46), with: .color(B))
                }
                ctx.fill(circle(0, 0, r * 0.36), with: .color(A))
                var sp = Path()
                sp.addArc(center: .zero, radius: r * 0.14, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                sp.addArc(center: pt(-r * 0.1, 0), radius: r * 0.24, startAngle: .degrees(0), endAngle: .degrees(190), clockwise: false)
                ctx.stroke(sp, with: .color(C), style: StrokeStyle(lineWidth: max(0.6, r * 0.08), lineCap: .round))
            } else {
                ctx.fill(circle(0, 0, r * 0.3), with: .color(C))
            }

        case .lala:
            let k = max(0.4, keep)
            var p = Path()
            p.move(to: pt(-0.7 * r, -0.25 * r))
            p.addQuadCurve(to: pt(0, 0.65 * r), control: pt(-0.78 * r, 0.6 * r))
            p.addQuadCurve(to: pt(0.7 * r, -0.25 * r), control: pt(0.78 * r, 0.6 * r))
            p.addLine(to: pt(0.48 * r, -r * k))
            p.addLine(to: pt(0.18 * r, -0.4 * r))
            p.addLine(to: pt(0, -1.1 * r * k))
            p.addLine(to: pt(-0.18 * r, -0.4 * r))
            p.addLine(to: pt(-0.48 * r, -r * k))
            p.closeSubpath()
            ctx.fill(p, with: .color(A))
            if let S { ctx.stroke(p, with: .color(S), style: StrokeStyle(lineWidth: 0.5, lineJoin: .round)) }
            var q = Path()
            q.move(to: pt(0, 0.6 * r))
            q.addQuadCurve(to: pt(0, -1.05 * r * k), control: pt(-0.38 * r, 0.05 * r))
            q.addQuadCurve(to: pt(0, 0.6 * r), control: pt(0.38 * r, 0.05 * r))
            ctx.fill(q, with: .color(B.opacity(0.85)))

        case .lavanda:
            let n = 11
            let vis = max(2, Int((CGFloat(n) * keep).rounded()))
            for i in 0..<vis {
                let fi = CGFloat(i)
                let y = -fi * 0.2 * r
                let w = (1 - fi / CGFloat(n) * 0.55) * 0.24 * r
                ctx.fill(ellipse(-w * 0.7, y, w, 0.15 * r), with: .color(i % 2 == 1 ? B : A))
                ctx.fill(ellipse(w * 0.7, y - 0.1 * r, w, 0.15 * r), with: .color(i % 2 == 1 ? A : B))
            }

        case .suncokret:
            let n = 20
            let vis = Int((CGFloat(n) * keep).rounded())
            var petal = Path()
            petal.move(to: pt(-0.17 * r, -0.5 * r))
            petal.addQuadCurve(to: pt(0.17 * r, -0.5 * r), control: pt(0, -1.2 * r))
            petal.closeSubpath()
            for q in 0..<vis {
                var c = ctx
                c.rotate(by: .degrees(Double(q) * 360 / Double(n)))
                c.fill(petal, with: .color(q % 2 == 1 ? B : A))
            }
            ctx.fill(circle(0, 0, 0.55 * r), with: .color(C))
            ctx.stroke(circle(0, 0, 0.55 * r), with: .color(Color(hex: "#8A5A2B")), lineWidth: max(0.5, r * 0.06))
            if r > 8 {
                let seedColor = Color(hex: "#3E2614")
                for q in 0..<14 {
                    let a = CGFloat(q) * 137.5 * .pi / 180
                    let d = sqrt(CGFloat(q) / 14) * 0.42 * r
                    ctx.fill(circle(cos(a) * d, sin(a) * d, r * 0.05), with: .color(seedColor))
                }
            }

        case .sakura:
            let vis = Int((5 * keep).rounded())
            for q in 0..<vis {
                let a = (CGFloat(q) * 72 - 90) * .pi / 180
                ctx.fill(circle(cos(a) * r * 0.52, sin(a) * r * 0.52, r * 0.5), with: .color(q % 2 == 1 ? B : A))
            }
            ctx.fill(circle(0, 0, r * 0.3), with: .color(C))
        }
    }

    static func headAt(_ ctx: GraphicsContext, _ type: FlowerType, x: CGFloat, y: CGFloat, r: CGFloat,
                       A: Color, B: Color, C: Color, keep: CGFloat = 1, stroke: Color? = nil) {
        let dy: CGFloat = type == .lavanda ? r * 0.45 : type == .lala ? r * 0.15 : 0
        let rr: CGFloat = (type == .lavanda || type == .lala) ? r * 0.85 : r
        var c = ctx
        c.translateBy(x: x, y: y + dy)
        head(c, type, r: rr, A: A, B: B, C: C, keep: keep, stroke: stroke)
    }

    // MARK: small garden icon (40 × 48 coordinate space)

    static func icon(_ ctx: GraphicsContext, kind: FlowerKind, type: FlowerType, pal: Palette) {
        let F = type.info
        let A = F.a, B = F.b, C = F.c

        ctx.fill(ellipse(20, 45, 10, 2), with: .color(pal.sageSoft))

        func stem() {
            var p = Path()
            p.move(to: pt(20, 44))
            p.addCurve(to: pt(20, 22), control1: pt(20, 36), control2: pt(21, 30))
            ctx.stroke(p, with: .color(pal.stem), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        func leaves() {
            fillRotEllipse(ctx, 14.5, 34, 5, 2.2, -30, pal.sage)
            fillRotEllipse(ctx, 25.5, 30, 5, 2.2, 30, pal.sage)
        }

        switch kind {
        case .seed:
            ctx.fill(ellipse(20, 42, 3.4, 2.6), with: .color(pal.wilt))
            var p = Path()
            p.move(to: pt(20, 40))
            p.addQuadCurve(to: pt(23, 35), control: pt(21, 36))
            ctx.stroke(p, with: .color(pal.sage.opacity(0.7)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))

        case .bud:
            stem(); leaves()
            var p = Path()
            p.move(to: pt(20, 11))
            p.addCurve(to: pt(20, 23), control1: pt(14, 15), control2: pt(15, 22))
            p.addCurve(to: pt(20, 11), control1: pt(25, 22), control2: pt(26, 15))
            ctx.fill(p, with: .color(A))
            var s = Path()
            s.move(to: pt(16, 21))
            s.addQuadCurve(to: pt(24, 21), control: pt(20, 17))
            ctx.stroke(s, with: .color(pal.sage), lineWidth: 1.6)

        case .wilt:
            var p = Path()
            p.move(to: pt(20, 44))
            p.addCurve(to: pt(28, 22), control1: pt(20, 34), control2: pt(24, 26))
            ctx.stroke(p, with: .color(pal.stem), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            fillRotEllipse(ctx, 15, 35, 5, 2.2, 20, pal.wilt)
            var h = ctx
            h.translateBy(x: 29, y: 21)
            h.rotate(by: .degrees(35))
            h.opacity = 0.9
            for i in 0..<5 {
                let a = (CGFloat(i) * 72 - 90) * .pi / 180
                h.fill(circle(cos(a) * 4.83, sin(a) * 4.83, 4.6), with: .color(pal.wilt))
            }
            h.fill(circle(0, 0, 2.8), with: .color(C.opacity(0.7)))

        case .fade:
            stem(); leaves()
            var c = ctx
            c.opacity = 0.7
            headAt(c, type, x: 20, y: 15, r: 10, A: B, B: B, C: C)

        case .bloom:
            stem(); leaves()
            headAt(ctx, type, x: 20, y: 14, r: 11, A: A, B: B, C: C)
        }
    }
}

/// A small flower used in the garden grid, legend, sheets and pickers.
struct FlowerIcon: View {
    let kind: FlowerKind
    var type: FlowerType? = nil
    var sway = false

    @Environment(\.palette) private var pal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var swing = false

    var body: some View {
        let t = type ?? pal.flower
        let p = pal
        Canvas { ctx, size in
            let s = min(size.width / 40, size.height / 48)
            ctx.translateBy(x: (size.width - 40 * s) / 2, y: (size.height - 48 * s) / 2)
            ctx.scaleBy(x: s, y: s)
            Art.icon(ctx, kind: kind, type: t, pal: p)
        }
        .rotationEffect(.degrees(sway ? (swing ? 3 : -3) : 0), anchor: UnitPoint(x: 0.5, y: 0.95))
        .onAppear {
            guard sway, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.25).repeatForever(autoreverses: true).delay(Double.random(in: 0...1.5))) {
                swing = true
            }
        }
        .accessibilityHidden(true)
    }
}
