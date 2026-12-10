import QtQuick

// Videos — the one body shared by the bar's Videos popup and the OmniMenu
// Videos tile: a paged 4×3 grid of recent recordings with duration badges.
// Paging and selection live on the navbar (videoPage, selectedVideo).
//
// Mouse: click opens, right-click copies the file (URI), middle-click
// copies the bytes, drag hands the file to dragon-drop. Keyboard: arrows
// (or hjkl) move, N/P page, Enter/O opens, C copies the file, Shift+C the
// bytes, F opens the folder.
Item {
    id: body
    required property var root   // colours / fonts (Navbar or OmniMenu)
    required property var nav    // video state and actions (Navbar)
    width: parent ? parent.width : 0

    signal close()

    // False inside the popup; true in OmniMenu, where this body raises
    // navbar.videosEmbedded so the page slice exists.
    property bool embedded: true

    implicitHeight: col.implicitHeight + 8

    function reset() {
        body.nav.captures.videoPage = 0;
        body.nav.captures.selectedVideo = 0;
        body.nav.captures.refreshVideos();
    }
    Component.onCompleted: if (body.embedded) { body.nav.videosEmbedded = true; body.reset(); }
    Component.onDestruction: if (body.embedded && body.nav) body.nav.videosEmbedded = false

    function openEntry(e) {
        if (!e) return;
        body.nav.run("xdg-open " + JSON.stringify(e.path));
        body.close();
    }
    function openFolder() {
        body.nav.run("xdg-open \"$HOME/Videos\"");
        body.close();
    }

    function kbdHandle(event) {
        const r = body.nav;
        const k = event.key;
        if (k === Qt.Key_Right || k === Qt.Key_L || k === Qt.Key_Tab) r.captures.moveVideoSelection(1);
        else if (k === Qt.Key_Left || k === Qt.Key_H || k === Qt.Key_Backtab) r.captures.moveVideoSelection(-1);
        else if (k === Qt.Key_Down || k === Qt.Key_J) r.captures.moveVideoRow(1);
        else if (k === Qt.Key_Up || k === Qt.Key_K) r.captures.moveVideoRow(-1);
        else if (k === Qt.Key_N || k === Qt.Key_PageDown) r.captures.pageVideos(1);
        else if (k === Qt.Key_P || k === Qt.Key_PageUp) r.captures.pageVideos(-1);
        else if (k === Qt.Key_O || k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
            body.openEntry(r.captures.selectedVideoEntry);
        else if (k === Qt.Key_C) {
            const e = r.captures.selectedVideoEntry;
            if (e) {
                if (event.modifiers & Qt.ShiftModifier) r.captures.copyVideoBytes(e.path);
                else r.captures.copyVideoUri(e.path);
            }
        }
        else if (k === Qt.Key_F) body.openFolder();
        else if (k === Qt.Key_R) r.captures.refreshVideos();
        else return false;
        return true;
    }

    Column {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 12

        // Toolbar: where you are, paging, refresh, folder.
        Item {
            width: parent.width
            height: 28
            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: body.nav.captures.videoFiles.length === 0 ? "NO RECENT VIDEOS"
                      : "PAGE " + (body.nav.captures.videoPage + 1) + " / " + body.nav.captures.videoPageCount
                        + "  ·  " + body.nav.captures.videoFiles.length + " TOTAL"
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
                    opacity: body.nav.captures.videoPage > 0 ? 1.0 : 0.3
                    onTriggered: body.nav.captures.pageVideos(-1)
                }
                CalendarChevron {
                    anchors.verticalCenter: parent.verticalCenter
                    root: body.root
                    text: body.nav.icoRefresh
                    restColor: body.root.inkDeep
                    font.pixelSize: 18
                    onTriggered: body.nav.captures.refreshVideos()
                }
                CalendarChevron {
                    anchors.verticalCenter: parent.verticalCenter
                    root: body.root
                    text: "›"
                    opacity: body.nav.captures.videoPage < body.nav.captures.videoPageCount - 1 ? 1.0 : 0.3
                    onTriggered: body.nav.captures.pageVideos(1)
                }
                QuickButton {
                    anchors.verticalCenter: parent.verticalCenter
                    root: body.root
                    label: "FOLDER"
                    onClicked: body.openFolder()
                }
            }
        }

        Text {
            width: parent.width
            height: 200
            visible: body.nav.captures.videoFiles.length === 0
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "~/Videos/*.mp4 · mkv · webm · mov · avi · m4v"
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
            visible: body.nav.captures.videoFiles.length > 0

            Repeater {
                model: body.nav.captures.videosPerPage
                delegate: Item {
                    id: vidCell
                    required property int index
                    readonly property var entry: body.nav.captures.visibleVideos[index] || null
                    readonly property bool filled: entry !== null
                    readonly property bool isSelected: filled && body.nav.captures.selectedVideo === index
                    readonly property bool justCopied: filled && body.nav.captures.copiedVideo === entry.path

                    width: (col.width - 18) / 4
                    height: width * 9 / 16

                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(body.root.ink.r, body.root.ink.g, body.root.ink.b, vidCell.filled ? 0.04 : 0.02)
                        border.color: vidCell.isSelected ? body.root.seal : body.root.sep
                        border.width: vidCell.isSelected ? 2 : 1
                        antialiasing: true
                    }

                    // Non-Ready statuses show the fallback glyph below: covers
                    // ffmpeg failures and the moment before a thumb lands.
                    Image {
                        id: vidThumb
                        anchors.fill: parent
                        anchors.margins: 1
                        visible: vidCell.filled && status === Image.Ready
                        // cache: false because the thumb on disk is rewritten
                        // when its video changes; the pixmap cache would keep
                        // serving the stale decode.
                        source: vidCell.filled && vidCell.entry.thumb ? "file://" + vidCell.entry.thumb : ""
                        sourceSize.width: 320
                        sourceSize.height: 180
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        clip: true
                        opacity: vidMouse.containsMouse || vidCell.isSelected ? 1.0 : 0.85
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: vidCell.filled && vidThumb.status !== Image.Ready
                        text: String.fromCodePoint(0xf040a)
                        color: body.root.inkDeep
                        font.family: body.root.mono
                        font.pixelSize: 28
                        opacity: 0.55
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 4
                        width: durLabel.implicitWidth + 8
                        height: durLabel.implicitHeight + 4
                        color: Qt.rgba(body.root.paper.r, body.root.paper.g, body.root.paper.b, 0.72)
                        visible: vidCell.filled && durLabel.text.length > 0
                        radius: body.root.cornerRadius
                        Text {
                            id: durLabel
                            anchors.centerIn: parent
                            text: vidCell.filled ? body.nav.captures.formatVideoDuration(vidCell.entry.duration) : ""
                            color: body.root.ink
                            font.family: body.root.mono
                            font.pixelSize: 9
                            font.letterSpacing: 1
                            font.weight: Font.Medium
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        color: "transparent"
                        border.color: body.root.seal
                        border.width: vidMouse.containsMouse && !vidCell.isSelected ? 1 : 0
                        visible: vidCell.filled
                        antialiasing: true
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        color: Qt.rgba(body.root.seal.r, body.root.seal.g, body.root.seal.b, 0.28)
                        border.color: body.root.seal
                        border.width: 2
                        visible: opacity > 0.01
                        opacity: vidCell.justCopied ? 1 : 0
                        antialiasing: true
                        Behavior on opacity {
                            NumberAnimation {
                                duration: vidCell.justCopied ? 80 : 600
                                easing.type: vidCell.justCopied ? Easing.OutQuad : Easing.InCubic
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: body.nav.captures.copiedVideoMode === "bytes" ? "BYTES COPIED" : "FILE COPIED"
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
                        id: vidMouse
                        anchors.fill: parent
                        hoverEnabled: vidCell.filled
                        enabled: vidCell.filled
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                        property point pressPos: Qt.point(0, 0)
                        property bool dragInitiated: false

                        onEntered: body.nav.captures.selectedVideo = vidCell.index
                        onPressed: (e) => {
                            pressPos = Qt.point(e.x, e.y);
                            dragInitiated = false;
                        }
                        onPositionChanged: (e) => {
                            if (!pressed || dragInitiated || !vidCell.filled) return;
                            if (!(e.buttons & Qt.LeftButton)) return;
                            const dx = e.x - pressPos.x;
                            const dy = e.y - pressPos.y;
                            if (dx * dx + dy * dy < 81) return;  // 9 px threshold
                            dragInitiated = true;
                            body.nav.captures.selectedVideo = vidCell.index;
                            // Layer-shell surfaces cannot be Wayland DnD
                            // sources, so hand off to dragon-drop: a small
                            // window holding the file that can be dragged
                            // onto any drop target (-x exits after one drop).
                            body.nav.run("dragon-drop -x -T -i -s 128 "
                                + JSON.stringify(vidCell.entry.path));
                            body.close();
                        }
                        onClicked: (e) => {
                            if (dragInitiated) return;
                            body.nav.captures.selectedVideo = vidCell.index;
                            if (e.button === Qt.RightButton) body.nav.captures.copyVideoUri(vidCell.entry.path);
                            else if (e.button === Qt.MiddleButton) body.nav.captures.copyVideoBytes(vidCell.entry.path);
                            else body.openEntry(vidCell.entry);
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: body.root.sep
            visible: body.nav.captures.selectedVideoEntry !== null
        }

        Item {
            width: parent.width
            height: 22
            visible: body.nav.captures.selectedVideoEntry !== null

            Text {
                anchors.left: parent.left
                anchors.right: vidInfo.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideMiddle
                text: body.nav.captures.selectedVideoEntry ? body.nav.captures.selectedVideoEntry.label : ""
                color: body.root.ink
                font.family: body.root.mono
                font.pixelSize: 11
                font.letterSpacing: 2
            }
            Text {
                id: vidInfo
                readonly property bool copied: body.nav.captures.copiedVideo !== ""
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: {
                    if (copied)
                        return body.nav.captures.copiedVideoMode === "bytes" ? "VIDEO BYTES ON CLIPBOARD" : "FILE ON CLIPBOARD";
                    const e = body.nav.captures.selectedVideoEntry;
                    if (!e) return "";
                    const bits = [];
                    const d = body.nav.captures.formatVideoDuration(e.duration); if (d) bits.push(d);
                    const s = body.nav.captures.formatVideoSize(e.size);         if (s) bits.push(s);
                    const t = body.nav.captures.formatVideoMtime(e.mtime);       if (t) bits.push(t);
                    return bits.join("  ·  ");
                }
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
