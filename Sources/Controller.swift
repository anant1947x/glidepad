import Cocoa
import Observation
import SwiftUI
import UniformTypeIdentifiers

enum Page: String, CaseIterable {
    case map = "Control pad"
    case shapes = "Gestures"
    case practice = "Practice"
    case settings = "Settings"
    var symbol: String {
        switch self {
        case .map: return "rectangle.split.3x1"
        case .shapes: return "scribble.variable"
        case .practice: return "hand.point.up.left"
        case .settings: return "gearshape"
        }
    }
}

private func receive(
    _ ticket: Int32, _ device: UInt, _ count: Int32, _ id: Int32, _ x: Double, _ y: Double, _ time: Double
) {
    DispatchQueue.main.async {
        guard let app = Controller.current, app.ticket == ticket else { return }
        app.touch(device, Int(count), Int(id), Pt(x, y), time)
    }
}
private func filterInput(
    _ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent, _ ctx: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    if let c = Controller.current, c.filter(type, event) { return nil }
    return .passUnretained(event)
}

@Observable final class Controller {
    static weak var current: Controller?
    static let storage = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Glidepad/Layouts.json")
    var prefs: Prefs {
        didSet {
            if !prefs.enabled || prefs.triggers != oldValue.triggers { release() }
            if prefs.enabled != oldValue.enabled { updateConnection() }
            if oldValue.overlay != prefs.overlay && prefs.overlay == .off { hud?.hide() }
            save()
        }
    }
    var selected = 0 {
        didSet {
            if oldValue != selected {
                clearTraining()
                release()
            }
        }
    }
    var page = Page.map {
        didSet {
            if oldValue != page {
                clearTraining()
                release()
                feedback = nil
            }
        }
    }
    var layout: Layout {
        get { prefs.layouts[min(selected, prefs.layouts.count - 1)] }
        set { prefs.layouts[min(selected, prefs.layouts.count - 1)] = newValue }
    }
    var note: String?
    var trusted = false
    var deviceCount = 0
    var listening = false
    var held = false
    var training = false
    var samples = [[Pt]]()
    var gestureName = ""
    var gestureAction = Action(.mission)
    var editing = false { didSet { if editing { release() } } }
    var currentLayout = Layout()
    var zone = Zone.pass
    var trail = [Pt]()
    var feedback: Feedback?
    var ready: Bool { trusted && listening && deviceCount > 0 && prefs.enabled }
    var status: String {
        if !prefs.enabled { return "Paused" }
        if !trusted { return "Set up" }
        if deviceCount < 1 { return "No trackpad" }
        if !listening { return "Reconnect needed" }
        return held ? "Key held" : "Ready"
    }
    var help: String {
        if !prefs.enabled { return "Resume Glidepad to use your controls." }
        if !trusted { return "Enable Accessibility for live gestures, or try Practice without access." }
        if deviceCount < 0 { return "This version of macOS doesn’t expose a compatible trackpad interface." }
        if deviceCount == 0 { return "Connect a trackpad and choose Reconnect." }
        if !listening { return "Reconnect after granting access. If needed, quit and reopen Glidepad." }
        return "Hold \(prefs.triggerName) and use one finger. Release to return to normal."
    }
    @ObservationIgnored var actions = Actions()
    @ObservationIgnored var hud: Overlay?
    @ObservationIgnored private var engine = Engine(Layout())
    @ObservationIgnored private var tap: CFMachPort?
    @ObservationIgnored private var source: CFRunLoopSource?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var watchdog: Timer?
    @ObservationIgnored private var device: UInt?
    @ObservationIgnored private var preventClickUntil = 0.0
    @ObservationIgnored private var clickDown = false
    @ObservationIgnored private var lastFrame = 0.0
    @ObservationIgnored private var lastTick = 0.0
    @ObservationIgnored private var dryRun = false
    @ObservationIgnored private var simulated = false
    @ObservationIgnored var ticket: Int32 = 0
    @ObservationIgnored private var store: PreferenceStore?
    @ObservationIgnored private var dirty = false
    @ObservationIgnored private var writing: DispatchWorkItem?
    @ObservationIgnored private var lastSlider: Rail?
    @ObservationIgnored private var levelPreview: Double = 0.5
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    init(settingsURL: URL? = Controller.storage) {
        var file = settingsURL.map { PreferenceStore(url: $0) }
        do {
            prefs = try file?.load() ?? Prefs()
        } catch {
            var fallback = Prefs()
            fallback.enabled = false
            prefs = fallback
            note = error.localizedDescription
        }
        store = file
    }
    private func save() {
        guard store != nil else { return }
        dirty = true
        writing?.cancel()
        let job = DispatchWorkItem { [weak self] in self?.flush() }
        writing = job
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28, execute: job)
    }
    func flush() {
        guard dirty, store != nil else { return }
        writing?.cancel()
        writing = nil
        do {
            try store?.write(prefs)
            dirty = false
        } catch { note = error.localizedDescription }
    }
    func addProfile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Add layout"
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier else {
            return
        }
        if let i = prefs.layouts.firstIndex(where: { $0.bundle == id }) {
            selected = i
            return
        }
        var copy = prefs.layouts[0]
        copy.name = String(url.deletingPathExtension().lastPathComponent.prefix(150))
        copy.id = UUID()
        copy.bundle = id
        if let recipe = Recipe.suggested(for: copy.name) {
            recipe.apply(to: &copy)
        }
        prefs.layouts.append(copy)
        selected = prefs.layouts.count - 1
    }
    func removeProfile() {
        guard selected > 0 else { return }
        let old = selected
        selected = 0
        prefs.layouts.remove(at: old)
    }
    func exportLayout() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Glidepad – \(layout.name).json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(layout).write(to: url, options: .atomic)
        } catch { note = error.localizedDescription }
    }
    func importLayout() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) < 4_000_000 else {
                throw CocoaError(.fileReadCorruptFile)
            }
            var candidate = try JSONDecoder().decode(Layout.self, from: Data(contentsOf: url))
            guard candidate.valid() else { throw CocoaError(.fileReadCorruptFile) }
            let alert = NSAlert()
            alert.messageText = "Replace \(layout.name) controls?"
            let items =
                candidate.buttons + candidate.shapes.map(\.action)
                + Edge.allCases.flatMap { [candidate[$0].up, candidate[$0].down] }
            alert.informativeText =
                "Only import layouts you trust. Check all actions before resuming.\n\n"
                + items.map {
                    $0.kind.rawValue + ($0.value.isEmpty ? "" : " · " + String($0.value.prefix(60)))
                }.joined(separator: "\n")
            alert.addButton(withTitle: "Import and pause")
            alert.addButton(withTitle: "Cancel")
            if alert.runModal() == .alertFirstButtonReturn {
                prefs.enabled = false
                candidate.name = layout.name
                candidate.id = layout.id
                candidate.bundle = layout.bundle
                layout = candidate
            }
        } catch { note = "Cannot load this layout. \(error.localizedDescription)" }
    }
    func start() {
        Self.current = self
        updateConnection()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.trusted != AXIsProcessTrusted() { self.updateConnection() }
        }
    }
    func requestAccess() {
        if !AXIsProcessTrusted() {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
            if let url = URL(
                string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
            {
                NSWorkspace.shared.open(url)
            }
        } else {
            updateConnection()
        }
    }
    func shutdown() {
        writing?.cancel()
        flush()
        timer?.invalidate()
        disconnect()
    }
    private func disconnect() {
        release()
        clickDown = false
        if let tap { CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil
        source = nil
        listening = false
        padStop()
        deviceCount = 0
    }
    func updateConnection() {
        disconnect()
        trusted = AXIsProcessTrusted()
        guard trusted, prefs.enabled else { return }
        deviceCount = Int(padStart(receive))
        guard deviceCount > 0 else { return }
        let inputs: [CGEventType] = [
            .flagsChanged, .mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged,
        ]
        let mask = inputs.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        for location in [CGEventTapLocation.cghidEventTap, .cgSessionEventTap] {
            if let port = CGEvent.tapCreate(
                tap: location, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
                callback: filterInput, userInfo: nil)
            {
                tap = port
                source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
                CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
                CGEvent.tapEnable(tap: port, enable: true)
                listening = CGEvent.tapIsEnabled(tap: port)
                if listening { break }
                CFMachPortInvalidate(port)
                tap = nil
            }
        }
    }
    func filter(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            release()
            clickDown = false
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        if event.getIntegerValueField(.eventSourceUserData) == Actions.marker { return false }
        if type == .flagsChanged {
            let match = prefs.matches(event.flags.rawValue)
            if !match && held { release() }
            if match && !held && !editing && !simulated && ready
                && prefs.triggers.contains(where: {
                    Int64($0.code) == event.getIntegerValueField(.keyboardEventKeycode)
                })
            {
                begin()
            }
            return false
        }
        // macOS can drop an up event when displays sleep or an input device reconnects.
        // Never let a previous click swallow the next drag and release.
        if type == .leftMouseDown { clickDown = false }
        if type == .leftMouseUp && clickDown {
            clickDown = false
            return true
        }
        if type == .leftMouseDragged && clickDown { return true }
        guard held else { return false }
        let recent = now - lastFrame < 0.18
        if type == .leftMouseDown && ((recent && capturesClick) || now < preventClickUntil) {
            clickDown = true
            return true
        }
        if type == .mouseMoved { return recent && engine.stopMotion }
        return false
    }
    private func begin() {
        held = true
        preventClickUntil = 0
        feedback = nil
        trail = []
        zone = .pass
        dryRun = NSApp.isActive && (page == .practice || training)
        currentLayout =
            dryRun ? layout : prefs.layout(for: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
        engine = Engine(currentLayout, learning: dryRun && training)
        ticket = padGate(1)
        if !dryRun && prefs.overlay != .off {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.held, !self.dryRun, self.prefs.overlay != .off else { return }
                if self.hud == nil { self.hud = Overlay(self) }
                self.hud?.show(self)
            }
        }
        let timer = Timer(timeInterval: 0.10, repeats: true) { [weak self] _ in
            guard let self else { return }
            if !self.prefs.triggers.allSatisfy({ CGEventSource.keyState(.hidSystemState, key: $0.code) })
                && !self.prefs.matches(CGEventSource.flagsState(.hidSystemState).rawValue)
            {
                self.release()
            }
            if self.device != nil && self.now - self.lastFrame > 0.55 { self.abortStroke() }
        }
        watchdog = timer
        RunLoop.main.add(timer, forMode: .common)
    }
    func release() {
        watchdog?.invalidate()
        watchdog = nil
        ticket = padGate(0)
        held = false
        simulated = false
        hud?.hide()
        abortStroke()
        if !dryRun { feedback = nil }
    }
    func abortStroke() {
        device = nil
        zone = .pass
        trail = []
        engine.cancel()
        actions.endStroke()
        actions.stopSeek()
        preventClickUntil = 0
    }
    func background() { if dryRun || training { release() } }
    func touch(_ dev: UInt, _ count: Int, _ id: Int, _ point: Pt, _ time: Double) {
        guard held, time >= now - 0.28 else { return }
        if let device, device != dev { return }
        if device == nil && count == 0 { return }
        device = dev
        lastFrame = time
        process(point, count, id, time)
        if count == 0 { device = nil }
    }
    func demo(_ p: Pt?) {
        guard !held else { return }
        if !simulated {
            guard p != nil else { return }
            dryRun = true
            simulated = true
            currentLayout = layout
            engine = Engine(layout, learning: training)
        }
        process(p, p == nil ? 0 : 1, 1, now)
        if p == nil { simulated = false }
    }
    private var capturesClick: Bool { engine.stopClick || (dryRun && engine.stopMotion) }

    private func process(_ p: Pt?, _ count: Int, _ id: Int, _ t: Double) {
        let previous = capturesClick
        let starting = engine.path.isEmpty && count > 0
        let before = engine.zone
        let effect = engine.frame(p, fingers: count, id: id, time: t)
        if count == 0 && previous && !simulated { preventClickUntil = now + 0.095 }
        if starting || engine.blocked { preventClickUntil = 0 }
        zone = engine.zone
        trail = zone == .pass ? [] : engine.path
        if starting { feedback = nil }
        if before == .pass && zone != .pass {
            lastSlider = nil
            if case .rail(let edge) = zone {
                let rail = currentLayout[edge].rail
                feedback = Feedback(rail.rawValue, rail.symbol)
            }
            if case .button(let idx) = zone {
                let a = currentLayout.buttons[idx]
                feedback = Feedback(a.title, a.kind.symbol)
            }
        }
        if engine.blocked {
            actions.stopSeek()
            feedback = nil
        }
        if count == 0 && effect == nil, case .button = before { feedback = nil }
        if let effect { perform(effect) }
        if count == 0 { actions.endStroke() }
    }
    private func perform(_ effect: Effect) {
        switch effect {
        case .step(let edge, let amount):
            let spec = currentLayout[edge]
            if dryRun {
                if lastSlider != spec.rail { levelPreview = 0.5 }
                lastSlider = spec.rail
                levelPreview = max(0, min(1, levelPreview + Double(amount) / 16))
                let continuous = [Rail.brightness, .keyboard, .volume].contains(spec.rail)
                let name =
                    spec.rail == .custom ? (amount > 0 ? spec.up.title : spec.down.title) : spec.rail.rawValue
                feedback = Feedback(
                    name + (continuous ? "" : (amount > 0 ? "  ↑" : "  ↓")), spec.rail.symbol,
                    continuous ? levelPreview : nil)
            } else {
                feedback = actions.step(spec, amount)
            }
            if spec.rail != .scroll { tick() }
        case .run(let action, let shape):
            var answer = dryRun ? Feedback(action.title, action.kind.symbol) : actions.run(action)
            if !shape.isEmpty { answer.title = shape + "  ·  " + answer.title }
            feedback = answer
            tick()
        case .drawing(let sample):
            if samples.count < 3 {
                if let first = samples.first, let a = Matcher.Pattern(first), let b = Matcher.Pattern(sample),
                    a.distance(b) > 0.32
                {
                    feedback = Feedback("Try the same shape again", "arrow.clockwise")
                    return
                }
                samples.append(sample)
                feedback = Feedback(
                    samples.count == 3 ? "Three samples ready" : "Draw it again", "checkmark.circle.fill")
                tick()
            }
        case .miss: feedback = Feedback(training ? "Draw a longer stroke" : "No match", "questionmark.circle")
        }
    }
    private func tick() {
        if prefs.haptic && now - lastTick > 0.046 {
            lastTick = now
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }
    func clearTraining() {
        training = false
        samples = []
        gestureName = ""
        gestureAction = Action(.mission)
        feedback = nil
    }
    func finishTraining() {
        guard samples.count == 3 && gestureAction.configured && layout.shapes.count < 64 else { return }
        if gestureAction.kind != .off, let conflict = Matcher.conflict(samples, in: layout.shapes) {
            note =
                "This looks like “\(conflict.name)”. Edit that gesture or start over with a different shape."
            return
        }
        let title = gestureName.trimmingCharacters(in: .whitespacesAndNewlines)
        layout.shapes.append(
            ShapeRule(
                name: title.isEmpty ? "Shape \(layout.shapes.count+1)" : String(title.prefix(60)),
                samples: samples, action: gestureAction))
        layout.drawing = true
        clearTraining()
        release()
    }
}
