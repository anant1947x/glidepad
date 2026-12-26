import Cocoa

// Drive the real preview, without registering any system event taps.
@main
struct ControllerTests {
    static func main() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("Glidepad-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Layouts.json")
        let controller = Controller(settingsURL: url)
        var count = 0
        func check(_ result: Bool, _ label: String) {
            count += 1
            if !result { fatalError(label) }
        }
        controller.prefs.haptic = false
        controller.page = .practice
        func draw(_ points: [Pt]) {
            for point in points { controller.demo(point) }
            controller.demo(nil)
        }
        draw([Pt(0.5, 0.9)])
        check(controller.feedback?.title == "Play / pause", "button preview")
        draw([Pt(0.5, 0.9), Pt(0.25, 0.4)])
        check(controller.feedback == nil, "cancelled tap must clear its preview")
        draw([Pt(0.96, 0.25), Pt(0.96, 0.7)])
        check(controller.feedback?.level == 1, "full-range volume preview")
        draw([Pt(0.96, 0.5), Pt(0.96, 0.41)])
        check(controller.feedback?.level == 0.375, "new stroke resets preview level")
        controller.layout.left.rail = .off
        draw([Pt(0.01, 0.5)])
        check(controller.feedback == nil && controller.trail.isEmpty, "pass-through clears prior result")
        controller.page = .shapes
        controller.training = true
        let circle = controller.layout.shapes[0].samples[0]
        for _ in 0..<3 { draw(circle) }
        check(controller.samples.count == 3, "trainer receives three traces")
        controller.finishTraining()
        check(controller.note != nil && controller.layout.shapes.count == 3, "block duplicate gestures")
        controller.clearTraining()
        controller.note = nil
        controller.training = true
        let v = [Pt(0.3, 0.7), Pt(0.5, 0.25), Pt(0.72, 0.7)]
        draw(v)
        draw(circle)
        check(controller.samples.count == 1, "ignore different sample")
        draw(v)
        draw(v)
        controller.gestureName = "Downstroke"
        controller.gestureAction = Action(.copy)
        controller.finishTraining()
        check(controller.layout.shapes.count == 4 && !controller.training, "save custom gesture")
        controller.page = .practice
        draw(v)
        check(controller.feedback?.title == "Downstroke  ·  Copy", "practice trained action")
        controller.flush()
        let reopened = Controller(settingsURL: url)
        check(reopened.layout == controller.layout, "new controller reloads gesture")
        let bad = Data("incomplete file".utf8)
        try bad.write(to: url)
        let recovery = Controller(settingsURL: url)
        check(!recovery.prefs.enabled && recovery.note != nil, "bad settings pause live gestures")
        recovery.shutdown()
        check(try Data(contentsOf: url) == bad, "quitting cannot discard unreadable settings")
        print("Passed \(count) controller checks")
    }
}
