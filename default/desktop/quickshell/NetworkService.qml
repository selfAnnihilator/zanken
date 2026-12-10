import QtQuick
import Quickshell
import Quickshell.Io

// Network for the bar icon, the Wi-Fi card and OmniMenu's tile: the
// uplink kind and signal for the bar (netProbe), and Wi-Fi state and
// control through nmcli. `nmcli monitor` events refresh it; slower polls
// only cover signal changes and scans while the card is open. Navbar
// creates this as `root.network`.
Item {
    id: network

    required property var nav

    // Wi-Fi signal-bars glyph from a 0-100% strength reading. Same ramp
    // the netProbe uses to drive the bar icon — shared so the Quick
    // panel rows render identical iconography.
    readonly property var _wifiBarsRamp: ["󰤯","󰤟","󰤢","󰤥","󰤨"]
    function wifiBarsGlyph(pct) {
        const idx = pct >= 80 ? 4 : pct >= 60 ? 3 : pct >= 40 ? 2 : pct >= 20 ? 1 : 0;
        return _wifiBarsRamp[idx];
    }

    property string netIcon: "󰤯"
    property string netKind: "none"   // "eth" | "wifi" | "none"
    property string wifiSsid: ""
    property int    wifiSignal: 0

    // Wi-Fi scan state for the Quick panel. `wifiNetworks` is a list of
    // {ssid, signal, security, inUse} sorted desc by signal. Driven by
    // nmcli; updated by NetworkManager events and cached reads while open.
    property var    wifiNetworks: []
    property bool   wifiRadioOn: true
    property bool   wifiScanning: false
    property string _wifiNetworksSer: ""
    property var    wifiKnownSsids: []
    property string wifiConnectingSSID: ""
    property string wifiConnectError: ""
    property bool   wifiDetailsLoading: false
    property var    wifiConnectionDetails: ({ address: "", gateway: "", band: "" })
    property bool   _wifiQuickPending: false
    property bool   _wifiKnownPending: false
    property bool   _wifiDetailsPending: false
    property string wifiDevice: ""

    // NetworkManager-based: detect the wifi device dynamically so
    // multi-radio laptops work. Reads and controls go through nmcli.
    function refreshWifi() {
      network.refreshWifiState();
      network.refreshWifiKnown();
      network.refreshWifiDetails();
      network.requestWifiScan(true);
    }
    function refreshWifiState() {
      if (wifiQuickProbe.running) {
        network._wifiQuickPending = true;
        return;
      }
      network._wifiQuickPending = false;
      wifiQuickProbe.running = true;
    }
    function refreshWifiKnown() {
      if (wifiKnownProbe.running) {
        network._wifiKnownPending = true;
        return;
      }
      network._wifiKnownPending = false;
      wifiKnownProbe.running = true;
    }
    function requestWifiScan(showIndicator) {
      if (wifiScanProbe.running || !network.wifiRadioOn) return;
      network.wifiScanning = showIndicator;
      wifiScanProbe.running = true;
    }
    function refreshWifiDetails() {
        if (wifiDetailsProbe.running) {
          network._wifiDetailsPending = true;
          return;
        }
        network._wifiDetailsPending = false;
        network.wifiDetailsLoading = true;
        wifiDetailsProbe.running = true;
    }
    // nmcli escapes both colons and backslashes. A '%' placeholder corrupts
    // real SSIDs containing percent signs; split before unescaping instead.
    function splitWifiFields(line) {
      const fields = [];
      let field = "";
      let escaped = false;
      for (const ch of line) {
        if (escaped) { field += ch; escaped = false; }
        else if (ch === "\\") escaped = true;
        else if (ch === ":") { fields.push(field); field = ""; }
        else field += ch;
      }
      if (escaped) field += "\\";
      fields.push(field);
      return fields;
    }
    function parseWifiNetworks(scanText) {
        const lines = scanText.split("\n").filter(s => s.length > 0);
        let radioOn = false;
        const networks = [];
        for (const line of lines) {
            if (line.startsWith("RADIO|")) {
                radioOn = line.slice(6) === "on";
                continue;
            }
            const f = network.splitWifiFields(line);
            if (f.length < 4 || !f[1]) continue;
            const candidate = {
                inUse: f[0] === "*",
                ssid: f[1],
                signal: Math.max(0, Math.min(100, parseInt(f[3]) || 0)),
                security: f[2]
            };
            const existingIndex = networks.findIndex(n => n.ssid === candidate.ssid);
            if (existingIndex < 0) {
                networks.push(candidate);
                continue;
            }
            const existing = networks[existingIndex];
            if ((candidate.inUse && !existing.inUse)
                || (candidate.inUse === existing.inUse && candidate.signal > existing.signal)) {
                networks[existingIndex] = candidate;
            }
        }
        networks.sort((a, b) => (b.inUse - a.inUse) || (b.signal - a.signal));
        return { radioOn: radioOn, networks: networks };
    }
    function connectWifi(ssid, passphrase) {
        if (!ssid || wifiConnectProc.running) return;
        wifiConnectErrorTimer.stop();
        network.wifiConnectingSSID = ssid;
        network.wifiConnectError = "";
        const command = ["nmcli", "--wait", "25", "device", "wifi", "connect", ssid];
        if (network.wifiDevice) command.push("ifname", network.wifiDevice);
        if (passphrase && passphrase.length > 0) {
            command.push("password", passphrase);
        }
        wifiConnectProc.command = command;
        wifiConnectProc.running = true;
    }
    function disconnectWifi() {
      if (!network.wifiDevice || wifiControlProc.running || wifiConnectProc.running) return;
      wifiControlProc.command = ["nmcli", "--wait", "10", "device", "disconnect", network.wifiDevice];
      wifiControlProc.running = true;
    }
    function toggleWifiRadio() {
      if (wifiControlProc.running) return;
      wifiControlProc.command = ["nmcli", "radio", "wifi", network.wifiRadioOn ? "off" : "on"];
      wifiControlProc.running = true;
    }
    function forgetWifi(ssid) {
      if (!ssid || wifiForgetProc.running) return;
      const profiles = network._wifiProfiles.filter(p => p.ssid === ssid);
      if (!profiles.length) return;
      wifiForgetProc.command = ["nmcli", "connection", "delete"].concat(profiles.map(p => p.uuid));
      wifiForgetProc.running = true;
    }
    Timer {
        id: wifiPostConnectTimer
        interval: 250
        repeat: false
        onTriggered: {
            network.refreshWifiState();
            network.refreshWifiKnown();
            network.refreshWifiDetails();
        }
    }
    Process {
        id: wifiConnectProc
        running: false
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: (code, status) => {
          network.wifiConnectError = code === 0 && status === 0 ? "" : network.wifiConnectingSSID;
          network.wifiConnectingSSID = "";
          if (network.wifiConnectError) wifiConnectErrorTimer.restart();
          network.refreshWifiState();
          network.refreshWifiKnown();
          network.refreshWifiDetails();
          wifiPostConnectTimer.restart();
        }
    }
    Process {
        id: wifiForgetProc
        running: false
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: {
          network.refreshWifiKnown();
          network.refreshWifiState();
        }
    }
    Process {
      id: wifiControlProc
      stdout: StdioCollector {}
      stderr: StdioCollector {}
      onExited: {
        network.refreshWifiState();
        network.refreshWifiDetails();
        wifiPostConnectTimer.restart();
      }
    }
    Timer {
        id: wifiConnectErrorTimer
        interval: 3000
        repeat: false
        onTriggered: { network.wifiConnectError = ""; }
    }

    // ---------- Network status ----------
    Process {
        id: netProbe
        running: false
        command: ["bash", "-c",
            "type=none; "
            + "if ip -o addr show | grep -qE '^[0-9]+: (en|eth)[^ ]*.*inet '; then type=eth; fi; "
            + "if [ \"$type\" = none ]; then "
            + "  for w in $(iw dev 2>/dev/null | awk '/Interface/{print $2}'); do "
            + "    link=$(iw dev \"$w\" link 2>/dev/null); "
            + "    dbm=$(printf '%s\\n' \"$link\" | awk '/signal:/{print $2}'); "
            + "    if [ -n \"$dbm\" ]; then "
            + "      pct=$((2 * (dbm + 100))); "
            + "      [ $pct -lt 0 ] && pct=0; "
            + "      [ $pct -gt 100 ] && pct=100; "
            + "      ssid=$(printf '%s\\n' \"$link\" | sed -n 's/^[[:space:]]*SSID: //p'); "
            + "      type=\"wifi:$pct:$ssid\"; break; "
            + "    fi; "
            + "  done; "
            + "fi; printf '%s' \"$type\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = this.text.trim();
                if (t === "eth") {
                    network.netIcon = "󰀂"; network.netKind = "eth";
                } else if (t.startsWith("wifi:")) {
                    // Split on the first two colons: signal pct, then SSID
                    // (which may itself contain colons, so a naive split
                    // would truncate networks like "Foo:Bar").
                    const rest = t.slice(5);
                    const c = rest.indexOf(":");
                    const sig = parseInt(c < 0 ? rest : rest.slice(0, c)) || 0;
                    const ssid = c < 0 ? "" : rest.slice(c + 1);
                    network.netIcon = network.wifiBarsGlyph(sig); network.netKind = "wifi";
                } else {
                    network.netIcon = "󰤮"; network.netKind = "none";
                }
            }
        }
    }
    // Connects, disconnects and roaming arrive as `nmcli monitor` events
    // (wifiEventTimer below re-runs this probe), so the timer only has to
    // keep the signal-strength bars fresh.
    Timer { interval: 10000; running: network.nav.modules.network; repeat: true; triggeredOnStart: true
        onTriggered: { netProbe.running = false; netProbe.running = true; } }

    // ---------- Wi-Fi live-refresh timer ----------
    // Events update cached state immediately. Polling covers signal changes
    // and missed events; active scans are slower and only run while open.
    Process {
      id: wifiWatcher
      running: true
      command: ["nmcli", "monitor"]
      environment: ({ LC_ALL: "C" })
      stdout: SplitParser {
        onRead: line => {
          if (line.length && !wifiEventTimer.running) wifiEventTimer.start();
        }
      }
      onExited: wifiWatcherRetry.restart()
    }
    Timer {
      id: wifiWatcherRetry
      interval: 1000
      onTriggered: {
        wifiWatcher.running = true;
        network.refreshWifiState();
        network.refreshWifiKnown();
      }
    }
    Timer {
      id: wifiEventTimer
      interval: 120
      onTriggered: {
        network.refreshWifiState();
        network.refreshWifiKnown();
        if (network.nav.wifiVisible) network.refreshWifiDetails();
        if (network.nav.modules.network) { netProbe.running = false; netProbe.running = true; }
      }
    }
    Timer {
      interval: 3000
      repeat: true
      running: network.nav.wifiVisible
      onTriggered: {
        network.refreshWifiState();
        network.refreshWifiDetails();
      }
    }
    Timer {
      interval: 15000
      repeat: true
      running: network.nav.wifiVisible
      onTriggered: network.requestWifiScan(false)
    }

    // ---------- Wi-Fi active-link diagnostics ----------
    // Use the same device as the cached snapshot, including on multi-radio
    // systems. Ignore a late diagnostics result after disconnection.
    Process {
        id: wifiDetailsProbe
        running: false
        command: ["bash", "-c",
            "DEV=$1; [[ -n $DEV ]] || exit 0;"
            + " address=$(ip -o -4 addr show dev \"$DEV\" 2>/dev/null | awk '{print $4; exit}' | cut -d/ -f1);"
            + " gateway=$(ip route show default dev \"$DEV\" 2>/dev/null | awk '{print $3; exit}');"
            + " freq=$(iw dev \"$DEV\" link 2>/dev/null | awk '/freq:/{print $2; exit}');"
            + " band=\"\";"
            + " if [[ -n $freq ]]; then"
            + "   if (( freq >= 5925 )); then band=\"6 GHz\";"
            + "   elif (( freq >= 4900 )); then band=\"5 GHz\";"
            + "   else band=\"2.4 GHz\"; fi;"
            + " fi;"
            + " printf '%s\\t%s\\t%s\\n' \"$address\" \"$gateway\" \"$band\"",
            "wifi-details", network.wifiDevice ]
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = network.wifiRadioOn && network.wifiSsid
                  ? this.text.replace(/\n$/, "").split("\t") : [];
                network.wifiConnectionDetails = ({
                    address: fields[0] || "",
                    gateway: fields[1] || "",
                    band: fields[2] || ""
                });
                network.wifiDetailsLoading = false;
            }
        }
        onExited: {
          network.wifiDetailsLoading = false;
          if (network._wifiDetailsPending) network.refreshWifiDetails();
        }
    }

    // ---------- Wi-Fi scan probe ----------
    // A rescan requests discovery; completion does not mean AP results are
    // ready. Only the quick probe publishes snapshots, avoiding older scan
    // output overwriting a newer connection or radio state.
    Process {
        id: wifiScanProbe
        running: false
        command: ["nmcli", "--wait", "10", "device", "wifi", "rescan"].concat(
          network.wifiDevice ? ["ifname", network.wifiDevice] : [])
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: {
          network.wifiScanning = false;
          network.refreshWifiState();
          wifiPostConnectTimer.restart();
        }
    }

    // ---------- Wi-Fi quick-read probe ----------
    // Explicit --rescan no: the default 'auto' can block on a scan. A queued
    // read follows an in-flight read rather than killing/restarting it.
    Process {
        id: wifiQuickProbe
        running: false
        environment: ({ LC_ALL: "C" })
        command: ["bash", "-c",
          "radio=$(nmcli -t radio wifi) || exit $?;"
          + " if [[ $radio != \"enabled\" ]]; then echo 'RADIO|off'; exit 0; fi;"
          + " devices=$(nmcli -t -f DEVICE,TYPE,STATE device) || exit $?;"
          + " DEV=$(printf '%s\\n' \"$devices\" | awk -F: '$2==\"wifi\" {if(!first)first=$1; if($3==\"connected\"){print $1; found=1; exit}} END{if(!found)print first}');"
          + " echo 'RADIO|on'; printf 'DEVICE|%s\\n' \"$DEV\";"
          + " [[ -n $DEV ]] || exit 0;"
          + " nmcli -t -f IN-USE,SSID,SECURITY,SIGNAL device wifi list ifname \"$DEV\" --rescan no"]
        stdout: StdioCollector { id: wifiQuickOut }
        stderr: StdioCollector {}
        onExited: (code, status) => {
          if (code === 0 && status === 0) {
            const scan = network.parseWifiNetworks(wifiQuickOut.text);
            network.wifiRadioOn = scan.radioOn;
            const deviceLine = wifiQuickOut.text.split("\n").find(s => s.startsWith("DEVICE|"));
            network.wifiDevice = deviceLine ? deviceLine.slice(7) : "";
            const ser = JSON.stringify(scan.networks);
            if (ser !== network._wifiNetworksSer) {
              network._wifiNetworksSer = ser;
              network.wifiNetworks = scan.networks;
            }
            const active = scan.networks.find(n => n.inUse);
            const nextSsid = active ? active.ssid : "";
            const changed = network.wifiSsid !== nextSsid;
            network.wifiSsid = nextSsid;
            network.wifiSignal = active ? active.signal : 0;
            if (!nextSsid) network.wifiConnectionDetails = ({address: "", gateway: "", band: ""});
            else if (changed) network.refreshWifiDetails();
          }
          if (network._wifiQuickPending) network.refreshWifiState();
        }
    }

    // ---------- Wi-Fi known-networks probe ----------
    // Connection names need not match SSIDs. Keep UUIDs for reliable deletion
    // and read the actual SSID (without credentials) from each Wi-Fi profile.
    property var _wifiProfiles: []
    Process {
        id: wifiKnownProbe
        running: false
        command: ["bash", "-c",
          "profiles=$(nmcli -t -f UUID,TYPE connection show) || exit $?;"
          + " while IFS=: read -r uuid type; do"
          + "   [[ $type == \"802-11-wireless\" ]] || continue;"
          + "   ssid=$(nmcli -g 802-11-wireless.ssid connection show uuid \"$uuid\") || exit $?;"
          + "   printf '%s:%s\\n' \"$uuid\" \"$ssid\";"
          + " done <<< \"$profiles\""]
        stdout: StdioCollector { id: wifiKnownOut }
        stderr: StdioCollector {}
        onExited: (code, status) => {
          if (code === 0 && status === 0) {
            network._wifiProfiles = wifiKnownOut.text.split("\n").filter(Boolean).map(line => {
              const f = network.splitWifiFields(line);
              return {uuid: f[0], ssid: f[1] || ""};
            }).filter(p => p.ssid.length > 0);
            const known = [...new Set(network._wifiProfiles.map(p => p.ssid))];
            if (JSON.stringify(known) !== JSON.stringify(network.wifiKnownSsids)) network.wifiKnownSsids = known;
          }
          if (network._wifiKnownPending) network.refreshWifiKnown();
        }
    }
    Timer {
        id: wifiKnownRefreshTimer
        interval: 30000
        repeat: true
        running: network.nav.modules.network
        onTriggered: network.refreshWifiKnown()
    }
}
