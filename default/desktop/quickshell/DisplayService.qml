import QtQuick
import Quickshell
import Quickshell.Io

// Display for the Display card and OmniMenu's tile: brightness through
// brightnessctl, warmth and gamma through wlsunset (restarted, debounced,
// with a fixed tint), presets, and monitor info read from niri. Navbar
// creates this as `root.display`.
Item {
    id: disp

    required property var nav

    property real  warmthK: 6500
    property int   brightnessPct: 100
    property real  gammaPct: 100
    property string monitorName: ""
    property string monitorRes:  ""
    property real  monitorRate:  0
    property real  monitorScale: 1.0
    readonly property var displayPresets: [
        { label: "DAY",     warmth: 6500, gamma: 100, bright: 100 },
        { label: "READING", warmth: 4500, gamma: 95,  bright: 60  },
        { label: "NIGHT",   warmth: 3000, gamma: 85,  bright: 30  },
        { label: "CANDLE",  warmth: 2000, gamma: 80,  bright: 15  }
    ]
    property int  selectedPreset: 0
    // ↑/↓ moves; ←/→ nudges sliders (0..2) or cycles the preset row (3).
    // Rows 4..6 are EDIT / BLANK / RESET — Enter activates.
    property int  displayRow: 0

    // Brightness goes through brightnessctl; warmth and gamma through
    // wlsunset, restarted (debounced) with a fixed tint whenever they change.
    Timer {
        id: sunsetApply
        interval: 250
        repeat: false
        onTriggered: {
            const k = Math.round(disp.warmthK);
            const g = (disp.gammaPct / 100).toFixed(2);
            if (k >= 6500 && Math.round(disp.gammaPct) === 100) {
                disp.nav.run("pkill -x wlsunset");
                return;
            }
            // A 1 K spread (wlsunset rejects equal temperatures) and a
            // one-minute "day" give a constant tint at -t without needing a
            // location.
            disp.nav.run("pkill -x wlsunset; sleep 0.1; setsid -f wlsunset -t " + k + " -T " + (k + 1)
                     + " -g " + g + " -S 00:00 -s 00:01 >/dev/null 2>&1");
        }
    }

    function setWarmth(k) {
        k = Math.max(1000, Math.min(6500, Math.round(k / 50) * 50));
        disp.warmthK = k;
        sunsetApply.restart();
    }
    function setBrightness(pct) {
        pct = Math.max(1, Math.min(100, Math.round(pct)));
        disp.brightnessPct = pct;
        disp.nav.run("brightnessctl set " + pct + "%");
    }
    function setGamma(pct) {
        pct = Math.max(50, Math.min(150, Math.round(pct)));
        disp.gammaPct = pct;
        sunsetApply.restart();
    }
    function applyPreset(p) {
        disp.warmthK = p.warmth;
        disp.gammaPct = p.gamma;
        disp.brightnessPct = p.bright;
        disp.nav.run("brightnessctl set " + p.bright + "%");
        sunsetApply.restart();
    }
    function blankScreen() {
        disp.nav.run("sleep 0.25 && niri msg action power-off-monitors");
        disp.nav.displayVisible = false;
    }
    function resetDisplay() {
        disp.warmthK = 6500;
        disp.gammaPct = 100;
        disp.brightnessPct = 100;
        disp.nav.run("brightnessctl set 100%");
        sunsetApply.restart();
    }

    // ---------- Display probe ----------
    function probe() { displayProbe.running = false; displayProbe.running = true; }
    // `niri msg --json outputs` is an object keyed by output name, and
    // current_mode is an index into modes (refresh_rate in mHz).
    Process {
        id: displayProbe
        running: false
        command: ["bash", "-c",
            "m=$(niri msg --json outputs 2>/dev/null"
            + " | jq -r '[.[]][0] | [.name,(\"\\(.logical.width)x\\(.logical.height)\"),(.modes[.current_mode].refresh_rate / 1000 | round | tostring),(.logical.scale | tostring)] | join(\"|\")' 2>/dev/null);"
            + " b=$(brightnessctl get 2>/dev/null);"
            + " mb=$(brightnessctl max 2>/dev/null);"
            + " pct=100;"
            + " if [ -n \"$b\" ] && [ -n \"$mb\" ] && [ \"$mb\" -gt 0 ]; then pct=$(( b * 100 / mb )); fi;"
            + " w=$(pgrep -ax wlsunset | head -1);"
            + " printf '%s|%d|%s' \"$m\" \"$pct\" \"$w\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim().split("|");
                if (p.length < 5) return;
                disp.monitorName   = p[0] || "";
                disp.monitorRes    = p[1] || "";
                disp.monitorRate   = parseFloat(p[2]) || 60.0;
                disp.monitorScale  = parseFloat(p[3]) || 1.0;
                disp.brightnessPct = parseInt(p[4]) || 100;
                // wlsunset running → its -t / -g are the live warmth/gamma;
                // not running → the screen is untinted.
                const w = p[5] || "";
                const t = w.match(/ -t (\d+)/);
                const gm = w.match(/ -g ([0-9.]+)/);
                disp.warmthK  = t ? parseInt(t[1]) : 6500;
                disp.gammaPct = gm ? Math.round(parseFloat(gm[1]) * 100) : 100;
            }
        }
    }
}
