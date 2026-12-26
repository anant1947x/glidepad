import Cocoa
import SwiftUI

extension Color {
    static let mintKey = Color(red: 0.43, green: 0.92, blue: 0.80)
    static let periwinkle = Color(red: 0.70, green: 0.66, blue: 1)
    static let amberKey = Color(red: 1, green: 0.79, blue: 0.49)
    static let muted = Color(red: 0.63, green: 0.66, blue: 0.72)
    static let bg = Color(red: 0.079, green: 0.087, blue: 0.113)
    static let card = Color(red: 0.118, green: 0.13, blue: 0.164)
}
extension Edge {
    var tint: Color { self == .left ? .amberKey : (self == .right ? .mintKey : .periwinkle) }
}
extension View {
    func panelStyle(_ r: CGFloat = 15) -> some View {
        self.background(RoundedRectangle(cornerRadius: r, style: .continuous).fill(Color.card))
            .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).stroke(.white.opacity(0.075)))
    }
}
struct StrokeArt: View {
    var pts: [Pt]
    var color: Color = .mintKey
    var line: Double = 2.7
    var fit = false
    var body: some View {
        Canvas { c, size in
            guard !pts.isEmpty else { return }
            var p = Path()
            let xs = pts.map(\.x)
            let ys = pts.map(\.y)
            let x = fit ? xs.min()! : 0
            let y = fit ? ys.min()! : 0
            let w = fit ? xs.max()! - x : 1
            let h = fit ? ys.max()! - y : 1
            let sx = fit ? (size.width - line) / max(w, h * 0.35, 0.0001) : size.width
            let sy = fit ? (size.height - line) / max(h, w * 0.35, 0.0001) : size.height
            for (i, a) in pts.enumerated() {
                let q = CGPoint(
                    x: (a.x - x - w / 2) * sx + size.width / 2, y: (y + h / 2 - a.y) * sy + size.height / 2)
                if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
            }
            c.stroke(
                p, with: .color(color), style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round)
            )
        }
    }
}
struct PadMap: View {
    let pad: Layout
    var zone = Zone.pass
    var trail = [Pt]()
    var learning = false
    var mini = false
    var interactive = false
    var tap: ((Zone) -> Void)?
    var demo: ((Pt?) -> Void)?
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let head = pad.buttons.isEmpty || learning ? 0 : h * pad.height
            let foot = pad.bottom.rail == .off || learning ? 0 : h * pad.width
            let side = w * pad.width
            let middle = h - head - foot
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [
                        Color(red: 0.173, green: 0.19, blue: 0.237),
                        Color(red: 0.104, green: 0.118, blue: 0.15),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing)
                dots
                if !learning {
                    ForEach(Array(pad.spans.enumerated()), id: \.offset) { i, span in
                        let a = pad.buttons[i]
                        tile(a.kind.symbol, .white, zone == .button(i), a.kind != .off)
                            .frame(width: max(1, w * (span.upperBound - span.lowerBound)), height: head)
                            .offset(x: w * span.lowerBound).help(a.title)
                    }
                    ForEach([Edge.left, .right], id: \.self) { e in
                        let spec = pad[e]
                        tile(spec.rail.symbol, e.tint, zone == .rail(e), spec.rail != .off, vertical: true)
                            .frame(width: side, height: middle).offset(x: e == .left ? 0 : w - side, y: head)
                            .help(spec.rail.rawValue)
                    }
                    if foot > 0 {
                        tile(pad.bottom.rail.symbol, .periwinkle, zone == .rail(.bottom), true)
                            .frame(width: w, height: foot).offset(y: h - foot).help(pad.bottom.rail.rawValue)
                    }
                }
                if trail.isEmpty {
                    VStack(spacing: mini ? 6 : 10) {
                        if learning || interactive {
                            Image(systemName: learning ? "scribble.variable" : "hand.point.up.left.fill")
                                .font(.system(size: 25)).foregroundStyle(Color.mintKey)
                            Text(learning ? "Trace your shape here" : "Try a control").font(
                                .system(size: 13, weight: .medium))
                        } else if !pad.enabledShapes.isEmpty {
                            let shapes = pad.enabledShapes
                            HStack(spacing: mini ? 12 : 22) {
                                ForEach(shapes.prefix(4)) { s in
                                    if let points = s.samples.first {
                                        StrokeArt(
                                            pts: points, color: .periwinkle, line: mini ? 2.2 : 3, fit: true
                                        )
                                        .frame(width: mini ? 19 : 26, height: mini ? 19 : 26).help(
                                            s.name + " · " + s.action.title)
                                    }
                                }
                            }
                            Text("\(shapes.count) gesture\(shapes.count == 1 ? "" : "s")").font(
                                .system(size: mini ? 10 : 12, weight: .medium)
                            ).foregroundStyle(Color.muted)
                        } else {
                            Text("Pointer").foregroundStyle(Color.muted)
                        }
                    }.frame(width: w, height: middle).offset(y: head)
                }
                if zone == .canvas && !trail.isEmpty {
                    StrokeArt(pts: trail, color: .periwinkle, line: mini ? 2.4 : 3.5).shadow(
                        color: .periwinkle.opacity(0.5), radius: 6)
                }
                if let p = trail.last {
                    Circle().fill(.white).frame(width: 11, height: 11)
                        .shadow(color: .white, radius: 7).position(x: p.x * w, y: (1 - p.y) * h)
                }
            }.clipShape(RoundedRectangle(cornerRadius: mini ? 15 : 21, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: mini ? 15 : 21, style: .continuous).stroke(
                        .white.opacity(0.23), lineWidth: 1)
                )
                .contentShape(Rectangle())
                .onTapGesture { loc in
                    let p = point(loc, w, h)
                    if !pad.buttons.isEmpty && p.y >= 1 - pad.height {
                        tap?(.button(pad.spans.firstIndex(where: { $0.contains(p.x) }) ?? 0))
                    } else if p.y <= pad.width && pad.bottom.rail != .off {
                        tap?(.rail(.bottom))
                    } else if p.x <= pad.width {
                        tap?(.rail(.left))
                    } else if p.x >= 1 - pad.width {
                        tap?(.rail(.right))
                    } else {
                        tap?(.canvas)
                    }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { v in
                        demo?(point(v.location, w, h))
                    }.onEnded { v in
                        demo?(point(v.location, w, h))
                        demo?(nil)
                    }, including: demo == nil ? .none : .all)
        }
    }
    func point(_ p: CGPoint, _ w: CGFloat, _ h: CGFloat) -> Pt {
        Pt(max(0, min(1, p.x / w)), max(0, min(1, 1 - p.y / h)))
    }
    var dots: some View {
        Canvas { c, s in
            for x in stride(from: s.width / 2 - 14 * floor(s.width / 28), to: s.width, by: 14) {
                for y in stride(from: s.height / 2 - 14 * floor(s.height / 28), to: s.height, by: 14) {
                    c.fill(
                        Path(ellipseIn: CGRect(x: x, y: y, width: 1.5, height: 1.5)),
                        with: .color(.white.opacity(0.12)))
                }
            }
        }
    }
    func tile(_ symbol: String, _ color: Color, _ active: Bool, _ on: Bool, vertical: Bool = false)
        -> some View
    {
        ZStack {
            if on {
                RoundedRectangle(cornerRadius: mini ? 10 : 14, style: .continuous).fill(
                    color.opacity(active ? 0.85 : (color == .white ? 0.07 : 0.115))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: mini ? 10 : 14, style: .continuous).stroke(
                        color.opacity(active ? 0.9 : 0.14)))
                VStack(spacing: mini ? 7 : 12) {
                    if vertical {
                        Image(systemName: "chevron.up").font(.system(size: 9, weight: .bold)).opacity(0.6)
                    }
                    Image(systemName: symbol).font(.system(size: mini ? 13 : 16, weight: .medium))
                    if vertical {
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).opacity(0.6)
                    }
                }.foregroundStyle(active ? Color.bg : color)
            }
        }.padding(mini ? 3 : 4)
    }
}
struct ResultStrip: View {
    var response: Feedback?
    var message: String
    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: response?.symbol ?? "hand.point.up.left").foregroundStyle(Color.mintKey).frame(
                width: 19)
            Text(response?.title ?? message).font(.system(size: 13, weight: .medium)).lineLimit(1)
                .truncationMode(.middle)
            if let f = response?.level {
                ProgressView(value: min(1, f)).frame(maxWidth: 88).tint(.mintKey)
                Text("\(Int(round(f*100)))%").monospacedDigit().font(.caption)
            }
        }.frame(maxWidth: .infinity)
    }
}
struct HUDView: View {
    let model: Controller
    var body: some View {
        VStack(spacing: 10) {
            if model.prefs.overlay == .full {
                PadMap(pad: model.currentLayout, zone: model.zone, trail: model.trail, mini: true)
                    .frame(width: 316, height: 186)
            } else if model.zone == .canvas {
                StrokeArt(pts: model.trail, color: .periwinkle, line: 2).frame(width: 146, height: 75)
            }
            ResultStrip(
                response: model.feedback,
                message: model.zone == .canvas ? "Drawing…" : model.currentLayout.name + "  ·  Glidepad"
            ).frame(height: 22)
        }.padding(13).frame(width: 342)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
            .background(Color.bg.opacity(0.84), in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.18)))
            .frame(maxHeight: .infinity, alignment: .bottom).preferredColorScheme(.dark)
    }
}
final class Overlay {
    let panel: NSPanel
    init(_ model: Controller) {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 342, height: 244),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        let view = NSHostingView(rootView: HUDView(model: model))
        view.sizingOptions = []
        panel.contentView = view
    }
    func show(_ model: Controller) {
        let p = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(p) }) ?? NSScreen.main else {
            return
        }
        let area = screen.visibleFrame.insetBy(dx: 12, dy: 12)
        let pointer = model.prefs.position == .pointer
        let h: CGFloat = model.prefs.overlay == .full ? 247 : 137
        let x = pointer ? min(area.maxX - 344, max(area.minX, p.x + 18)) : area.midX - 172
        let y = pointer ? min(area.maxY - h, max(area.minY, p.y + 18)) : area.minY + 12
        panel.setFrame(NSRect(x: x, y: y, width: 344, height: h), display: true)
        panel.orderFrontRegardless()
    }
    func hide() { panel.orderOut(nil) }
}
