// The notch pets, drawn in code so they stay sharp at any size and weigh nothing.
//
// Every pet is a small skeleton posed by a handful of numbers (`PetPose`). Behaviour lives in
// Pets.swift and only ever changes those numbers, so any two poses blend into each other.
// Units are points at the size the notch uses. The pet faces right, stands on y = 0, y goes up.

import AppKit

enum PetKind: String, CaseIterable, Identifiable {
    case cat, dog, wolf, parrot, bunny, penguin
    var id: String { rawValue }
    var title: String {
        switch self {
        case .cat: return "Cat"
        case .dog: return "Dog"
        case .wolf: return "Wolf"
        case .parrot: return "Parrot"
        case .bunny: return "Bunny"
        case .penguin: return "Penguin"
        }
    }
    /// What it's like to live with, for Settings.
    var detail: String {
        switch self {
        case .cat: return "Strolls, washes, stops to stare."
        case .dog: return "Sprints, wags, chases its tail."
        case .wolf: return "Prowls low, then howls."
        case .parrot: return "Flies across and bobs along."
        case .bunny: return "Hops, twitches, leaps for joy."
        case .penguin: return "Waddles, then belly-slides."
        }
    }
}

struct PetPose {
    /// How far through a stride, in strides. Never blended.
    var phase = 0.0
    var step = 0.0        // size of the stride: 0 standing, 1 walking
    var bound = 0.0       // 0 legs take turns, 1 front pair and back pair together
    var lift = 0.0        // off the ground
    var pitch = 0.0       // whole body, radians, + nose up
    var roll = 0.0        // leaning side to side
    var squash = 0.0      // + flatter, - taller
    var sit = 0.0, lie = 0.0, curl = 0.0
    var bow = 0.0         // chest down, back end up
    var look = 0.0        // head, radians, + up
    var drop = 0.0        // head lowered
    var reach = 0.0       // head forward
    var shut = 0.0        // eyes
    var mouth = 0.0, tongue = 0.0
    var paw = 0.0         // front paw raised to the mouth
    var tail = 0.0        // tail raised or lowered
    var wag = 0.0
    var ears = 0.0        // + pricked, - back
    var wing = 0.0        // 0 folded, 1 open
    var flap = 0.0        // -1 down … 1 up
    var slide = 0.0       // on its belly

    private static let slow: [WritableKeyPath<PetPose, Double>] = [\.step, \.bound, \.sit, \.lie, \.curl, \.bow, \.look, \.drop, \.reach, \.tail, \.paw, \.ears, \.wing, \.slide, \.tongue]
    private static let quick: [WritableKeyPath<PetPose, Double>] = [\.lift, \.pitch, \.roll, \.squash, \.shut, \.mouth, \.wag, \.flap]

    /// Moves towards `goal`, the way a body does: limbs settle, small quick things snap.
    mutating func ease(to goal: PetPose, dt: Double) {
        let a = 1 - exp(-dt * 9), b = 1 - exp(-dt * 34)
        for k in Self.slow { self[keyPath: k] += (goal[keyPath: k] - self[keyPath: k]) * a }
        for k in Self.quick { self[keyPath: k] += (goal[keyPath: k] - self[keyPath: k]) * b }
        phase = goal.phase
    }
}

enum PetArt {
    /// The room a pet needs around its feet, in points, wings and leaps included.
    static let box = CGRect(x: -23, y: -3, width: 46, height: 36)

    static func draw(_ kind: PetKind, _ p: PetPose, in c: CGContext) {
        c.saveGState()
        c.setLineCap(.round); c.setLineJoin(.round)
        c.translateBy(x: 0, y: p.lift)
        if kind != .penguin { c.rotate(by: p.roll * 0.6) }
        c.scaleBy(x: 1 + p.squash * 0.5, y: 1 - p.squash)
        switch kind {
        case .cat: quad(.cat, p, c)
        case .dog: quad(.dog, p, c)
        case .wolf: quad(.wolf, p, c)
        case .bunny: bunny(p, c)
        case .parrot: parrot(p, c)
        case .penguin: penguin(p, c)
        }
        c.restoreGState()
    }

    // MARK: brushes

