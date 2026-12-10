import QtQuick

// The bar's Bluetooth popup: CardWindow chrome around the same
// QuickBluetoothBody the OmniMenu Bluetooth tile shows.
CardWindow {
    id: btPopup
    required property var root

    theme: root
    revealed: root.bluetoothVisible
    cardWidth: 400
    layerNamespace: "zanken-bluetooth"
    footer: "↵ ACTION · T POWER · S SCAN · ESC CLOSE"

    anchorEdge: root.barEdge
    anchorBarX: root.popupAnchorX
    anchorBarY: root.popupAnchorY

    title: "BLUETOOTH"
    subtitle: !root.bluetooth.btPowered ? "OFF"
            : root.bluetooth.btScanning ? "SCANNING"
            : root.bluetooth.btCount > 0 ? "CONNECTED"
            : "READY"

    onDismiss: root.bluetoothVisible = false
    onRevealedChanged: if (revealed) btBody.refresh()

    onKeyPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            root.bluetoothVisible = false;
            event.accepted = true;
        } else if (btBody.kbdHandle(event)) {
            event.accepted = true;
        }
    }

    QuickBluetoothBody {
        id: btBody
        width: parent.width
        root: btPopup.root
        nav:  btPopup.root
    }
}
