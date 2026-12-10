import QtQuick

// Audio output — the one body shared by the bar's Audio popup and the
// OmniMenu Audio tile: mute + master volume, output device picker, and
// per-app playback volumes. Sinks come from `wpctl status`; streams from
// `pactl list sink-inputs`.
//
// Keyboard: rows are [mute, volume, sinks…, streams…]. Up/Down move,
// Left/Right adjust the focused slider by 5%, Enter/Space activates (mute,
// pick sink, mute stream), M mutes from anywhere.
Item {
    id: body
    required property var root   // colours / fonts (Navbar or OmniMenu)
    required property var nav    // audio state and actions (Navbar)
    width: parent ? parent.width : 0

    signal close()

    implicitHeight: col.implicitHeight + 8

    function refresh() {
        if (!body.nav) return;
        body.nav.audio.refreshSinks();
        body.nav.audio.refreshStreams();
    }
    Component.onCompleted: body.refresh()

    property int kbdIndex: 1   // start on the volume slider — most common adjust
    readonly property int _headerCount: 2
    readonly property var _sinks: body.nav ? (body.nav.audio.sinks || []) : []
    readonly property var _streams: body.nav ? (body.nav.audio.streams || []) : []
    readonly property int _streamBase: _headerCount + _sinks.length
    readonly property int _kbdMax: _streamBase + _streams.length

    function _stream(i) { return body._streams[i - body._streamBase]; }

    function kbdHandle(event) {
        const k = event.key;
        if (!body.nav) return false;
        if (k === Qt.Key_M) { body.nav.audio.toggleMute(); return true; }
        const n = body._kbdMax;
        if (k === Qt.Key_Left || k === Qt.Key_Right) {
            const delta = (k === Qt.Key_Left) ? -5 : 5;
            if (body.kbdIndex === 1) {
                body.nav.audio.setVolume(Math.max(0, Math.min(150, body.nav.audio.vol + delta)));
                return true;
            }
            const s = body._stream(body.kbdIndex);
            if (s) {
                body.nav.audio.setStreamVolume(s.index, Math.max(0, Math.min(100, s.vol + delta)));
                return true;
            }
        }
        if (k === Qt.Key_Up) { body.kbdIndex = Math.max(0, body.kbdIndex - 1); return true; }
        if (k === Qt.Key_Down || k === Qt.Key_Tab) { body.kbdIndex = Math.min(n - 1, body.kbdIndex + 1); return true; }
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            if (body.kbdIndex < body._headerCount) { body.nav.audio.toggleMute(); return true; }
            if (body.kbdIndex < body._streamBase) {
                const sink = body._sinks[body.kbdIndex - body._headerCount];
                if (sink) body.nav.audio.setDefaultSink(sink.id);
                return true;
            }
            const s = body._stream(body.kbdIndex);
            if (s) body.nav.audio.toggleStreamMute(s.index);
            return true;
        }
        return false;
    }

    Column {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 6
        spacing: 12

        // Mute + master volume
        Item {
            width: parent.width
            height: 28

            QuickButton {
                id: muteBtn
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                root: body.root
                glyph: body.nav && body.nav.audio.muted
                       ? body.nav.icoMute
                       : (body.nav ? body.nav.audio.icon : "󰕾")
                label: body.nav && body.nav.audio.muted ? "UNMUTE" : "MUTE"
                selected: body.kbdIndex === 0
                onClicked: if (body.nav) body.nav.audio.toggleMute()
            }
            QuickSlider {
                anchors.left: muteBtn.right
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                root: body.root
                value: body.nav ? body.nav.audio.vol : 0
                min: 0; max: 150
                onCommitted: (v) => { if (body.nav) body.nav.audio.setVolume(Math.round(v)); }
                label: body.nav && body.nav.audio.muted ? "MUTED"
                       : (body.nav ? body.nav.audio.vol + "%" : "—")
            }
        }

        // QuickSlider has no selected state of its own: underline the track
        // while the keyboard is on it.
        Rectangle {
            visible: body.kbdIndex === 1
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 90
            anchors.rightMargin: 60
            height: 1
            color: body.root.seal
            opacity: 0.6
        }

        // Output devices
        Column {
            visible: body._sinks.length > 0
            width: parent.width
            spacing: 6

            Text {
                text: "OUTPUT"
                color: body.root.inkDeep
                font.family: body.root.mono
                font.pixelSize: 10
                font.letterSpacing: 2
            }
            Column {
                width: parent.width
                spacing: 4
                Repeater {
                    model: body._sinks
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool kbdFocused: body.kbdIndex === (index + body._headerCount)
                        width: parent.width
                        height: 30
                        radius: body.root.cornerRadius
                        color: modelData.isDefault || kbdFocused
                               ? body.root.rowSel
                               : sinkMouse.containsMouse ? body.root.rowHi : "transparent"
                        border.color: modelData.isDefault || kbdFocused ? body.root.seal : body.root.sep
                        border.width: kbdFocused ? 2 : 1
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.isDefault ? "✓" : " "
                            color: body.root.seal
                            font.family: body.root.mono
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 26
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name
                            elide: Text.ElideRight
                            color: modelData.isDefault ? body.root.ink : body.root.fg
                            font.family: body.root.mono
                            font.pixelSize: 11
                        }
                        MouseArea {
                            id: sinkMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                body.kbdIndex = index + body._headerCount;
                                if (body.nav) body.nav.audio.setDefaultSink(modelData.id);
                            }
                        }
                    }
                }
            }
        }

        // Per-app playback volumes
        Column {
            visible: body._streams.length > 0
            width: parent.width
            spacing: 2

            Text {
                text: "PLAYBACK"
                color: body.root.inkDeep
                font.family: body.root.mono
                font.pixelSize: 10
                font.letterSpacing: 2
                bottomPadding: 4
            }
            Repeater {
                model: body._streams
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool kbdFocused: body.kbdIndex === (index + body._streamBase)
                    width: parent.width
                    height: 34
                    radius: body.root.cornerRadius
                    color: kbdFocused ? body.root.rowSel : "transparent"
                    border.color: kbdFocused ? body.root.seal : "transparent"
                    border.width: kbdFocused ? 1 : 0

                    Text {
                        id: pIcon
                        anchors.left: parent.left; anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        text: modelData.muted ? body.nav.icoMute : body.nav.audio.icon
                        color: modelData.muted ? body.root.inkDeep : body.root.seal
                        font.family: body.root.mono; font.pixelSize: 12
                        Behavior on color { ColorAnimation { duration: 150 } }
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                body.kbdIndex = index + body._streamBase;
                                body.nav.audio.toggleStreamMute(modelData.index);
                            }
                        }
                    }
                    Text {
                        id: pName
                        anchors.left: pIcon.right; anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 80; elide: Text.ElideRight
                        text: modelData.name
                        color: body.root.ink
                        font.family: body.root.mono; font.pixelSize: 11; font.letterSpacing: 1
                    }
                    QuickSlider {
                        anchors.left: pName.right; anchors.right: parent.right
                        anchors.leftMargin: 8; anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        root: body.root
                        value: modelData.vol
                        min: 0; max: 100
                        label: modelData.muted ? "MUTED" : modelData.vol + "%"
                        onCommitted: (v) => body.nav.audio.setStreamVolume(modelData.index, Math.round(v))
                    }
                }
            }
        }
    }
}
