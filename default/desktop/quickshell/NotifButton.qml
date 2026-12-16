import QtQuick

// Text button for the notification centre. outlined: header controls
// (Silence, Clear all); filled: a notification's own actions and Reply.
Rectangle {
    id: btn
    required property var theme
    property string label: ""
    property bool on: false
    property bool outlined: false
    signal clicked()

    width: label_.implicitWidth + (outlined ? 16 : 20)
    height: outlined ? 24 : 26
    radius: outlined ? (theme.cornerRadius > 0 ? height / 2 : 0) : theme.cornerRadius
    color: {
        if (on) return Qt.alpha(theme.seal, 0.16);
        if (outlined) return mouse.containsMouse ? Qt.alpha(theme.ink, 0.08) : "transparent";
        return mouse.containsMouse ? Qt.alpha(theme.seal, 0.18) : Qt.alpha(theme.ink, 0.07);
    }
    border.color: on ? Qt.alpha(theme.seal, 0.6) : Qt.alpha(theme.ink, 0.14)
    border.width: outlined ? 1 : 0

    Text {
        id: label_
        anchors.centerIn: parent
        text: btn.label
        textFormat: Text.PlainText
        color: btn.on || (!btn.outlined && mouse.containsMouse) ? btn.theme.seal
             : (btn.outlined && !mouse.containsMouse ? btn.theme.muted : btn.theme.ink)
        font.family: btn.theme.mono
        font.pixelSize: 11
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
