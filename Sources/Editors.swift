import Cocoa
import SwiftUI

struct SolidButton: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 13, weight: .semibold)).padding(.horizontal, 14).frame(height: 32)
            .foregroundStyle(Color.bg).background(
                Color.mintKey.opacity(c.isPressed ? 0.72 : 1), in: RoundedRectangle(cornerRadius: 9))
    }
}

struct ActionField: View {
    @Binding var a: Action
    @State private var monitor: Any?
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Picker(
                "Action",
                selection: Binding(
                    get: { a.kind },
                    set: {
                        stop()
                        a = Action($0)
                    })
            ) {
                ForEach(Kind.sections.indices, id: \.self) { i in
                    Section(Kind.sections[i].0) {
                        ForEach(Kind.sections[i].1, id: \.self) { k in
                            Label(k.rawValue, systemImage: k.symbol).tag(k)
                        }
                    }
                }
            }.labelsHidden().frame(maxWidth: .infinity)
            switch a.kind {
            case .file:
                HStack {
                    Text(a.value.isEmpty ? "No item selected" : a.value).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Choose…") {
                        let p = NSOpenPanel()
                        p.canChooseDirectories = true
                        p.canChooseFiles = true
                        p.allowsMultipleSelection = false
                        if p.runModal() == .OK, let url = p.url { a.value = url.path }
                    }
                }
            case .keys:
                HStack {
                    Text(
                        monitor == nil
                            ? (a.value.isEmpty ? "No shortcut" : a.value)
                            : "Press a shortcut, or Esc to cancel"
                    ).monospaced()
                    Spacer()
                    Button(monitor == nil ? "Record" : "Cancel") {
                        if monitor == nil { listen() } else { stop() }
                    }
                }
            case .link, .shortcut, .type:
                TextField(
                    a.kind == .link
                        ? "https://example.com"
                        : (a.kind == .shortcut ? "Exact name in Shortcuts" : "Text to insert"),
                    text: $a.value, axis: .vertical
                )
                .textFieldStyle(.roundedBorder).lineLimit(1...4)
                if a.value.utf8.count > 8192 {
                    Text("Shorten the text to 8,192 UTF-8 bytes to save.").font(.caption).foregroundStyle(
                        .orange)
                }
                if a.kind == .type {
                    Text("Saved as plain text. Avoid passwords and other secrets.").font(.caption)
                        .foregroundStyle(.secondary)
                }
            default: EmptyView()
            }
        }.onDisappear { stop() }
    }
    func stop() {
        if let m = monitor {
            NSEvent.removeMonitor(m)
            monitor = nil
        }
    }
    func listen() {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            if e.keyCode != 53 {
                let flags = e.modifierFlags.intersection([.command, .control, .option, .shift])
                var label = ""
                if flags.contains(.control) { label += "⌃" }
                if flags.contains(.option) { label += "⌥" }
                if flags.contains(.shift) { label += "⇧" }
                if flags.contains(.command) { label += "⌘" }
                let names: [UInt16: String] = [
                    36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 123: "←", 124: "→", 125: "↓",
                    126: "↑", 122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7",
                    100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
                ]
                label += names[e.keyCode] ?? e.charactersIgnoringModifiers?.uppercased() ?? "Key \(e.keyCode)"
                a = Action(.keys, label, e.keyCode, UInt64(flags.rawValue))
            }
            stop()
            return nil
        }
    }
}
enum EditItem: Identifiable {
    case rail(Edge)
    case button(Int)
    case shape(Int)
    case sizes, training, add
    var id: String { title }
    var title: String {
        switch self {
        case .rail(let e): return e.rawValue + " edge"
        case .button(let n): return "Button \(n+1)"
        case .add: return "Add button"
        case .shape: return "Edit gesture"
        case .sizes: return "Control sizes"
        case .training: return "Gesture action"
        }
    }
}
struct Editor: View {
    var c: Controller
    let item: EditItem
    @Environment(\.dismiss) var dismiss
    @State private var work: Layout
    @State private var action: Action
    @State private var name = ""
    @State private var remove = false
    init(c: Controller, item: EditItem) {
        self.c = c
        self.item = item
        _work = State(initialValue: c.layout)
        var a = Action(.play)
        switch item {
        case .shape(let n):
            a = c.layout.shapes[n].action
            _name = State(initialValue: c.layout.shapes[n].name)
        case .button(let n): a = c.layout.buttons[n]
        case .add: a = Action(.mute)
        case .training: a = c.gestureAction
        default: break
        }
        _action = State(initialValue: a)
    }
    var valid: Bool {
        switch item {
        case .rail(let e):
            return work[e].rail != .custom || (work[e].up.configured && work[e].down.configured)
        case .shape: return action.configured && !name.isEmpty
        default: return action.configured
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 19) {
            Text(item.title).font(.system(size: 21, weight: .semibold))
            switch item {
            case .rail(let e):
                let spec = Binding<SliderSpec>(get: { work[e] }, set: { work[e] = $0 })
                Picker("Control", selection: spec.rail) {
                    ForEach(Rail.allCases, id: \.self) { r in Label(r.rawValue, systemImage: r.symbol).tag(r)
                    }
                }.labelsHidden()
                if work[e].rail == .custom {
                    Text(e == .bottom ? "Slide right" : "Slide up").foregroundStyle(Color.muted)
                    ActionField(a: spec.up)
                    Text(e == .bottom ? "Slide left" : "Slide down").foregroundStyle(Color.muted)
                    ActionField(a: spec.down)
                } else if work[e].rail != .off {
                    Toggle("Reverse direction", isOn: spec.reversed)
                }
                Text(
                    "A stroke stays on the edge where it starts. Change the width and sensitivity in Control sizes."
                ).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            case .sizes:
                PadMap(pad: work, mini: true).frame(width: 300, height: 176).frame(maxWidth: .infinity)
                sizeRow("Edge width", $work.width, 0.06...0.22)
                sizeRow("Button height", $work.height, 0.11...0.30)
                sizeRow("Sensitivity", $work.speed, 0.5...2.3)
                if (2...3).contains(work.buttons.count) {
                    ForEach(work.buttons.indices, id: \.self) { i in
                        sizeRow("Button \(i+1) weight", $work.weights[i], 0.5...2.5)
                    }
                }
            case .shape(let index):
                HStack {
                    StrokeArt(pts: work.shapes[index].samples[0], color: .periwinkle, fit: true).frame(
                        width: 32, height: 32)
                    TextField("Name", text: $name).textFieldStyle(.roundedBorder)
                }
                ActionField(a: $action)
            case .button, .training, .add: ActionField(a: $action)
            }
            Divider()
            HStack {
                if case .shape(let n) = item {
                    Button("Delete…", role: .destructive) { remove = true }
                        .confirmationDialog("Delete this gesture?", isPresented: $remove) {
                            Button("Delete", role: .destructive) {
                                work.shapes.remove(at: n)
                                c.layout = work
                                dismiss()
                            }
                        }
                }
                if case .button(let n) = item {
                    Button("Remove") {
                        work.buttons.remove(at: n)
                        work.weights = [1, 1, 1]
                        c.layout = work
                        dismiss()
                    }
                    Button("Move left") {
                        work.buttons.swapAt(n, n - 1)
                        c.layout = work
                        dismiss()
                    }.disabled(n == 0)
                }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") { save() }.keyboardShortcut(.defaultAction).disabled(!valid)
            }
        }.padding(26).frame(width: 436).background(Color.bg).preferredColorScheme(.dark).tint(.mintKey)
    }
    func sizeRow(_ label: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(label).frame(width: 115, alignment: .leading)
            Slider(value: value, in: range, step: 0.01)
            Text("\(Int(round(value.wrappedValue*100)))%").monospacedDigit().frame(
                width: 45, alignment: .trailing)
        }
    }
    func save() {
        switch item {
        case .training:
            c.gestureAction = action
            dismiss()
            return
        case .shape(let i):
            work.shapes[i].name = String(name.prefix(60))
            work.shapes[i].action = action
        case .button(let i): work.buttons[i] = action
        case .add: if work.buttons.count < 8 { work.buttons.append(action) }
        case .rail(let e):
            if work[e].rail == .custom {
                work[e].reversed = false
            } else {
                // Discard hidden custom actions when switching back to a built-in control.
                work[e].up = Action(.zoomIn)
                work[e].down = Action(.zoomOut)
            }
        default: break
        }
        c.layout = work
        dismiss()
    }
}
