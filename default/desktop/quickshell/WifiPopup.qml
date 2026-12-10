import QtQuick

// The bar's Wi-Fi popup: CardWindow chrome around the same QuickWifiBody
// the OmniMenu Wi-Fi tile shows.
CardWindow {
    id: wifiPopup
    required property var root

    theme: root
    revealed: root.wifiVisible
    cardWidth: 400
    layerNamespace: "zanken-wifi"
    footer: "↵ CONNECT · D DISCONNECT · T RADIO · ESC"

    anchorEdge: root.barEdge
    anchorBarX: root.popupAnchorX
    anchorBarY: root.popupAnchorY

    title: "WI-FI"
    subtitle: root.network.wifiRadioOn
        ? (wifiBody.activeNetwork ? "CONNECTED" : "NOT CONNECTED")
        : "RADIO OFF"

    // The body's state, under the names test/check_wifi_live.py reads.
    readonly property alias activeSsid: wifiBody.activeSsid
    readonly property alias activeNetwork: wifiBody.activeNetwork
    readonly property alias knownAvailableNetworks: wifiBody.knownAvailableNetworks
    readonly property alias availableNetworks: wifiBody.availableNetworks
    property alias pendingConnectSsid: wifiBody.pendingConnectSsid
    property alias pendingConnectPassword: wifiBody.pendingConnectPassword

    onDismiss: root.wifiVisible = false
    onRevealedChanged: if (!revealed) wifiBody.pendingConnectSsid = ""

    onKeyPressed: function(event) {
        if (wifiBody.kbdHandle(event)) {
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            root.wifiVisible = false;
            event.accepted = true;
        }
    }

    QuickWifiBody {
        id: wifiBody
        width: parent.width
        root: wifiPopup.root
        nav:  wifiPopup.root
        focusHost: wifiPopup
    }
}
