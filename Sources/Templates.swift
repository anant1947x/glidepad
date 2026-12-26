import Foundation

struct Recipe: Identifiable {
    var id: String { name }
    let name: String
    var left: Rail, right: Rail, bottom: Rail
    var buttons: [Action]
    init(_ name: String, _ left: Rail, _ right: Rail, _ bottom: Rail, _ kinds: [Kind], _ other: [Action] = [])
    {
        self.name = name
        self.left = left
        self.right = right
        self.bottom = bottom
        buttons = kinds.map { Action($0) } + other
    }
    func apply(to l: inout Layout) {
        l.left = SliderSpec(left)
        l.right = SliderSpec(right)
        l.bottom = SliderSpec(bottom)
        l.buttons = buttons
        l.weights = [1, 1, 1]
    }
    static let everyday: [Recipe] = [
        Recipe("Listening", .brightness, .volume, .seek, [.prev, .play, .next, .mute]),
        Recipe("Daily essentials", .brightness, .volume, .off, [.prev, .play, .next]),
        Recipe(
            "Window management", .apps, .spaces, .tabs,
            [.desktop, .windows, .mission, .fullscreen, .minimize]),
        Recipe("Web browsing", .scroll, .zoom, .tabs, [.back, .forward, .newTab, .refresh, .closeTab]),
        Recipe("Writing", .scroll, .undo, .zoom, [.cut, .copy, .paste, .find, .save]),
        Recipe("Reading", .scroll, .brightness, .zoom, [.back, .forward, .find, .fullscreen]),
        Recipe("Screen capture", .brightness, .zoom, .off, [.screen, .region, .capture, .desktop]),
        Recipe("Presenting", .brightness, .volume, .off, [.mute, .fullscreen], [arrow(false), arrow(true)]),
        Recipe("Video", .seek, .volume, .brightness, [.prev, .play, .next, .fullscreen]),
        Recipe("Mac controls", .brightness, .volume, .keyboard, [.mission, .spotlight, .mute, .desktop]),
        Recipe("Quiet", .off, .volume, .off, []),
    ]
    static func arrow(_ right: Bool) -> Action { Action(.keys, right ? "→" : "←", right ? 124 : 123) }
    static func chord(_ name: String, _ code: UInt16, _ flags: UInt64 = 0x100000) -> Action {
        Action(.keys, name, code, flags)
    }

