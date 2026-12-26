import Foundation

var tests = 0
func verify(_ condition: Bool, _ name: String) {
    tests += 1
    if !condition {
        print("Failure: \(name)")
        exit(1)
    }
}
let defaultPad = Layout()
func stroke(_ raw: [Pt], _ pad: Layout = defaultPad, _ learn: Bool = false) -> Effect? {
    var engine = Engine(pad, learning: learn)
    var t = 0.0
    for p in raw {
        _ = engine.frame(p, fingers: 1, time: t)
        t += 0.007
    }
    return engine.frame(nil, fingers: 0, time: t)
}
verify(Zone.hit(Pt(0.05, 0.35), defaultPad) == .rail(.left), "left")
verify(Zone.hit(Pt(0.99, 0.34), defaultPad) == .rail(.right), "right")
verify(Zone.hit(Pt(0.5, 0.01), defaultPad) == .canvas, "bottom default")
verify(Zone.hit(Pt(0.97, 0.95), defaultPad) == .button(2), "corner priority")
verify(stroke([Pt(0.12, 0.93)]) == .run(Action(.prev), ""), "prev tap")
verify(stroke([Pt(0.5, 0.9)]) == .run(Action(.play), ""), "play tap")
verify(stroke([Pt(0.9, 0.93)]) == .run(Action(.next), ""), "next tap")
verify(stroke([Pt(0.5, 0.9), Pt(0.3, 0.7)]) == nil, "button drag")
verify(stroke([Pt(0.5, 0.5)]) == nil, "regular click")
var p = defaultPad
p.left.rail = .off
p.right.reversed = true
p.bottom.rail = .tabs
p.weights = [1, 3, 1]
verify(Zone.hit(Pt(0.27, 0.83), p) == .button(1), "weighted")
verify(Zone.hit(Pt(0.13, 0.05), p) == .rail(.bottom), "optional bottom")
verify(Zone.hit(Pt(0.025, 0.5), p) == .pass, "off area")
var engine = Engine(p)
func frame(_ x: Double, _ y: Double, _ count: Int = 1, _ finger: Int = 1) -> Effect? {
    engine.frame(Pt(x, y), fingers: count, id: finger, time: 1)
}
verify(frame(0.98, 0.3) == nil && engine.stopMotion && engine.stopClick, "edge grab")
verify(frame(0.97, 0.31) == nil, "dead zone")
verify(frame(0.65, 0.4) == .step(.right, -2), "reverse and lock")
verify(frame(0.9, 0.4, 2) == nil && !engine.stopMotion, "multi cancel")
verify(frame(0.9, 0.57) == nil && !engine.stopMotion, "multi stays released")
verify(frame(0, 0, 0) == nil, "end multi")
_ = frame(0.4, 0.01)
verify(frame(0.52, 0.06) == .step(.bottom, 1), "horizontal")
_ = frame(0, 0, 0)
_ = frame(0.44, 0.5)
verify(engine.stopMotion && !engine.stopClick, "center click")
_ = frame(0.54, 0.5, 1, 2)
verify(engine.blocked && !engine.stopMotion, "finger replaced")
for s in p.shapes {
    let pts = s.samples[0]
    verify(stroke(pts) == .run(s.action, s.name), "starter \(s.name)")
    let smaller = Matcher.resample(pts).enumerated().map { (i, v) in
        Pt(v.x * 0.66 + 0.12, v.y * 0.61 + 0.07 + sin(Double(i)) * 0.005)
    }
    verify(stroke(smaller) == .run(s.action, s.name), "noisy \(s.name)")
}
let loop = (0...62).map { i -> Pt in
    let t = Double(i) * Double.pi / 31
    return Pt(0.5 + sin(t) * 0.2, 0.46 - cos(t) * 0.18)
}
verify(stroke(loop.reversed()) == .run(Action(.mission), "Circle"), "opposite direction shifted circle")
verify(stroke([Pt(0.21, 0.5), Pt(0.7, 0.45)]) == .miss, "line ignored")
let v = [Pt(0.2, 0.7), Pt(0.42, 0.2), Pt(0.7, 0.72)]
if case .drawing(let pattern) = stroke(v, p, true) {
    verify(pattern.count == 80, "sample normalization")
    let rule = ShapeRule(name: "V", samples: [pattern, pattern, pattern], action: Action(.copy))
    var layout = p
    layout.shapes = [rule]
    verify(stroke(v, layout) == .run(Action(.copy), "V"), "custom")
    layout.shapes.append(ShapeRule(name: "Also V", samples: [v], action: Action(.paste)))
    verify(stroke(v, layout) == .miss, "ambiguous")
} else {
    verify(false, "training")
}
let presets = Recipe.apps + Recipe.everyday
verify(presets.count == 42 && Set(presets.map(\.id)).count == 42, "presets")
for r in presets {
    var pad = Layout()
    r.apply(to: &pad)
    verify(pad.valid() && pad.buttons.allSatisfy(\.configured), "valid recipe " + r.name)
}
var prefs = Prefs()
prefs.triggers = [.rightCmd, .leftShift]
verify(prefs.matches(18) && !prefs.matches(2) && !prefs.matches(10), "two modifier sides")
p.bundle = "test"
p.name = "Test"
prefs.layouts.append(p)
let json = try JSONEncoder().encode(prefs)
let restored = try JSONDecoder().decode(Prefs.self, from: json)
verify(
    restored.valid && restored.layout(for: "test") == p && restored.layout(for: "other").bundle == nil,
    "profile persistence")
