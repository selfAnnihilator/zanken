import QtQuick

// The bar's Display popup: CardWindow chrome around the same
// QuickDisplayBody the OmniMenu Display tile shows.
CardWindow {
    id: displayPopup
    required property var root

    theme: root
    revealed: root.displayVisible
    cardWidth: 480
    layerNamespace: "zanken-display"
    footer: "←→ ADJUST · 1-4 PRESET · B BLANK · E EDIT · ESC"

    anchorEdge: root.barEdge
    anchorBarX: root.popupAnchorX
    anchorBarY: root.popupAnchorY

    title: "DISPLAY"
    subtitle: Math.round(root.display.warmthK) + "K  ·  BR " + root.display.brightnessPct
              + "  ·  γ " + Math.round(root.display.gammaPct)
              + "  ·  " + root.display.monitorRate.toFixed(0) + "HZ"

    headerRight: CalendarChevron {
        root: displayPopup.root
        text: displayPopup.root.icoRefresh
        restColor: displayPopup.root.inkDeep
        font.pixelSize: 22
        onTriggered: displayPopup.root.display.resetDisplay()
    }

    onDismiss: root.displayVisible = false
    onKeyPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
            root.displayVisible = false;
            event.accepted = true;
        } else if (displayBody.kbdHandle(event)) {
            event.accepted = true;
        }
    }

    QuickDisplayBody {
        id: displayBody
        width: parent.width
        root: displayPopup.root
        nav:  displayPopup.root
        showSummary: false
        onClose: displayPopup.root.displayVisible = false
    }
}
