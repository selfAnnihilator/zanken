import QtQuick
import Quickshell
import Quickshell.Io

// Mic / camera in-use indicator for the bar. Hidden unless something is
// recording audio (not monitor captures such as cava) or holding a camera
// open; then a red pill with blinking icons appears. Flipping the hardware
// camera shutter shows a grey camera / camera-off pill for 3 s. Hover lists
// the apps. Fed by privacy_watch.py, which prints a JSON line on change.
Item {
    id: privacy
    required property var root

    property var micApps: []
    property var camApps: []
    // Hardware camera shutter: true closed, false open, null unknown/none.
    property var shutter: null
    // Shown briefly after the shutter is flipped, like an OSD.
    property bool shutterFlash: false
    readonly property bool micOn: micApps.length > 0
    readonly property bool camOn: camApps.length > 0
    readonly property bool camBlocked: shutter === true
    readonly property bool recordingNow: micOn || camOn
    readonly property bool active: recordingNow || shutterFlash
    readonly property bool showCam: camOn || shutterFlash
    readonly property string tipText: {
        const parts = [];
        if (micOn) parts.push("Mic: " + micApps.join(", "));
        if (camOn) parts.push("Camera: " + camApps.join(", ") + (camBlocked ? " (blocked by shutter)" : ""));
        else if (shutterFlash) parts.push(camBlocked ? "Camera shutter closed" : "Camera shutter open");
        return parts.join("  ·  ");
    }
    Timer { id: flashTimer; interval: 3000; onTriggered: privacy.shutterFlash = false }

    visible: active
    height: 16
    width: pill.width

    Process {
        id: watcher
        command: ["python3", "-I", Quickshell.shellDir + "/privacy_watch.py"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const s = JSON.parse(line);
                    privacy.micApps = s.mic || [];
                    privacy.camApps = s.cam || [];
                    const sh = s.shutter === undefined ? null : s.shutter;
                    if (privacy.shutter !== null && sh !== null && sh !== privacy.shutter) {
                        privacy.shutterFlash = true;
                        flashTimer.restart();
                    }
                    privacy.shutter = sh;
                } catch (e) {
                    console.warn("privacy: bad line", line);
                }
            }
        }
        onExited: restartWatcher.start()
    }
    Timer { id: restartWatcher; interval: 3000; onTriggered: watcher.running = true }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: icons.width + 16
        height: parent.height
        radius: height / 2
        // Fixed recording red: the themed accent/warn can be any hue (blue here),
        // and a privacy light must read as "recording" on every theme.
        // Grey when only showing the shutter flip; red whenever something records.
        color: privacy.recordingNow ? privacy.root.statusErr : Qt.rgba(privacy.root.ink.r, privacy.root.ink.g, privacy.root.ink.b, 0.85)
        Behavior on color { ColorAnimation { duration: 180 } }

        Row {
            id: icons
            anchors.centerIn: parent
            spacing: 6

            Text {
                visible: privacy.micOn
                anchors.verticalCenter: parent.verticalCenter
                text: privacy.root.icoMicOn
                color: privacy.root.paper
                font.family: privacy.root.mono
                font.pixelSize: 11
            }
            Text {
                visible: privacy.showCam
                anchors.verticalCenter: parent.verticalCenter
                // md-camera-off when the shutter is closed.
                text: privacy.camBlocked ? String.fromCodePoint(0xf05df) : privacy.root.icoCamera
                color: privacy.root.paper
                font.family: privacy.root.mono
                font.pixelSize: 12
            }

            // Steady while recording: the red pill is the signal. A pulse
            // here ran for as long as the mic stayed open (an always-on
            // assistant keeps it open), redrawing the bar ~100 times a second.
        }
    }

    Timer {
        id: tipDelay
        interval: 450
        onTriggered: {
            const p = privacy.mapToItem(null, privacy.width / 2, privacy.height / 2);
            privacy.root.showTooltip(privacy.tipText, p.x, p.y);
        }
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: tipDelay.restart()
        onExited: { tipDelay.stop(); privacy.root.hideTooltip(privacy.tipText); }
    }
}
