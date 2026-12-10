import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

// Bluetooth for the bar icon, the Bluetooth card and OmniMenu's tile.
// Power and the connected count come live from BlueZ (Quickshell.Bluetooth);
// the card's device list and pair/connect/scan go through bluetoothctl.
// Navbar creates this as `root.bluetooth`.
Item {
    id: bt

    required property var nav

    property string btIcon:  "󰂲"
    property bool   btPowered: false
    property int    btCount: 0
    // Bluetooth device list for the Quick panel. Each entry:
    // { mac, name, connected, paired, trusted }.
    property var    btDevices: []
    property bool   btScanning: false
    property string _btDevicesSer: ""
    property string btPairingMac: ""
    property string btPairError: ""

    function refreshBluetooth() {
        if (btDevicesProbe.running) return;
        btDevicesProbe.running = false;
        btDevicesProbe.running = true;
    }
    // bluez-tools path (zanken ships bt-adapter / bt-device, not the
    // bluetoothctl utility). Same semantics as before, different CLI.
    function btConnect(mac) {
        if (!mac) return;
        bt.nav.run("bluetoothctl connect " + mac);
        btPostActionTimer.restart();
    }
    function btPairAndConnect(mac) {
        if (!/^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$/.test(mac)) return;
        if (bt.btPairingMac !== "") return;
        bt.btPairingMac = mac;
        bt.btPairError = "";
        btPairConnectProc.command = ["bash", "-lc",
            "bluetoothctl pair " + mac + " && bluetoothctl connect " + mac];
        btPairConnectProc.running = false;
        btPairConnectProc.running = true;
    }
    function btDisconnect(mac) {
        if (!mac) return;
        bt.nav.run("bluetoothctl disconnect " + mac);
        btPostActionTimer.restart();
    }
    function btTogglePower() {
        bt.btPowered = !bt.btPowered;
        bt.nav.run("bluetoothctl power " + (bt.btPowered ? "on" : "off"));
        btPostActionTimer.restart();
    }
    function btToggleScan() {
        bt.btScanning = !bt.btScanning;
        if (bt.btScanning) {
            bt.nav.run("setsid -f bluetoothctl --timeout 15 scan on >/dev/null 2>&1");
            btScanStopTimer.restart();
        } else {
            bt.nav.run("bluetoothctl scan off");
            btScanStopTimer.stop();
        }
        btPostActionTimer.restart();
    }
    Timer {
        id: btPostActionTimer
        interval: 600
        repeat: false
        onTriggered: bt.refreshBluetooth()
    }
    Timer {
        // Clear the "scanning" flag once the bluetoothctl --timeout expires.
        id: btScanStopTimer
        interval: 15000
        repeat: false
        onTriggered: bt.btScanning = false
    }
    Timer {
        id: btPairErrorTimer
        interval: 3000
        repeat: false
        onTriggered: bt.btPairError = ""
    }
    Process {
        id: btPairConnectProc
        running: false
        command: ["true"]
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: function(code) {
            const mac = bt.btPairingMac;
            bt.btPairingMac = "";
            if (code !== 0 && mac !== "") {
                bt.btPairError = mac;
                btPairErrorTimer.restart();
            }
            btPostActionTimer.restart();
        }
    }

    // ---------- Bluetooth status ----------
    // Live from BlueZ over D-Bus (Quickshell.Bluetooth): power and the
    // number of connected devices update the moment they change. This
    // replaced a 5 s bash + bluetoothctl + awk poll, and the count now
    // follows connections made outside the popup too. The popup's device
    // list still comes from btDevicesProbe, on demand.
    readonly property string _btLive: {
        const a = Bluetooth.defaultAdapter;
        if (!a || !a.enabled) return "off";
        return "on:" + Bluetooth.devices.values.filter(d => d.connected).length;
    }
    on_BtLiveChanged: bt._syncBluetooth()
    Component.onCompleted: bt._syncBluetooth()
    function _syncBluetooth() {
        const powered = bt._btLive !== "off";
        const count = powered ? parseInt(bt._btLive.slice(3)) : 0;
        if (bt.btPowered !== powered) bt.btPowered = powered;
        if (bt.btCount !== count) bt.btCount = count;
        const icon = !powered ? "󰂲" : count > 0 ? "󰂱" : bt.nav.icoBtOn;
        if (bt.btIcon !== icon) bt.btIcon = icon;
    }

    // ---------- Bluetooth device probe ----------
    // Walks every paired/known device through `bt-device --info` to pull
    // its name + connected/paired/trusted flags. Cheap at the few-devices-
    // per-machine scale; the `bt-device -l` output is "Name (MAC)" lines
    // with a leading "Added devices:" header that tail strips.
    Process {
        id: btDevicesProbe
        running: false
        command: ["bash", "-c",
            "bluetoothctl devices 2>/dev/null | while IFS= read -r line; do"
            + "   mac=$(printf '%s' \"$line\" | awk '{print $2}');"
            + "   [ -z \"$mac\" ] && continue;"
            + "   info=$(bluetoothctl info \"$mac\" 2>/dev/null);"
            + "   [ -z \"$info\" ] && continue;"
            + "   name=$(printf '%s' \"$info\" | awk -F': ' '/Name:/{print $2; exit}' | sed 's/[[:space:]]*$//');"
            + "   conn=$(printf '%s' \"$info\" | awk '/Connected: yes/{print 1; exit}');"
            + "   paired=$(printf '%s' \"$info\" | awk '/Paired: yes/{print 1; exit}');"
            + "   trusted=$(printf '%s' \"$info\" | awk '/Trusted: yes/{print 1; exit}');"
            + "   printf '%s\\t%s\\t%s\\t%s\\t%s\\n' \"$mac\" \"${name:-$mac}\" \"${conn:-0}\" \"${paired:-0}\" \"${trusted:-0}\";"
            + " done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(s => s.length > 0);
                const devs = lines.map(line => {
                    const f = line.split("\t");
                    return {
                        mac:       f[0] || "",
                        name:      (f[1] || "").trim() || (f[0] || ""),
                        connected: f[2] === "1",
                        paired:    f[3] === "1",
                        trusted:   f[4] === "1"
                    };
                });
                // Connected first, then paired, then everything else.
                devs.sort((a, b) =>
                    (b.connected - a.connected)
                    || (b.paired - a.paired)
                    || a.name.localeCompare(b.name));
                // Equality guard so the Quick panel's Repeater doesn't
                // re-evaluate every refresh when nothing has changed.
                const serialised = JSON.stringify(devs);
                if (serialised === bt._btDevicesSer) return;
                bt._btDevicesSer = serialised;
                bt.btDevices = devs;
                const connCount = devs.filter(d => d.connected).length;
                if (bt.btCount !== connCount) bt.btCount = connCount;
            }
        }
    }
}