    typealias V = CGPoint
    static func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
    }
    static func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
    static func mix(_ a: V, _ b: V, _ t: Double) -> V { V(x: mix(a.x, b.x, t), y: mix(a.y, b.y, t)) }
    static func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> CGRect { CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2) }

    static func dot(_ c: CGContext, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double? = nil, _ color: CGColor) {
        c.setFillColor(color); c.fillEllipse(in: oval(x, y, rx, ry ?? rx))
    }

    /// A soft limb: circles along a line, joined by straight sides, so it can change thickness.
    static func chain(_ pts: [V], _ radii: [Double]) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<(pts.count - 1) {
            let a = pts[i], b = pts[i + 1], ra = radii[i], rb = radii[i + 1], d = hypot(b.x - a.x, b.y - a.y)
            guard d > abs(ra - rb) + 0.001 else {          // one circle swallows the other
                let (o, r) = ra > rb ? (a, ra) : (b, rb)
                path.move(to: V(x: o.x + r, y: o.y)); path.addArc(center: o, radius: r, startAngle: 0, endAngle: 2 * .pi, clockwise: false); path.closeSubpath()
                continue
            }
            let way = atan2(b.y - a.y, b.x - a.x), side = acos((ra - rb) / d)
            path.move(to: V(x: a.x + cos(way + side) * ra, y: a.y + sin(way + side) * ra))
            path.addArc(center: a, radius: ra, startAngle: way + side, endAngle: way - side + 2 * .pi, clockwise: false)
            path.addArc(center: b, radius: rb, startAngle: way - side, endAngle: way + side, clockwise: false)
            path.closeSubpath()
        }
        return path
    }

    /// Fills with light from above, so nothing looks like a flat sticker.
    static func fill(_ c: CGContext, _ path: CGPath, _ top: CGColor, _ bottom: CGColor) {
        let b = path.boundingBoxOfPath
        guard !b.isEmpty, let g = CGGradient(colorsSpace: nil, colors: [top, bottom] as CFArray, locations: [0, 1]) else { return }
        c.saveGState(); c.addPath(path); c.clip()
        c.drawLinearGradient(g, start: V(x: b.midX, y: b.maxY), end: V(x: b.midX, y: b.minY), options: [])
        c.restoreGState()
    }

    static func shape(_ build: (CGMutablePath) -> Void) -> CGPath { let p = CGMutablePath(); build(p); return p }

    /// A tail: each joint turns a little more than the last, so it swings like a whip.
    static func tailPath(from a: V, angle: Double, bend: Double, wag: Double, length: Double, r0: Double, r1: Double) -> (path: CGPath, tip: CGPath) {
        var pts = [a], heading = angle; let n = 8
        for i in 1...n {
            let f = Double(i) / Double(n)
            heading += bend / Double(n) + wag * f * 0.42
            let l = pts[i - 1]
            pts.append(V(x: l.x + cos(heading) * length / Double(n), y: l.y + sin(heading) * length / Double(n)))
        }
        // Fullest past the middle when r1 is the bushy part.
        let radii = (0...n).map { i -> Double in let f = Double(i) / Double(n); return mix(r0, r1, sin(min(1, f * 1.25) * .pi / 2)) * (f > 0.82 ? 1 - (f - 0.82) * 2.4 : 1) }
        return (chain(pts, radii), chain(Array(pts[6...]), Array(radii[6...])))
    }

    static func eye(_ c: CGContext, _ x: Double, _ y: Double, _ r: Double, _ shut: Double, ink: CGColor = rgb(0x1B1518), lid: CGColor = rgb(0x1B1518)) {
        if shut > 0.6 {
            c.setStrokeColor(lid); c.setLineWidth(0.75)
            c.move(to: V(x: x - r, y: y + 0.15)); c.addQuadCurve(to: V(x: x + r, y: y + 0.15), control: V(x: x, y: y - r * 0.9)); c.strokePath()
        } else {
            let h = r * 1.18 * (1 - shut)
            dot(c, x, y, r, h, ink)
            if h > 0.6 { dot(c, x + r * 0.32, y + h * 0.42, r * 0.36, r * 0.36, rgb(0xFFFFFF, 0.95)) }
        }
    }

    /// Where a foot is in its stride: planted and moving back, then lifted and brought forward.
    static func foot(_ phase: Double, reach: Double, lift: Double, planted: Double = 0.58) -> V {
        let f = phase - floor(phase)
        if f < planted { return V(x: mix(reach, -reach, f / planted), y: 0) }
        let s = (f - planted) / (1 - planted), e = s * s * (3 - 2 * s)
        return V(x: mix(-reach, reach, e), y: sin(s * .pi) * lift)
    }

    // MARK: cat, dog, wolf

    struct Quad {
        var length: Double, leg: Double, hip: Double, chest: Double, legWidth: Double, head: Double
        var neck: V            // from chest to the middle of the head
        var coat: (CGColor, CGColor), far: CGColor, pale: CGColor, sock: CGColor
        var stride = 3.0

        static let cat = Quad(length: 8.4, leg: 3.7, hip: 3.1, chest: 2.8, legWidth: 1.9, head: 4.3, neck: V(x: 2.5, y: 3.7),
                              coat: (rgb(0xFFB45C), rgb(0xEE8A2F)), far: rgb(0xC96C1F), pale: rgb(0xFFF1DF), sock: rgb(0xFFF1DF), stride: 2.7)
        static let dog = Quad(length: 9.0, leg: 3.5, hip: 3.2, chest: 3.4, legWidth: 2.2, head: 4.4, neck: V(x: 2.7, y: 4.1),
                              coat: (rgb(0xFFFDF8), rgb(0xE6DCCF)), far: rgb(0xBFB2A4), pale: rgb(0xFFFFFF), sock: rgb(0xFFFFFF), stride: 3.3)
        static let wolf = Quad(length: 10.2, leg: 4.6, hip: 3.1, chest: 3.7, legWidth: 2.0, head: 4.1, neck: V(x: 3.3, y: 3.5),
                               coat: (rgb(0x9FB0C6), rgb(0x6B7D96)), far: rgb(0x4C5B71), pale: rgb(0xEEF3F9), sock: rgb(0xD5DEE9), stride: 3.6)
    }

    static func quad(_ q: Quad, _ p: PetPose, _ c: CGContext) {
        let isCat = q.length == 8.4, isDog = q.length == 9.0
        // Shoulders and hips. Everything else hangs off these two points.
        var hip = V(x: -q.length / 2, y: q.leg + q.hip * 0.62), chest = V(x: q.length / 2, y: q.leg + q.chest * 0.62)
        let sway = p.step * sin(p.phase * 4 * .pi) * 0.32
        hip.y += sway; chest.y -= sway
        let s = p.sit, l = max(p.lie, p.curl)
        hip = mix(hip, V(x: -q.length * 0.30, y: q.hip * 0.98), s)
        chest = mix(chest, V(x: q.length * 0.17, y: q.leg + q.chest * 1.28), s)
        hip = mix(hip, V(x: -q.length * 0.44, y: q.hip * 0.95), l)
        chest = mix(chest, V(x: q.length * 0.42, y: q.chest * 0.92), l)
        hip = mix(hip, V(x: -q.length * 0.26, y: q.hip * 1.12), p.curl)
        chest = mix(chest, V(x: q.length * 0.20, y: q.chest * 1.0), p.curl)
        chest.y = mix(chest.y, q.chest * 0.98, p.bow); chest.x += p.bow * 1.4
        hip.y += p.bow * 0.7
        if p.pitch != 0 {
            let m = mix(hip, chest, 0.35), cs = cos(p.pitch), sn = sin(p.pitch)
            func turn(_ a: V) -> V { V(x: m.x + (a.x - m.x) * cs - (a.y - m.y) * sn, y: m.y + (a.x - m.x) * sn + (a.y - m.y) * cs) }
            hip = turn(hip); chest = turn(chest)
        }

        // Tail, behind everything.
        let root = V(x: hip.x - q.hip * 0.72, y: hip.y + q.hip * 0.42)
        if p.curl < 0.5 {
            let t: (path: CGPath, tip: CGPath)
            if isCat { t = tailPath(from: root, angle: 2.75 - p.tail * 1.0 + s * 0.35, bend: -1.5 - p.tail * 0.5, wag: p.wag, length: 11.5, r0: 1.15, r1: 0.95) }
            else if isDog { t = tailPath(from: root, angle: 2.35 - p.tail * 0.6, bend: -1.0, wag: p.wag, length: 7.4, r0: 1.35, r1: 1.15) }
            else { t = tailPath(from: root, angle: 3.75 - p.tail * 1.15, bend: -0.35, wag: p.wag, length: 9.6, r0: 1.3, r1: 2.25) }
            fill(c, t.path, isDog ? rgb(0xA9673A) : q.coat.0, isDog ? rgb(0x8E512B) : q.coat.1)
            fill(c, t.tip, isCat ? rgb(0xD9741F) : q.pale, isCat ? rgb(0xC9641A) : q.pale)
        }

        // Legs. `side` 0 is the far pair, 1 the near pair.
        func leg(front: Bool, side: Int) {
            let near = side == 1, turn = near ? 0.0 : 0.5
            let own = front ? chest : hip
            let phase = p.phase + mix(front ? turn + 0.25 : turn, front ? 0.42 + turn * 0.16 : turn * 0.16, p.bound)
            let g = foot(phase, reach: q.stride * p.step * mix(1, 1.5, p.bound), lift: 2.1 * p.step)
            let dx = (front ? 0.7 : -0.5) + (near ? 0.55 : -0.75)
            var top = V(x: own.x + dx, y: own.y - (front ? q.chest : q.hip) * 0.30)
            var toe = V(x: own.x + dx + (front ? 0.2 : -0.1) + g.x, y: 0.85 + g.y)
            if p.lift > 0.4 { toe.x += (front ? 1 : -1) * min(2.6, p.lift * 0.5); toe.y += min(1.6, p.lift * 0.3) }
            if front {
                toe.x = mix(toe.x, chest.x + (near ? 1.5 : 0.5), s)
                toe.x = mix(toe.x, chest.x + 3.4 + (near ? 0.5 : -0.4), max(l, p.bow))
                if near, p.paw > 0 {                       // up to the mouth
                    toe = mix(toe, V(x: chest.x + q.neck.x + 2.2, y: chest.y + 1.4), p.paw)
                }
            } else {
                toe.x = mix(toe.x, hip.x + 3.5 + (near ? 0.3 : -0.5), max(s, l))
                top = mix(top, V(x: hip.x + 0.4, y: hip.y * 0.8), max(s, l))
            }
            let bend = (front ? 0.35 : -0.75) * (1 - max(s, l)) + g.y * (front ? 0.55 : -0.25)
            let knee = V(x: (top.x + toe.x) / 2 + bend, y: (top.y + toe.y) / 2 + 0.15)
            let w = q.legWidth / 2
            let limb = chain([top, knee, toe], [w * 1.25, w * 1.02, w * 0.92])
            if near { fill(c, limb, q.coat.1, q.coat.1) } else { fill(c, limb, q.far, q.far) }
            // Sock and paw.
            let sock = near ? q.sock : q.far
            fill(c, chain([mix(knee, toe, 0.72), toe], [w * 0.98, w * 0.98]), sock, sock)
            dot(c, toe.x + 0.45, toe.y - 0.12, w * 1.22, w * 0.86, sock)
        }
        leg(front: false, side: 0); leg(front: true, side: 0)

        // Body.
        let mid = V(x: (hip.x + chest.x) / 2, y: (hip.y + chest.y) / 2 + 0.15 + p.curl * 0.7)
        let body = chain([hip, mid, chest], [q.hip, (q.hip + q.chest) / 2 * (isCat ? 0.93 : 0.95) + p.curl * 0.5, q.chest])
        if s < 0.5 && l < 0.5 { leg(front: false, side: 1) }
        fill(c, body, q.coat.0, q.coat.1)
        c.saveGState(); c.addPath(body); c.clip()
        if isCat {
            c.setStrokeColor(rgb(0xD06C1C, 0.85)); c.setLineWidth(0.95)
            for i in 0..<3 {
                let a = mix(hip, chest, 0.12 + Double(i) * 0.27), nx = -(chest.y - hip.y), ny = chest.x - hip.x, n = max(0.01, hypot(nx, ny))
                c.move(to: V(x: a.x + nx / n * 4, y: a.y + ny / n * 4)); c.addLine(to: V(x: a.x + nx / n * 0.9 - 0.3, y: a.y + ny / n * 0.9)); c.strokePath()
            }
        } else if isDog {
            dot(c, mix(hip.x, chest.x, 0.22), mix(hip.y, chest.y, 0.22) + 1.6, 3.3, 2.5, rgb(0xA9673A))
        } else {
            let saddle = chain([V(x: hip.x, y: hip.y + 2.4), V(x: mid.x, y: mid.y + 2.6), V(x: chest.x, y: chest.y + 2.9)], [1.5, 1.7, 1.9])
            fill(c, saddle, rgb(0x5C6D86, 0.9), rgb(0x5C6D86, 0.55))
        }
        dot(c, chest.x + 1.5, chest.y - 1.1, 2.4, 2.9, isCat ? rgb(0xFFF1DF, 0.95) : q.pale)
        c.restoreGState()
        if s >= 0.5 || l >= 0.5 {
            leg(front: false, side: 1)
            dot(c, hip.x + 0.7, hip.y - 0.1, q.hip * 0.92, q.hip * 0.95, q.coat.1)
        }
        leg(front: true, side: 1)
        if p.curl >= 0.5 {      // tail wrapped round the front
            let wrap = chain([V(x: hip.x - 2.2, y: 2.2), V(x: hip.x + 0.5, y: 1.2), V(x: chest.x, y: 1.0), V(x: chest.x + 3, y: 1.5)], isCat ? [1.1, 1.15, 1.1, 0.9] : [1.3, 1.8, 1.8, 1.2])
            fill(c, wrap, isDog ? rgb(0xA9673A) : q.coat.0, isDog ? rgb(0x8E512B) : q.coat.1)
        }

        // Head.
        var h = V(x: chest.x + q.neck.x + p.reach, y: chest.y + q.neck.y - p.drop)
        h.x = mix(h.x, chest.x + q.neck.x * 0.55, s); h.y = mix(h.y, chest.y + q.neck.y * 0.98 - p.drop, s)
        h = mix(h, V(x: chest.x + 2.8, y: q.head * 0.86), max(0, l - s * 0.2) * (0.45 + 0.55 * p.shut))
        h = mix(h, V(x: chest.x + 1.9, y: q.head * 0.92), p.curl)
        h.y = max(h.y, q.head * 0.80)
        if !isCat || s > 0.2 {   // neck
            fill(c, chain([V(x: chest.x + 0.3, y: chest.y + 0.5), h], [q.chest * 0.78, q.head * 0.62]), q.coat.0, q.coat.1)
        }
        if isDog && p.curl < 0.5 {     // collar
            c.setStrokeColor(rgb(0xF0483E)); c.setLineWidth(1.25)
            let n = mix(V(x: chest.x + 0.3, y: chest.y + 0.5), h, 0.42)
            c.move(to: V(x: n.x - 2.3, y: n.y + 0.9)); c.addQuadCurve(to: V(x: n.x + 2.5, y: n.y - 1.0), control: V(x: n.x + 0.6, y: n.y - 1.1)); c.strokePath()
            dot(c, n.x + 1.9, n.y - 1.8, 0.75, 0.75, rgb(0xFFCF4A))
        }
        c.saveGState(); c.translateBy(x: h.x, y: h.y); c.rotate(by: p.look)
        if isCat { catHead(q, p, c) } else if isDog { dogHead(q, p, c) } else { wolfHead(q, p, c) }
        c.restoreGState()
        if p.paw > 0.5 { leg(front: true, side: 1) }
    }

    private static func ear(_ c: CGContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ lean: Double, _ a: CGColor, _ inner: CGColor?) {
        func tri(_ k: Double) -> CGPath {
            shape { p in
                p.move(to: V(x: x - w * k, y: y)); p.addQuadCurve(to: V(x: x + lean, y: y + h * k), control: V(x: x - w * 0.72 * k + lean * 0.4, y: y + h * 0.72 * k))
                p.addQuadCurve(to: V(x: x + w * k, y: y - 0.3), control: V(x: x + w * 0.8 * k + lean * 0.4, y: y + h * 0.62 * k)); p.closeSubpath()
            }
        }
        fill(c, tri(1), a, a)
        if let inner { fill(c, tri(0.55), inner, inner) }
    }

    private static func catHead(_ q: Quad, _ p: PetPose, _ c: CGContext) {
        let e = p.ears * 0.5
        ear(c, -2.0, 2.3, 1.75, 3.7, -0.7 + e, q.coat.1, rgb(0xF7A7A0))
        ear(c, 2.0, 2.4, 1.75, 3.7, 0.6 + e, q.coat.0, rgb(0xFFBFB6))
        fill(c, CGPath(ellipseIn: oval(0, 0, 4.55, 3.85), transform: nil), q.coat.0, q.coat.1)
        c.setStrokeColor(rgb(0xD06C1C)); c.setLineWidth(0.8)
        for x in [-0.6, 0.6, 1.8] { c.move(to: V(x: x, y: 3.55)); c.addLine(to: V(x: x + 0.05, y: 2.3)) }
        c.strokePath()
        dot(c, 1.5, -1.5, 2.25, 1.6, q.pale)
        eye(c, -0.75, 0.35, 0.92, p.shut); eye(c, 3.05, 0.35, 0.86, p.shut)
        dot(c, 1.45, -0.72, 0.62, 0.45, rgb(0xF0797A))
        if p.mouth > 0.15 { dot(c, 1.5, -1.95, 0.75, 0.95 * p.mouth, rgb(0x8C2F39)) }
        if p.tongue > 0.1 { dot(c, 1.7, -2.1 - 0.5 * p.tongue, 0.7, 0.9 * p.tongue, rgb(0xFF8FA0)) }
        c.setStrokeColor(rgb(0xFFFFFF, 0.55)); c.setLineWidth(0.32)
        for (y, d) in [(-0.9, 0.45), (-1.6, -0.35)] {
            c.move(to: V(x: -1.0, y: y)); c.addLine(to: V(x: -4.6, y: y + d)); c.move(to: V(x: 3.6, y: y)); c.addLine(to: V(x: 6.0, y: y + d))
        }
        c.strokePath()
    }

    private static func dogHead(_ q: Quad, _ p: PetPose, _ c: CGContext) {
        let brown = rgb(0xA9673A), dark = rgb(0x8E512B)
        // Far ear, head, brown cap, near ear flopping over it.
        func flop(_ x: Double, _ side: Double, _ a: CGColor, _ b: CGColor) {
            let up = p.ears * 2.6
            fill(c, chain([V(x: x, y: 2.9), V(x: x + side * 1.7, y: 1.9 + up * 0.7), V(x: x + side * 2.1, y: -1.3 + up * 1.6)], [1.2, 1.55, 1.35]), a, b)
        }
        flop(2.5, 0.75, dark, dark)
        fill(c, CGPath(ellipseIn: oval(0, 0.1, 4.3, 3.95), transform: nil), q.coat.0, q.coat.1)
        c.saveGState(); c.addEllipse(in: oval(0, 0.1, 4.3, 3.95)); c.clip()
        dot(c, -2.1, 1.5, 3.1, 3.1, brown)
        dot(c, 4.0, 1.9, 1.7, 2.6, brown)
        c.restoreGState()
        // Muzzle.
        if p.mouth > 0.1 { dot(c, 3.1, -2.2 - p.mouth * 0.5, 1.6, 1.0 + p.mouth * 0.4, rgb(0x7D2C34)) }
        if p.tongue > 0.1 { fill(c, chain([V(x: 3.2, y: -2.1), V(x: 3.5, y: -2.6 - 2.0 * p.tongue)], [0.85, 0.95]), rgb(0xFF93A2), rgb(0xF4697D)) }
        fill(c, CGPath(ellipseIn: oval(3.0, -0.95, 2.75, 1.85), transform: nil), rgb(0xFFFFFF), rgb(0xEFE7DC))
        dot(c, 4.85, -0.05, 1.0, 0.8, rgb(0x2A1F22)); dot(c, 5.0, 0.25, 0.3, 0.18, rgb(0xFFFFFF, 0.7))
        eye(c, -0.35, 0.85, 0.95, p.shut, lid: rgb(0x2A1A12)); eye(c, 3.1, 1.3, 0.85, p.shut, lid: rgb(0x2A1A12))
        flop(-2.3, -0.85, brown, dark)
    }

    private static func wolfHead(_ q: Quad, _ p: PetPose, _ c: CGContext) {
        let e = p.ears * 0.6
        ear(c, -1.0, 2.3, 1.45, 4.0, -0.5 + e, rgb(0x4C5B71), nil)
        ear(c, 1.5, 2.2, 1.45, 4.0, 0.1 + e, q.coat.1, rgb(0x3F4C60))
        // Ruff, then the skull, then a long muzzle.
        for (x, y, r) in [(-3.1, -1.2, 2.0), (-2.2, -2.5, 1.9), (-3.3, 0.6, 1.8)] { dot(c, x, y, r, r, q.coat.1) }
        fill(c, CGPath(ellipseIn: oval(0, 0, 3.95, 3.45), transform: nil), q.coat.0, q.coat.1)
        dot(c, -0.7, -1.9, 2.7, 1.5, q.pale)
        let open = p.mouth
        if open > 0.1 {
            let jaw = shape { j in j.move(to: V(x: 1.2, y: -1.4)); j.addLine(to: V(x: 6.0, y: -1.6 - open * 1.6)); j.addQuadCurve(to: V(x: 1.0, y: -3.2), control: V(x: 3.6, y: -4.2)); j.closeSubpath() }
            fill(c, jaw, rgb(0xDCE5EF), rgb(0xC3CEDB)); dot(c, 3.2, -1.7 - open * 0.4, 1.9, 0.75 * open, rgb(0x7D2C34))
        }
        let muzzle = shape { m in
            m.move(to: V(x: 1.4, y: 1.5)); m.addQuadCurve(to: V(x: 7.1, y: -0.3), control: V(x: 4.2, y: 1.0))
            m.addQuadCurve(to: V(x: 5.9, y: -1.75), control: V(x: 7.4, y: -1.6)); m.addQuadCurve(to: V(x: 0.8, y: -2.4), control: V(x: 3.4, y: -2.6)); m.closeSubpath()
        }
        fill(c, muzzle, q.coat.0, q.pale)
        dot(c, 6.75, -0.35, 0.92, 0.74, rgb(0x20242C)); dot(c, 6.9, -0.08, 0.28, 0.16, rgb(0xFFFFFF, 0.6))
        dot(c, 1.55, 0.65, 1.25, 0.95, rgb(0xE8EEF6, 0.85))
        if p.shut > 0.6 { eye(c, 1.6, 0.6, 0.85, p.shut) } else {
            dot(c, 1.6, 0.6, 0.9, 0.85 * (1 - p.shut), rgb(0xFFC53D)); dot(c, 1.8, 0.6, 0.46, 0.6 * (1 - p.shut), rgb(0x1B1518)); dot(c, 1.95, 0.85, 0.2, 0.2, rgb(0xFFFFFF))
        }
    }

    // MARK: bunny

    static func bunny(_ p: PetPose, _ c: CGContext) {
        let top = rgb(0xF3EBF4), low = rgb(0xCDBFD3), far = rgb(0xA797AF), pale = rgb(0xFFFBFF), pink = rgb(0xF6A9B8)
        let s = p.sit, air = min(1, p.lift / 3)
        var hip = V(x: -2.6, y: 4.0), chest = V(x: 2.2, y: 4.3 + s * 2.6)
        hip.x += s * 1.0; chest.x -= s * 1.6
        let cs = cos(p.pitch), sn = sin(p.pitch)
        func turn(_ a: V) -> V { V(x: a.x * cs - (a.y - 4) * sn, y: 4 + a.x * sn + (a.y - 4) * cs) }
        hip = turn(hip); chest = turn(chest); hip.y -= p.lie * 0.6; chest.y -= p.lie * 1.4
        dot(c, hip.x - 3.8, hip.y + 0.7 + p.wag, 1.75, 1.75, pale)                     // cotton tail
        // Far legs, long back feet that push off and trail in the air.
        func back(_ near: Bool) {
            let o = near ? 0.4 : -0.7, col = near ? low : far
            let heel = mix(V(x: hip.x - 0.6 + o, y: 1.0), V(x: hip.x - 3.4 + o, y: hip.y - 3.0), air), toe = mix(V(x: heel.x + 3.4, y: 0.85), V(x: heel.x - 2.0, y: heel.y - 1.2), air)
            fill(c, chain([V(x: hip.x + o * 0.4, y: hip.y - 0.6), heel], [1.7, 1.0]), col, col)
            fill(c, chain([heel, toe], [0.95, 0.9]), near ? pale : far, near ? pale : far)
        }
        func front(_ near: Bool) {
            let o = near ? 0.5 : -0.5, col = near ? low : far
            var toe = mix(V(x: chest.x + 0.9 + o, y: 0.85), V(x: chest.x + 3.0 + o, y: chest.y - 2.6), air)
            toe = mix(toe, V(x: chest.x + 1.9 + o, y: chest.y - 0.6), max(s * 0.9, 0) * (1 - p.paw))
            toe = mix(toe, V(x: chest.x + 3.0 + o, y: chest.y + 2.1), p.paw)
            fill(c, chain([V(x: chest.x + 0.6 + o * 0.5, y: chest.y - 0.9), toe], [1.05, 0.85]), col, near ? pale : far)
        }
        back(false); front(false)
        let body = chain([hip, chest], [3.75, 2.95])
        fill(c, body, top, low)
        c.saveGState(); c.addPath(body); c.clip(); dot(c, chest.x + 1.4, chest.y - 1.2, 2.2, 2.9, pale); c.restoreGState()
        dot(c, hip.x + 0.3, hip.y - 0.7, 2.7, 2.6, low); dot(c, hip.x + 0.2, hip.y - 0.3, 2.5, 2.3, rgb(0xDDD1E1))
        back(true)

        let h = V(x: chest.x + 2.3 + p.reach - s * 0.6 - p.lie * 0.2, y: chest.y + 3.6 - p.drop)
        c.saveGState(); c.translateBy(x: h.x, y: h.y); c.rotate(by: p.look)
        // Ears trail behind a hop and swing past upright as it lands.
        func lug(_ x: Double, _ a: Double, _ col: CGColor, _ inner: Bool) {
            let ang = 1.75 - p.ears * 1.05 + a, root = V(x: x, y: 2.6)
            let tip = V(x: root.x + cos(ang) * 7.4, y: root.y + sin(ang) * 7.4), bend = V(x: root.x + cos(ang - 0.16) * 4, y: root.y + sin(ang - 0.16) * 4)
            fill(c, chain([root, bend, tip], [0.95, 1.55, 0.85]), col, col)
            if inner { fill(c, chain([mix(root, bend, 0.35), bend, mix(bend, tip, 0.7)], [0.4, 0.8, 0.4]), pink, pink) }
        }
        lug(-0.1, -0.22, low, false); lug(-1.3, 0.16, top, true)
        fill(c, CGPath(ellipseIn: oval(0, 0, 4.0, 3.55), transform: nil), top, low)
        dot(c, 2.4, -1.25, 1.95, 1.5, pale)
        dot(c, 0.35, -1.35, 1.1, 0.7, rgb(0xF9B9C6, 0.75))
        eye(c, 1.0, 0.55, 1.0, p.shut, ink: rgb(0x2B1B2C), lid: rgb(0x4A3650))
        dot(c, 3.75, -0.45 + p.mouth * 0.35, 0.62, 0.48, rgb(0xEF7C93))
        c.restoreGState()
        front(true)
    }

    // MARK: parrot

    static func parrot(_ p: PetPose, _ c: CGContext) {
        let red = rgb(0xFF5A4B), deep = rgb(0xD92F33), yellow = rgb(0xFFC93C), blue = rgb(0x3D8BFF), navy = rgb(0x2560D6)
        let fly = p.wing
        c.saveGState()
        c.translateBy(x: 0, y: 7.2); c.rotate(by: -fly * 0.95 + p.pitch + p.roll * 0.3); c.translateBy(x: 0, y: -7.2)
        // Feathers of an open wing, from the shoulder, longest at the front.
        func wing(_ near: Bool) {
            let root = V(x: 0.4, y: 9.0), beat = p.flap * 1.0 + (near ? 0 : 0.18)
            for i in (0..<6).reversed() {
                let f = Double(i) / 5, ang = .pi + 0.95 - (beat + 0.35) * 1.15 - f * 0.62 * fly, len = (11.0 - f * 4.0) * (0.35 + 0.65 * fly)
                let tip = V(x: root.x + cos(ang) * len, y: root.y + sin(ang) * len)
                let a = near ? (f < 0.35 ? blue : f < 0.7 ? yellow : red) : navy
                fill(c, chain([root, mix(root, tip, 0.55), tip], [1.6, 1.75, 0.8]), a, near ? (f < 0.35 ? navy : a) : navy)
            }
            dot(c, root.x, root.y, 2.2, 2.0, near ? red : navy)
        }
        if fly > 0.25 { wing(false) }
        // Tail: long, layered.
        for (dx, len, col) in [(-0.6, 8.6, navy), (0.1, 7.8, blue), (0.8, 6.4, deep)] {
            let a = 4.05 + p.tail * 0.35 + p.wag * 0.2 - fly * 0.55
            fill(c, chain([V(x: -1.4 + dx, y: 5.2), V(x: -1.4 + dx + cos(a) * len, y: max(0.7 - fly * 6, 5.2 + sin(a) * len))], [1.35, 0.75]), col, col)
        }
        // Feet.
        if fly < 0.6 {
            c.setStrokeColor(rgb(0x8D93A3)); c.setLineWidth(1.0)
            for (x, o) in [(-0.6, 0.5), (1.4, 0.0)] {
                let g = foot(p.phase + o, reach: 1.5 * p.step, lift: 1.6 * p.step)
                c.move(to: V(x: x, y: 3.4)); c.addLine(to: V(x: x + g.x, y: 0.6 + g.y)); c.move(to: V(x: x + g.x - 0.9, y: 0.5 + g.y)); c.addLine(to: V(x: x + g.x + 1.4, y: 0.5 + g.y))
            }
            c.strokePath()
        }
        // Body, then a folded wing in three colours.
        fill(c, chain([V(x: -0.5, y: 5.2), V(x: 0.5, y: 8.3), V(x: 1.0, y: 10.6)], [3.0, 3.35, 2.7]), red, deep)
        if fly <= 0.25 {
            let w = V(x: -0.9, y: 8.9)
            fill(c, chain([w, V(x: -2.1, y: 6.0), V(x: -3.3, y: 3.0)], [2.15, 2.0, 0.8]), blue, navy)
            fill(c, chain([w, V(x: -1.6, y: 6.8)], [2.0, 1.65]), yellow, rgb(0xF0A92B))
            fill(c, chain([V(x: -0.8, y: 9.4), V(x: -1.1, y: 8.2)], [1.95, 1.75]), red, deep)
        } else { wing(true) }
        c.restoreGState()

        // The head stays level while the body tips, the way a bird's does.
        let t = -fly * 0.95 + p.pitch, r = V(x: 1.4 + p.reach, y: 5.6 - p.drop)
        c.saveGState()
        c.translateBy(x: r.x * cos(t) - r.y * sin(t), y: 7.2 + r.x * sin(t) + r.y * cos(t)); c.rotate(by: p.look)
        if p.ears > 0.2 { for (a, l) in [(2.2, 3.6), (1.9, 4.2), (1.6, 3.6)] { fill(c, chain([V(x: -0.8, y: 2.4), V(x: -0.8 + cos(a) * l * p.ears, y: 2.4 + sin(a) * l * p.ears)], [0.9, 0.5]), yellow, yellow) } }
        fill(c, CGPath(ellipseIn: oval(0, 0, 3.6, 3.45), transform: nil), red, deep)
        // Beak: hooked, dark below.
        fill(c, shape { b in b.move(to: V(x: 2.3, y: -0.9)); b.addQuadCurve(to: V(x: 4.6, y: -2.0 - p.mouth * 1.3), control: V(x: 4.0, y: -0.8 - p.mouth * 0.4)); b.addQuadCurve(to: V(x: 1.9, y: -2.5), control: V(x: 3.2, y: -3.1 - p.mouth)); b.closeSubpath() }, rgb(0x3A3F4C), rgb(0x262A34))
        fill(c, shape { b in b.move(to: V(x: 2.2, y: 1.7)); b.addCurve(to: V(x: 5.5, y: -2.4), control1: V(x: 5.0, y: 2.2), control2: V(x: 6.4, y: -0.2)); b.addQuadCurve(to: V(x: 2.3, y: -1.0), control: V(x: 4.2, y: -0.9)); b.closeSubpath() }, rgb(0xFFF6E6), rgb(0xE9D8BC))
        dot(c, 1.25, 0.1, 1.85, 1.75, rgb(0xFFF9F2))
        eye(c, 1.15, 0.45, 0.88, p.shut)
        c.restoreGState()
    }

    // MARK: penguin

    static func penguin(_ p: PetPose, _ c: CGContext) {
        let top = rgb(0x6E88B4), low = rgb(0x465C86), dark = rgb(0x3A4D73), white = rgb(0xFFFFFF), cream = rgb(0xDDE7F5), orange = rgb(0xFFA62E)
        let g = p.slide
        // Feet stay flat on the floor while the body rocks over them.
        func feet(_ at: V) {
            for (x, o) in [(-1.7, 0.0), (1.7, 0.5)] {
                let f = foot(p.phase + o, reach: 1.7 * p.step, lift: 1.5 * p.step)
                dot(c, at.x + x + f.x + 0.5, at.y + 0.75 + f.y, 1.85, 0.85, orange)
            }
        }
        if g < 0.5 { feet(.zero) }
        c.saveGState()
        c.rotate(by: p.roll + p.pitch)
        // Tipping onto the belly: swing the body down and bring it back over the same spot.
        c.translateBy(x: -g * 5.8, y: g * 3.7); c.rotate(by: -g * .pi / 2 * 0.97)
        if g >= 0.5 { for x in [-1.3, 1.5] { fill(c, chain([V(x: x, y: 1.0), V(x: x + 0.2, y: -1.4 + p.wag * 1.4 * (x > 0 ? 1 : -1))], [0.95, 1.15]), orange, orange) } }
        dot(c, -3.1, 1.7, 1.5, 0.9, dark)                                                    // tail
        func flipper(_ near: Bool) {
            let a = near ? -(1.95 - p.flap * 1.25 - g * 0.1) : -(1.2 + p.flap * 1.2), x = near ? -2.5 : 3.5
            fill(c, chain([V(x: x, y: 8.6), V(x: x + cos(a) * 5.2, y: 8.6 + sin(a) * 5.2)], [1.25, 0.75]), near ? dark : low, dark)
        }
        flipper(false)
        let body = chain([V(x: 0, y: 4.9), V(x: 0.1, y: 8.2), V(x: 0.5, y: 12.3)], [4.5, 4.1, 3.45])
        fill(c, body, top, low)
        c.saveGState(); c.addPath(body); c.clip()
        fill(c, chain([V(x: 1.7, y: 4.2), V(x: 1.9, y: 8.3)], [3.75, 3.1]), white, cream)
        c.restoreGState()
        // Head turns level when it's sliding, so it sees where it's going.
        c.translateBy(x: 0.5, y: 12.4 - p.drop); c.rotate(by: p.look + g * 1.42)
        dot(c, 0, 0, 3.6, 3.45, low); fill(c, CGPath(ellipseIn: oval(0, 0.1, 3.6, 3.45), transform: nil), top, low)
        dot(c, 1.55, -0.55, 2.0, 2.0, white); dot(c, 0.55, -1.0, 1.0, 0.75, rgb(0xFFC2A8, 0.9))
        eye(c, 1.35, 0.35, 0.92, p.shut)
        if p.mouth > 0.1 { fill(c, shape { b in b.move(to: V(x: 2.7, y: -0.9)); b.addLine(to: V(x: 5.0, y: -1.2 - p.mouth * 1.1)); b.addLine(to: V(x: 2.5, y: -1.7)); b.closeSubpath() }, rgb(0xE58A1C), rgb(0xE58A1C)) }
        fill(c, shape { b in b.move(to: V(x: 2.8, y: 0.45)); b.addQuadCurve(to: V(x: 5.9, y: -0.85), control: V(x: 5.0, y: 0.2)); b.addQuadCurve(to: V(x: 2.6, y: -1.2), control: V(x: 4.0, y: -1.3)); b.closeSubpath() }, rgb(0xFFBE55), orange)
        c.restoreGState()
        c.saveGState(); c.rotate(by: p.roll + p.pitch); c.translateBy(x: -g * 5.8, y: g * 3.7); c.rotate(by: -g * .pi / 2 * 0.97); flipper(true); c.restoreGState()
    }
}
