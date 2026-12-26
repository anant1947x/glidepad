import Cocoa
import SwiftUI

struct Shell: View {
    @Bindable var c: Controller
    @State private var item: EditItem?
    @State private var deleting = false
    @State private var preset: Recipe?
    @State private var reset = false
    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 205)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                header
                if !c.ready && c.page != .settings { access.padding(.horizontal, 28).padding(.bottom, 18) }
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        switch c.page {
                        case .map: overview
                        case .shapes: if c.training { learn } else { gestures }
                        case .practice: practice
                        case .settings: settings
                        }
                    }.padding(.horizontal, 28).padding(.bottom, 28).padding(.top, 2)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }.scrollIndicators(.automatic).id(c.page)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }.frame(minWidth: 867, minHeight: 611).background(Color.bg).foregroundStyle(Color.white).tint(
            .mintKey
        )
        .preferredColorScheme(.dark)
        .sheet(item: $item, onDismiss: { c.editing = false }) { edit in Editor(c: c, item: edit) }
        .alert("Glidepad", isPresented: Binding(get: { c.note != nil }, set: { _ in c.note = nil })) {
            Button("OK") { c.note = nil }
        } message: {
            Text(c.note ?? "")
        }
        .alert("Remove \(c.layout.name) layout?", isPresented: $deleting) {
            Button("Remove", role: .destructive) { c.removeProfile() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This app will use the All apps layout again.")
        }
        .alert("Reset this layout?", isPresented: $reset) {
            Button("Reset", role: .destructive) {
                var l = Layout()
                l.name = c.layout.name
                l.bundle = c.layout.bundle
                l.id = c.layout.id
                c.layout = l
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This replaces the buttons, sliders and gestures for \(c.layout.name).")
        }
        .alert(
            "Apply \(preset?.name ?? "")?",
            isPresented: Binding(get: { preset != nil }, set: { if !$0 { preset = nil } }), presenting: preset
        ) { r in
            Button("Apply") {
                var l = c.layout
                r.apply(to: &l)
                c.layout = l
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text(
                "This replaces the buttons and edge controls for \(c.layout.name). Your gestures stay the same."
            )
        }
    }
    func edit(_ e: EditItem) {
        c.editing = true
        item = e
    }
    func section(_ name: String) -> some View {
        Text(name.uppercased()).font(.system(size: 10.5, weight: .semibold)).tracking(1.25).foregroundStyle(
            Color.muted)
    }
    var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 38, height: 38)
                Text("Glidepad").font(.system(size: 20, weight: .semibold, design: .rounded))
            }.padding(.top, 16).padding(.leading, 4).padding(.bottom, 30)
            section("Layout").padding(.leading, 9).padding(.bottom, 9)
            Menu {
                ForEach(c.prefs.layouts.indices, id: \.self) { i in
                    Button {
                        c.selected = i
                    } label: {
                        Label(c.prefs.layouts[i].name, systemImage: i == c.selected ? "checkmark" : "app")
                    }
                }
                Divider()
                Button("Add app layout…") { c.addProfile() }
                if c.selected > 0 { Button("Remove this layout…") { deleting = true } }
                Divider()
                Button("Import layout…") { c.importLayout() }
                Button("Export layout…") { c.exportLayout() }
            } label: {
                HStack {
                    Image(systemName: c.selected == 0 ? "square.grid.2x2.fill" : "app.fill").foregroundStyle(
                        Color.periwinkle)
                    Text(c.layout.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").font(.caption2)
                }.padding(.horizontal, 11).frame(height: 39).panelStyle(10)
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).padding(.bottom, 8)
            Button {
                c.addProfile()
            } label: {
                Label("Add app layout", systemImage: "plus").font(.system(size: 12)).padding(.leading, 10)
                    .padding(.vertical, 6)
            }.buttonStyle(.plain).foregroundStyle(Color.muted)
            Divider().padding(.vertical, 21)
            VStack(spacing: 5) {
                ForEach(Page.allCases, id: \.self) { p in
                    Button {
                        c.page = p
                    } label: {
                        HStack(spacing: 11) {
                            Image(systemName: p.symbol).frame(width: 18).font(.system(size: 15))
                            Text(p.rawValue).font(.system(size: 13.5, weight: .medium))
                            Spacer()
                        }.foregroundStyle(c.page == p ? Color.mintKey : Color.white.opacity(0.81))
                            .padding(.horizontal, 11).frame(height: 38)
                            .background(
                                RoundedRectangle(cornerRadius: 10).fill(
                                    c.page == p ? Color.mintKey.opacity(0.12) : .clear)
                            )
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            Spacer(minLength: 20)
            section("Hold to activate").padding(.bottom, 9).padding(.leading, 8)
            Button {
                c.page = .settings
            } label: {
                HStack {
                    Text(c.prefs.triggerName).font(.system(size: 13, weight: .medium)).padding(
                        .horizontal, 10
                    ).padding(.vertical, 6).panelStyle(7)
                    Spacer()
                    Image(systemName: "slider.horizontal.3").foregroundStyle(Color.muted)
                }.padding(.horizontal, 8)
            }.buttonStyle(.plain)
            Divider().padding(.vertical, 18)
            HStack(spacing: 8) {
                Circle().fill(c.ready ? Color.mintKey : Color.amberKey).frame(width: 7, height: 7)
                Text(c.status).font(.system(size: 12, weight: .medium)).lineLimit(2).fixedSize(
                    horizontal: false, vertical: true)
                Spacer()
                Toggle("Enabled", isOn: $c.prefs.enabled).labelsHidden().toggleStyle(.switch).controlSize(
                    .small)
            }.padding(.horizontal, 8).padding(.bottom, 20)
        }.padding(.horizontal, 14).background(Color.black.opacity(0.21))
    }
    var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text(c.training ? "Teach a gesture" : c.page.rawValue).font(
                    .system(size: 27, weight: .semibold)
                ).tracking(-0.55)
                Text(subtitle).font(.system(size: 13)).foregroundStyle(Color.muted).lineLimit(2)
            }
            Spacer()
            if c.page == .map {
                Menu {
                    Section("General") { ForEach(Recipe.everyday) { r in Button(r.name) { preset = r } } }
                    Menu("App presets") { ForEach(Recipe.apps) { r in Button(r.name) { preset = r } } }
                } label: {
                    Label("Presets", systemImage: "square.grid.2x2")
                }.fixedSize().controlSize(.large)
                Menu {
                    Button("Control sizes…") { edit(.sizes) }
                    Button("Import layout…") { c.importLayout() }
                    Button("Export layout…") { c.exportLayout() }
                    Divider()
                    Button("Reset this layout…") { reset = true }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.system(size: 19))
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            }
            if c.page == .shapes && !c.training {
                Button {
                    c.release()
                    c.clearTraining()
                    c.training = true
                } label: {
                    Label("New gesture", systemImage: "plus")
                }.buttonStyle(SolidButton()).disabled(c.layout.shapes.count >= 64)
            }
        }.padding(.horizontal, 28).padding(.top, 21).padding(.bottom, 20)
    }
    var subtitle: String {
        switch c.page {
        case .map:
            return c.selected == 0
                ? "Choose a zone to change what it does."
                : "These controls apply when \(c.layout.name) is in front."
        case .shapes:
            return c.training
                ? "Draw the same shape three times, starting in the same place."
                : "Draw with one finger in the center of the pad."
        case .practice:
            return "Test \(c.layout.name) here. Actions and system changes are disabled in this view."
        case .settings: return "Control when Glidepad listens and what appears on screen."
        }
    }
    var access: some View {
        HStack(spacing: 12) {
            Image(systemName: c.prefs.enabled ? "hand.raised.fill" : "pause.fill").font(.system(size: 17))
                .foregroundStyle(Color.amberKey)
            Text(c.help).font(.system(size: 12)).lineSpacing(2).foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 10)
            Button(!c.prefs.enabled ? "Resume" : c.trusted ? "Reconnect" : "Allow access…") {
                if !c.prefs.enabled { c.prefs.enabled = true } else { c.requestAccess() }
            }.controlSize(.large)
        }.padding(.horizontal, 15).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.amberKey.opacity(0.085)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.amberKey.opacity(0.18)))
    }
    @ViewBuilder var overview: some View {
        VStack(spacing: 14) {
            PadMap(
                pad: c.layout,
                tap: { zone in
                    switch zone {
                    case .rail(let e): edit(.rail(e))
                    case .button(let i): edit(.button(i))
                    default: c.page = .shapes
                    }
                }
            ).frame(width: 383, height: 226)
                .shadow(color: .black.opacity(0.36), radius: 12, y: 10)
                .padding(.top, 9)
            Button {
                edit(.sizes)
            } label: {
                Label("Control sizes", systemImage: "slider.horizontal.3").font(
                    .system(size: 12, weight: .medium)
                ).foregroundStyle(Color.muted)
            }.buttonStyle(.plain)
        }.frame(maxWidth: .infinity).padding(.vertical, 6)
            .background(
                RadialGradient(
                    colors: [Color.periwinkle.opacity(0.1), .clear], center: .center, startRadius: 10,
                    endRadius: 290))
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                section("Edge sliders").frame(height: 21)
                VStack(spacing: 0) {
                    ForEach(Edge.allCases, id: \.self) { e in
                        let rail = c.layout[e].rail
                        row(e.rawValue, rail.rawValue, rail.symbol, e.tint) { edit(.rail(e)) }
                        if e != .bottom { Divider().padding(.leading, 14) }
                    }
                }.panelStyle()
            }
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    section("Top buttons")
                    Text("\(c.layout.buttons.count)/8").font(.caption).foregroundStyle(Color.muted)
                    Spacer()
                    Button {
                        edit(.add)
                    } label: {
                        Image(systemName: "plus.circle.fill").foregroundStyle(Color.mintKey).font(
                            .system(size: 17))
                    }
                    .buttonStyle(.plain).disabled(c.layout.buttons.count >= 8).help("Add a button")
                }.frame(height: 21)
                VStack(spacing: 0) {
                    if c.layout.buttons.isEmpty {
                        Text("Press + to add a button.").padding(15).frame(maxWidth: .infinity)
                            .foregroundStyle(Color.muted)
                    }
                    ForEach(Array(c.layout.buttons.enumerated()), id: \.offset) { i, a in
                        if i > 0 { Divider().padding(.leading, 14) }
                        row("\(i+1)", a.title, a.kind.symbol, .periwinkle) { edit(.button(i)) }
                    }
                }.panelStyle()
            }
        }
    }
    func row(_ start: String, _ end: String, _ symbol: String, _ color: Color, _ hit: @escaping () -> Void)
        -> some View
    {
        Button(action: hit) {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(color)
                    .frame(width: 25)
                Text(start).font(.system(size: 13, weight: .medium))
                Spacer(minLength: 3)
                Text(end).font(.system(size: 12.5)).lineLimit(1).foregroundStyle(Color.muted)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(
                    Color.muted)
            }.padding(.horizontal, 14).frame(height: 46).contentShape(Rectangle())
        }.buttonStyle(.plain).help(end)
    }
    @ViewBuilder var gestures: some View {
        Toggle("Recognize drawn shapes", isOn: $c.layout.drawing).toggleStyle(.switch).frame(
            maxWidth: .infinity, alignment: .leading)
        if c.layout.shapes.isEmpty {
            Text("Choose New gesture to teach your first shape.").foregroundStyle(Color.muted)
        }
        ForEach(Array(c.layout.shapes.enumerated()), id: \.element.id) { i, s in
            Button {
                edit(.shape(i))
            } label: {
                HStack(spacing: 16) {
                    StrokeArt(pts: s.samples[0], color: .periwinkle, line: 3, fit: true)
                        .frame(width: 33, height: 29).padding(11).background(
                            Color.periwinkle.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 5) {
                        Text(s.name).font(.system(size: 15, weight: .medium)).lineLimit(1)
                        Text(s.samples.count == 1 ? "Built-in shape" : "Trained on this Mac or imported")
                            .font(.caption).foregroundStyle(Color.muted)
                    }
                    Spacer()
                    Label(s.action.title, systemImage: s.action.kind.symbol).foregroundStyle(Color.mintKey)
                        .lineLimit(1)
                    Image(systemName: "chevron.right").foregroundStyle(Color.muted).font(.caption)
                }.padding(16).panelStyle().contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        Text(
            "Start in the center. Lift your finger before releasing the key. A tap without a stroke stays a click."
        ).foregroundStyle(Color.muted).font(.callout)
    }
    var learn: some View {
        HStack(alignment: .top, spacing: 18) {
            VStack(spacing: 14) {
                PadMap(pad: c.layout, zone: c.zone, trail: c.trail, learning: true, demo: c.demo)
                    .frame(height: 213)
                ResultStrip(response: c.feedback, message: "Click and drag to draw")
                HStack(spacing: 12) {
                    ForEach(0..<3, id: \.self) { i in
                        ZStack {
                            RoundedRectangle(cornerRadius: 10).fill(Color.card)
                            if i < c.samples.count {
                                StrokeArt(pts: c.samples[i], color: .periwinkle, line: 2, fit: true).frame(
                                    width: 31, height: 30)
                            } else {
                                Text("\(i+1)").foregroundStyle(Color.muted)
                            }
                        }.frame(height: 54)
                    }
                }
                Button("Start over") {
                    c.samples = []
                    c.feedback = nil
                }.disabled(c.samples.isEmpty)
            }.frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 14) {
                section("Name")
                TextField("My gesture", text: $c.gestureName).textFieldStyle(.roundedBorder)
                section("Action")
                Button {
                    edit(.training)
                } label: {
                    Label(c.gestureAction.title, systemImage: c.gestureAction.kind.symbol).lineLimit(1)
                }
                Divider()
                Text(
                    "Click and drag in the preview, or hold \(c.prefs.triggerName) and draw directly on your trackpad after granting access."
                ).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                Button("Save gesture") { c.finishTraining() }.buttonStyle(SolidButton()).disabled(
                    c.samples.count != 3
                ).opacity(c.samples.count == 3 ? 1 : 0.4)
                Button("Cancel") {
                    c.release()
                    c.clearTraining()
                }.buttonStyle(.plain)
            }.padding(18).frame(width: 217, alignment: .leading).panelStyle()
        }
    }
    var practice: some View {
        VStack(spacing: 22) {
            PadMap(pad: c.layout, zone: c.zone, trail: c.trail, interactive: true, demo: c.demo)
                .frame(width: 476, height: 283)
            ResultStrip(response: c.feedback, message: "Click, drag an edge or draw a shape")
                .frame(height: 47).padding(.horizontal, 16).panelStyle()
            Text(
                c.ready
                    ? "Hold \(c.prefs.triggerName) to use your physical trackpad while this window is active. You can also click and drag on the preview."
                    : "Click the buttons or drag on this preview without granting access. Try drawing a circle in the center."
            ).font(.callout).foregroundStyle(Color.muted)
                .multilineTextAlignment(.center).frame(maxWidth: 460)
        }.frame(maxWidth: .infinity).padding(.top, 12)
    }
    @ViewBuilder var settings: some View {
        if !c.ready { access }
        section("Activation key")
        VStack(alignment: .leading, spacing: 14) {
            Text("Select one or more keys to hold together.").foregroundStyle(Color.muted)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 9) {
                ForEach(Trigger.allCases, id: \.self) { k in
                    let on = c.prefs.triggers.contains(k)
                    Button {
                        if on {
                            if c.prefs.triggers.count > 1 { c.prefs.triggers.removeAll { $0 == k } }
                        } else {
                            c.prefs.triggers.append(k)
                        }
                    } label: {
                        Text(k.rawValue).frame(maxWidth: .infinity).frame(height: 31)
                            .foregroundStyle(on ? Color.bg : Color.white)
                            .background(
                                on ? Color.mintKey : .white.opacity(0.07),
                                in: RoundedRectangle(cornerRadius: 8))
                    }.buttonStyle(.plain)
                }
            }
        }.padding(17).panelStyle()
        section("Feedback")
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Overlay")
                Spacer()
                Picker("Overlay", selection: $c.prefs.overlay) {
                    ForEach(OverlayStyle.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden().pickerStyle(.segmented).frame(width: 300)
            }
            Divider()
            HStack {
                Text("Location")
                Spacer()
                Picker("Location", selection: $c.prefs.position) {
                    ForEach(Corner.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden().fixedSize()
            }
            Divider()
            Toggle("Haptic feedback", isOn: $c.prefs.haptic).toggleStyle(.switch)
        }.padding(17).panelStyle()
        section("Device & privacy")
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(c.ready ? "\(c.deviceCount) trackpad\(c.deviceCount==1 ? "" : "s") connected" : c.status)
                Spacer()
                Button("Reconnect") { c.updateConnection() }.disabled(!c.prefs.enabled)
            }
            Text(
                "Accessibility lets Glidepad hold the pointer still and send your chosen shortcuts. The app keeps settings and trained shapes locally. It doesn’t store ordinary touch paths or record typing."
            ).font(.callout).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            Text(
                "Close this window to keep Glidepad in your menu bar. Choose Quit there to stop it completely."
            ).font(.callout).foregroundStyle(Color.muted)
        }.padding(17).panelStyle()
    }
}
