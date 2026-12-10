import QtQuick

// Bluetooth — the one body shared by the bar's Bluetooth popup and the
// OmniMenu Bluetooth tile: power and scan, then devices grouped as
// CONNECTED / SAVED / NEARBY, each row with the action that fits it
// (disconnect, connect, or pair + connect).
//
// Keyboard: rows are [power, scan, devices…]. Up/Down (or Tab) move,
// Enter/Space activates, T toggles power, S scans, R refreshes.
Item {
    id: body
    required property var root   // colours / fonts (Navbar or OmniMenu)
    required property var nav    // Bluetooth state and actions (Navbar)
    width: parent ? parent.width : 0

    signal close()

    implicitHeight: col.implicitHeight + 8

    function refresh() { if (body.nav) body.nav.bluetooth.refreshBluetooth(); }
    Component.onCompleted: body.refresh()

    readonly property bool powered: !!(body.nav && body.nav.bluetooth.btPowered)
    readonly property bool scanning: !!(body.nav && body.nav.bluetooth.btScanning)

    function _byName(devs) {
        return devs.slice().sort((a, b) =>
            (a.name || a.mac || "").localeCompare(b.name || b.mac || ""));
    }
    // A device sits in exactly one group, so a connected device is never
    // repeated under saved.
    readonly property var _all: body.powered ? (body.nav.bluetooth.btDevices || []) : []
    readonly property var connectedDevs: _byName(_all.filter(d => d.connected)).slice(0, 6)
    readonly property var savedDevs: _byName(_all.filter(d => !d.connected && (d.paired || d.trusted))).slice(0, 6)
    readonly property var nearbyDevs: _byName(_all.filter(d => !d.connected && !d.paired && !d.trusted)).slice(0, 6)

    // One flat list in display order; each entry knows its group.
    readonly property var rows: {
        const out = [];
        const add = (list, group) => list.forEach((d, i) => out.push({ dev: d, group: group, first: i === 0 }));
        add(body.connectedDevs, "connected");
        add(body.savedDevs, "saved");
        add(body.nearbyDevs, "nearby");
        return out;
    }

    readonly property int _headerCount: 2
    property int kbdIndex: rows.length > 0 ? _headerCount : 0

    function _activateAt(i) {
        body.kbdIndex = i;
        if (!body.nav) return;
        if (i === 0) { body.nav.bluetooth.btTogglePower(); return; }
        if (i === 1) { if (body.powered) body.nav.bluetooth.btToggleScan(); return; }
        const r = body.rows[i - body._headerCount];
        if (!r) return;
        if (r.group === "connected") body.nav.bluetooth.btDisconnect(r.dev.mac);
        else if (r.group === "saved") body.nav.bluetooth.btConnect(r.dev.mac);
        else if (body.nav.bluetooth.btPairingMac === "") body.nav.bluetooth.btPairAndConnect(r.dev.mac);
    }

    function kbdHandle(event) {
        const k = event.key;
        if (!body.nav) return false;
        if (k === Qt.Key_T) { body.nav.bluetooth.btTogglePower(); return true; }
        if (k === Qt.Key_S) { if (body.powered) body.nav.bluetooth.btToggleScan(); return true; }
        if (k === Qt.Key_R) { body.refresh(); return true; }
        const n = body._headerCount + body.rows.length;
        if (k === Qt.Key_Up || k === Qt.Key_Left) { body.kbdIndex = Math.max(0, body.kbdIndex - 1); return true; }
        if (k === Qt.Key_Down || k === Qt.Key_Right || k === Qt.Key_Tab) { body.kbdIndex = Math.min(n - 1, body.kbdIndex + 1); return true; }
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) { body._activateAt(body.kbdIndex); return true; }
        return false;
    }

    Column {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 6
        spacing: 6

        // Power + scan
        Item {
            width: parent.width
            height: 30
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: !body.powered ? "POWER OFF"
                      : body._all.length + " DEVICES"
                        + (body.connectedDevs.length > 0 ? "  ·  " + body.connectedDevs.length + " CONN" : "")
                color: body.root.inkDeep
                font.family: body.root.mono
                font.pixelSize: 10
                font.letterSpacing: 2
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                QuickButton {
                    root: body.root
                    label: body.powered ? "POWER OFF" : "POWER ON"
                    selected: body.kbdIndex === 0
                    onClicked: body._activateAt(0)
                }
                QuickButton {
                    root: body.root
                    visible: body.powered
                    label: body.scanning ? "STOP SCAN" : "SCAN"
                    selected: body.kbdIndex === 1 || body.scanning
                    onClicked: body._activateAt(1)
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: body.root.sep }

        Repeater {
            model: body.rows
            delegate: Column {
                id: rowItem
                required property var modelData
                required property int index
                readonly property var dev: modelData.dev
                readonly property string group: modelData.group
                readonly property bool kbdFocused: body.kbdIndex === index + body._headerCount
                readonly property bool pairing: dev.mac === body.nav.bluetooth.btPairingMac
                readonly property bool failed: dev.mac === body.nav.bluetooth.btPairError
                width: col.width
                spacing: 4

                Text {
                    visible: rowItem.modelData.first
                    topPadding: 4
                    text: rowItem.group === "connected" ? "CONNECTED"
                          : rowItem.group === "saved" ? "SAVED DEVICES" : "NEARBY"
                    color: body.root.inkDeep
                    font.family: body.root.mono
                    font.pixelSize: 10
                    font.letterSpacing: 2
                }

                Rectangle {
                    width: parent.width
                    height: 32
                    radius: body.root.cornerRadius
                    color: rowItem.group === "connected" || rowItem.kbdFocused ? body.root.rowSel
                           : devMouse.containsMouse ? body.root.rowHi : "transparent"
                    border.color: rowItem.group === "connected" || rowItem.kbdFocused ? body.root.seal : body.root.sep
                    border.width: rowItem.kbdFocused ? 2 : 1
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    Text {
                        id: devIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: rowItem.group === "connected" ? "󰂱" : rowItem.group === "saved" ? "󰂴" : "󰂯"
                        color: rowItem.group === "connected" ? body.root.seal : body.root.inkDeep
                        font.family: body.root.mono
                        font.pixelSize: 14
                    }
                    Text {
                        anchors.left: devIcon.right
                        anchors.right: action.left
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: rowItem.dev.name || rowItem.dev.mac || "Unknown"
                        elide: Text.ElideRight
                        color: rowItem.group === "connected" ? body.root.ink : body.root.fg
                        font.family: body.root.mono
                        font.pixelSize: 11
                        font.weight: rowItem.group === "connected" ? Font.Medium : Font.Normal
                    }
                    // What Enter or a click will do. Steady while pairing:
                    // no looping animation (see the bar redraw notes).
                    Text {
                        id: action
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: rowItem.group === "connected" ? "DISCONNECT"
                              : rowItem.group === "saved" ? "CONNECT"
                              : rowItem.pairing ? "PAIRING…"
                              : rowItem.failed ? "FAILED" : "PAIR + CONNECT"
                        color: rowItem.failed ? body.root.statusErr
                               : rowItem.pairing || devMouse.containsMouse || rowItem.kbdFocused ? body.root.seal
                               : body.root.inkDeep
                        font.family: body.root.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1.5
                        font.weight: rowItem.pairing || rowItem.failed ? Font.Medium : Font.Normal
                    }
                    MouseArea {
                        id: devMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: rowItem.pairing ? Qt.BusyCursor : Qt.PointingHandCursor
                        onClicked: body._activateAt(rowItem.index + body._headerCount)
                    }
                }
            }
        }

        // Empty states: radio off, or nothing found yet.
        Item {
            visible: !body.powered || body.rows.length === 0
            width: parent.width
            height: 72
            Column {
                anchors.centerIn: parent
                spacing: 6
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: !body.powered ? "BLUETOOTH OFF"
                          : body.scanning ? "DISCOVERING…" : "NO DEVICES DISCOVERED"
                    color: body.root.ink
                    font.family: body.root.mono
                    font.pixelSize: 11
                    font.letterSpacing: 2
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: !body.powered ? "T or POWER ON to turn it on"
                          : body.scanning ? "Looking for devices near you."
                          : "S or SCAN to look for headphones, keyboards…"
                    color: body.root.inkDeep
                    font.family: body.root.mono
                    font.pixelSize: 9
                    opacity: 0.8
                }
            }
        }
    }
}
