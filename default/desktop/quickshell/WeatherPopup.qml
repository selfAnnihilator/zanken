import QtQuick

// The bar's Weather popup: CardWindow chrome around the same
// QuickWeatherBody the OmniMenu Weather tile shows.
CardWindow {
    id: weatherPopup
    required property var root

    theme: root
    revealed: root.weatherVisible
    cardWidth: 380
    layerNamespace: "zanken-weather"
    footer: "R REFRESH · E EDIT PLACE · ESC CLOSE"

    anchorEdge: root.barEdge
    anchorBarX: root.popupAnchorX
    anchorBarY: root.popupAnchorY

    title: "WEATHER"

    onDismiss: root.weatherVisible = false

    onKeyPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
            root.weatherVisible = false;
            event.accepted = true;
        } else if (weatherBody.kbdHandle(event)) {
            event.accepted = true;
        }
    }

    QuickWeatherBody {
        id: weatherBody
        width: parent.width
        root: weatherPopup.root
        nav:  weatherPopup.root
        onClose: weatherPopup.root.weatherVisible = false
    }
}
