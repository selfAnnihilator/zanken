import QtQuick

// Screenshots — the one body shared by the bar's Screenshots popup and the
// OmniMenu Screenshots tile: a paged 4×3 grid of recent captures.
// Paging and selection live on the navbar (screenshotPage,
// selectedScreenshot), so both views agree.
//
// Mouse: click opens, right-click copies. Keyboard: arrows (or hjkl) move,
// N/P page, Enter/O opens, C copies, S takes a new screenshot.
Item {
    id: body
    required property var root   // colours / fonts (Navbar or OmniMenu)
    required property var nav    // screenshot state and actions (Navbar)
    width: parent ? parent.width : 0

    signal close()

    // False inside the popup (the popup's own visibility drives the grid);
    // true in OmniMenu, where this body raises navbar.screenshotsEmbedded.
    property bool embedded: true

    implicitHeight: col.implicitHeight + 8

    function reset() {
        body.nav.captures.screenshotPage = 0;
        body.nav.captures.selectedScreenshot = 0;
        body.nav.captures.refreshScreenshots();
    }
    Component.onCompleted: if (body.embedded) { body.nav.screenshotsEmbedded = true; body.reset(); }
    Component.onDestruction: if (body.embedded && body.nav) body.nav.screenshotsEmbedded = false

    function openEntry(e) {
        if (!e) return;
        body.nav.run("xdg-open " + JSON.stringify(e.path));
        body.close();
    }
    function capture() {
        body.close();
        body.nav.run("zanken-capture-screenshot");
    }

    function kbdHandle(event) {
        const r = body.nav;
        const k = event.key;
        if (k === Qt.Key_Right || k === Qt.Key_L || k === Qt.Key_Tab) r.captures.moveScreenshotSelection(1);
        else if (k === Qt.Key_Left || k === Qt.Key_H || k === Qt.Key_Backtab) r.captures.moveScreenshotSelection(-1);
        else if (k === Qt.Key_Down || k === Qt.Key_J) r.captures.moveScreenshotRow(1);
        else if (k === Qt.Key_Up || k === Qt.Key_K) r.captures.moveScreenshotRow(-1);
        else if (k === Qt.Key_N || k === Qt.Key_PageDown) r.captures.pageScreenshots(1);
        else if (k === Qt.Key_P || k === Qt.Key_PageUp) r.captures.pageScreenshots(-1);
        else if (k === Qt.Key_O || k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
            body.openEntry(r.captures.selectedScreenshotEntry);
        else if (k === Qt.Key_C) { if (r.captures.selectedScreenshotEntry) r.captures.copyScreenshotToClipboard(r.captures.selectedScreenshotEntry.path); }
        else if (k === Qt.Key_S) body.capture();
        else if (k === Qt.Key_R) r.captures.refreshScreenshots();
        else return false;
        return true;
    }

    Column {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 12

        // Toolbar: where you are, paging, refresh, capture.
        Item {
            width: parent.width
            height: 28
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: body.nav.captures.screenshotFiles.length === 0 ? "NO RECENT CAPTURES"
                      : "PAGE " + (body.nav.captures.screenshotPage + 1) + " / " + body.nav.captures.screenshotPageCount
                        + "  ·  " + body.nav.captures.screenshotFiles.length + " TOTAL"
                color: body.root.inkDeep
                font.family: body.root.mono
                font.pixelSize: 10
                font.letterSpacing: 2
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                CalendarChevron {
                    anchors.verticalCenter: parent.verticalCenter
                    root: body.root
                    text: "‹"
                    opacity: body.nav.captures.screenshotPage > 0 ? 1.0 : 0.3
                    onTriggered: body.nav.captures.pageScreenshots(-1)
                }
                CalendarChevron {
                    anchors.verticalCenter: parent.verticalCenter
                    root: body.root
                    text: body.nav.icoRefresh
                    restColor: body.root.inkDeep
                    font.pixelSize: 18
                    onTriggered: body.nav.captures.refreshScreenshots()
                }
                CalendarChevron {
                    anchors.verticalCenter: parent.verticalCenter
                    root: body.root
                    text: "›"
                    opacity: body.nav.captures.screenshotPage < body.nav.captures.screenshotPageCount - 1 ? 1.0 : 0.3
                    onTriggered: body.nav.captures.pageScreenshots(1)
                }
                QuickButton {
                    anchors.verticalCenter: parent.verticalCenter
                    root: body.root
                    label: "CAPTURE"
                    onClicked: body.capture()
                }
            }
        }

        Text {
            width: parent.width
            height: 200
            visible: body.nav.captures.screenshotFiles.length === 0
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "~/Pictures/Screenshots/screenshot-*.png"
            color: body.root.inkDeep
            font.family: body.root.mono
            font.pixelSize: 11
            font.letterSpacing: 2
            opacity: 0.6
        }

        Grid {
            columns: 4
            rowSpacing: 6
            columnSpacing: 6
            width: parent.width
            visible: body.nav.captures.screenshotFiles.length > 0

            Repeater {
                // A full page of slots regardless of fill, so the grid keeps
                // its shape on a partial last page.
                model: body.nav.captures.screenshotsPerPage
                delegate: Item {
                    id: shotCell
                    required property int index
                    readonly property var entry: body.nav.captures.visibleScreenshots[index] || null
                    readonly property bool filled: entry !== null
                    readonly property bool isSelected: filled && body.nav.captures.selectedScreenshot === index
                    readonly property bool justCopied: filled && body.nav.captures.copiedPath === entry.path

                    width: (col.width - 18) / 4
                    height: width * 9 / 16

                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(body.root.ink.r, body.root.ink.g, body.root.ink.b, shotCell.filled ? 0.04 : 0.02)
                        border.color: shotCell.isSelected ? body.root.seal : body.root.sep
                        border.width: shotCell.isSelected ? 2 : 1
                        antialiasing: true
                    }

                    Image {
                        anchors.fill: parent
                        anchors.margins: 1
                        visible: shotCell.filled
                        // visibleScreenshots is empty while no grid is shown,
                        // so the pixmap cache drops decoded thumbs then.
                        source: shotCell.filled ? "file://" + shotCell.entry.path : ""
                        sourceSize.width: 256
                        sourceSize.height: 144
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        clip: true
                        opacity: shotMouse.containsMouse || shotCell.isSelected ? 1.0 : 0.85
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        color: "transparent"
                        border.color: body.root.seal
                        border.width: shotMouse.containsMouse && !shotCell.isSelected ? 1 : 0
                        visible: shotCell.filled
                        antialiasing: true
                    }

                    // Snap-on / fade-out ack; the navbar's copiedReset clears
                    // copiedPath after 1.4 s.
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        color: Qt.rgba(body.root.seal.r, body.root.seal.g, body.root.seal.b, 0.28)
                        border.color: body.root.seal
                        border.width: 2
                        visible: opacity > 0.01
                        opacity: shotCell.justCopied ? 1 : 0
                        antialiasing: true
                        Behavior on opacity {
                            NumberAnimation {
                                duration: shotCell.justCopied ? 80 : 600
                                easing.type: shotCell.justCopied ? Easing.OutQuad : Easing.InCubic
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: "COPIED"
                            color: body.root.ink
                            style: Text.Outline
                            styleColor: body.root.paper
                            font.family: body.root.mono
                            font.pixelSize: 11
                            font.letterSpacing: 3
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: shotMouse
                        anchors.fill: parent
                        hoverEnabled: shotCell.filled
                        enabled: shotCell.filled
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onEntered: body.nav.captures.selectedScreenshot = shotCell.index
                        onClicked: (e) => {
                            body.nav.captures.selectedScreenshot = shotCell.index;
                            if (e.button === Qt.RightButton)
                                body.nav.captures.copyScreenshotToClipboard(shotCell.entry.path);
                            else
                                body.openEntry(shotCell.entry);
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: body.root.sep
            visible: body.nav.captures.selectedScreenshotEntry !== null
        }

        Item {
            width: parent.width
            height: 22
            visible: body.nav.captures.selectedScreenshotEntry !== null

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: body.nav.captures.selectedScreenshotEntry ? body.nav.captures.selectedScreenshotEntry.label : ""
                color: body.root.ink
                font.family: body.root.mono
                font.pixelSize: 11
                font.letterSpacing: 2
            }
            Text {
                readonly property bool copied: body.nav.captures.copiedPath !== ""
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: copied ? "COPIED TO CLIPBOARD" : "RIGHT-CLICK OR C TO COPY"
                color: copied ? body.root.seal : body.root.inkDeep
                font.family: body.root.mono
                font.pixelSize: 11
                font.letterSpacing: 2
                opacity: copied ? 1.0 : 0.7
                Behavior on color { ColorAnimation { duration: 180 } }
            }
        }
    }
}
