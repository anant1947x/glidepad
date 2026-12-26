import Foundation

struct Pt: Codable, Hashable {
    var x: Double, y: Double
    init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }
    func distance(_ p: Pt) -> Double { hypot(x - p.x, y - p.y) }
    func mix(_ p: Pt, _ t: Double) -> Pt { Pt(x + (p.x - x) * t, y + (p.y - y) * t) }
}

enum Trigger: String, CaseIterable, Codable {
    case rightCmd = "Right ⌘"
    case leftCmd = "Left ⌘"
    case rightOpt = "Right ⌥"
    case leftOpt = "Left ⌥"
    case rightCtl = "Right ⌃"
    case leftCtl = "Left ⌃"
    case rightShift = "Right ⇧"
    case leftShift = "Left ⇧"
    case fn = "fn"
    var mask: UInt64 {
        switch self {
        case .rightCmd: return 16
        case .leftCmd: return 8
        case .leftShift: return 2
        case .rightShift: return 4
        case .leftCtl: return 1
        case .rightCtl: return 0x2000
        case .rightOpt: return 64
        case .leftOpt: return 32
        case .fn: return 1 << 23
        }
    }
    var code: UInt16 {
        switch self {
        case .rightCmd: return 54
        case .leftCmd: return 55
        case .leftShift: return 56
        case .rightShift: return 60
        case .leftCtl: return 59
        case .rightCtl: return 62
        case .rightOpt: return 61
        case .leftOpt: return 58
        case .fn: return 63
        }
    }
}
enum OverlayStyle: String, Codable, CaseIterable {
    case compact = "Compact"
    case full = "Full pad"
    case off = "Hidden"
}
enum Corner: String, Codable, CaseIterable {
    case bottom = "Bottom of screen"
    case pointer = "Near pointer"
}

