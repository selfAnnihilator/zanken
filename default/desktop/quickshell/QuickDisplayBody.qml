import QtQuick

// Display — the one body shared by the bar's Display popup and the
// OmniMenu Display tile: sliders, preset chips, monitor info, actions.
// Selection lives in the navbar's displayRow, so both track the same row.
// Keyboard: ↑↓ (or j/k, Tab) move through rows 0..6, ←→ (h/l) adjust the
// slider or cycle presets, Enter fires the row; 1-4 apply a preset,
// R resets, B blanks, E edits the monitor config.
Item {
    id: body
    required property var root
    required property var nav
    width: parent ? parent.width : 0

    signal close()

    implicitHeight: col.implicitHeight + 8

    // The popup shows the same summary in its subtitle.
    property bool showSummary: true

    function _editMonitors() {
        body.nav.run("zanken-launch-editor ~/.config/niri/config.kdl");
        body.close();
    }

    function kbdHandle(event) {
        if (!body.nav) return false;
        const r = body.nav;
        let k = event.key;
        if (k === Qt.Key_K) k = Qt.Key_Up;
        else if (k === Qt.Key_J) k = Qt.Key_Down;
        else if (k === Qt.Key_H) k = Qt.Key_Left;
        else if (k === Qt.Key_L) k = Qt.Key_Right;
        if (k >= Qt.Key_1 && k <= Qt.Key_4) {
            const idx = k - Qt.Key_1;
            if (idx < r.display.displayPresets.length) {
                r.display.selectedPreset = idx;
                r.display.applyPreset(r.display.displayPresets[idx]);
            }
            return true;
        }
        if (k === Qt.Key_R) { r.display.resetDisplay(); return true; }
        if (k === Qt.Key_B) { r.display.blankScreen(); body.close(); return true; }
        if (k === Qt.Key_E) { body._editMonitors(); return true; }
        if (k === Qt.Key_Up) {
            r.display.displayRow = Math.max(0, r.display.displayRow - 1);
            return true;
        }
        if (k === Qt.Key_Down || k === Qt.Key_Tab) {
            r.display.displayRow = Math.min(6, r.display.displayRow + 1);
            return true;
        }
        if (k === Qt.Key_Left) {
            if      (r.display.displayRow === 0) r.display.setWarmth(r.display.warmthK - 250);
            else if (r.display.displayRow === 1) r.display.setBrightness(r.display.brightnessPct - 5);
            else if (r.display.displayRow === 2) r.display.setGamma(r.display.gammaPct - 5);
            else if (r.display.displayRow === 3) {
                const n = r.display.displayPresets.length;
                r.display.selectedPreset = (r.display.selectedPreset - 1 + n) % n;
            }
            return true;
        }
        if (k === Qt.Key_Right) {
            if      (r.display.displayRow === 0) r.display.setWarmth(r.display.warmthK + 250);
            else if (r.display.displayRow === 1) r.display.setBrightness(r.display.brightnessPct + 5);
            else if (r.display.displayRow === 2) r.display.setGamma(r.display.gammaPct + 5);
            else if (r.display.displayRow === 3) {
                r.display.selectedPreset = (r.display.selectedPreset + 1) % r.display.displayPresets.length;
            }
            return true;
        }
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            if (r.display.displayRow === 3) {
                r.display.applyPreset(r.display.displayPresets[r.display.selectedPreset]);
            } else if (r.display.displayRow === 4) {
                body._editMonitors();
            } else if (r.display.displayRow === 5) {
                r.display.blankScreen();
                body.close();
            } else if (r.display.displayRow === 6) {
                r.display.resetDisplay();
            }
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
        spacing: 10

        Text {
            visible: body.showSummary
            text: body.nav
                  ? Math.round(body.nav.display.warmthK) + "K  ·  BR " + body.nav.display.brightnessPct
                    + "  ·  γ " + Math.round(body.nav.display.gammaPct)
                    + "  ·  " + body.nav.display.monitorRate.toFixed(0) + "HZ"
                  : ""
            color: body.root.inkDeep
            font.family: body.root.mono
            font.pixelSize: 10
            font.letterSpacing: 2
        }

        Repeater {
            model: [
                { label: "WARMTH",     valKey: "warmthK",       lo: 1000, hi: 6500, unit: "K", row: 0 },
                { label: "BRIGHTNESS", valKey: "brightnessPct", lo: 1,    hi: 100,  unit: "%", row: 1 },
                { label: "GAMMA",      valKey: "gammaPct",      lo: 50,   hi: 150,  unit: "",  row: 2 }
            ]
            delegate: DisplaySlider {
                required property var modelData
                root: body.root
                width: col.width
                label: modelData.label
                value: body.nav ? body.nav.display[modelData.valKey] : 0
                minV: modelData.lo
                maxV: modelData.hi
                unit: modelData.unit
                selected: body.nav && body.nav.display.displayRow === modelData.row
                onCommit: function(v) {
                    if (!body.nav) return;
                    if      (modelData.row === 0) body.nav.display.setWarmth(v);
                    else if (modelData.row === 1) body.nav.display.setBrightness(v);
                    else                          body.nav.display.setGamma(v);
                }
                onFocusRequested: if (body.nav) body.nav.display.displayRow = modelData.row
            }
        }

        Rectangle { width: parent.width; height: 1; color: body.root.sep }

        Item {
            width: parent.width
            height: 38
            Text {
                anchors.left: parent.left
                anchors.top: parent.top
                text: "PRESETS"
                color: body.nav && body.nav.display.displayRow === 3 ? body.root.seal : body.root.inkDeep
                font.family: body.root.mono
                font.pixelSize: 10
                font.letterSpacing: 2
                Behavior on color { ColorAnimation { duration: 140 } }
            }
            Row {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                spacing: 6
                Repeater {
                    model: body.nav ? body.nav.display.displayPresets : []
                    delegate: DisplayChip {
                        required property var modelData
                        required property int index
                        root: body.root
                        label: modelData.label
                        selected: body.nav && body.nav.display.selectedPreset === index
                        onActivated: {
                            if (!body.nav) return;
                            body.nav.display.selectedPreset = index;
                            body.nav.display.displayRow = 3;
                            body.nav.display.applyPreset(modelData);
                        }
                    }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: body.root.sep }

        Text {
            width: parent.width
            elide: Text.ElideRight
            text: body.nav
                  ? "MONITOR · " + body.nav.display.monitorName + " · " + body.nav.display.monitorRes
                    + " · ×" + body.nav.display.monitorScale.toFixed(2)
                  : ""
            color: body.root.inkDeep
            font.family: body.root.mono
            font.pixelSize: 10
            font.letterSpacing: 2
        }

        Item {
            width: parent.width
            height: 28
            DisplayChip {
                root: body.root
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                label: "EDIT MONITORS"
                selected: body.nav && body.nav.display.displayRow === 4
                onActivated: {
                    if (!body.nav) return;
                    body.nav.display.displayRow = 4;
                    body._editMonitors();
                }
            }
            DisplayChip {
                root: body.root
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                label: (body.nav ? body.nav.icoPower : "") + " BLANK"
                selected: body.nav && body.nav.display.displayRow === 5
                onActivated: {
                    if (!body.nav) return;
                    body.nav.display.displayRow = 5;
                    body.nav.display.blankScreen();
                    body.close();
                }
            }
            DisplayChip {
                root: body.root
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                label: "RESET"
                selected: body.nav && body.nav.display.displayRow === 6
                onActivated: {
                    if (!body.nav) return;
                    body.nav.display.displayRow = 6;
                    body.nav.display.resetDisplay();
                }
            }
        }
    }
}
