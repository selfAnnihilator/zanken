import QtQuick
import QtQuick.Layouts

Item {
    id: wsCell
    required property var root

    property int wsId: 0
    property string label: ""
    property bool active: false
    property bool present: false
    // A named workspace (a project) shows its name instead of the kanji, in
    // the project's accent when it has one.
    property string name: ""
    property string tint: ""
    signal activated()

    readonly property bool accessible: wsCell.present || wsCell.active

    visible: wsCell.accessible
    Layout.alignment: root.isHorizontal ? Qt.AlignVCenter : Qt.AlignHCenter
    Layout.preferredWidth:  root.isHorizontal ? Math.max(20, kanji.implicitWidth + 10) : root.barHeight
    Layout.preferredHeight: root.isHorizontal ? root.barHeight : 20

    onActiveChanged: {
        if (active && root.lastDirection !== 0) {
            slideHome.stop();
            if (root.isHorizontal) {
                kanji.slideX = root.lastDirection * 2;
                kanji.slideY = 0;
            } else {
                kanji.slideY = root.lastDirection * 2;
                kanji.slideX = 0;
            }
            slideHome.start();
        }
    }

    NumberAnimation {
        id: slideHome
        target: kanji
        properties: "slideX,slideY"
        to: 0
        duration: 180
        easing.type: Easing.OutCubic
    }

    Bloom { id: bloom; root: wsCell.root }

    Text {
        id: kanji
        property real slideX: 0
        property real slideY: 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: slideX
        anchors.verticalCenter: parent.verticalCenter
        // -1 lift matches Module.qml so kanji optically align with icons.
        anchors.verticalCenterOffset: slideY - 1
        text: wsCell.name === "" ? wsCell.label
            : wsCell.root.isHorizontal ? wsCell.name.toUpperCase()
            : wsCell.name.charAt(0).toUpperCase()
        color: wsCell.active ? wsCell.root.seal
            : wsCell.tint !== "" ? wsCell.tint : wsCell.root.ink
        opacity: wsCell.active ? 1.0 : 0.75
        font.family: wsCell.name === "" ? wsCell.root.serif : wsCell.root.mono
        font.pixelSize: wsCell.name === "" ? (wsCell.active ? 14 : 12) : (wsCell.active ? 11 : 10)
        font.letterSpacing: wsCell.name === "" ? 0 : 1.2
        font.weight: wsCell.name === "" ? Font.Light : Font.Medium
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Behavior on font.pixelSize { NumberAnimation { duration: 120 } }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: bloom.fire(mouseX, mouseY)
        onClicked: wsCell.activated()
    }
}
