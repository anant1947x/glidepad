import Foundation

// Resample by path length so recognition is independent of drawing speed.
enum Matcher {
    static func length(_ pts: [Pt]) -> Double {
        zip(pts, pts.dropFirst()).reduce(0) { $0 + $1.0.distance($1.1) }
    }
    static func resample(_ pts: [Pt], count: Int = 48) -> [Pt] {
        let len = length(pts)
        guard pts.count > 1, len > 0.00001, count >= 2 else { return [] }
        var out = [pts[0]]
        var travelled = 0.0
        let step = len / Double(count - 1)
        for (a, b) in zip(pts, pts.dropFirst()) {
            let span = a.distance(b)
            if span < 0.000001 { continue }
            while out.count < count - 1 && Double(out.count) * step <= travelled + span {
                out.append(a.mix(b, max(0, (Double(out.count) * step - travelled) / span)))
            }
            travelled += span
        }
        out.append(pts.last!)
        return out
    }
    struct Pattern {
        let points: [Pt]
        let closed: Bool
        let turns: Double
        init?(_ raw: [Pt]) {
            let curve = Matcher.resample(raw)
            guard curve.count == 48 else { return nil }
            let x = curve.map(\.x)
            let y = curve.map(\.y)
            let w = x.max()! - x.min()!
            let h = y.max()! - y.min()!
            let scale = max(w, h)
            guard scale > 0.001 else { return nil }
            let cx = x.reduce(0, +) / 48
            let cy = y.reduce(0, +) / 48
            points = curve.map { Pt(($0.x - cx) / max(w, 0.52 * scale), ($0.y - cy) / max(h, 0.52 * scale)) }
            turns = Matcher.length(points)
            closed = points[0].distance(points[47]) < 0.39 && turns > 2.0
        }
        func distance(_ other: Pattern) -> Double {
            var best = Double.infinity
            let ring = closed && other.closed
            let n = ring ? 47 : 48
            for shift in 0..<(ring ? n : 1) {
                for sign in (ring ? [1, -1] : [1]) {
                    var error = 0.0
                    for i in 0..<n {
                        error += points[i].distance(other.points[(n + shift + sign * i) % n])
                        if error >= best * Double(n) { break }
                    }
                    best = min(best, error / Double(n))
                }
            }
            return best + 0.045 * abs(turns - other.turns)
        }
    }
    private static let minimumSeparation = 0.023

    static func conflict(_ samples: [[Pt]], in rules: [ShapeRule]) -> ShapeRule? {
        let candidates = samples.compactMap(Pattern.init)
        return rules.first { rule in
            rule.action.kind != .off
                && rule.samples.compactMap(Pattern.init).contains { existing in
                    candidates.contains { $0.distance(existing) < minimumSeparation }
                }
        }
    }

