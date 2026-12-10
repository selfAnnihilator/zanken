import QtQuick
import Quickshell
import Quickshell.Io

// Audio for the bar icons, the Audio and Microphone cards and OmniMenu's
// tiles: output volume/mute, output devices, per-app playback streams,
// microphones and capture streams. Volume and mute follow `pactl
// subscribe`; the lists are probed when a card opens or after a change.
// Navbar creates this as `root.audio`.
Item {
    id: audio

    required property var nav

    property string icon: ""
    property int    vol: 0
    property bool   muted: false
    // List of PipeWire/Pulse output sinks with the current default flagged.
    // Each entry: { id, name, description, isDefault }. Populated by the
    // audioSinks probe on demand (refreshed when the Audio quick panel opens).
    property var    sinks: []
    property string defaultSink: ""
    property string _sinksSer: ""
    property var    streams: []        // [{index, name, vol, muted}, ...]
    property var    inputSources: []  // [{id, srcName, name, vol, muted, isDefault}]
    property var    inputStreams: []  // [{index, name, vol, muted}]
    readonly property var defaultSource: audio.inputSources.find(s => s.isDefault) || null

    function setDefaultSink(id) {
        if (!id) return;
        audio.defaultSink = id;
        audio.nav.run("wpctl set-default " + id);
        // Re-probe so the badge re-evaluates after wpctl applies.
        audioSinksProbe.running = false;
        audioSinksProbe.running = true;
    }
    function refreshSinks() {
        audioSinksProbe.running = false;
        audioSinksProbe.running = true;
    }
    function refreshStreams() {
        audioStreamsProbe.running = false;
        audioStreamsProbe.running = true;
    }
    function setStreamVolume(index, pct) {
        audio.nav.run("pactl set-sink-input-volume " + index + " " + Math.max(0, Math.min(100, pct)) + "%");
        audioStreamsRefreshTimer.restart();
    }
    function toggleStreamMute(index) {
        audio.nav.run("pactl set-sink-input-mute " + index + " toggle");
        audioStreamsRefreshTimer.restart();
    }
    function refreshInputs() {
        audioInputSourcesProbe.running = false;
        audioInputSourcesProbe.running = true;
        audioInputStreamsProbe.running = false;
        audioInputStreamsProbe.running = true;
    }
    function setDefaultSource(srcName) {
        if (!srcName) return;
        audio.nav.run("pactl set-default-source " + JSON.stringify(srcName));
        audioInputSourcesRefreshTimer.restart();
    }
    function setSourceVolume(srcName, pct) {
        if (!srcName) return;
        audio.nav.run("pactl set-source-volume " + JSON.stringify(srcName) + " " + Math.max(0, Math.min(100, pct)) + "%");
        audioInputSourcesRefreshTimer.restart();
    }
    function toggleSourceMute(srcName) {
        if (!srcName) return;
        audio.nav.run("pactl set-source-mute " + JSON.stringify(srcName) + " toggle");
        audioInputSourcesRefreshTimer.restart();
    }
    function setInputStreamVolume(index, pct) {
        audio.nav.run("pactl set-source-output-volume " + index + " " + Math.max(0, Math.min(100, pct)) + "%");
        audioInputStreamsRefreshTimer.restart();
    }
    function toggleInputStreamMute(index) {
        audio.nav.run("pactl set-source-output-mute " + index + " toggle");
        audioInputStreamsRefreshTimer.restart();
    }

    function setVolume(pct) {
        pct = Math.max(0, Math.min(150, Math.round(pct)));
        audio.vol = pct;
        // --allow-boost lets values above 100 land; pamixer caps at 150
        // anyway, matching the visible range on most distros.
        audio.nav.run("pamixer --allow-boost --set-volume " + pct);
    }
    function toggleMute() {
        audio.muted = !audio.muted;
        audio.nav.run("pamixer -t");
    }

    // ---------- Audio status ----------
    // Icon ramps with volume: muted → icoMute, 0 → off, <50 → low, ≥50 → high.
    Process {
        id: audioProbe
        running: false
        command: ["sh", "-c",
            "v=$(pamixer --get-volume 2>/dev/null || echo 0); "
            + "m=$(pamixer --get-mute 2>/dev/null || echo false); "
            + "printf '%s|%s' \"$v\" \"$m\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.split("|");
                if (p.length !== 2) return;
                const v = parseInt(p[0]);
                const m = p[1].trim() === "true";
                audio.vol = isNaN(v) ? 0 : v;
                audio.muted = m;
                if (m) {
                    audio.icon = audio.nav.icoMute;
                } else if (isNaN(v) || v <= 0) {
                    audio.icon = audio.nav.icoVol1;
                } else if (v < 50) {
                    audio.icon = audio.nav.icoVol2;
                } else {
                    audio.icon = audio.nav.icoVol3;
                }
            }
        }
    }
    // Volume and mute changes arrive through `pactl subscribe` below (sink
    // and server events), so this is only a slow safety net in case the
    // subscription is restarting.
    Timer { interval: 30000; running: audio.nav.modules.audio || audio.nav.modules.microphone; repeat: true; triggeredOnStart: true
        onTriggered: { audioProbe.running = false; audioProbe.running = true; } }
    Timer {
        id: audioRefreshSoon
        interval: 60
        onTriggered: { audioProbe.running = false; audioProbe.running = true; }
    }

    // ---------- Audio sinks probe ----------
    // wpctl status's structured form: lines like
    //   "*    52. WH-1000XM4              [vol: 0.45]"
    // The leading "*" flags the current default; we capture id, label, and
    // default state. Skipped automatically when wireplumber isn't around.
    Process {
        id: audioSinksProbe
        running: false
        // Tracks the Audio top-level section AND the Sinks subsection (`sect`; `sub`
        // is an awk builtin, and using it as a variable broke this parser)
        // separately so we don't pick up Sources, Filters, or Video's
        // Sinks. Section header lines start with `├─` or `└─`; the Audio
        // section ends at the next top-level label (Video / Settings).
        command: ["bash", "-c",
            "wpctl status 2>/dev/null | awk '"
            + "  /^Audio$/                                    {sec=\"audio\"; sect=\"\"; next}"
            + "  /^[A-Z][a-zA-Z]+$/                           {sec=\"\";      sect=\"\"; next}"
            + "  /^[[:space:]]*[├└]─[[:space:]]*Sinks:/       {sect=\"sinks\"; next}"
            + "  /^[[:space:]]*[├└]─/                          {sect=\"\";      next}"
            + "  sec==\"audio\" && sect==\"sinks\" {"
            + "    star=(index($0,\"*\")>0 && index($0,\"*\")<index($0,\".\")) ? 1 : 0;"
            + "    line=$0;"
            + "    sub(/^[ │├─└*]+/, \"\", line);"
            + "    if (match(line, /^([0-9]+)\\. (.+)\\[/, m)) {"
            + "      gsub(/[ \\t]+$/, \"\", m[2]);"
            + "      printf \"%s\\t%s\\t%d\\n\", m[1], m[2], star;"
            + "    }"
            + "  }'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(s => s.length > 0);
                const sinks = lines.map(line => {
                    const f = line.split("\t");
                    return {
                        id: f[0] || "",
                        name: (f[1] || "").trim(),
                        isDefault: f[2] === "1"
                    };
                });
                const ser = JSON.stringify(sinks);
                if (ser !== audio._sinksSer) {
                    audio._sinksSer = ser;
                    audio.sinks = sinks;
                }
                const def = sinks.find(s => s.isDefault);
                if (def && audio.defaultSink !== def.id) audio.defaultSink = def.id;
            }
        }
    }

    // ---------- Audio streams probe ----------
    // pactl list sink-inputs → per-app playback stream list.
    // Each output line: index\tname\tvol\tmuted
    Process {
        id: audioStreamsProbe
        running: false
        command: ["bash", "-c",
            "pactl list sink-inputs 2>/dev/null | awk '"
            + "BEGIN{idx=0;name=\"\";vol=0;muted=0}"
            + "/^Sink Input #/{if(idx>0)printf \"%s\\t%s\\t%s\\t%s\\n\",idx,name,vol,muted;idx=substr($0,index($0,\"#\")+1)+0;name=\"\";vol=0;muted=0}"
            + "/^\\tMute: /{muted=($2==\"yes\")?1:0}"
            + "/^\\tVolume: /{match($0,/[0-9]+%/);vol=int(substr($0,RSTART,RLENGTH-1))}"
            + "/application\\.name =/{n=$0;sub(/.*= /,\"\",n);sub(/^\"/,\"\",n);sub(/\"$/,\"\",n);name=n}"
            + "END{if(idx>0)printf \"%s\\t%s\\t%s\\t%s\\n\",idx,name,vol,muted}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(l => l.length > 0);
                audio.streams = lines.map(l => {
                    const f = l.split("\t");
                    return { index: parseInt(f[0]) || 0, name: f[1] || "Unknown", vol: parseInt(f[2]) || 0, muted: f[3] === "1" };
                });
            }
        }
    }
    Timer {
        id: audioStreamsRefreshTimer
        interval: 400
        repeat: false
        onTriggered: { audioStreamsProbe.running = false; audioStreamsProbe.running = true; }
    }

    // ---------- Audio input sources probe ----------
    // pactl list sources → mic/capture devices, skipping .monitor (loopback) sources.
    // Each output line: id\tsrcName\tfriendlyName\tvol\tmuted\tisDefault
    Process {
        id: audioInputSourcesProbe
        running: true
        command: ["bash", "-c",
            "DEF=$(pactl info 2>/dev/null | awk '/Default Source:/{print $NF}');"
            + " pactl list sources 2>/dev/null | awk -v def=\"$DEF\" '"
            + "BEGIN{idx=0;sn=\"\";name=\"\";vol=0;muted=0;isdef=0;skip=0}"
            + "/^Source #/{if(idx>0&&!skip)printf \"%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n\",idx,sn,name,vol,muted,isdef;idx=substr($0,index($0,\"#\")+1)+0;sn=\"\";name=\"\";vol=0;muted=0;isdef=0;skip=0}"
            + "/^\\tName: /{sn=$NF;if(sn~/\\.monitor$/)skip=1;if(sn==def)isdef=1}"
            + "/^\\tMute: /{muted=($2==\"yes\")?1:0}"
            + "/^\\tVolume: /{match($0,/[0-9]+%/);vol=int(substr($0,RSTART,RLENGTH-1))}"
            + "/^\\tDescription: /{n=$0;sub(/^\\tDescription: /,\"\",n);name=n}"
            + "END{if(idx>0&&!skip)printf \"%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n\",idx,sn,name,vol,muted,isdef}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(l => l.length > 0);
                audio.inputSources = lines.map(l => {
                    const f = l.split("\t");
                    return { id: parseInt(f[0]) || 0, srcName: f[1] || "", name: f[2] || "Unknown", vol: parseInt(f[3]) || 0, muted: f[4] === "1", isDefault: f[5] === "1" };
                });
            }
        }
    }
    Timer {
        id: audioInputSourcesRefreshTimer
        interval: 400
        repeat: false
        onTriggered: { audioInputSourcesProbe.running = false; audioInputSourcesProbe.running = true; }
    }

    // Watches audio changes made anywhere (keybinds, pavucontrol, wpctl).
    // pactl subscribe emits "Event 'change' on source|sink|server #N".
    Process {
        id: pactlSourceWatcher
        running: true
        command: ["pactl", "subscribe"]
        onRunningChanged: if (!running) pactlSourceRestartTimer.start()
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(line) {
                if (line.indexOf("on source #") !== -1 || line.indexOf("on server #") !== -1)
                    audioInputSourcesRefreshTimer.restart();
                // Output volume/mute, or the default output switching.
                if ((line.indexOf("on sink #") !== -1 || line.indexOf("on server #") !== -1)
                        && (audio.nav.modules.audio || audio.nav.modules.microphone))
                    audioRefreshSoon.restart();
            }
        }
    }
    Timer {
        id: pactlSourceRestartTimer
        interval: 2000
        repeat: false
        onTriggered: pactlSourceWatcher.running = true
    }

    // ---------- Audio input streams probe ----------
    // pactl list source-outputs → per-app capture streams (e.g. OBS, Discord).
    // Each output line: index\tname\tvol\tmuted
    Process {
        id: audioInputStreamsProbe
        running: false
        command: ["bash", "-c",
            "pactl list source-outputs 2>/dev/null | awk '"
            + "BEGIN{idx=0;name=\"\";vol=0;muted=0}"
            + "/^Source Output #/{if(idx>0)printf \"%s\\t%s\\t%s\\t%s\\n\",idx,name,vol,muted;idx=substr($0,index($0,\"#\")+1)+0;name=\"\";vol=0;muted=0}"
            + "/^\\tMute: /{muted=($2==\"yes\")?1:0}"
            + "/^\\tVolume: /{match($0,/[0-9]+%/);vol=int(substr($0,RSTART,RLENGTH-1))}"
            + "/application\\.name =/{n=$0;sub(/.*= /,\"\",n);sub(/^\"/,\"\",n);sub(/\"$/,\"\",n);name=n}"
            + "END{if(idx>0)printf \"%s\\t%s\\t%s\\t%s\\n\",idx,name,vol,muted}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(l => l.length > 0);
                audio.inputStreams = lines.map(l => {
                    const f = l.split("\t");
                    return { index: parseInt(f[0]) || 0, name: f[1] || "Unknown", vol: parseInt(f[2]) || 0, muted: f[3] === "1" };
                });
            }
        }
    }
    Timer {
        id: audioInputStreamsRefreshTimer
        interval: 400
        repeat: false
        onTriggered: { audioInputStreamsProbe.running = false; audioInputStreamsProbe.running = true; }
    }
}