    // Avoid matching unrelated apps whose names contain a short preset name.
    static func suggested(for name: String) -> Recipe? {
        let aliases = [
            "google chrome": "Chrome", "visual studio code": "VS Code", "microsoft word": "Word",
            "microsoft powerpoint": "PowerPoint", "microsoft excel": "Excel", "zoom.us": "Zoom",
            "zoom workplace": "Zoom", "adobe photoshop": "Photoshop",
            "adobe after effects": "After Effects", "adobe premiere pro": "Premiere Pro",
        ]
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = normalized.replacingOccurrences(
            of: #"^((?:adobe )(?:photoshop|after effects|premiere pro)) 20\d\d$"#,
            with: "$1", options: .regularExpression)
        let canonical = aliases[base] ?? base
        return apps.first { $0.name.caseInsensitiveCompare(canonical) == .orderedSame }
    }
    static let apps: [Recipe] = {
        let new = chord("⌘N", 45)
        let palette = chord("⇧⌘P", 35, 0x120000)
        let search = chord("⌘K", 40)
        let bold = chord("⌘B", 11)
        let italic = chord("⌘I", 34)
        let open = chord("⌘O", 31)
        let timeline = [chord("J", 38, 0), chord("K", 40, 0), chord("L", 37, 0)]
        return [
            Recipe("ChatGPT", .scroll, .zoom, .apps, [.copy, .paste], [new, search]),
            Recipe("Claude", .scroll, .zoom, .undo, [.paste, .copy], [new]),
            Recipe(
                "Preview", .scroll, .zoom, .tabs, [.find, .copy, .fullscreen], [arrow(false), arrow(true)]),
            Recipe(
                "Safari", .scroll, .zoom, .tabs, [.back, .forward, .newTab, .refresh],
                [chord("⇧⌘R", 15, 0x120000)]),
            Recipe(
                "Chrome", .scroll, .zoom, .tabs, [.back, .forward, .refresh, .newTab],
                [chord("⇧⌘T", 17, 0x120000)]),
            Recipe(
                "Xcode", .scroll, .tabs, .undo, [.save, .find],
                [chord("⌘B", 11), chord("⌘R", 15), chord("⌘.", 47)]),
            Recipe("VS Code", .scroll, .zoom, .tabs, [.save, .find], [palette, chord("⌘P", 35)]),
            Recipe("Cursor", .scroll, .tabs, .undo, [.copy, .paste, .save], [search, palette]),
            Recipe("Terminal", .scroll, .zoom, .tabs, [.newTab, .copy, .paste, .find]),
            Recipe(
                "Finder", .scroll, .tabs, .apps, [.back, .forward, .newTab],
                [chord("Space", 49, 0), chord("⇧⌘N", 45, 0x120000)]),
            Recipe(
                "Mail", .scroll, .zoom, .apps, [.find], [new, chord("⌘R", 15), chord("⇧⌘F", 3, 0x120000)]),
            Recipe("Notes", .scroll, .undo, .zoom, [.find, .paste], [new, bold, italic]),
            Recipe("Messages", .scroll, .zoom, .apps, [.find, .copy, .paste], [new]),
            Recipe("Music", .seek, .volume, .scroll, [.prev, .play, .next], [chord("⌘L", 37)]),
            Recipe("Spotify", .scroll, .volume, .seek, [.prev, .play, .next], [search]),
            Recipe(
                "Photos", .scroll, .zoom, .brightness, [.fullscreen],
                [arrow(false), arrow(true), chord("Info · ⌘I", 34)]),
            Recipe("Pages", .scroll, .zoom, .undo, [.find, .save], [bold, italic]),
            Recipe(
                "Keynote", .zoom, .volume, .undo, [.save],
                [arrow(false), arrow(true), chord("⌥⌘P", 35, 0x180000)]),
            Recipe("Numbers", .scroll, .zoom, .undo, [.copy, .paste, .find, .save], [bold]),
            Recipe("Final Cut Pro", .zoom, .volume, .undo, [.undo], timeline),
            Recipe(
                "Logic Pro", .scroll, .volume, .undo, [.save],
                [chord("Space", 49, 0), chord("Return", 36, 0)]),
            Recipe(
                "Figma", .scroll, .zoom, .undo, [.copy, .paste], [chord("⌘D", 2), chord("⇧1", 18, 0x20000)]),
            Recipe(
                "Photoshop", .zoom, .undo, .scroll, [.save],
                [open, chord("Brush · B", 11, 0), chord("Move · V", 9, 0)]),
            Recipe("Premiere Pro", .scroll, .volume, .undo, [.save], timeline),
            Recipe("After Effects", .scroll, .zoom, .undo, [.save], [chord("Space", 49, 0), chord("⌘D", 2)]),
            Recipe("Slack", .scroll, .zoom, .apps, [.back, .forward, .paste], [search]),
            Recipe(
                "Zoom", .brightness, .volume, .off, [.fullscreen],
                [chord("⇧⌘A", 0, 0x120000), chord("⇧⌘V", 9, 0x120000)]),
            Recipe("Notion", .scroll, .zoom, .tabs, [.back, .forward, .find], [new, search]),
            Recipe("Word", .scroll, .undo, .zoom, [.save, .find, .paste], [bold, italic]),
            Recipe("Excel", .scroll, .zoom, .undo, [.copy, .paste, .save, .find], [chord("⌘1", 18)]),
            Recipe(
                "PowerPoint", .scroll, .volume, .zoom, [.save],
                [arrow(false), arrow(true), chord("⇧⌘Return", 36, 0x120000)]),
        ]
    }()
}
