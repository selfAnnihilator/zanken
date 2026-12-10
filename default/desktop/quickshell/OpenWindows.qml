import QtQuick
import Quickshell.Io
import "Data.js" as Data

// Open windows as OmniMenu rows, so typing an app or window title jumps to
// it (niri has no window switcher of its own). Re-read on every OmniMenu
// open; the focused window is left out, since it is already in front.
Item {
    id: openWindows

    property var items: []

    function probe() {
        lister.running = false;
        lister.running = true;
    }

    Process {
        id: lister
        running: false
        command: ["niri", "msg", "--json", "windows"]
        stdout: StdioCollector {
            onStreamFinished: {
                let wins = [];
                try { wins = JSON.parse(this.text); } catch (e) { return; }
                openWindows.items = Data.annotate(wins
                    .filter(w => !w.is_focused)
                    .map(w => ({
                        title: (w.title || w.app_id || "Window") + (w.app_id && w.title ? "  ·  " + w.app_id : ""),
                        icon: "󰖯",
                        category: "Windows",
                        keywords: "window switch focus " + (w.app_id || "") + " " + (w.title || ""),
                        exec: "niri msg action focus-window --id " + w.id
                    })));
            }
        }
    }
}
