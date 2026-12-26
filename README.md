<img src="Docs/Glidepad.png" width="88" alt="Glidepad icon">

# Glidepad

**[Download Glidepad 1.0.1 for Apple silicon](https://github.com/anant1947x/glidepad/releases/download/v1.0.1/Glidepad-1.0.1-arm64.dmg)** · macOS 14 or later · [Release notes and checksum](https://github.com/anant1947x/glidepad/releases/tag/v1.0.1)

Hold **right ⌘** and slide a finger along the right edge of your Mac’s trackpad to adjust the volume. Draw a circle to open Mission Control. Release the key to use the trackpad normally.

Glidepad runs in the macOS menu bar. It supports up to eight buttons, three configurable edges, hand-drawn shortcuts and 42 editable presets. Each app can have its own layout.

[![Watch the 20-second Glidepad demo showing edge sliders, media buttons and a check mark for play or pause](Docs/demo.jpg)](https://anant1947x.github.io/glidepad/)

**[Watch the 20-second demo](https://anant1947x.github.io/glidepad/)** · [Open the MP4](https://anant1947x.github.io/glidepad/Glidepad-Demo.mp4) · [Screenshots](#screenshots)

## Install on your Mac

1. Open the downloaded DMG and drag **Glidepad** into **Applications**.
2. Eject the disk image. Launch **Glidepad** from Applications.
3. Open **Practice** to try the controls. For system-wide gestures, click **Allow access…** and enable Glidepad in **System Settings → Privacy & Security → Accessibility**.
4. When Glidepad says **Ready**, close the window, hold **right ⌘** and slide along the right edge of your trackpad. Release the key to return to normal.

This build is signed locally without Apple Developer ID or notarization. macOS may block the first launch. Review [Apple’s guidance on opening downloaded apps](https://support.apple.com/en-us/102445) and proceed only if you trust the source. Keep macOS security protections enabled.

**Upgrading?** Quit Glidepad from its menu bar before replacing the app. If Accessibility is already on but the app still says **Set up**, remove just Glidepad from the Accessibility list with **−**, then click **+** and select the new app in Applications.

## Screenshots

The demo uses a custom layout. To try it yourself, open **Control pad** and add **Mute** as the fourth button. Set the bottom edge to **Switch desktops**.

![Control pad with brightness on the left, volume on the right, desktop switching below and four media buttons above](Docs/control-pad.jpg)

| Gestures | Practice |
| --- | --- |
| [![Circle opens Mission Control, a check mark toggles playback and Z opens Spotlight](Docs/gestures.jpg)](Docs/gestures.jpg) | [![Practice preview with a trackpad map for trying an action without running it](Docs/practice.jpg)](Docs/practice.jpg) |
| Assign actions to shapes or teach Glidepad a new one. | Try a gesture here without changing your Mac’s settings. |

## Build from source

Use macOS 14 or later and the macOS Command Line Tools with a recent Swift compiler. The project has no external package dependencies. From the repository root, run

```sh
./test.sh
./build.sh
open build/Glidepad.app
```

The build script targets the current machine’s architecture. It signs the app locally and checks the signature. If you plan to keep the app in Applications, move it there before enabling access.

### Package a disk image

To build a DMG from the compiled app, run the following in the repository root. Only packaging requires the Python tools.

```sh
python3 -m venv build/package-env
source build/package-env/bin/activate
python3 -m pip install -r Packaging/requirements.txt
./Packaging/package.sh
```

The installer and its SHA-256 checksum appear in `build/`. The script uses the architecture and version of the compiled app to name both files.

## Try it without changing your Mac

Choose **Practice** and click a button on the preview. Drag up or down along an edge or draw a shape with a click and drag. Practice shows the action without performing it. Its level indicators start at 50% on each stroke.

For live gestures, select **Allow access…** and enable Glidepad in **System Settings → Privacy & Security → Accessibility**. This lets Glidepad filter pointer movement and send your chosen shortcuts. When the sidebar says **Ready**, hold right Command and use one finger. Keeping Practice in front lets you test the physical trackpad without running actions.

| Default gesture | Action |
| --- | --- |
| Slide along the left edge | Adjust screen brightness |
| Slide along the right edge | Adjust output volume |
| Tap the left, middle or right button across the top | Previous track, play or pause, next track |
| Draw a circle | Open Mission Control |
| Draw a check mark | Play or pause |
| Draw a Z | Open Spotlight |

Start a shape in the center and lift your finger before releasing the key. The starting point determines the control for that stroke. A second finger cancels recognition until both fingers lift. A stationary center tap stays a click in live mode.

Closing the window leaves Glidepad in the menu bar. Use the menu to reopen the controls, pause, reconnect a trackpad or quit.

## Customize your layout

- **Control pad** lets you click an edge or button to assign an action. Use **+** to add a button. Remove all buttons to free the top strip. **Control sizes** adjusts slider sensitivity, edge width, button height and individual widths for two or three buttons.
- **Bottom edge** adds a horizontal slider. Try switching tabs, zooming or scrolling. Use **Custom pair** to assign separate actions to the two directions.
- **Gestures → New gesture** learns three similar strokes. Choose a name and an action, then save. Draw open strokes in the same direction each time. If a gesture looks like an existing one, edit the existing action or choose a different shape.
- **Add app layout** starts from **All apps** and applies a matching preset when available. Glidepad chooses a layout based on the frontmost app when you press the activation key. Applying a preset changes the buttons and sliders while keeping your shapes.
- **Settings** lets you select left or right modifiers, fn, or a combination. To change keys, select the new key before deselecting the old one. Choose a compact indicator, a live map or a hidden overlay. You can also change its location and turn off haptics.
- **Import layout** and **Export layout** transfer a layout as JSON. An import replaces the selected layout after confirmation and pauses live control. Only import trusted files and review their actions before resuming.

## Local data and recovery

Settings and gesture samples are saved in `~/Library/Application Support/Glidepad/Layouts.json`. Glidepad discards ordinary touch paths. The shortcut recorder is active only while you record a shortcut in the editor.

Configured text, file paths and URLs appear in the settings file and exported layouts as plain text. Avoid storing secrets in actions. Glidepad has no account or analytics service. An app, website or Shortcut you choose to launch can use its own services.

If a settings file is unreadable, Glidepad starts paused. Quitting without making edits preserves the file. Before replacing malformed data with new settings, Glidepad saves a copy named `Layouts-recovery-<id>.json` in the same directory. If the file changes in another process, reopen the app to load the latest version before editing.

## Compatibility

The app was built and tested on an Apple silicon Mac with macOS 26.6.2. It is locally signed and has no Apple notarization. Rebuilding or moving it can require renewed Accessibility approval. If the sidebar still shows a connection problem, use **Reconnect** or quit and reopen the app.

Glidepad uses private macOS interfaces for trackpad coordinates and brightness. An OS update can change those interfaces. Brightness targets the built-in display when it is active. Some displays, keyboards, fixed-volume audio outputs and media players may ignore individual actions. Keyboard shortcuts depend on the active keyboard layout, system preferences and target app.

## Development

The test suite uses synthetic touch frames, temporary settings files and the real Practice controller. It does not request Accessibility permission or send system shortcuts. Physical gestures, haptics and media keys still need hands-on checks on the target Mac.

| Component | Responsibility |
| --- | --- |
| [Engine](Sources/Engine.swift) | Zone selection, slider steps and stroke recognition |
| [Bridge](Sources/Bridge.m) | Trackpad callbacks and hardware levels |
| [Controller](Sources/Controller.swift) | Activation, live input, Practice and training |
| [Actions](Sources/Actions.swift) | Media keys, system shortcuts and custom actions |
| [Preferences](Sources/Preferences.swift) | Local storage and recovery |
| [Tests](Tests) | Engine, decoder, controller and storage checks |

Glidepad is an independent implementation inspired by [ZincWolf Trackpad](https://zincwolf.app/trackpad). The bridge uses the documented observations of the [MultitouchSupport contact layout](https://gist.github.com/aaronkollasch/3afeaf00792c08387482053512041cdc).