enum Kind: String, Codable, CaseIterable {
    case play = "Play / pause"
    case prev = "Previous track"
    case next = "Next track"
    case mute = "Mute"
    case louder = "Volume up"
    case quieter = "Volume down"
    case brighter = "Brightness up"
    case dimmer = "Brightness down"
    case sleep = "Sleep display"
    case lock = "Lock screen"
    case screen = "Capture screen"
    case region = "Capture area"
    case capture = "Screenshot tools"
    case mission = "Mission Control"
    case windows = "App windows"
    case desktop = "Show desktop"
    case spotlight = "Spotlight"
    case lastApp = "Last app"
    case copy = "Copy"
    case paste = "Paste"
    case cut = "Cut"
    case undo = "Undo"
    case redo = "Redo"
    case all = "Select all"
    case find = "Find"
    case save = "Save"
    case newTab = "New tab"
    case closeTab = "Close tab"
    case nextTab = "Next tab"
    case prevTab = "Previous tab"
    case back = "Back"
    case forward = "Forward"
    case refresh = "Reload"
    case minimize = "Minimize"
    case fullscreen = "Full screen"
    case zoomIn = "Zoom in"
    case zoomOut = "Zoom out"
    case file = "Open app, file or folder"
    case link = "Open website"
    case keys = "Keyboard shortcut"
    case type = "Type text"
    case shortcut = "Run Shortcut"
    case off = "Off"
    var symbol: String {
        switch self {
        case .play: return "playpause.fill"
        case .prev: return "backward.end.fill"
        case .next: return "forward.end.fill"
        case .mute: return "speaker.slash.fill"
        case .louder: return "speaker.plus.fill"
        case .quieter: return "speaker.minus.fill"
        case .brighter: return "sun.max.fill"
        case .dimmer: return "sun.min.fill"
        case .sleep: return "moon.fill"
        case .lock: return "lock.fill"
        case .screen, .region, .capture: return "camera.viewfinder"
        case .mission: return "rectangle.3.group"
        case .windows: return "square.on.square"
        case .desktop: return "desktopcomputer"
        case .spotlight, .find: return "magnifyingglass"
        case .lastApp: return "arrow.left.arrow.right"
        case .copy: return "doc.on.doc"
        case .paste: return "doc.on.clipboard"
        case .cut: return "scissors"
        case .undo: return "arrow.uturn.backward"
        case .redo: return "arrow.uturn.forward"
        case .all: return "selection.pin.in.out"
        case .save: return "square.and.arrow.down"
        case .newTab: return "plus.square"
        case .closeTab: return "xmark.square"
        case .nextTab: return "arrow.right.square"
        case .prevTab: return "arrow.left.square"
        case .back: return "chevron.left"
        case .forward: return "chevron.right"
        case .refresh: return "arrow.clockwise"
        case .minimize: return "minus.circle"
        case .fullscreen: return "arrow.up.left.and.arrow.down.right"
        case .zoomIn: return "plus.magnifyingglass"
        case .zoomOut: return "minus.magnifyingglass"
        case .file: return "folder"
        case .link: return "link"
        case .keys: return "command"
        case .type: return "text.cursor"
        case .shortcut: return "square.stack.3d.up"
        case .off: return "minus"
        }
    }
    static let sections: [(String, [Kind])] = [
        ("Audio", [.play, .prev, .next, .mute, .louder, .quieter]),
        ("Display", [.brighter, .dimmer, .sleep, .lock, .screen, .region, .capture]),
        ("System", [.mission, .windows, .desktop, .spotlight, .lastApp]),
        ("Editing", [.copy, .paste, .cut, .undo, .redo, .all, .find, .save]),
        (
            "Navigation",
            [
                .newTab, .closeTab, .prevTab, .nextTab, .back, .forward, .refresh, .minimize, .fullscreen,
                .zoomIn, .zoomOut,
            ]
        ),
        ("Custom", [.file, .link, .keys, .type, .shortcut]), ("Disable", [.off]),
    ]
}
struct Action: Codable, Hashable {
    var kind: Kind
    var value = ""
    var keyCode: UInt16? = nil
    var flags: UInt64 = 0
    init(_ kind: Kind, _ value: String = "", _ keyCode: UInt16? = nil, _ flags: UInt64 = 0) {
        self.kind = kind
        self.value = value
        self.keyCode = keyCode
        self.flags = flags
    }
    var title: String {
        if value.isEmpty { return kind.rawValue }
        switch kind {
        case .file: return URL(fileURLWithPath: value).deletingPathExtension().lastPathComponent
        case .keys, .shortcut: return value
        case .link: return URL(string: value)?.host ?? kind.rawValue
        default: return kind.rawValue
        }
    }
    var configured: Bool {
        guard value.utf8.count <= 8192, (keyCode ?? 0) < 128, flags & ~UInt64(0x1e0000) == 0 else {
            return false
        }
        switch kind {
        case .file: return value.hasPrefix("/") && !value.contains("\0")
        case .link:
            guard let url = URL(string: value), let host = url.host, !host.isEmpty else { return false }
            return ["http", "https"].contains(url.scheme?.lowercased() ?? "")
        case .type: return !value.isEmpty
        case .shortcut: return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .keys: return keyCode != nil
        default: return true
        }
    }
}
enum Rail: String, CaseIterable, Codable {
    case brightness = "Brightness"
    case volume = "Volume"
    case keyboard = "Key backlight"
    case scroll = "Scroll"
    case zoom = "Zoom"
    case apps = "Switch apps"
    case tabs = "Switch tabs"
    case spaces = "Switch desktops"
    case undo = "Undo / redo"
    case seek = "Seek media"
    case custom = "Custom pair"
    case off = "Off"
    var symbol: String {
        switch self {
        case .brightness: return "sun.max.fill"
        case .volume: return "speaker.wave.2.fill"
        case .keyboard: return "light.max"
        case .scroll: return "arrow.up.and.down"
        case .zoom: return "plus.magnifyingglass"
        case .apps: return "square.stack"
        case .tabs: return "rectangle.on.rectangle"
        case .spaces: return "rectangle.split.3x1"
        case .undo: return "arrow.uturn.left"
        case .seek: return "forward.fill"
        case .custom: return "slider.horizontal.3"
        case .off: return "minus"
        }
    }
}
struct SliderSpec: Codable, Hashable {
    var rail: Rail
    var reversed = false
    var up = Action(.zoomIn)
    var down = Action(.zoomOut)
    init(_ r: Rail) { rail = r }
}
enum Edge: String, CaseIterable, Codable {
    case left = "Left"
    case right = "Right"
    case bottom = "Bottom"
}
struct ShapeRule: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var samples: [[Pt]]
    var action: Action
    static var starters: [ShapeRule] {
        let circle = (0...64).map { i -> Pt in
            let t = Double(i) * Double.pi / 32
            return Pt(0.5 + cos(t) * 0.17, 0.47 + sin(t) * 0.25)
        }
        return [
            ShapeRule(name: "Circle", samples: [circle], action: Action(.mission)),
            ShapeRule(
                name: "Check", samples: [[Pt(0.3, 0.45), Pt(0.45, 0.24), Pt(0.71, 0.7)]],
                action: Action(.play)),
            ShapeRule(
                name: "Z", samples: [[Pt(0.32, 0.72), Pt(0.68, 0.72), Pt(0.32, 0.2), Pt(0.68, 0.2)]],
                action: Action(.spotlight)),
        ]
    }
}
struct Layout: Codable, Hashable, Identifiable {
    var id = UUID()
    var name = "All apps"
    var bundle: String? = nil
    var left = SliderSpec(.brightness), right = SliderSpec(.volume), bottom = SliderSpec(.off)
    var buttons = [Action(.prev), Action(.play), Action(.next)]
    var weights = [1.0, 1.0, 1.0]
    var width = 0.12, height = 0.19
    var speed = 1.0
    var drawing = true
    var shapes = ShapeRule.starters
    var enabledShapes: [ShapeRule] {
        drawing ? shapes.filter { $0.action.kind != .off } : []
    }
    subscript(_ edge: Edge) -> SliderSpec {
        get {
            switch edge {
            case .left: return left
            case .right: return right
            case .bottom: return bottom
            }
        }
        set {
            switch edge {
            case .left: left = newValue
            case .right: right = newValue
            case .bottom: bottom = newValue
            }
        }
    }
    var spans: [ClosedRange<Double>] {
        let values =
            buttons.count <= 3
            ? Array(weights.prefix(buttons.count)) : Array(repeating: 1.0, count: buttons.count)
        let total = values.reduce(0, +)
        var cursor = 0.0
        return values.map { w in
            let a = cursor
            cursor += w / total
            return a...cursor
        }
    }
    func valid() -> Bool {
        guard (0...8).contains(buttons.count), weights.count == 3,
            weights.allSatisfy({ (0.4...3).contains($0) }),
            (0.06...0.23).contains(width), (0.10...0.32).contains(height), (0.4...2.5).contains(speed),
            shapes.count <= 64, Set(shapes.map(\.id)).count == shapes.count, name.count <= 150
        else { return false }
        guard
            shapes.allSatisfy({ s in
                !s.samples.isEmpty && s.samples.count <= 3 && s.name.count <= 60
                    && s.samples.allSatisfy {
                        (2...1024).contains($0.count)
                            && $0.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) }
                    }
            })
        else { return false }
        guard buttons.allSatisfy(\.configured), shapes.allSatisfy({ $0.action.configured }) else {
            return false
        }
        return Edge.allCases.allSatisfy {
            let spec = self[$0]
            return spec.rail != .custom || (spec.up.configured && spec.down.configured)
        }
    }
}
struct Prefs: Codable {
    var triggers = [Trigger.rightCmd]
    var layouts = [Layout()]
    var overlay = OverlayStyle.full
    var position = Corner.bottom
    var haptic = true
    var enabled = true
    var triggerName: String { triggers.map(\.rawValue).joined(separator: " + ") }
    func layout(for app: String?) -> Layout { layouts.first(where: { $0.bundle == app }) ?? layouts[0] }
    func matches(_ flags: UInt64) -> Bool {
        !triggers.isEmpty && triggers.allSatisfy { flags & $0.mask != 0 }
    }
    var valid: Bool {
        !triggers.isEmpty && Set(triggers).count == triggers.count && !layouts.isEmpty
            && layouts.first?.bundle == nil
            && Set(layouts.dropFirst().compactMap(\.bundle)).count == layouts.count - 1
            && Set(layouts.map(\.id)).count == layouts.count && layouts.allSatisfy { $0.valid() }
    }
}
