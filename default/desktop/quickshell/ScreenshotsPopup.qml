import QtQuick

// The bar's Screenshots popup: CardWindow chrome around the same
// QuickScreenshotsBody the OmniMenu Screenshots tile shows.
CardWindow {
    id: screenshotsPopup
    required property var root

    theme: root
    revealed: root.screenshotsVisible
    cardWidth: 566
    layerNamespace: "zanken-screenshots"
    title: "SCREENSHOTS"
    footer: "↵ OPEN · C COPY · N/P PAGE · S CAPTURE · ESC CLOSE"

    anchorEdge: root.barEdge
    anchorBarX: root.popupAnchorX
    anchorBarY: root.popupAnchorY

    onDismiss: root.screenshotsVisible = false
    onKeyPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
            root.screenshotsVisible = false;
            event.accepted = true;
        } else if (shotBody.kbdHandle(event)) {
            event.accepted = true;
        }
    }

    QuickScreenshotsBody {
        id: shotBody
        width: parent.width
        root: screenshotsPopup.root
        nav:  screenshotsPopup.root
        embedded: false
        onClose: screenshotsPopup.root.screenshotsVisible = false
    }
}
