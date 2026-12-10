import QtQuick

// The bar's Videos popup: CardWindow chrome around the same
// QuickVideosBody the OmniMenu Videos tile shows.
CardWindow {
    id: videosPopup
    required property var root

    theme: root
    revealed: root.videosVisible
    cardWidth: 566
    layerNamespace: "zanken-videos"
    title: "VIDEOS"
    footer: "↵ OPEN · C COPY · ⇧C BYTES · DRAG TO APP · F FOLDER · ESC"

    anchorEdge: root.barEdge
    anchorBarX: root.popupAnchorX
    anchorBarY: root.popupAnchorY

    onDismiss: root.videosVisible = false
    onKeyPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
            root.videosVisible = false;
            event.accepted = true;
        } else if (vidBody.kbdHandle(event)) {
            event.accepted = true;
        }
    }

    QuickVideosBody {
        id: vidBody
        width: parent.width
        root: videosPopup.root
        nav:  videosPopup.root
        embedded: false
        onClose: videosPopup.root.videosVisible = false
    }
}