p.buttons = Array(repeating: Action(.play), count: 9)
verify(!p.valid(), "invalid buttons rejected")
p = defaultPad
p.shapes[0].samples = [[Pt(-1, 0), Pt(1, 0)]]
verify(!p.valid(), "invalid sample")
verify(
    !Action(.link, "javascript:void(0)").configured && Action(.link, "https://example.com").configured,
    "allowed link schemes")
verify(Set(Kind.sections.flatMap { $0.1 }) == Set(Kind.allCases), "actions exposed")

var disabled = defaultPad
for i in disabled.shapes.indices { disabled.shapes[i].action = Action(.off) }
verify(Zone.hit(Pt(0.5, 0.5), disabled) == .pass, "disabled shapes must release the pointer")
disabled.shapes[1].action = Action(.play)
verify(Zone.hit(Pt(0.5, 0.5), disabled) == .canvas, "one enabled shape restores drawing")
disabled.drawing = false
verify(Zone.hit(Pt(0.5, 0.5), disabled) == .pass, "global switch disables drawing")
var broken = Engine(defaultPad)
_ = broken.frame(Pt(0.1, 0.9), fingers: 1, time: 0.3)
verify(broken.frame(nil, fingers: -1, time: 0.31) == nil, "invalid contact count cannot tap a button")
verify(broken.blocked && !broken.stopMotion, "invalid input cancels until lift")
_ = broken.frame(nil, fingers: 0, time: 0.32)
verify(!broken.blocked, "lift resets cancelled stroke")
_ = broken.frame(Pt(0.1, 0.9), fingers: 1, time: 0.4)
_ = broken.frame(Pt(0.1, 0.9), fingers: 1, time: 0.2)
verify(broken.frame(nil, fingers: 0, time: 0.5) == nil, "out of order contact cannot fire a tap")
_ = broken.frame(Pt(0.97, 0.3), fingers: 1, time: 0.6)
verify(
    broken.frame(Pt(0.97, 0.75), fingers: 1, time: 0.61) == .step(.right, 10),
    "fast volume slide retains all steps")
verify(broken.frame(Pt(0.97, 0.75), fingers: 1, time: 0.62) == nil, "no further steps at rest")
verify(Recipe.suggested(for: "1Password") == nil, "unrelated app is not Word")
verify(Recipe.suggested(for: "Music Studio") == nil, "avoid partial app matches")
verify(Recipe.suggested(for: "Google Chrome")?.name == "Chrome", "browser alias")
verify(Recipe.suggested(for: "Visual Studio Code")?.name == "VS Code", "editor alias")
verify(Recipe.suggested(for: "Microsoft Word")?.name == "Word", "Office app alias")
verify(Recipe.suggested(for: "Adobe Photoshop 2026")?.name == "Photoshop", "versioned app")
verify(Recipe.apps.allSatisfy { Recipe.suggested(for: $0.name)?.id == $0.id }, "all canonical names")

var invalid = Layout()
invalid.buttons = [Action(.keys)]
verify(!invalid.valid(), "reject unfinished keyboard actions")
invalid.buttons = [Action(.link, "https:///docs")]
verify(!invalid.valid(), "missing web host")
invalid.buttons = []
invalid.left = SliderSpec(.custom)
invalid.left.down = Action(.shortcut, " ")
verify(!invalid.valid(), "incomplete slider action")
verify(!Action(.type, String(repeating: "🐈", count: 2049)).configured, "limit by UTF-8 bytes")
verify(Action(.type, String(repeating: "🐈", count: 2048)).configured, "accept the exact UTF-8 limit")
var duplicate = Prefs()
duplicate.layouts.append(Layout())
verify(!duplicate.valid, "only one global layout")
duplicate.layouts[1].bundle = "app.one"
var second = Layout()
second.bundle = "app.one"
duplicate.layouts.append(second)
verify(!duplicate.valid, "only one profile per app")

func checkStorage() throws {
    let fm = FileManager.default
    let directory = fm.temporaryDirectory.appendingPathComponent("Glidepad-\(UUID().uuidString)")
    defer { try? fm.removeItem(at: directory) }
    let url = directory.appendingPathComponent("Layouts.json")
    var store = PreferenceStore(url: url)
    var fresh = try store.load()
    verify(fresh.valid && !fm.fileExists(atPath: url.path), "opening does not write preferences")
    fresh.layouts[0].buttons = [Action(.type, "a short test")]
    try store.write(fresh)
    let permissions = try fm.attributesOfItem(atPath: url.path)[.posixPermissions] as? NSNumber
    verify(permissions?.intValue == 0o600, "owner-only preference file")
    var restart = PreferenceStore(url: url)
    verify(try restart.load().layouts == fresh.layouts, "settings survive relaunch")
    fresh.enabled = false
    try store.write(fresh)
    do {
        try restart.write(Prefs())
        verify(false, "must refuse stale writes")
    } catch PreferenceStore.Problem.changed { verify(true, "concurrent edit preserved") }
    let damaged = Data("{incomplete".utf8)
    try damaged.write(to: url)
    do {
        _ = try store.load()
        verify(false, "corrupted input must be reported")
    } catch PreferenceStore.Problem.unrecognized { verify(true, "corruption reported") }
    verify(try Data(contentsOf: url) == damaged, "invalid file survives loading")
    try store.write(fresh)
    let backups = try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        .filter { $0.lastPathComponent.hasPrefix("Layouts-recovery-") }
    verify(backups.count == 1, "exactly one backup")
    verify(try Data(contentsOf: backups[0]) == damaged, "preserve original bytes")
    do {
        try store.write(duplicate)
        verify(false, "do not save invalid profiles")
    } catch PreferenceStore.Problem.invalid { verify(true, "reject invalid profiles before writing") }
    verify(try !store.load().enabled, "failed save leaves previous preferences intact")
}
try checkStorage()
print("Passed \(tests) checks")
