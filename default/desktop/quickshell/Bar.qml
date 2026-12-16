import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: bar
    required property var root

    color: "transparent"
    // Anchors track barEdge — three sides anchored, the side opposite
    // the bar's edge is left free for the bar's thickness to extend.
    anchors {
        top:    bar.root.barEdge !== "bottom"
        bottom: bar.root.barEdge !== "top"
        left:   bar.root.barEdge !== "right"
        right:  bar.root.barEdge !== "left"
    }
    // Cloud mode: horizontal+round only. Vertical bars keep the original
    // slab geometry to avoid breaking the proven layout.
    readonly property int cloudPad: 4
    readonly property int cloudHAir: 16
    readonly property int cloudVAir: 5
    readonly property int cloudInnerAir: 2
    readonly property int cloudHPad: 8
    readonly property bool cloudMode: bar.root.round && bar.root.isHorizontal
    readonly property int extraThickness: cloudMode ? 2 * cloudPad + cloudVAir + cloudInnerAir : 0
    // innerSign tells which side gets the extra outer air (away from screen).
    readonly property int innerSign: bar.root.barEdge === "top" ? 1 : (bar.root.barEdge === "bottom" ? -1 : 0)

    implicitHeight: bar.root.isHorizontal ? bar.root.barHeight + extraThickness : 0
    implicitWidth:  bar.root.isHorizontal ? 0 : bar.root.barHeight
    exclusiveZone:  bar.root.isHorizontal ? bar.root.barHeight + extraThickness : bar.root.barHeight

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "zanken-menu"

    // In cloud mode the slab bg is replaced by a single rounded backdrop
    // sized to match the inner bar (barHeight tall, with cloudAir margins
    // on each side along the bar axis, sliding toward the inner edge so
    // outer-side air sits between cloud and screen edge).
    Rectangle {
        visible: bar.cloudMode
        x: bar.cloudHAir
        y: bar.innerSign === 1 ? bar.cloudVAir : bar.cloudInnerAir
        width: parent.width - 2 * bar.cloudHAir
        height: bar.root.barHeight + 2 * bar.cloudPad
        radius: 0
        color: bar.root.bg
        border.width: 2
        border.color: bar.root.seal
        opacity: 1.0
        z: 0
    }

    // Container for clock + modules + hairlines. In cloud mode the bg
    // becomes transparent so the cloud rectangle above shows through;
    // in slab mode this acts as the bar background.
    Rectangle {
        anchors.fill: parent
        color: bar.cloudMode ? "transparent" : bar.root.bg
        opacity: 1.0

        // 静 (stillness) mark, parked in the bar's trailing corner.
        Text {
            visible: !bar.cloudMode
            anchors.right:  bar.root.isHorizontal ? parent.right  : undefined
            anchors.bottom: bar.root.isHorizontal ? undefined     : parent.bottom
            anchors.rightMargin:  bar.root.isHorizontal ? 8 : 0
            anchors.bottomMargin: bar.root.isHorizontal ? 0 : 8
            anchors.verticalCenter:   bar.root.isHorizontal ? parent.verticalCenter   : undefined
            anchors.horizontalCenter: bar.root.isHorizontal ? undefined : parent.horizontalCenter
            text: "静"
            color: Qt.rgba(bar.root.ink.r, bar.root.ink.g, bar.root.ink.b, 0.07)
            font.family: bar.root.serif
            font.pixelSize: bar.root.barHeight + 6
            font.weight: Font.Light
            z: 0
        }

        // Inner-edge hairline (facing the rest of the screen). Hidden in
        // cloud mode — the rounded backdrop replaces it visually.
        Rectangle {
            visible: !bar.cloudMode && bar.root.isHorizontal
            anchors.left:   parent.left
            anchors.right:  parent.right
            anchors.top:    bar.root.barEdge === "bottom" ? parent.top    : undefined
            anchors.bottom: bar.root.barEdge === "top"    ? parent.bottom : undefined
            height: 2
            color: bar.root.seal
        }
        Rectangle {
            visible: !bar.cloudMode && !bar.root.isHorizontal
            anchors.top:    parent.top
            anchors.bottom: parent.bottom
            anchors.right:  bar.root.barEdge === "left"  ? parent.right : undefined
            anchors.left:   bar.root.barEdge === "right" ? parent.left  : undefined
            width: 2
            color: bar.root.seal
        }

        // Centre cluster: clock only, clickable. Horizontal bars show
        // "HH:MM" on one line; vertical bars stack HH and MM.
        Item {
            id: clockItem
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter:   parent.verticalCenter
            z: 10
            Component.onCompleted: bar.root.calendarAnchorItem = clockItem

            implicitWidth:  bar.root.isHorizontal
                            ? clockOneLine.implicitWidth + 14
                            : Math.max(clockHH.implicitWidth, clockMM.implicitWidth) + 8
            implicitHeight: bar.root.isHorizontal
                            ? clockOneLine.implicitHeight + 8
                            : (clockHH.implicitHeight + clockMM.implicitHeight + 6)

            Bloom { id: clockBloom; root: bar.root }

            Text {
                id: clockOneLine
                visible: bar.root.isHorizontal
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -1
                text: bar.root.hh + ":" + bar.root.mm
                color: clockMouse.containsMouse ? bar.root.seal : bar.root.ink
                font.family: bar.root.mono
                font.pixelSize: 12
                font.letterSpacing: 2
                font.weight: Font.Light
                Behavior on color { ColorAnimation { duration: 180 } }
            }
            Text {
                id: clockHH
                visible: !bar.root.isHorizontal
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.verticalCenter
                anchors.bottomMargin: 1
                text: bar.root.hh
                color: clockMouse.containsMouse ? bar.root.seal : bar.root.ink
                font.family: bar.root.mono
                font.pixelSize: 11
                font.weight: Font.Light
                Behavior on color { ColorAnimation { duration: 180 } }
            }
            Text {
                id: clockMM
                visible: !bar.root.isHorizontal
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.verticalCenter
                anchors.topMargin: 1
                text: bar.root.mm
                color: clockMouse.containsMouse ? bar.root.seal : bar.root.ink
                font.family: bar.root.mono
                font.pixelSize: 11
                font.weight: Font.Light
                Behavior on color { ColorAnimation { duration: 180 } }
            }

            Timer {
                id: clockTipDelay
                interval: 320
                onTriggered: {
                    const p = clockItem.mapToItem(null, clockItem.width / 2, clockItem.height / 2);
                    bar.root.showTooltip("Calendar", p.x, p.y);
                }
            }

            MouseArea {
                id: clockMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: { clockBloom.fire(mouseX, mouseY); clockTipDelay.restart(); }
                onExited:  { clockTipDelay.stop(); bar.root.hideTooltip("Calendar"); }
                onClicked: {
                    clockTipDelay.stop();
                    bar.root.hideTooltip("Calendar");
                    if (bar.root.calendarVisible) bar.root.calendarVisible = false;
                    else bar.root.openCalendar();
                }
            }
        }

        // Now-playing pill, anchored to the bar's right edge so it sits
        // outside (to the right of) the system-icons cluster. The
        // GridLayout reserves room for it via an enlarged rightMargin when
        // visible so the icons stop short and don't overlap. Sits above
        // the GridLayout (same z trick the clockItem uses).
        // Mic / camera in-use pill at the far right (right of the music pill).
        // Hidden unless something is recording; the music pill and the
        // GridLayout shift left by its width while it shows.
        PrivacyIndicator {
            id: privacyItem
            root: bar.root
            visible: bar.root.isHorizontal && active && bar.root.modules.privacy
            anchors.right: parent.right
            anchors.rightMargin: bar.cloudMode ? bar.cloudHAir + bar.cloudHPad : 10
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -1
        }

        Item {
            id: musicItem
            visible: bar.root.isHorizontal && bar.root.musicTitle.length > 0 && bar.root.modules.music
            anchors.right: privacyItem.visible ? privacyItem.left : parent.right
            anchors.rightMargin: privacyItem.visible ? 6 : (bar.cloudMode ? bar.cloudHAir + bar.cloudHPad : 10)
            anchors.verticalCenter: parent.verticalCenter
            // Match the -1 optical lift applied to icons / clock so the
            // pill sits on the same baseline as the rest of the bar row.
            anchors.verticalCenterOffset: -1
            height: 16
            width: musicPill.width
            z: 10
            Component.onCompleted: bar.root.musicAnchorItem = musicItem

            readonly property string tipText: bar.root.musicArtist.length > 0
                                              ? bar.root.musicTitle + " - " + bar.root.musicArtist
                                              : bar.root.musicTitle

            Rectangle {
                id: musicPill
                anchors.verticalCenter: parent.verticalCenter
                width: musicRow.width + 22
                height: parent.height
                radius: height / 2
                color: bar.root.accent
                opacity: musicMouse.containsMouse ? 1.0 : 0.9
                Behavior on opacity { NumberAnimation { duration: 180 } }

                Row {
                    id: musicRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        id: musicIcon
                        anchors.verticalCenter: parent.verticalCenter
                        text: bar.root.icoMusic
                        color: bar.root.paper
                        font.family: bar.root.mono
                        font.pixelSize: 13
                    }

                    Text {
                        id: musicLabel
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, 140)
                        text: bar.root.musicTitle
                        color: bar.root.paper
                        font.family: bar.root.mono
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                }
            }

            Timer {
                id: musicTipDelay
                interval: 320
                onTriggered: {
                    const p = musicItem.mapToItem(null, musicItem.width / 2, musicItem.height / 2);
                    bar.root.showTooltip(musicItem.tipText, p.x, p.y);
                }
            }

            MouseArea {
                id: musicMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onEntered: musicTipDelay.restart()
                onExited:  { musicTipDelay.stop(); bar.root.hideTooltip(musicItem.tipText); }
                onClicked: (e) => {
                    musicTipDelay.stop();
                    bar.root.hideTooltip(musicItem.tipText);
                    if (e.button === Qt.RightButton)       bar.root.musicNext();
                    else if (e.button === Qt.MiddleButton) bar.root.musicPrev();
                    else {
                        if (bar.root.musicVisible) bar.root.musicVisible = false;
                        else bar.root.openMusic();
                    }
                }
            }
        }

        GridLayout {
            anchors.fill: parent
            anchors.leftMargin:   bar.root.isHorizontal ? (bar.cloudMode ? bar.cloudHAir + bar.cloudHPad : 10) : 0
            anchors.rightMargin:  bar.root.isHorizontal
                                  ? ((bar.cloudMode ? bar.cloudHAir + bar.cloudHPad : 10)
                                     + (musicItem.visible ? musicItem.width + 8 : 0)
                                     + (privacyItem.visible ? privacyItem.width + (musicItem.visible ? 6 : 8) : 0))
                                  : 0
            anchors.topMargin:    bar.root.isHorizontal
                                  ? (bar.cloudMode
                                     ? (bar.root.barEdge === "top" ? bar.cloudVAir + bar.cloudPad : bar.cloudInnerAir + bar.cloudPad)
                                     : 0)
                                  : 10
            anchors.bottomMargin: bar.root.isHorizontal
                                  ? (bar.cloudMode
                                     ? (bar.root.barEdge === "top" ? bar.cloudInnerAir + bar.cloudPad : bar.cloudVAir + bar.cloudPad)
                                     : 0)
                                  : 10
            flow: bar.root.isHorizontal ? GridLayout.LeftToRight : GridLayout.TopToBottom
            rowSpacing: 4
            columnSpacing: 4
            columns: bar.root.isHorizontal ? -1 : 1
            rows:    bar.root.isHorizontal ? 1  : -1

            Module {
                id: zankenModule
                root: bar.root
                glyph: bar.root.icoZanken
                tooltip: "Cards"
                color: bar.root.seal
                fontFamily: bar.root.serif
                fontSize: 14
                onActivated: {
                    bar.root.anchorPopupTo(zankenModule);
                    if (bar.root.cardsVisible) bar.root.cardsVisible = false;
                    else bar.root.openCards();
                }
                onRightActivated: bar.root.run("xdg-terminal-exec")
                Component.onCompleted: bar.root.cardsAnchorItem = zankenModule
            }

            Separator { root: bar.root }

            Repeater {
                model: 10
                delegate: Workspace {
                    required property int index
                    root: bar.root
                    wsId: index + 1
                    label: bar.root.indexKanji(index + 1)
                    active: bar.root.activeWs === (index + 1)
                    present: bar.root.existingWs.indexOf(index + 1) !== -1
                    name: bar.root.wsNames[index + 1] || ""
                    tint: bar.root.projectAccents[name] || ""
                    onActivated: bar.root.run("niri msg action focus-workspace " + (index + 1))
                }
            }

            Item {
                Layout.fillWidth:  bar.root.isHorizontal
                Layout.fillHeight: !bar.root.isHorizontal
            }

            Module {
                id: trayMod
                visible: bar.root.modules.tray
                root: bar.root
                glyph: bar.root.trayVisible ? String.fromCodePoint(0xf0143) : String.fromCodePoint(0xf0140)
                tooltip: bar.root.trayItemCount > 0 ? "System tray · " + bar.root.trayItemCount + " items" : "System tray"
                color: bar.root.trayVisible ? bar.root.seal : bar.root.trayItemCount > 0 ? bar.root.ink : bar.root.muted
                fontSize: 14
                Component.onCompleted: bar.root.trayAnchorItem = trayMod
                onActivated: {
                    if (bar.root.trayItemCount === 0) return;
                    if (bar.root.trayVisible) bar.root.trayVisible = false;
                    else bar.root.openTray();
                }
            }

            Separator { root: bar.root; visible: bar.root.modules.tray && bar.root.modules.weather }

            // Pop-up / overlay openers sit on the inside of the right
            // cluster — weather, display tweaks, screenshots browser.
            Module {
                id: weatherMod
                visible: bar.root.modules.weather
                root: bar.root
                Component.onCompleted: bar.root.weatherAnchorItem = weatherMod
                // Muted middle dot stands in until the first wttr fetch
                // lands; a "?" marks an unreachable network.
                glyph: bar.root.weather.unavailable ? "?"
                       : (bar.root.weather.loaded ? bar.root.weather.icon : "·")
                tooltip: bar.root.weather.unavailable
                         ? "Weather offline"
                         : (bar.root.weather.loaded
                            ? bar.root.weather.tempC + "°C"
                            : "Weather…")
                color: bar.root.weather.unavailable ? bar.root.inkDeep : bar.root.ink
                fontSize: 17
                onActivated: {
                    if (bar.root.weatherVisible) bar.root.weatherVisible = false;
                    else bar.root.openWeather();
                }
                onRightActivated: bar.root.weather.refresh()
            }

            // Aether / Display / Screenshots / Videos moved into the
            // OmniMenu Quick panel (Alt+Space). The bar keeps only the
            // always-glanced status indicators on the right.

            Separator { root: bar.root; visible: bar.root.modules.tray || bar.root.modules.weather }

            // System indicators read right-to-left as
            //   battery · sound · wifi · bluetooth · cpu · [edge]
            // so the most-glanced item (battery) sits adjacent to the
            // bar-position chevron.
            Module {
                id: coffeeMod
                visible: bar.root.modules.idle
                root: bar.root
                glyph: bar.root.icoCoffee
                tooltip: bar.root.idleInhibit ? "Idle inhibitor: ON" : "Idle inhibitor: OFF"
                color: bar.root.idleInhibit ? bar.root.seal : bar.root.ink
                // The accent colour marks "on". It used to pulse forever as
                // well, which kept the bar redrawing ~95 times a second for
                // as long as the inhibitor was on.
                onActivated: bar.root.toggleIdleInhibit()
            }

            Module {
                id: clipboardMod
                visible: bar.root.modules.clipboard
                root: bar.root
                glyph: String.fromCodePoint(0xf0c5)
                tooltip: bar.root.clipHistory.length > 0
                         ? "Clipboard · " + bar.root.clipHistory.length + " items"
                         : "Clipboard"
                color: bar.root.clipboardVisible ? bar.root.seal : bar.root.ink
                Component.onCompleted: bar.root.clipboardAnchorItem = clipboardMod
                onActivated: {
                    if (bar.root.clipboardVisible) bar.root.clipboardVisible = false;
                    else bar.root.openClipboard();
                }
            }

            Module {
                id: bluetoothMod
                visible: bar.root.modules.bluetooth
                root: bar.root
                glyph: bar.root.bluetooth.btIcon
                tooltip: {
                    if (!bar.root.bluetooth.btPowered) return "Bluetooth off";
                    return bar.root.bluetooth.btCount > 0
                        ? "Bluetooth · " + bar.root.bluetooth.btCount + " connected"
                        : "Bluetooth on";
                }
                Component.onCompleted: bar.root.bluetoothAnchorItem = bluetoothMod
                onActivated: {
                    if (bar.root.bluetoothVisible) bar.root.bluetoothVisible = false;
                    else bar.root.openBluetooth();
                }
            }

            Module {
                id: netMod
                visible: bar.root.modules.network
                root: bar.root
                glyph: bar.root.network.netIcon
                tooltip: {
                    let connection = "Offline";
                    if (bar.root.network.netKind === "eth")
                        connection = bar.root.vpnStatus.uplinkKind === "usb" ? "USB tethering" : "Ethernet";
                    if (bar.root.network.netKind === "wifi") {
                        const name = bar.root.network.wifiSsid || "(hidden)";
                        connection = "Wi-Fi · " + name + " · " + bar.root.network.wifiSignal + "%";
                    }
                    return connection + (bar.root.vpnStatus.enabled
                        ? " · " + bar.root.vpnStatus.description + " · Right-click for VPN controls" : "");
                }
                Component.onCompleted: bar.root.wifiAnchorItem = netMod
                onActivated: {
                    if (bar.root.wifiVisible) bar.root.wifiVisible = false;
                    else bar.root.openWifi();
                }

                onRightActivated: bar.root.vpnStatus.open()

                // A lock requires a recent verified exit and intact local routes.
                Text {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 1
                    anchors.bottomMargin: 2
                    visible: bar.root.vpnStatus.enabled && bar.root.vpnStatus.state !== "disconnected"
                    text: bar.root.vpnStatus.isProtected ? String.fromCodePoint(0xf023)
                        : bar.root.vpnStatus.state === "paused" ? String.fromCodePoint(0xf04c) : "!"
                    color: bar.root.vpnStatus.isProtected ? bar.root.statusOk : bar.root.statusWarn
                    font.family: bar.root.mono
                    font.pixelSize: 9
                    style: Text.Outline
                    styleColor: bar.root.bg
                }

                // Network-burst dot: traverses the wifi glyph's outermost
                // arc once when a heavy rx+tx burst is detected.
                // Geometry is eyeballed for the Nerd Font wifi icon
                // rendered at fontSize 12 inside the 24x26 Module slot.
                Item {
                    id: arc
                    anchors.fill: parent
                    property real t: 0
                    property real op: 0
                    readonly property real cx: width / 2
                    readonly property real cy: 17
                    readonly property real r:  6

                    Rectangle {
                        width: 3
                        height: 3
                        radius: 1.5
                        color: Qt.lighter(bar.root.seal, 1.7)
                        antialiasing: true
                        opacity: arc.op
                        x: arc.cx - arc.r * Math.cos(Math.PI * arc.t) - width / 2
                        y: arc.cy - arc.r * Math.sin(Math.PI * arc.t) - height / 2
                    }

                    ParallelAnimation {
                        id: arcAnim
                        NumberAnimation {
                            target: arc; property: "t"
                            from: 0; to: 1
                            duration: 700
                            easing.type: Easing.InOutQuad
                        }
                        SequentialAnimation {
                            NumberAnimation { target: arc; property: "op"; from: 0; to: 1; duration: 120; easing.type: Easing.OutQuad }
                            PauseAnimation { duration: 380 }
                            NumberAnimation { target: arc; property: "op"; to: 0; duration: 200; easing.type: Easing.InCubic }
                        }
                    }

                    Connections {
                        target: bar.root
                        function onNetBurst() { arc.t = 0; arcAnim.restart(); }
                    }
                }
            }

            Module {
                id: audioMod
                visible: bar.root.modules.audio
                root: bar.root
                glyph: bar.root.audio.icon
                tooltip: bar.root.audio.muted
                         ? "Audio muted · " + bar.root.audio.vol + "%"
                         : "Audio " + bar.root.audio.vol + "%"
                Component.onCompleted: bar.root.audioAnchorItem = audioMod
                onActivated: {
                    if (bar.root.audioVisible) bar.root.audioVisible = false;
                    else bar.root.openAudio();
                }
                onRightActivated: bar.root.run("pamixer -t")
            }

            Module {
                id: microphoneMod
                visible: bar.root.modules.microphone
                root: bar.root
                glyph: bar.root.audio.defaultSource && bar.root.audio.defaultSource.muted
                       ? bar.root.icoMicOff : bar.root.icoMicOn
                tooltip: {
                    const source = bar.root.audio.defaultSource;
                    if (!source) return "Microphone · No input device";
                    return (source.muted ? "Microphone muted · " : "Microphone · ") + source.vol + "%";
                }
                Component.onCompleted: bar.root.microphoneAnchorItem = microphoneMod
                onActivated: {
                    if (bar.root.audioInputVisible) bar.root.audioInputVisible = false;
                    else bar.root.openAudioInput();
                }
            }

            Module {
                id: battMod
                visible: bar.root.hasBattery && bar.root.modules.battery
                root: bar.root
                Component.onCompleted: bar.root.batteryAnchorItem = battMod
                glyph: bar.root.batteryIcon()
                tooltip: {
                    let s = "Battery " + bar.root.batVal + "%";
                    if (bar.root.batPower >= 0.05) {
                        const sign = bar.root.batState === "Charging"    ? "+"
                                   : bar.root.batState === "Discharging" ? "-"
                                   : "";
                        s += "  " + sign + bar.root.batPower.toFixed(1) + " W";
                    }
                    return s;
                }
                color: bar.root.batVal <= 10 ? bar.root.seal : bar.root.batVal <= 20 ? bar.root.indigo : bar.root.ink
                onActivated: {
                    if (bar.root.batteryVisible) bar.root.batteryVisible = false;
                    else bar.root.openBattery();
                }
            }

            Item {
                id: notifItem
                visible: bar.root.modules.notifications
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 28
                Layout.preferredHeight: bar.root.barHeight

                Module {
                    id: notifMod
                    anchors.fill: parent
                    root: bar.root
                    glyph: bar.root.doNotDisturb
                           ? String.fromCodePoint(0xf1f6)
                           : String.fromCodePoint(0xf0f3)
                    color: bar.root.doNotDisturb
                           ? bar.root.muted
                           : bar.root.notificationCount > 0 ? bar.root.seal : bar.root.ink
                    tooltip: bar.root.doNotDisturb
                             ? "Do not disturb"
                             : bar.root.notificationCount > 0
                               ? bar.root.notificationCount + (bar.root.notificationCount === 1 ? " notification" : " notifications")
                               : "Notifications"
                    Component.onCompleted: bar.root.notificationAnchorItem = notifItem
                    onActivated: {
                        if (bar.root.notificationsVisible) bar.root.notificationsVisible = false;
                        else bar.root.openNotifications();
                    }
                }

                Rectangle {
                    visible: bar.root.notificationCount > 0
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 3
                    anchors.rightMargin: 2
                    width: 6; height: 6; radius: 3
                    color: bar.root.seal
                }
            }

            Separator {
                root: bar.root
                visible: bar.root.isHorizontal && bar.root.musicTitle.length > 0 && bar.root.modules.music
            }
        }
    }
}
