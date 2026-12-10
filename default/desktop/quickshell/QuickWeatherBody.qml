import QtQuick

// Weather detail — mirrors WeatherPopup's body inline. Mostly read-only;
// keyboard shortcuts: R = refresh, E = edit location file, Enter on the
// default focus also refreshes.
Item {
    id: body
    required property var root
    required property var nav
    width: parent ? parent.width : 0

    signal close()

    implicitHeight: col.implicitHeight + 8

    property int kbdIndex: 0
    readonly property int _kbdMax: 2  // 0 = refresh, 1 = edit place

    function kbdHandle(event) {
        const k = event.key;
        if (k === Qt.Key_R) {
            if (body.nav) body.nav.weather.refresh();
            return true;
        }
        if (k === Qt.Key_E) {
            if (body.nav) body.nav.weather.editLocation();
            body.close();
            return true;
        }
        if (k === Qt.Key_Left || k === Qt.Key_Up) {
            body.kbdIndex = Math.max(0, body.kbdIndex - 1);
            return true;
        }
        if (k === Qt.Key_Right || k === Qt.Key_Down || k === Qt.Key_Tab) {
            body.kbdIndex = Math.min(body._kbdMax - 1, body.kbdIndex + 1);
            return true;
        }
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            if (body.kbdIndex === 0) { if (body.nav) body.nav.weather.refresh(); return true; }
            if (body.kbdIndex === 1) { if (body.nav) body.nav.weather.editLocation(); body.close(); return true; }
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

        Item {
            width: parent.width
            height: 22
            Text {
                id: placeLabel
                anchors.left: parent.left
                anchors.right: refreshBtn.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: {
                    if (!body.nav) return "";
                    const src = body.nav.weather.location === "" ? "AUTO" : "MANUAL";
                    if (!body.nav.weather.loaded)
                        return src + "  ·  " + (body.nav.weather.unavailable ? "UNAVAILABLE" : "FETCHING…");
                    // A cached or older forecast stays visible, labelled.
                    return body.nav.weather.place.toUpperCase()
                           + "  ·  " + (body.nav.weather.unavailable ? "OFFLINE" : src)
                           + "  ·  " + body.nav.weather.updatedAt;
                }
                color: placeMouse.containsMouse || body.kbdIndex === 1
                       ? body.root.seal : body.root.inkDeep
                font.family: body.root.mono
                font.pixelSize: 10
                font.letterSpacing: 2
                Behavior on color { ColorAnimation { duration: 140 } }
                MouseArea {
                    id: placeMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (body.nav) body.nav.weather.editLocation();
                        body.close();
                    }
                }
            }
            CalendarChevron {
                id: refreshBtn
                root: body.root
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: body.nav ? body.nav.icoRefresh : ""
                restColor: body.kbdIndex === 0 ? body.root.seal : body.root.inkDeep
                font.pixelSize: 18
                onTriggered: if (body.nav) body.nav.weather.refresh()
            }
        }

        Item {
            visible: body.nav && body.nav.weather.loaded
            width: parent.width
            height: visible ? 80 : 0

            Text {
                id: heroGlyph
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: body.nav ? body.nav.weather.icon : ""
                color: body.root.seal
                font.family: body.root.mono
                font.pixelSize: 52
            }
            Column {
                anchors.left: heroGlyph.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: body.nav ? body.nav.weather.fmtTemp(body.nav.weather.tempC) + "C" : ""
                    color: body.root.ink
                    font.family: body.root.mono
                    font.pixelSize: 34
                    font.weight: Font.Light
                    font.letterSpacing: 2
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: body.nav ? body.nav.weather.desc.toUpperCase() : ""
                    color: body.root.inkDeep
                    font.family: body.root.mono
                    font.pixelSize: 10
                    font.letterSpacing: 3
                }
            }
        }

        Text {
            visible: body.nav && !body.nav.weather.loaded
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: body.nav && body.nav.weather.unavailable ? "WTTR.IN UNREACHABLE" : "FETCHING…"
            color: body.root.inkDeep
            font.family: body.root.mono
            font.pixelSize: 11
            font.letterSpacing: 3
            opacity: 0.6
        }

        Grid {
            visible: body.nav && body.nav.weather.loaded
            width: parent.width
            columns: 4
            rowSpacing: 4
            columnSpacing: 8
            Repeater {
                model: body.nav && body.nav.weather.loaded ? [
                    { label: "FEELS",    value: body.nav.weather.fmtTemp(body.nav.weather.feelsC) + "C" },
                    { label: "WIND",     value: body.nav.weather.windKmh + " " + body.nav.weather.windDir },
                    { label: "HUMIDITY", value: body.nav.weather.humidity + "%" },
                    { label: "UV",       value: String(body.nav.weather.uv) }
                ] : []
                delegate: Item {
                    required property var modelData
                    width: (parent.width - 24) / 4
                    height: 20
                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: body.root.inkDeep
                        font.family: body.root.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1.5
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.value
                        color: body.root.ink
                        font.family: body.root.mono
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                }
            }
        }

        Rectangle {
            visible: body.nav && body.nav.weather.loaded
            width: parent.width; height: 1; color: body.root.sep
        }

        Item {
            visible: body.nav && body.nav.weather.loaded
            width: parent.width
            height: visible ? 28 : 0
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: body.nav
                      ? String.fromCodePoint(0xe34c) + " " + body.nav.weather.sunrise
                        + "   " + String.fromCodePoint(0xe34d) + " " + body.nav.weather.sunset
                      : ""
                color: body.root.inkDeep
                font.family: body.root.mono
                font.pixelSize: 10
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Text {
                    text: body.nav ? "↑ " + body.nav.weather.fmtTemp(body.nav.weather.highC) : ""
                    color: body.root.seal
                    font.family: body.root.mono
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
                Text {
                    text: body.nav ? "↓ " + body.nav.weather.fmtTemp(body.nav.weather.lowC) : ""
                    color: body.root.indigo
                    font.family: body.root.mono
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }
        }

        Repeater {
            model: body.nav ? body.nav.weather.forecast : []
            delegate: Item {
                required property var modelData
                width: col.width
                height: 22

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.day
                    color: body.root.ink
                    font.family: body.root.mono
                    font.pixelSize: 10
                    font.letterSpacing: 3
                    font.weight: Font.Medium
                }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 56
                    anchors.verticalCenter: parent.verticalCenter
                    text: body.nav ? body.nav.weather.glyph(modelData.code, false) : ""
                    color: body.root.inkDeep
                    font.family: body.root.mono
                    font.pixelSize: 16
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Text {
                        text: body.nav ? "↑ " + body.nav.weather.fmtTemp(modelData.high) : ""
                        color: body.root.seal
                        font.family: body.root.mono
                        font.pixelSize: 11
                    }
                    Text {
                        text: body.nav ? "↓ " + body.nav.weather.fmtTemp(modelData.low) : ""
                        color: body.root.indigo
                        font.family: body.root.mono
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
