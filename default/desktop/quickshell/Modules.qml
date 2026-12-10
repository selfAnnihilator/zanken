import QtQuick
import Quickshell
import Quickshell.Io

// Which shell features are switched on. Set in ~/.config/zanken/shell.json:
//
//   { "modules": { "weather": false, "bluetooth": false } }
//
// Anything not listed is on, so a missing file means the full desktop. The
// file is watched: edits (or `zanken shell module …`) apply live. A switched
// off feature disappears from the bar, OmniMenu and keybind/IPC toggles, and
// its background polling stops.
Item {
    id: modules

    readonly property string path: Quickshell.env("HOME") + "/.config/zanken/shell.json"

    // Every switchable feature. Keep in sync with bin/zanken-shell-module.
    readonly property var names: [
        "system", "tray", "weather", "idle", "clipboard", "bluetooth", "network",
        "audio", "microphone", "battery", "notifications", "music", "privacy",
        "calendar", "display", "screenshots", "videos", "aether", "power"
    ]

    property var off: ({})
    function on(name) { return modules.off[name] !== true; }

    readonly property bool system:        off.system !== true
    readonly property bool tray:          off.tray !== true
    readonly property bool weather:       off.weather !== true
    readonly property bool idle:          off.idle !== true
    readonly property bool clipboard:     off.clipboard !== true
    readonly property bool bluetooth:     off.bluetooth !== true
    readonly property bool network:       off.network !== true
    readonly property bool audio:         off.audio !== true
    readonly property bool microphone:    off.microphone !== true
    readonly property bool battery:       off.battery !== true
    readonly property bool notifications: off.notifications !== true
    readonly property bool music:         off.music !== true
    readonly property bool privacy:       off.privacy !== true
    readonly property bool calendar:      off.calendar !== true
    readonly property bool display:       off.display !== true
    readonly property bool screenshots:   off.screenshots !== true
    readonly property bool videos:        off.videos !== true
    readonly property bool aether:        off.aether !== true
    readonly property bool power:         off.power !== true

    function parse(text) {
        const next = {};
        try {
            const config = JSON.parse(text);
            const m = config && config.modules;
            if (m && typeof m === "object") {
                for (const key in m) if (m[key] === false) next[key] = true;
            }
        } catch (e) {
            // A half-written or invalid file keeps the previous state rather
            // than flashing every module back on.
            return;
        }
        modules.off = next;
    }

    FileView {
        id: file
        path: modules.path
        printErrors: false
        preload: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: modules.parse(file.text())
        onLoadFailed: modules.off = ({})
    }
}
