import QtQuick

// Wi-Fi — the one body shared by the bar's Wi-Fi popup and the OmniMenu
// Wi-Fi tile: radio and scan, VPN status, the connected network with
// details and disconnect, saved networks in range (connect, forget), and
// new nearby networks with an inline password box for secured ones.
//
// Mouse: double-click a network to connect. Keyboard: ↑↓ move through the
// networks, Enter connects (or opens the password box), D disconnects,
// T toggles the radio, R rescans, Esc closes an open password box.
Item {
    id: body
    required property var root   // colours / fonts (Navbar or OmniMenu)
    required property var nav    // Wi-Fi state and actions (Navbar)
    width: parent ? parent.width : 0

    signal close()

    // The popup passes itself so the password box gets keyboard focus on a
    // layer-shell surface; elsewhere plain focus is enough.
    property var focusHost: null
    function requestKeyboardFocus(item) {
        if (body.focusHost && body.focusHost.requestKeyboardFocus) body.focusHost.requestKeyboardFocus(item);
        else item.forceActiveFocus();
    }

    implicitHeight: col.implicitHeight + 8

    function refresh() { if (body.nav) body.nav.network.refreshWifi(); }
    Component.onCompleted: body.refresh()

    // The Wi-Fi snapshot owns this state independently of the bar's uplink.
    readonly property string activeSsid: {
      return body.nav.network.wifiRadioOn ? (body.nav.network.wifiSsid || "") : "";
    }

    // The active network is shown exactly once in its own detail block.
    // Fall back to bar telemetry before the first scan completes.
    readonly property var activeNetwork: {
        const active = body.activeSsid;
        const networks = body.nav.network.wifiNetworks || [];
        const inUse = active ? networks.find(n => n.ssid === active) : null;
        if (inUse) return inUse;
        if (active) return { ssid: active, inUse: true, signal: body.nav.network.wifiSignal || 0, security: "" };
        return null;
    }
    readonly property var activeNetworkData: body.activeNetwork || ({
        ssid: "",
        signal: 0,
        security: ""
    })

    property bool detailsExpanded: false
    // SSID awaiting password entry (shows inline password panel in available list)
    property string pendingConnectSsid: ""
    property string pendingConnectPassword: ""
    onPendingConnectSsidChanged: pendingConnectPassword = ""

    // Known-available = in-range + saved to NM + not currently connected
    property var knownAvailableNetworks: {
        const active = body.activeSsid;
        const known = new Set(body.nav.network.wifiKnownSsids || []);
        return (body.nav.network.wifiNetworks || []).filter(n =>
            !n.inUse && n.ssid !== active && known.has(n.ssid))
            .sort((a, b) => (b.signal || 0) - (a.signal || 0));
    }

    // Available = in-range + not connected + NOT saved to NM (new/unknown networks)
    property var availableNetworks: {
        const active = body.activeSsid;
        const known = new Set(body.nav.network.wifiKnownSsids || []);
        return (body.nav.network.wifiNetworks || []).filter(n =>
            !n.inUse && n.ssid !== active && !known.has(n.ssid))
            .sort((a, b) => (b.signal || 0) - (a.signal || 0));
    }

    // Keyboard: one list in display order (saved first, then new).
    readonly property var _kbdNets: body.nav.network.wifiRadioOn
        ? body.knownAvailableNetworks.slice(0, 6).concat(body.availableNetworks) : []
    property string kbdSsid: ""
    function _connect(net) {
        if (!net || net.ssid === (body.nav.network.wifiConnectingSSID || "")) return;
        const hasSec = net.security && net.security !== "" && net.security !== "none";
        const isKnown = (body.nav.network.wifiKnownSsids || []).includes(net.ssid);
        if (hasSec && !isKnown) body.pendingConnectSsid = net.ssid;
        else body.nav.network.connectWifi(net.ssid, "");
    }
    function kbdHandle(event) {
        const k = event.key;
        if (k === Qt.Key_Escape && body.pendingConnectSsid !== "") { body.pendingConnectSsid = ""; return true; }
        if (k === Qt.Key_T) { body.nav.network.toggleWifiRadio(); return true; }
        if (k === Qt.Key_R) { body.nav.network.refreshWifi(); return true; }
        if (k === Qt.Key_D) { if (body.activeNetwork) body.nav.network.disconnectWifi(); return true; }
        const nets = body._kbdNets;
        if (nets.length === 0) return false;
        let i = nets.findIndex(n => n.ssid === body.kbdSsid);
        if (k === Qt.Key_Down || k === Qt.Key_Tab) { body.kbdSsid = nets[Math.min(nets.length - 1, i + 1)].ssid; return true; }
        if (k === Qt.Key_Up) { body.kbdSsid = nets[Math.max(0, i - 1)].ssid; return true; }
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            if (i >= 0) body._connect(nets[i]);
            return true;
        }
        return false;
    }

    Column {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 12

        // Radio + scan. The SSID lives in the connected block below.
        Item {
            width: parent.width
            height: 28
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: !body.nav.network.wifiRadioOn ? "RADIO OFF"
                      : body.nav.network.wifiScanning ? "SCANNING…"
                      : (body.nav.network.wifiNetworks || []).length + " NETWORKS"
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
                    label: body.nav.network.wifiRadioOn ? "RADIO OFF" : "RADIO ON"
                    onClicked: body.nav.network.toggleWifiRadio()
                }
                QuickButton {
                    root: body.root
                    visible: body.nav.network.wifiRadioOn
                    glyph: body.nav.icoRefresh
                    label: body.nav.network.wifiScanning ? "SCANNING" : "SCAN"
                    selected: body.nav.network.wifiScanning
                    onClicked: if (!body.nav.network.wifiScanning) body.nav.network.refreshWifi()
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: body.root.sep }

        // Share the bar's verified VPN state; Wi-Fi remains its own link.
        Item {
          id: vpnConnectionStatus
          width: parent.width
          height: 38
          visible: body.nav.vpnStatus.enabled

          Text {
            id: vpnConnectionIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            text: body.nav.vpnStatus.isProtected ? String.fromCodePoint(0xf023)
              : body.nav.vpnStatus.state === "paused" ? String.fromCodePoint(0xf04c)
              : body.nav.vpnStatus.state === "disconnected" ? String.fromCodePoint(0xf09c) : "!"
            color: body.nav.vpnStatus.isProtected ? body.root.statusOk
              : body.nav.vpnStatus.needsAttention ? body.root.statusWarn : body.root.inkDeep
            font.family: body.root.mono
            font.pixelSize: 14
          }

          Column {
            anchors.left: vpnConnectionIcon.right
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Text {
              width: parent.width
              elide: Text.ElideRight
              text: ({
                connected: "VPN CONNECTED · " + body.nav.vpnStatus.connectionLabel.toUpperCase(),
                disconnected: "VPN DISCONNECTED",
                paused: "INTERNET PAUSED · VPN GUARD ON",
                checking: "CHECKING VPN CONNECTION",
                unverified: "VPN CONNECTION NOT VERIFIED",
                unprotected: "VPN PROTECTION INCOMPLETE",
                unavailable: "VPN STATUS UNAVAILABLE"
              })[body.nav.vpnStatus.state] || "VPN STATUS UNAVAILABLE"
              color: vpnConnectionIcon.color
              font.family: body.root.mono
              font.pixelSize: 11
              font.letterSpacing: 1
              font.weight: Font.Medium
            }
            Text {
              width: parent.width
              elide: Text.ElideRight
              text: body.nav.vpnStatus.isProtected ? "Internet connection verified and protected"
                : body.nav.vpnStatus.state === "disconnected" ? "Regular internet connection"
                : body.nav.vpnStatus.state === "paused" ? "Open VPN controls to connect or disconnect"
                : "Open VPN controls to check your connection"
              color: body.root.inkDeep
              font.family: body.root.mono
              font.pixelSize: 10
            }
          }
        }

        // Radio off state
        Text {
            width: parent.width
            height: 60
            visible: !body.nav.network.wifiRadioOn
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "RADIO OFF"
            color: body.root.inkDeep
            font.family: body.root.mono
            font.pixelSize: 11
            font.letterSpacing: 3
            opacity: 0.6
        }

        // === ACTIVE CONNECTION ===
        Column {
            width: parent.width
            spacing: 4
            visible: body.nav.network.wifiRadioOn && body.activeNetwork !== null

            Text {
                text: "CONNECTED"
                color: body.root.inkDeep
                font.family: body.root.mono
                font.pixelSize: 9
                font.letterSpacing: 2
                opacity: 0.7
            }

            Item {
                width: parent.width
                height: body.detailsExpanded ? 100 : 62
                Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }

                Rectangle {
                    anchors.fill: parent
                    color: body.root.seal
                    opacity: 0.08
                }

                Text {
                    id: activeSignal
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.top: parent.top
                    anchors.topMargin: 8
                    width: 20
                    text: body.nav.network.wifiBarsGlyph(body.activeNetworkData.signal || 0)
                    color: body.root.seal
                    font.family: body.root.mono
                    font.pixelSize: 14
                }

                Text {
                    anchors.left: activeSignal.right
                    anchors.leftMargin: 6
                    anchors.right: activeMeta.left
                    anchors.rightMargin: 8
                    anchors.top: parent.top
                    anchors.topMargin: 7
                    elide: Text.ElideRight
                    text: body.activeNetworkData.ssid || "(hidden)"
                    color: body.root.ink
                    font.family: body.root.mono
                    font.pixelSize: 12
                    font.letterSpacing: 1
                    font.weight: Font.Medium
                }

                Text {
                    id: activeMeta
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.top: parent.top
                    anchors.topMargin: 8
                    text: (body.activeNetworkData.signal || 0) + "%"
                    color: body.root.seal
                    font.family: body.root.mono
                    font.pixelSize: 10
                    font.letterSpacing: 1
                }

                Text {
                    anchors.left: activeSignal.right
                    anchors.leftMargin: 6
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.top: activeSignal.bottom
                    anchors.topMargin: 3
                    elide: Text.ElideRight
                    text: (body.activeNetworkData.security || "OPEN").toUpperCase()
                        + " · " + (body.nav.network.wifiConnectionDetails.band || "LINK ACTIVE")
                    color: body.root.inkDeep
                    font.family: body.root.mono
                    font.pixelSize: 9
                    font.letterSpacing: 1
                }

                Row {
                    anchors.left: activeSignal.right
                    anchors.leftMargin: 6
                    anchors.top: parent.top
                    anchors.topMargin: 42
                    spacing: 16

                    Text {
                        text: "DETAILS"
                        color: activeDetailsMouse.containsMouse ? body.root.seal : body.root.inkDeep
                        font.family: body.root.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1
                        MouseArea {
                            id: activeDetailsMouse
                            anchors.fill: parent
                            anchors.margins: -5
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                body.detailsExpanded = !body.detailsExpanded;
                                if (body.detailsExpanded) body.nav.network.refreshWifiDetails();
                            }
                        }
                    }

                    Text {
                        text: "DISCONNECT"
                        color: activeDisconnectMouse.containsMouse ? body.root.seal : body.root.inkDeep
                        font.family: body.root.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1
                        MouseArea {
                            id: activeDisconnectMouse
                            anchors.fill: parent
                            anchors.margins: -5
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: body.nav.network.disconnectWifi()
                        }
                    }
                }

                Text {
                    anchors.left: activeSignal.right
                    anchors.leftMargin: 6
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7
                    visible: body.detailsExpanded
                    elide: Text.ElideRight
                    text: body.nav.network.wifiDetailsLoading
                        ? "READING LINK…"
                        : ((body.nav.network.wifiConnectionDetails.address || "NO IPV4")
                            + " · " + (body.nav.network.wifiConnectionDetails.gateway || "NO GATEWAY"))
                    color: body.root.inkDeep
                    font.family: body.root.mono
                    font.pixelSize: 9
                    font.letterSpacing: 1
                }
            }
        }

        // === SAVED NEARBY (in range, saved to NetworkManager) ===
        Column {
            width: parent.width
            spacing: 0
            visible: body.nav.network.wifiRadioOn && body.knownAvailableNetworks.length > 0

            Text {
                text: "SAVED NEARBY"
                color: body.root.inkDeep
                font.family: body.root.mono
                font.pixelSize: 9
                font.letterSpacing: 2
                opacity: 0.7
                bottomPadding: 6
            }

            Repeater {
                model: body.knownAvailableNetworks.slice(0, 6)
                delegate: Item {
                    required property var modelData
                    Rectangle {
                        anchors.fill: parent
                        z: 5
                        color: "transparent"
                        border.color: body.root.seal
                        border.width: modelData.ssid === body.kbdSsid ? 1 : 0
                        radius: body.root.cornerRadius
                    }
                    width: parent.width
                    height: 34

                    readonly property bool isConnecting: modelData.ssid === (body.nav.network.wifiConnectingSSID || "")
                    readonly property bool hasFailed: modelData.ssid === (body.nav.network.wifiConnectError || "")

                    Text {
                        id: knSigIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        text: body.nav.network.wifiBarsGlyph(modelData.signal || 0)
                        color: body.root.inkDeep
                        font.family: body.root.mono
                        font.pixelSize: 14
                    }

                    Text {
                        anchors.left: knSigIcon.right
                        anchors.leftMargin: 6
                        anchors.right: knRightRow.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: modelData.ssid || "(hidden)"
                        color: body.root.ink
                        font.family: body.root.mono
                        font.pixelSize: 12
                        font.letterSpacing: 1
                    }

                    Row {
                        id: knRightRow
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: isConnecting ? "CONNECTING…"
                                : hasFailed ? "FAILED"
                                : (modelData.signal || 0) + "%"
                            color: isConnecting ? body.root.ink
                                : hasFailed ? body.root.statusErr
                                : body.root.inkDeep
                            font.family: body.root.mono
                            font.pixelSize: 9
                            font.letterSpacing: 1
                            font.weight: (isConnecting || hasFailed) ? Font.Medium : Font.Normal
                            SequentialAnimation on opacity {
                                running: isConnecting
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.4; duration: 600; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰩺"
                            color: knDeleteArea.containsMouse ? body.root.seal : body.root.inkDeep
                            opacity: knDeleteArea.containsMouse ? 1.0 : 0.35
                            font.family: body.root.mono
                            font.pixelSize: 14
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                            MouseArea {
                                id: knDeleteArea
                                anchors.fill: parent
                                anchors.margins: -5
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: body.nav.network.forgetWifi(modelData.ssid)
                            }
                        }
                    }

                    MouseArea {
                        anchors.left: parent.left
                        anchors.right: knRightRow.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        cursorShape: isConnecting ? Qt.BusyCursor : Qt.PointingHandCursor
                        onClicked: {}
                        onDoubleClicked: {
                            if (isConnecting) return;
                            body.nav.network.connectWifi(modelData.ssid, "");
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: body.root.sep
                        opacity: 0.4
                    }
                }
            }
        }

        // === NEARBY (new networks, sorted strongest first) ===
        Text {
            width: parent.width
            visible: body.nav.network.wifiRadioOn
                  && (body.availableNetworks.length > 0 || body.nav.network.wifiScanning)
            text: body.nav.network.wifiScanning ? "NEARBY · SCANNING…" : "NEARBY"
            color: body.root.inkDeep
            font.family: body.root.mono
            font.pixelSize: 9
            font.letterSpacing: 2
            opacity: 0.7
        }

        // === AVAILABLE NETWORKS list ===
        Column {
            width: parent.width
            spacing: 0
            visible: body.nav.network.wifiRadioOn
                  && (body.availableNetworks.length > 0 || body.nav.network.wifiScanning)

            ListView {
                id: availList
                width: parent.width
                height: Math.min(contentHeight, 5 * 34)
                clip: true
                model: body.availableNetworks
                boundsBehavior: Flickable.StopAtBounds
                delegate: Item {
                    required property var modelData
                    Rectangle {
                        anchors.fill: parent
                        z: 5
                        color: "transparent"
                        border.color: body.root.seal
                        border.width: modelData.ssid === body.kbdSsid ? 1 : 0
                        radius: body.root.cornerRadius
                    }
                    width: availList.width
                    readonly property bool isPending: body.pendingConnectSsid === modelData.ssid
                    height: isPending ? 86 : 34
                    Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

                    readonly property bool isActive: modelData.inUse === true
                        || modelData.ssid === body.activeSsid
                    readonly property bool isConnecting: modelData.ssid === (body.nav.network.wifiConnectingSSID || "")
                    readonly property bool hasFailed: modelData.ssid === (body.nav.network.wifiConnectError || "")

                    // Top row
                    Item {
                        id: aTopRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 34

                        Rectangle {
                            anchors.fill: parent
                            color: isActive ? body.root.seal : "transparent"
                            opacity: isActive ? 0.10 : 0
                        }

                        Text {
                            id: aSigIcon
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 20
                            text: body.nav.network.wifiBarsGlyph(modelData.signal || 0)
                            color: isActive ? body.root.seal : body.root.inkDeep
                            font.family: body.root.mono
                            font.pixelSize: 14
                        }

                        Text {
                            anchors.left: aSigIcon.right
                            anchors.leftMargin: 6
                            anchors.right: aSigText.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: modelData.ssid || "(hidden)"
                            color: isActive ? body.root.seal : body.root.ink
                            font.family: body.root.mono
                            font.pixelSize: 12
                            font.letterSpacing: 1
                            font.weight: isActive ? Font.Medium : Font.Normal
                        }

                        Text {
                            id: aSigText
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: isConnecting ? "CONNECTING…"
                                : hasFailed ? "FAILED"
                                : isActive ? "CONNECTED"
                                : ((modelData.security && modelData.security !== "" && modelData.security !== "none" ? "󰌆 " : "") + (modelData.signal || 0) + "%")
                            color: isConnecting ? body.root.ink
                                : hasFailed ? body.root.statusErr
                                : isActive ? body.root.seal
                                : body.root.inkDeep
                            font.family: body.root.mono
                            font.pixelSize: (isConnecting || hasFailed || isActive) ? 9 : 10
                            font.letterSpacing: 1
                            font.weight: (isConnecting || hasFailed || isActive) ? Font.Medium : Font.Normal
                            SequentialAnimation on opacity {
                                running: isConnecting
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.4; duration: 600; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: isConnecting ? Qt.BusyCursor : Qt.PointingHandCursor
                            onClicked: {}
                            onDoubleClicked: {
                                if (isConnecting) return;
                                const hasSec = modelData.security
                                    && modelData.security !== ""
                                    && modelData.security !== "none";
                                const isKnown = (body.nav.network.wifiKnownSsids || []).includes(modelData.ssid);
                                if (hasSec && !isActive && !isKnown) {
                                    body.pendingConnectSsid = modelData.ssid;
                                } else {
                                    body.nav.network.connectWifi(modelData.ssid, "");
                                }
                            }
                        }
                    }

                    // Inline password panel — expands below the row for secured networks
                    Item {
                        id: aPassPanel
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: aTopRow.bottom
                        height: 52
                        visible: isPending
                        clip: true

                        onVisibleChanged: {
                            if (visible) {
                                passInput.text = body.pendingConnectPassword;
                                passInput.cursorPosition = passInput.text.length;
                                body.requestKeyboardFocus(passInput);
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: body.root.seal
                            opacity: 0.06
                        }

                        Rectangle {
                            anchors.top: parent.top
                            width: parent.width
                            height: 1
                            color: body.root.sep
                            opacity: 0.5
                        }

                        // Lock icon
                        Text {
                            id: aLockIcon
                            anchors.left: parent.left
                            anchors.leftMargin: 34
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰌆"
                            color: body.root.seal
                            font.family: body.root.mono
                            font.pixelSize: 13
                        }

                        // Cancel button (rightmost)
                        Text {
                            id: aCancelBtn
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰅖"
                            color: aCancelMouse.containsMouse ? body.root.statusErr : body.root.inkDeep
                            opacity: aCancelMouse.containsMouse ? 1.0 : 0.5
                            font.family: body.root.mono
                            font.pixelSize: 14
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                            MouseArea {
                                id: aCancelMouse
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    passInput.text = "";
                                    body.pendingConnectSsid = "";
                                }
                            }
                        }

                        // Connect button (left of cancel)
                        Text {
                            id: aConnectBtn
                            anchors.right: aCancelBtn.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰌑"
                            color: aConnectMouse.containsMouse ? body.root.seal : body.root.inkDeep
                            font.family: body.root.mono
                            font.pixelSize: 16
                            Behavior on color { ColorAnimation { duration: 120 } }
                            MouseArea {
                                id: aConnectMouse
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (passInput.text.length > 0) {
                                        body.nav.network.connectWifi(body.pendingConnectSsid, passInput.text);
                                        passInput.text = "";
                                        body.pendingConnectSsid = "";
                                    }
                                }
                            }
                        }

                        // Password text field (fills middle)
                        Item {
                            anchors.left: aLockIcon.right
                            anchors.leftMargin: 8
                            anchors.right: aConnectBtn.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            height: 24
                            clip: true

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: passInput.text === ""
                                text: "PASSWORD"
                                color: body.root.inkDeep
                                opacity: 0.4
                                font.family: body.root.mono
                                font.pixelSize: 11
                                font.letterSpacing: 2
                            }

                            TextInput {
                                id: passInput
                                text: body.pendingConnectPassword
                                onTextEdited: body.pendingConnectPassword = text
                                anchors.fill: parent
                                onActiveFocusChanged: if (activeFocus) body.requestKeyboardFocus(passInput)
                                TapHandler {
                                    onTapped: body.requestKeyboardFocus(passInput)
                                }
                                echoMode: TextInput.Password
                                color: body.root.ink
                                font.family: body.root.mono
                                font.pixelSize: 12
                                verticalAlignment: TextInput.AlignVCenter
                                selectionColor: body.root.seal
                                selectedTextColor: body.root.paper
                                Keys.onReturnPressed: {
                                    if (text.length > 0) {
                                        body.nav.network.connectWifi(body.pendingConnectSsid, text);
                                        text = "";
                                        body.pendingConnectSsid = "";
                                    }
                                }
                                Keys.onEscapePressed: {
                                    text = "";
                                    body.pendingConnectSsid = "";
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: body.root.sep
                        opacity: 0.4
                    }
                }
            }
        }

        // Empty state
        Text {
            width: parent.width
            height: 36
            visible: body.nav.network.wifiRadioOn
                  && !body.nav.network.wifiScanning
                  && body.nav.network.wifiNetworks.length === 0
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "NO NETWORKS FOUND"
            color: body.root.inkDeep
            font.family: body.root.mono
            font.pixelSize: 11
            font.letterSpacing: 3
            opacity: 0.6
        }
    }
}
