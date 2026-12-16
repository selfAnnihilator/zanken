import QtQuick

// Notification centre: newest first, one tile per notification. Each tile says
// where it came from (app, or "from phone" for KDE Connect, whose summary is
// the phone app's name) and shows the message itself, not a squeezed preview.
// Repeats of the same message collapse into one tile with a count.
CardWindow {
    id: notifPopup
    required property var root

    theme: root
    revealed: root.notificationsVisible
    cardWidth: 400
    layerNamespace: "zanken-notifications"
    title: ""
    subtitle: ""
    cardSurface.color: Qt.rgba(root.paper.r, root.paper.g, root.paper.b, 0.985)

    anchorEdge: root.barEdge
    anchorBarX: root.popupAnchorX
    anchorBarY: root.popupAnchorY

    property var selectedItem: null
    property var openBodies: ({})
    property bool showAll: false
    readonly property int pageSize: 8

    function isPhone(item) { return /^kde ?connect$/i.test((item && item.appName) || ""); }
    function clean(text) { return (text || "").replace(/^[ \t]+/gm, "").replace(/[ \t]{2,}/g, " ").trim(); }

    // What the top line of a tile says: the app the message is from.
    function sourceName(item) {
        if (isPhone(item)) return clean(item.summary) || "Phone";
        return item.appName || "System";
    }
    // The bold line: phone notifications put the app in the summary, so their
    // headline is the body's first line instead (when it has more than one).
    function headline(item) {
        if (!isPhone(item)) return clean(item.summary);
        const body = clean(item.body);
        const cut = body.indexOf("\n");
        return cut > 0 ? body.slice(0, cut) : "";
    }
    function message(item) {
        if (!isPhone(item)) return clean(item.body);
        const body = clean(item.body);
        const cut = body.indexOf("\n");
        return cut > 0 ? body.slice(cut + 1).trim() : body;
    }

    function tileKey(item) { return (item.appName || "") + "\u0001" + (item.summary || "") + "\u0001" + (item.body || ""); }

    // Newest first; identical messages merge into the newest copy.
    readonly property var tiles: {
        const out = [];
        const byKey = {};
        for (let i = root.cardItems.length - 1; i >= 0; i--) {
            const item = root.cardItems[i];
            const key = tileKey(item);
            if (byKey[key]) { byKey[key].items.push(item); continue; }
            byKey[key] = { key: key, item: item, items: [item] };
            out.push(byKey[key]);
        }
        return out;
    }
    readonly property var shownTiles: showAll ? tiles : tiles.slice(0, pageSize)

    onRevealedChanged: if (!revealed) { showAll = false; selectedItem = null; }

    function dismissTile(tile) {
        const items = tile.items.slice();
        for (let i = 0; i < items.length; i++) root.removeFromCard(items[i]);
    }

    function isBodyOpen(tile) { return openBodies[tile.key] === true; }
    function toggleBody(tile) {
        const next = {};
        for (const k in openBodies) next[k] = openBodies[k];
        next[tile.key] = !next[tile.key];
        openBodies = next;
    }

    function relativeTime(timestamp) {
        if (!timestamp) return "";
        const seconds = Math.max(0, Math.floor((Date.now() - timestamp) / 1000));
        if (seconds < 60) return "now";
        if (seconds < 3600) return Math.floor(seconds / 60) + "m";
        if (seconds < 86400) return Math.floor(seconds / 3600) + "h";
        return Math.floor(seconds / 86400) + "d";
    }

    function focusRelative(step) {
        const list = shownTiles;
        if (list.length === 0) return;
        let index = -1;
        for (let i = 0; i < list.length; i++) if (list[i].item === selectedItem) index = i;
        if (index < 0) index = step > 0 ? -1 : 0;
        index = (index + step + list.length) % list.length;
        selectedItem = list[index].item;
    }

    onDismiss: root.notificationsVisible = false

    onKeyPressed: function(e) {
        if (e.key === Qt.Key_Escape) {
            root.notificationsVisible = false;
        } else if (e.key === Qt.Key_Backspace) {
            root.dismissAllNotifications();
        } else if (e.key === Qt.Key_Down) {
            focusRelative(1);
        } else if (e.key === Qt.Key_Up) {
            focusRelative(-1);
        } else if (e.key === Qt.Key_Delete) {
            for (let i = 0; i < shownTiles.length; i++)
                if (shownTiles[i].item === selectedItem) { dismissTile(shownTiles[i]); break; }
        } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            const notification = selectedItem && selectedItem.notif;
            const defaultAction = root.notificationDefaultAction(notification);
            if (defaultAction) root.invokeNotificationAction(notification, defaultAction);
        } else {
            return;
        }
        e.accepted = true;
    }

    Column {
        width: parent.width
        spacing: 12

        // ---- header: title, count, controls
        Item {
            width: parent.width
            height: 28

            Text {
                id: headTitle
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                text: "Notifications"
                color: root.ink
                font.family: root.mono
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }

            Rectangle {
                visible: root.notificationCount > 0
                anchors { left: headTitle.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
                width: Math.max(20, countText.implicitWidth + 10)
                height: 18
                radius: root.cornerRadius > 0 ? 9 : 0
                color: Qt.alpha(root.seal, 0.18)
                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: notifPopup.tiles.length
                    color: root.seal
                    font.family: root.mono
                    font.pixelSize: 11
                }
            }

            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 6

                NotifButton {
                    theme: root
                    outlined: true
                    label: root.doNotDisturb ? "Silenced" : "Silence"
                    on: root.doNotDisturb
                    onClicked: root.doNotDisturb = !root.doNotDisturb
                }
                NotifButton {
                    theme: root
                    outlined: true
                    visible: root.notificationCount > 0
                    label: "Clear all"
                    onClicked: root.dismissAllNotifications()
                }
            }
        }

        // ---- empty state
        Item {
            visible: root.notificationCount === 0
            width: parent.width
            height: 96

            Column {
                anchors.centerIn: parent
                spacing: 8
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String.fromCodePoint(0xf009b)
                    color: Qt.alpha(root.ink, 0.35)
                    font.family: root.mono
                    font.pixelSize: 26
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.doNotDisturb ? "Nothing new · pop-ups are silenced" : "You're all caught up"
                    color: root.muted
                    font.family: root.mono
                    font.pixelSize: 12
                }
            }
        }

        // ---- tiles
        Flickable {
            id: notifFlick
            visible: root.notificationCount > 0
            width: parent.width
            height: Math.min(contentHeight, Math.max(360, notifPopup.height * 0.6))
            contentHeight: tileColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: tileColumn
                width: notifFlick.width
                spacing: 8

                Repeater {
                    model: notifPopup.shownTiles

                    delegate: Rectangle {
                        id: tile
                        required property var modelData
                        readonly property var entry: modelData
                        readonly property var item: entry.item
                        readonly property var notification: item.notif
                        readonly property var actions: root.notificationActions(notification)
                        readonly property var defaultAction: root.notificationDefaultAction(notification)
                        readonly property var buttonActions: actions.filter(a => a !== defaultAction)
                        readonly property bool canOpen: defaultAction !== null
                        readonly property bool canReply: notification && notification.hasInlineReply
                        readonly property bool selected: notifPopup.selectedItem === item
                        readonly property string headText: notifPopup.headline(item)
                        readonly property string bodyText: notifPopup.message(item)
                        property bool replyOpen: false

                        width: tileColumn.width
                        height: tileBody.implicitHeight + 24
                        radius: root.cornerRadius
                        color: tileMouse.containsMouse || selected ? Qt.alpha(root.ink, 0.085) : Qt.alpha(root.ink, 0.045)
                        border.color: selected ? Qt.alpha(root.seal, 0.55) : "transparent"
                        border.width: 1

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !tile.replyOpen
                            cursorShape: tile.canOpen ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                notifPopup.selectedItem = tile.item;
                                if (tile.canOpen) root.invokeNotificationAction(tile.notification, tile.defaultAction);
                            }
                        }

                        Column {
                            id: tileBody
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                            spacing: 6

                            // source line: avatar  App  · time            ×
                            Item {
                                width: parent.width
                                height: 20

                                Rectangle {
                                    id: avatar
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                    width: 20
                                    height: 20
                                    radius: root.cornerRadius > 0 ? 10 : 0
                                    color: Qt.alpha(root.seal, 0.2)
                                    Text {
                                        anchors.centerIn: parent
                                        text: notifPopup.sourceName(tile.item).charAt(0).toUpperCase()
                                        color: root.seal
                                        font.family: root.mono
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }

                                Text {
                                    id: sourceText
                                    anchors { left: avatar.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
                                    width: Math.min(implicitWidth, parent.width - 150)
                                    elide: Text.ElideRight
                                    text: notifPopup.sourceName(tile.item)
                                    textFormat: Text.PlainText
                                    color: root.ink
                                    font.family: root.mono
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                Text {
                                    anchors { left: sourceText.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
                                    text: (notifPopup.isPhone(tile.item) ? "from phone · " : "")
                                          + notifPopup.relativeTime(tile.item.time)
                                          + (tile.entry.items.length > 1 ? " · ×" + tile.entry.items.length : "")
                                    color: root.muted
                                    font.family: root.mono
                                    font.pixelSize: 11
                                }

                                Text {
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    text: "×"
                                    color: closeMouse.containsMouse ? root.seal : root.muted
                                    opacity: tileMouse.containsMouse || closeMouse.containsMouse || tile.selected ? 1 : 0.4
                                    font.family: root.mono
                                    font.pixelSize: 18

                                    MouseArea {
                                        id: closeMouse
                                        anchors.fill: parent
                                        anchors.margins: -6
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: notifPopup.dismissTile(tile.entry)
                                    }
                                }
                            }

                            Text {
                                visible: tile.headText.length > 0
                                width: parent.width
                                text: tile.headText
                                textFormat: Text.PlainText
                                color: root.ink
                                font.family: root.mono
                                font.pixelSize: 13
                                font.bold: true
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            Text {
                                id: messageText
                                visible: tile.bodyText.length > 0
                                width: parent.width
                                text: tile.bodyText
                                textFormat: Text.PlainText
                                color: Qt.alpha(root.ink, 0.78)
                                font.family: root.mono
                                font.pixelSize: 12
                                lineHeight: 1.15
                                wrapMode: Text.Wrap
                                maximumLineCount: notifPopup.isBodyOpen(tile.entry) ? 200 : 3
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: messageText.visible && (messageText.truncated || notifPopup.isBodyOpen(tile.entry))
                                text: notifPopup.isBodyOpen(tile.entry) ? "Show less" : "Read all"
                                color: readMouse.containsMouse ? root.seal : root.muted
                                font.family: root.mono
                                font.pixelSize: 11
                                font.underline: true

                                MouseArea {
                                    id: readMouse
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notifPopup.toggleBody(tile.entry)
                                }
                            }

                            Flow {
                                visible: tile.buttonActions.length > 0 || (tile.canReply && !tile.replyOpen)
                                width: parent.width
                                spacing: 6
                                topPadding: 2

                                Repeater {
                                    model: tile.buttonActions
                                    delegate: NotifButton {
                                        theme: root
                                        required property var modelData
                                        label: modelData.text
                                        onClicked: root.invokeNotificationAction(tile.notification, modelData)
                                    }
                                }

                                NotifButton {
                                    theme: root
                                    visible: tile.canReply && !tile.replyOpen
                                    label: "Reply"
                                    onClicked: {
                                        tile.replyOpen = true;
                                        notifPopup.requestKeyboardFocus(replyInput);
                                    }
                                }
                            }

                            Rectangle {
                                visible: tile.canReply && tile.replyOpen
                                width: parent.width
                                height: 32
                                radius: root.cornerRadius
                                color: Qt.alpha(root.ink, 0.06)
                                border.color: replyInput.activeFocus ? root.seal : Qt.alpha(root.ink, 0.14)
                                border.width: 1

                                TextInput {
                                    id: replyInput
                                    anchors {
                                        left: parent.left
                                        right: sendReply.left
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 10
                                        rightMargin: 8
                                    }
                                    color: root.ink
                                    font.family: root.mono
                                    font.pixelSize: 12
                                    clip: true
                                    selectByMouse: true
                                    focus: tile.replyOpen
                                    onActiveFocusChanged: if (activeFocus) notifPopup.requestKeyboardFocus(replyInput)
                                    TapHandler { onTapped: notifPopup.requestKeyboardFocus(replyInput) }
                                    Keys.onReturnPressed: function(event) {
                                        if (root.sendNotificationReply(tile.notification, replyInput.text)) event.accepted = true;
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: replyInput.text.length === 0
                                        text: (tile.notification && tile.notification.inlineReplyPlaceholder) || "Write a reply"
                                        textFormat: Text.PlainText
                                        color: root.muted
                                        font: replyInput.font
                                    }
                                }

                                Text {
                                    id: sendReply
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 10 }
                                    text: "Send"
                                    color: replyInput.text.trim().length > 0 ? root.seal : root.muted
                                    font.family: root.mono
                                    font.pixelSize: 11
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -6
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.sendNotificationReply(tile.notification, replyInput.text)
                                    }
                                }
                            }
                        }
                    }
                }

                // more than a page: reveal the rest
                Rectangle {
                    visible: !notifPopup.showAll && notifPopup.tiles.length > notifPopup.pageSize
                    width: parent.width
                    height: 32
                    radius: root.cornerRadius
                    color: moreMouse.containsMouse ? Qt.alpha(root.ink, 0.085) : "transparent"
                    border.color: Qt.alpha(root.ink, 0.12)
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "Show " + (notifPopup.tiles.length - notifPopup.pageSize) + " older"
                        color: moreMouse.containsMouse ? root.ink : root.muted
                        font.family: root.mono
                        font.pixelSize: 11
                    }
                    MouseArea {
                        id: moreMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: notifPopup.showAll = true
                    }
                }
            }
        }
    }
}
