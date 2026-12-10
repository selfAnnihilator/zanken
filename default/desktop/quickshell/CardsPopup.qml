import QtQuick

// The bar logo's menu: every card the bar has no icon for (Navbar
// .hiddenCards), each with its shortcut. Picking one opens it under the
// logo. Keyboard: ↑↓ move, Enter opens, 1-9 open directly.
CardWindow {
    id: cardsPopup
    required property var root

    theme: root
    revealed: root.cardsVisible
    cardWidth: 340
    layerNamespace: "zanken-cards"
    title: root.icoZanken + "  CARDS"
    footer: "↑↓ MOVE · ↵ OPEN · 1-" + Math.max(1, root.visibleCards.length) + " · ESC CLOSE"

    anchorEdge: root.barEdge
    anchorBarX: root.popupAnchorX
    anchorBarY: root.popupAnchorY

    property int kbdIndex: 0
    onRevealedChanged: if (revealed) kbdIndex = 0

    onDismiss: root.cardsVisible = false
    onKeyPressed: function(event) {
        const k = event.key;
        const cards = root.visibleCards;
        if (k === Qt.Key_Escape || k === Qt.Key_Q) root.cardsVisible = false;
        else if (k === Qt.Key_Down || k === Qt.Key_J || k === Qt.Key_Tab)
            kbdIndex = Math.min(cards.length - 1, kbdIndex + 1);
        else if (k === Qt.Key_Up || k === Qt.Key_K || k === Qt.Key_Backtab)
            kbdIndex = Math.max(0, kbdIndex - 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
            root.openCard(cards[kbdIndex]);
        else if (k >= Qt.Key_1 && k <= Qt.Key_9) {
            const i = k - Qt.Key_1;
            if (i < cards.length) root.openCard(cards[i]);
        } else return;
        event.accepted = true;
    }

    Column {
        width: parent.width
        spacing: 4

        Repeater {
            model: cardsPopup.root.visibleCards
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool focused: cardsPopup.kbdIndex === index
                width: parent.width
                height: 44
                radius: cardsPopup.root.cornerRadius
                color: focused ? cardsPopup.root.rowSel
                       : rowMouse.containsMouse ? cardsPopup.root.rowHi : "transparent"
                border.color: focused ? cardsPopup.root.seal : "transparent"
                border.width: focused ? 1 : 0
                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    id: num
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.index + 1
                    color: row.focused ? cardsPopup.root.seal : cardsPopup.root.inkDeep
                    font.family: cardsPopup.root.mono
                    font.pixelSize: 9
                    opacity: 0.8
                }
                Text {
                    id: glyph
                    anchors.left: num.right
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    text: row.modelData.glyph
                    color: row.focused ? cardsPopup.root.seal : cardsPopup.root.ink
                    font.family: cardsPopup.root.mono
                    font.pixelSize: 16
                }
                Column {
                    anchors.left: glyph.right
                    anchors.leftMargin: 10
                    anchors.right: keys.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        text: row.modelData.label
                        color: cardsPopup.root.ink
                        font.family: cardsPopup.root.mono
                        font.pixelSize: 11
                        font.letterSpacing: 2
                        font.weight: Font.Medium
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: row.modelData.sub
                        color: cardsPopup.root.inkDeep
                        font.family: cardsPopup.root.mono
                        font.pixelSize: 9
                    }
                }
                Text {
                    id: keys
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.keys
                    color: cardsPopup.root.inkDeep
                    font.family: cardsPopup.root.mono
                    font.pixelSize: 9
                    font.letterSpacing: 1
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: cardsPopup.kbdIndex = row.index
                    onClicked: cardsPopup.root.openCard(row.modelData)
                }
            }
        }
    }
}