    static func match(_ path: [Pt], in rules: [ShapeRule]) -> ShapeRule? {
        guard length(path) > 0.11, let p = Pattern(path) else { return nil }
        let ranked = rules.compactMap { r -> (ShapeRule, Double)? in
            guard r.action.kind != .off,
                let score = r.samples.compactMap({ Pattern($0) }).map({ p.distance($0) }).min()
            else { return nil }
            return (r, score)
        }.sorted { $0.1 < $1.1 }
        guard let best = ranked.first, best.1 < 0.205 else { return nil }
        if ranked.count > 1 && ranked[1].1 - best.1 < minimumSeparation { return nil }
        return best.0
    }
}
enum Zone: Equatable {
    case pass, canvas
    case button(Int)
    case rail(Edge)
    static func hit(_ p: Pt, _ pad: Layout) -> Zone {
        if !pad.buttons.isEmpty && p.y >= 1 - pad.height {
            let index = pad.spans.firstIndex(where: { $0.contains(p.x) }) ?? pad.buttons.count - 1
            return pad.buttons[index].kind == .off ? .pass : .button(index)
        }
        if p.y <= pad.width && pad.bottom.rail != .off { return .rail(.bottom) }
        if p.x <= pad.width { return pad.left.rail == .off ? .pass : .rail(.left) }
        if p.x >= 1 - pad.width { return pad.right.rail == .off ? .pass : .rail(.right) }
        return pad.enabledShapes.isEmpty ? .pass : .canvas
    }
}
enum Effect: Equatable {
    case step(Edge, Int)
    case run(Action, String)
    case drawing([Pt])
    case miss
}
struct Engine {
    var layout: Layout
    var learning = false
    private(set) var zone = Zone.pass
    private(set) var path = [Pt]()
    private(set) var blocked = false
    private var began = 0.0
    private var lastTime = -Double.infinity
    private var lastValue = 0.0
    private var extent = 0.0
    private var finger: Int?
    init(_ layout: Layout, learning: Bool = false) {
        self.layout = layout
        self.learning = learning
    }
    var stopMotion: Bool { zone != .pass && !blocked }
    var stopClick: Bool { stopMotion && (zone != .canvas || learning || extent > 0.03) }
    mutating func cancel() {
        zone = .pass
        path = []
        finger = nil
        blocked = false
        extent = 0
        lastTime = -.infinity
    }
    mutating func frame(_ p: Pt?, fingers: Int, id: Int = 1, time: Double) -> Effect? {
        if fingers == 0 {
            defer { cancel() }
            guard time.isFinite, time >= lastTime else { return nil }
            return finish(time)
        }
        guard !blocked, fingers == 1, time.isFinite, time >= lastTime, let p, (0...1).contains(p.x),
            (0...1).contains(p.y),
            finger == nil || finger == id
        else {
            cancel()
            blocked = true
            return nil
        }
        lastTime = time
        if path.isEmpty {
            finger = id
            began = time
            path = [p]
            zone = learning ? .canvas : Zone.hit(p, layout)
            lastValue = zone == .rail(.bottom) ? p.x : p.y
            return nil
        }
        if zone == .pass { return nil }
        extent = max(extent, p.distance(path[0]))
        if p.distance(path.last!) > 0.002 && path.count < 1024 { path.append(p) }
        guard case .rail(let edge) = zone else { return nil }
        let spec = layout[edge]
        let units: Double
        switch spec.rail {
        case .scroll: units = 0.009
        case .volume, .brightness, .keyboard: units = 0.045
        case .seek: units = 0.075
        default: units = 0.105
        }
        let delta = (edge == .bottom ? p.x : p.y) - lastValue
        let step = units / layout.speed
        // Include exact thresholds despite floating-point subtraction near a boundary.
        let count = Int(delta / step + (delta < 0 ? -1e-9 : 1e-9))
        guard count != 0 else { return nil }
        lastValue += Double(count) * step
        // A single level write can cover the whole range. Bound repeated shortcuts
        // separately so a delayed frame cannot produce a burst of keystrokes.
        let limit: Int
        switch spec.rail {
        case .volume, .brightness, .keyboard, .scroll: limit = 16
        case .spaces, .custom: limit = 1
        default: limit = 4
        }
        return .step(edge, max(-limit, min(limit, count)) * (spec.reversed ? -1 : 1))
    }
    private func finish(_ now: Double) -> Effect? {
        guard !blocked, !path.isEmpty, now >= began else { return nil }
        switch zone {
        case .button(let index):
            if now - began < 0.7 && extent < 0.085 { return .run(layout.buttons[index], "") }
        case .canvas:
            guard extent > 0.045, Matcher.length(path) > 0.11, now - began < 10 else {
                return learning ? .miss : nil
            }
            if learning { return .drawing(Matcher.resample(path, count: 80)) }
            if let shape = Matcher.match(path, in: layout.enabledShapes) {
                return .run(shape.action, shape.name)
            }
            return .miss
        default: break
        }
        return nil
    }
}
