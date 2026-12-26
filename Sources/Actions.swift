import Carbon.HIToolbox
import Cocoa

struct Feedback {
    var title: String
    var symbol: String
    var level: Double?
    init(_ title: String, _ symbol: String, _ level: Double? = nil) {
        self.title = title
        self.symbol = symbol
        self.level = level
    }
}

final class Actions {
    private let source = CGEventSource(stateID: .privateState)
    private var order = [pid_t]()
    private var switching = [NSRunningApplication]()
    private var selected = 0
    private var seeking: Int?
    private var seekEnd: DispatchWorkItem?
    static let marker: Int64 = 0x47_4C49_4445
    init() {
        order = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.map(
            \.processIdentifier)
        noteActivation()
    }
    func noteActivation() {
        if let app = NSWorkspace.shared.frontmostApplication, app.activationPolicy == .regular {
            order.removeAll { $0 == app.processIdentifier }
            order.insert(app.processIdentifier, at: 0)
        }
    }
    private func moveApp(_ steps: Int) -> Feedback {
        if switching.isEmpty {
            noteActivation()
            switching = order.compactMap { NSRunningApplication(processIdentifier: $0) }.filter {
                !$0.isTerminated && $0.activationPolicy == .regular
            }
            selected = 0
        }
        guard switching.count > 1 else { return Feedback("No other app", "square.stack") }
        selected = (selected + steps % switching.count + switching.count) % switching.count
        let target = switching[selected]
        target.activate(options: [])
        return Feedback(target.localizedName ?? "Switch apps", "square.stack")
    }
    func endStroke() {
        switching = []
        selected = 0
    }
    private func send(_ e: CGEvent?) {
        e?.setIntegerValueField(.eventSourceUserData, value: Self.marker)
        e?.post(tap: .cgSessionEventTap)
    }
    private func key(_ code: UInt16, _ flags: CGEventFlags = []) {
        for pressed in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: pressed)
            event?.flags = flags
            send(event)
        }
    }
    private func type(_ text: String) {
        var part = [UniChar]()
        func sendPart() {
            guard !part.isEmpty else { return }
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)
                e?.flags = []
                e?.keyboardSetUnicodeString(stringLength: part.count, unicodeString: part)
                send(e)
            }
            part = []
        }
        for u in text.unicodeScalars {
            let bytes = Array(u.utf16)
            if part.count + bytes.count > 18 { sendPart() }
            part += bytes
        }
        sendPart()
    }
    private func mediaEvent(_ number: Int, _ down: Bool) {
        let bits = down ? 0xa00 : 0xb00
        let event = NSEvent.otherEvent(
            with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(bits)),
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil, subtype: 8,
            data1: (number << 16) | bits, data2: -1)
        send(event?.cgEvent)
    }
    private func media(_ number: Int) {
        mediaEvent(number, true)
        mediaEvent(number, false)
    }
    func stopSeek() {
        seekEnd?.cancel()
        if let n = seeking {
            mediaEvent(n, false)
            seeking = nil
        }
    }
    private func seek(_ amount: Int) {
        let code = amount > 0 ? 19 : 20
        if seeking != code {
            stopSeek()
            mediaEvent(code, true)
            seeking = code
        }
        seekEnd?.cancel()
        let end = DispatchWorkItem { [weak self] in self?.stopSeek() }
        seekEnd = end
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.52, execute: end)
    }
    private func adjust(_ index: Int32, _ n: Int, _ rail: Rail) -> Feedback {
        let result = padAdjust(index, Float(n) / 16)
        if result >= 0 { return Feedback(rail.rawValue, rail.symbol, Double(result)) }
        let codes = [(0, 1), (2, 3), (21, 22)][Int(index)]
        for _ in 0..<abs(n) { media(n > 0 ? codes.0 : codes.1) }
        return Feedback(rail.rawValue, rail.symbol)
    }
    func step(_ spec: SliderSpec, _ n: Int) -> Feedback {
        let rail = spec.rail
        let up = n > 0
        switch rail {
        case .volume: return adjust(0, n, rail)
        case .brightness: return adjust(1, n, rail)
        case .keyboard: return adjust(2, n, rail)
        case .scroll:
            let e = CGEvent(
                scrollWheelEvent2Source: source, units: .pixel, wheelCount: 1, wheel1: Int32(n * 14),
                wheel2: 0, wheel3: 0)
            e?.flags = []
            send(e)
        case .apps: return moveApp(n)
        case .seek: seek(n)
        case .spaces: key(up ? 124 : 123, .maskControl)
        case .custom: return run(up ? spec.up : spec.down)
        case .zoom, .tabs, .undo:
            let kind: Kind =
                rail == .zoom
                ? (up ? .zoomIn : .zoomOut)
                : (rail == .tabs ? (up ? .nextTab : .prevTab) : (up ? .redo : .undo))
            for _ in 0..<abs(n) { _ = run(Action(kind)) }
            return Feedback(kind.rawValue, kind.symbol)
        case .off: break
        }
        return Feedback(rail.rawValue, rail.symbol)
    }
    func run(_ a: Action) -> Feedback {
        let cmd = CGEventFlags.maskCommand
        let cs: CGEventFlags = [.maskCommand, .maskShift]
        let cc: CGEventFlags = [.maskCommand, .maskControl]
        guard a.configured else { return Feedback("Finish setting up this action", "exclamationmark.circle") }
        switch a.kind {
        case .off: break
        case .prev: media(18)
        case .play: media(16)
        case .next: media(17)
        case .mute:
            let result = padMute()
            if result < 0 { media(7) }
            if result == 0 { return Feedback("Sound on", "speaker.wave.2") }
        case .louder, .quieter: return adjust(0, a.kind == .louder ? 1 : -1, .volume)
        case .brighter, .dimmer: return adjust(1, a.kind == .brighter ? 1 : -1, .brightness)
        case .sleep:
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            p.arguments = ["displaysleepnow"]
            do { try p.run() } catch { return Feedback("Couldn’t sleep display", "exclamationmark.circle") }
        case .lock: key(12, cc)
        case .screen: key(20, cs)
        case .region: key(21, cs)
        case .capture: key(23, cs)
        case .mission: key(126, .maskControl)
        case .windows: key(125, .maskControl)
        case .desktop: key(103, .maskSecondaryFn)
        case .spotlight: key(49, cmd)
        case .lastApp:
            endStroke()
            let feedback = moveApp(1)
            endStroke()
            return feedback
        case .copy: key(8, cmd)
        case .paste: key(9, cmd)
        case .cut: key(7, cmd)
        case .undo: key(6, cmd)
        case .redo: key(6, cs)
        case .all: key(0, cmd)
        case .find: key(3, cmd)
        case .save: key(1, cmd)
        case .newTab: key(17, cmd)
        case .closeTab: key(13, cmd)
        case .nextTab: key(48, .maskControl)
        case .prevTab: key(48, [.maskControl, .maskShift])
        case .back: key(33, cmd)
        case .forward: key(30, cmd)
        case .refresh: key(15, cmd)
        case .minimize: key(46, cmd)
        case .fullscreen: key(3, cc)
        case .zoomIn: key(24, cmd)
        case .zoomOut: key(27, cmd)
        case .keys: if let code = a.keyCode { key(code, CGEventFlags(rawValue: a.flags)) }
        case .type: type(a.value)
        case .file:
            if !NSWorkspace.shared.open(URL(fileURLWithPath: a.value)) {
                return Feedback("Can’t open item", "questionmark.folder")
            }
        case .link: if let url = URL(string: a.value) { _ = NSWorkspace.shared.open(url) }
        case .shortcut:
            var u = URLComponents(string: "shortcuts://run-shortcut")
            u?.queryItems = [URLQueryItem(name: "name", value: a.value)]
            if let url = u?.url { _ = NSWorkspace.shared.open(url) }
        }
        return Feedback(a.title, a.kind.symbol)
    }
}
