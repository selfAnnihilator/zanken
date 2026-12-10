import QtQuick
import QtCore
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.SystemTray

// Zanken top bar. Owns the per-bar state, probes, and IPC; per-feature
// surfaces (Bar, *Popup, TooltipOverlay) and widgets (Module, Workspace,
// Bloom, …) read from `root` via `root: root` injection. Palette comes
// from the shared Theme; colours are re-exposed on root so sibling files
// keep their `root.paper` bindings.
Item {
    id: root

    required property var theme

    readonly property color paper:   theme.paper
    readonly property color ink:     theme.ink
    readonly property color inkDeep: theme.inkDeep
    readonly property color sumi:    theme.inkDeep
    readonly property color indigo:  theme.indigo
    readonly property color seal:    theme.seal
    readonly property color bg:      theme.bg
    readonly property color fg:      theme.fg
    readonly property color muted:   theme.muted
    readonly property color accent:  theme.accent
    readonly property color warn:    theme.warn
    readonly property color sep:     theme.sep
    readonly property color rowHi:   theme.rowHi
    readonly property color rowSel:  theme.rowSel
    readonly property color statusOk:   theme.statusOk
    readonly property color statusWarn: theme.statusWarn
    readonly property color statusErr:  theme.statusErr

    readonly property string serif: theme.serif
    readonly property string mono:  theme.mono

    readonly property int  cornerRadius: theme.cornerRadius
    readonly property bool round:        theme.round

    // Wired in desktop/shell.qml to the sibling OmniMenu's toggle().
    signal paletteToggleRequested()
    signal paletteOpenCategoryRequested(string cat)
    signal paletteOpenQuickTileRequested(string key)

    // Kanji numerals 〇 一 二 ... 十.
    readonly property var kanjiNum: ["〇","一","二","三","四","五","六","七","八","九","十"]
    function indexKanji(n) { return n >= 0 && n <= 10 ? kanjiNum[n] : String(n); }

    // BMP Private Use Area icons; written via fromCodePoint so the source
    // stays ASCII-safe.
    readonly property string icoZanken: "斬"
    readonly property string icoBtOn:    String.fromCodePoint(0xf294)
    readonly property string icoVol1:    String.fromCodePoint(0xf026)
    readonly property string icoVol2:    String.fromCodePoint(0xf027)
    readonly property string icoVol3:    String.fromCodePoint(0xf028)
    readonly property string icoMute:    String.fromCodePoint(0xeee8)
    readonly property string icoMicOn:  String.fromCodePoint(0xf130)    // fa-microphone
    readonly property string icoMicOff: String.fromCodePoint(0xf131)    // fa-microphone-slash
    readonly property string icoCamera:  String.fromCodePoint(0xf0100)
    readonly property string icoRefresh: String.fromCodePoint(0xf0450)
    readonly property string icoDisplay: String.fromCodePoint(0xf0379)
    readonly property string icoPower:   String.fromCodePoint(0xf0425)
    readonly property string icoAether:  String.fromCodePoint(0xf03d8)
    readonly property string icoFilm:    String.fromCodePoint(0xf0231)
    readonly property string icoSearch:  String.fromCodePoint(0xf0349)
    readonly property string icoUpdate:  String.fromCodePoint(0xf021)
    readonly property string icoPlug:    String.fromCodePoint(0xf06a5)
    readonly property string icoCharging: String.fromCodePoint(0xf0084)
    readonly property string icoMusic:   String.fromCodePoint(0xf001)
    readonly property string icoPause:   String.fromCodePoint(0xf04c)
    readonly property string icoPlay:    String.fromCodePoint(0xf04b)
    readonly property string icoStop:    String.fromCodePoint(0xf04d)
    readonly property string icoPrev:    String.fromCodePoint(0xf04a)
    readonly property string icoNext:    String.fromCodePoint(0xf04e)
    readonly property string icoRepeat:  String.fromCodePoint(0xf01e)
    readonly property string icoShuffle: String.fromCodePoint(0xf074)
    readonly property string icoCoffee:  String.fromCodePoint(0xf0f4)

    readonly property int barHeight: 26

    // ---------- Edge ----------
    // Drives bar anchors, internal Row/Column flow, and where the toggle
    // arrow points.
    property string barEdge: "top"
    readonly property bool isHorizontal: barEdge === "top" || barEdge === "bottom"
    // The rounded horizontal bar includes outer and inner air around its
    // 26px content row. Popup overlays must exclude the whole surface so a
    // second bar click reaches the original trigger instead of dismissing
    // against the overlay first.
    readonly property int barSurfaceThickness: barHeight + (round && isHorizontal ? 15 : 0)

    function cycleBarEdge() {
        const edges = ["top", "right", "bottom", "left"];
        root.barEdge = edges[(edges.indexOf(root.barEdge) + 1) % 4];
    }

    function edgeArrow() {
        return ({top: "↑", right: "→", bottom: "↓", left: "←"})[root.barEdge] || "?";
    }

    // ---------- Tooltips ----------
    // A single overlay panel reads these and renders the label near the
    // hovered icon. Positions are bar-window-local; the overlay translates
    // them into its own (full-screen) coordinate space based on barEdge.
    property string tooltipText: ""
    property real   tooltipBarX: 0
    property real   tooltipBarY: 0
    property bool   tooltipShown: false

    function showTooltip(text, x, y) {
        if (!text) return;
        root.tooltipText  = text;
        root.tooltipBarX  = x;
        root.tooltipBarY  = y;
        root.tooltipShown = true;
    }

    function hideTooltip(text) {
        // Guard against a late-fired hide from a module the cursor has
        // already left for another tooltip-bearing module.
        if (!text || root.tooltipText === text) root.tooltipShown = false;
    }

    // ---------- Popup anchor ----------
    // Bar-window-local coordinates, the same coordinate space the tooltip
    // overlay consumes — both surfaces are full-edge PanelWindows so the
    // bar-local point translates 1:1.
    property real popupAnchorX: 0
    property real popupAnchorY: 0

    // Bar registers its trigger Items here so openCalendar/Weather/Display
    // can re-anchor on every open — including IPC opens from OmniMenu that
    // don't go through a click handler.
    property Item calendarAnchorItem:   null
    property Item weatherAnchorItem:   null
    property Item displayAnchorItem:   null
    property Item cardsAnchorItem:     null
    property Item wifiAnchorItem:      null
    property Item bluetoothAnchorItem: null
    property Item audioAnchorItem:    null
    property Item microphoneAnchorItem: null
    property Item musicAnchorItem:    null
    property Item batteryAnchorItem:  null

    property bool wifiVisible:      false
    property bool bluetoothVisible: false
    property bool audioVisible:     false
    property bool audioInputVisible: false
    property bool musicVisible:     false
    property bool batteryVisible:   false
    property bool notificationsVisible: false
    property Item notificationAnchorItem: null
    property bool doNotDisturb: false

    property bool clipboardVisible: false
    property Item clipboardAnchorItem: null

    property bool trayVisible: false
    property Item trayAnchorItem: null
    readonly property int trayItemCount: (SystemTray.items ? SystemTray.items.values.length : 0) + (root.vpnStatus.backgroundActive && !root.vpnStatus.nativeTray ? 1 : 0)

    property bool powerVisible: false

    // Feature switches from ~/.config/zanken/shell.json (see Modules.qml).
    Modules { id: modulesObj }
    readonly property var modules: modulesObj

    // ---------- Usage logging (opt-in: `zanken usage on`)
    // While the session's BASH_ENV points at Zanken's usage hook, each popup
    // open (and OmniMenu use, via logUse) is appended to the same local log
    // the hook writes, as "popup:<name>" or "omni:<title>". Entries are queued and flushed in one write so opening
    // popups never spawns a process per click.
    readonly property bool usageLogging: (Quickshell.env("BASH_ENV") || "").endsWith("/usage-hook")
    property var usageQueue: []
    function logUse(name) {
        if (!root.usageLogging) return;
        root.usageQueue.push(Math.floor(Date.now() / 1000) + "\t" + String(name).replace(/[\t\n]/g, " ") + "\ttop");
        usageFlush.restart();
    }
    Timer {
        id: usageFlush
        interval: 5000
        onTriggered: {
            if (usageWriter.running || root.usageQueue.length === 0) { if (root.usageQueue.length) restart(); return; }
            const lines = root.usageQueue.join("\n") + "\n";
            root.usageQueue = [];
            const dir = (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/zanken";
            usageWriter.command = ["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" >> "$1/usage.log"', "sh", dir, lines];
            usageWriter.running = true;
        }
    }
    Process { id: usageWriter }
    onWifiVisibleChanged: if (wifiVisible) { if (!modules.network) wifiVisible = false; else logUse("popup:wifi"); }
    onBluetoothVisibleChanged: if (bluetoothVisible) { if (!modules.bluetooth) bluetoothVisible = false; else logUse("popup:bluetooth"); }
    onAudioVisibleChanged: if (audioVisible) { if (!modules.audio) audioVisible = false; else logUse("popup:audio"); }
    onAudioInputVisibleChanged: if (audioInputVisible) { if (!modules.microphone) audioInputVisible = false; else logUse("popup:audio-input"); }
    onMusicVisibleChanged: if (musicVisible) { if (!modules.music) musicVisible = false; else logUse("popup:music"); }
    onBatteryVisibleChanged: if (batteryVisible) { if (!modules.battery) batteryVisible = false; else logUse("popup:battery"); }
    onNotificationsVisibleChanged: if (notificationsVisible) { if (!modules.notifications) notificationsVisible = false; else logUse("popup:notifications"); }
    onClipboardVisibleChanged: if (clipboardVisible) { if (!modules.clipboard) clipboardVisible = false; else logUse("popup:clipboard"); }
    onTrayVisibleChanged: if (trayVisible) { if (!modules.tray) trayVisible = false; else logUse("popup:tray"); }
    onPowerVisibleChanged: if (powerVisible) { if (!modules.power) powerVisible = false; else logUse("popup:power"); }
    onCardsVisibleChanged: if (cardsVisible) logUse("popup:cards");
    onSystemVisibleChanged: if (systemVisible) { if (!modules.system) systemVisible = false; else logUse("popup:system"); }
    onScreenshotsVisibleChanged: if (screenshotsVisible) { if (!modules.screenshots) screenshotsVisible = false; else logUse("popup:screenshots"); }
    onVideosVisibleChanged: if (videosVisible) { if (!modules.videos) videosVisible = false; else logUse("popup:videos"); }
    onAetherVisibleChanged: if (aetherVisible) { if (!modules.aether) aetherVisible = false; else logUse("popup:aether"); }
    onCalendarVisibleChanged: if (calendarVisible) { if (!modules.calendar) calendarVisible = false; else logUse("popup:calendar"); }
    onDisplayVisibleChanged: if (displayVisible) { if (!modules.display) displayVisible = false; else logUse("popup:display"); }
    onWeatherVisibleChanged: if (weatherVisible) { if (!modules.weather) weatherVisible = false; else logUse("popup:weather"); }

    property bool systemVisible: false

    // ---------- Cards list (the bar logo) ----------
    // Every card the bar has no icon of its own for, in one menu under the
    // logo. `keys` mirrors the niri binds in default/desktop/niri/config.kdl.
    property bool cardsVisible: false
    readonly property var hiddenCards: [
        { module: "system",      glyph: "󰋊", label: "SYSTEM",      sub: "CPU · memory · disk · uptime", keys: "",            open: "openSystem" },
        { module: "display",     glyph: "󰍹", label: "DISPLAY",     sub: "warmth · brightness · gamma",  keys: "SUPER ALT B", open: "openDisplay" },
        { module: "screenshots", glyph: "󰄀", label: "SCREENSHOTS", sub: "recent captures",              keys: "SUPER ALT I", open: "openScreenshots" },
        { module: "videos",      glyph: "󰟞", label: "VIDEOS",      sub: "recent recordings",            keys: "SUPER ALT M", open: "openVideos" },
        { module: "power",       glyph: "󰐥", label: "POWER",       sub: "lock · suspend · reboot · off", keys: "SUPER ESC",  open: "openPower" },
        { module: "aether",      glyph: "󰏘", label: "AETHER",      sub: "palettes · wallhaven",         keys: "",            open: "openAether" }
    ]
    readonly property var visibleCards: hiddenCards.filter(c => root.modules[c.module] !== false)
    function openCards() {
        root.closeAllCards();
        if (root.cardsAnchorItem) root.anchorPopupTo(root.cardsAnchorItem);
        root.cardsVisible = true;
    }
    // Opens a listed card where the list was: the anchor stays on the logo.
    function openCard(card) {
        root.cardsVisible = false;
        if (card && typeof root[card.open] === "function") root[card.open]();
    }
    property string sysHostname: ""
    property string sysOs:       ""
    property string sysKernel:   ""
    property string sysUptime:   ""
    property int    diskVal:     0

    Process {
        running: true
        command: ["pkill", "-x", "mako"]
    }

    NotificationServer {
        id: notifServer
        keepOnReload: true
        actionsSupported: true
        inlineReplySupported: true
        bodyMarkupSupported: false
        onNotification: function(n) {
            n.tracked = true;
            // Keep the Repeater model independent from the lifetime of the
            // Quickshell Notification QObject. Senders can replace or close a
            // notification at any time, which turns direct QObject entries
            // into null while their delegates are still being regenerated.
            const item = {
                appName: n.appName,
                summary: n.summary,
                body: n.body,
                time: Date.now(),
                expireTimeout: n.expireTimeout,
                toastId: ++root.nextToastId,
                notif: n
            };
            root.cardItems = root.cardItems.concat([item]);
            root.saveNotifications();
            if (!root.doNotDisturb)
                root.toastItems = root.toastItems.concat([item]);
        }
    }

    FileView {
        id: notifStore
        path: root.notifStorePath
        blockLoading: true
    }

    FileView {
        id: barStateStore
        path: StandardPaths.writableLocation(StandardPaths.CacheLocation) + "/qs-bar-state.json"
        blockLoading: true
    }

    FileView {
        id: idleStateStore
        path: StandardPaths.writableLocation(StandardPaths.RuntimeLocation) + "/qs-idle-inhibit"
        blockLoading: true
    }

    ClipboardHistory { id: clipboardHistory }

    readonly property string notifStorePath: StandardPaths.writableLocation(StandardPaths.CacheLocation) + "/qs-notifications.json"
    readonly property var clipHistory: clipboardHistory.entries
    property var cardItems: []
    readonly property int notificationCount: root.cardItems.length
    property var toastItems: []
    property int nextToastId: 0

    function saveBarState() {
        barStateStore.setText(JSON.stringify({
            doNotDisturb: root.doNotDisturb
        }));
        idleStateStore.setText(root.idleInhibit ? "1" : "0");
    }

    onIdleInhibitChanged:  root.saveBarState()
    onDoNotDisturbChanged: root.saveBarState()



    function saveNotifications() {
        const data = root.cardItems.map(function(c) {
            return { appName: c.appName, summary: c.summary, body: c.body, time: c.time };
        });
        notifStore.setText(JSON.stringify(data));
    }

    function removeFromToast(targetNotif, targetToastId) {
        // A toast's expiry timer runs from inside its Repeater delegate.
        // Replacing the model synchronously there can make Qt regenerate the
        // Repeater while it is still dispatching that delegate's signal.
        Qt.callLater(function() {
            root.toastItems = root.toastItems.filter(function(item) {
                const matchesNotif = targetNotif && item.notif === targetNotif;
                const matchesId = targetToastId !== undefined
                    && targetToastId !== null
                    && item.toastId === targetToastId;
                return !matchesNotif && !matchesId;
            });
        });
    }

    function removeNotification(notification) {
        root.removeFromToast(notification);
        Qt.callLater(function() {
            root.cardItems = root.cardItems.filter(function(c) { return c.notif !== notification; });
            root.saveNotifications();
        });
    }

    function removeFromCard(item) {
        if (item.notif) {
            try { item.notif.dismiss(); } catch(e) {}
            root.removeNotification(item.notif);
            return;
        }
        Qt.callLater(function() {
            root.cardItems = root.cardItems.filter(function(c) { return c !== item; });
            root.saveNotifications();
        });
    }

    function notificationDefaultAction(notification) {
        if (!notification || !notification.actions) return null;
        for (let i = 0; i < notification.actions.length; i++) {
            const action = notification.actions[i];
            if (action && action.identifier === "default") return action;
        }
        return null;
    }

    function notificationActions(notification) {
        if (!notification || !notification.actions) return [];
        const actions = [];
        for (let i = 0; i < notification.actions.length; i++) {
            const action = notification.actions[i];
            if (action && action.identifier !== "default") actions.push(action);
        }
        return actions;
    }

    function invokeNotificationAction(notification, action) {
        if (!notification || !action) return false;
        try {
            action.invoke();
        } catch(e) {
            return false;
        }
        // Non-resident notifications dismiss when their action is invoked.
        // The user chose the same resolved behavior for resident ones.
        if (notification.resident) {
            try { notification.dismiss(); } catch(e) {}
        }
        root.removeNotification(notification);
        return true;
    }

    function invokeDefaultNotificationAction(notification) {
        return root.invokeNotificationAction(notification, root.notificationDefaultAction(notification));
    }

    function sendNotificationReply(notification, replyText) {
        const reply = replyText ? replyText.trim() : "";
        if (!notification || !notification.hasInlineReply || reply.length === 0) return false;
        try {
            notification.sendInlineReply(reply);
        } catch(e) {
            return false;
        }
        try { notification.dismiss(); } catch(e) {}
        root.removeNotification(notification);
        return true;
    }

    function openNotifications() {
        root.closeAllCards();
        if (root.notificationAnchorItem) root.anchorPopupTo(root.notificationAnchorItem);
        root.notificationsVisible = true;
    }
    function dismissAllNotifications() {
        root.toastItems = [];
        root.cardItems.forEach(function(c) {
            try { if (c.notif) c.notif.dismiss(); } catch(e) {}
        });
        root.cardItems = [];
        notifStore.setText("[]");
    }

    function openTray() {
        if (root.trayItemCount === 0) return;
        root.closeAllCards();
        if (root.trayAnchorItem) root.anchorPopupTo(root.trayAnchorItem);
        root.trayVisible = true;
    }

    // The session actions, shared by the Power overlay and the OmniMenu
    // Power tile. Order matters: the overlay binds 1-5 to it. No hibernate:
    // the only swap is zram, which does not survive power-off.
    readonly property var powerActions: [
        { glyph: "󰐥", label: "SHUTDOWN", cmd: "systemctl poweroff" },
        { glyph: "󰜉", label: "REBOOT",   cmd: "systemctl reboot" },
        { glyph: "󰗽", label: "LOGOUT",   cmd: "zanken-system-logout" },
        { glyph: "󰤄", label: "SUSPEND",  cmd: "systemctl suspend" },
        { glyph: "󰌾", label: "LOCK",     cmd: "zanken-system-lock" }
    ]

    function openPower() {
        root.closeAllCards();
        root.powerVisible = true;
    }

    function openSystem() {
        root.closeAllCards();
        root.systemVisible = true;
    }

    function openClipboard() {
        root.closeAllCards();
        if (root.clipboardAnchorItem) root.anchorPopupTo(root.clipboardAnchorItem);
        root.clipboardVisible = true;
        root.refreshScreenshots();
    }

    function clearClipHistory() {
        clipboardHistory.clear();
    }

    function removeClipItem(index) {
        clipboardHistory.remove(index);
    }

    property bool idleInhibit:      false

    function toggleIdleInhibit() { root.idleInhibit = !root.idleInhibit; }

    function anchorPopupTo(item) {
        const p = item.mapToItem(null, item.width / 2, item.height / 2);
        root.popupAnchorX = p.x;
        root.popupAnchorY = p.y;
    }

    // ---------- State ----------
    property int activeWs: 1
    property var existingWs: [1]
    // Workspace names (idx -> name) on the focused output, and the accents
    // of saved projects (name -> colour) from ~/.config/zanken/projects.
    property var wsNames: ({})
    property var projectAccents: ({})
    readonly property string currentProject: {
        const n = root.wsNames[root.activeWs] || "";
        return root.projectAccents[n] !== undefined ? n : "";
    }
    // +1 = user navigated to a higher-numbered workspace (rightward along
    // the bar), -1 = lower-numbered (leftward), 0 = no recent travel. The
    // active Workspace cell reads this to bias its kanji's entry offset.
    property int lastDirection: 0

    property int cpuVal: 0
    property int memVal: 0
    property int batVal: 0
    property string batState: "Unknown"
    // Instantaneous power draw in watts; magnitude only — direction is in batState.
    property real batPower: 0
    property bool hasBattery: false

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
      root.refreshWifiState();
      root.refreshWifiKnown();
      root.refreshWifiDetails();
      root.requestWifiScan(true);
    }
    function refreshWifiState() {
      if (wifiQuickProbe.running) {
        root._wifiQuickPending = true;
        return;
      }
      root._wifiQuickPending = false;
      wifiQuickProbe.running = true;
    }
    function refreshWifiKnown() {
      if (wifiKnownProbe.running) {
        root._wifiKnownPending = true;
        return;
      }
      root._wifiKnownPending = false;
      wifiKnownProbe.running = true;
    }
    function requestWifiScan(showIndicator) {
      if (wifiScanProbe.running || !root.wifiRadioOn) return;
      root.wifiScanning = showIndicator;
      wifiScanProbe.running = true;
    }
    function refreshWifiDetails() {
        if (wifiDetailsProbe.running) {
          root._wifiDetailsPending = true;
          return;
        }
        root._wifiDetailsPending = false;
        root.wifiDetailsLoading = true;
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
            const f = root.splitWifiFields(line);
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
        root.wifiConnectingSSID = ssid;
        root.wifiConnectError = "";
        const command = ["nmcli", "--wait", "25", "device", "wifi", "connect", ssid];
        if (root.wifiDevice) command.push("ifname", root.wifiDevice);
        if (passphrase && passphrase.length > 0) {
            command.push("password", passphrase);
        }
        wifiConnectProc.command = command;
        wifiConnectProc.running = true;
    }
    function disconnectWifi() {
      if (!root.wifiDevice || wifiControlProc.running || wifiConnectProc.running) return;
      wifiControlProc.command = ["nmcli", "--wait", "10", "device", "disconnect", root.wifiDevice];
      wifiControlProc.running = true;
    }
    function toggleWifiRadio() {
      if (wifiControlProc.running) return;
      wifiControlProc.command = ["nmcli", "radio", "wifi", root.wifiRadioOn ? "off" : "on"];
      wifiControlProc.running = true;
    }
    function forgetWifi(ssid) {
      if (!ssid || wifiForgetProc.running) return;
      const profiles = root._wifiProfiles.filter(p => p.ssid === ssid);
      if (!profiles.length) return;
      wifiForgetProc.command = ["nmcli", "connection", "delete"].concat(profiles.map(p => p.uuid));
      wifiForgetProc.running = true;
    }
    Timer {
        id: wifiPostConnectTimer
        interval: 250
        repeat: false
        onTriggered: {
            root.refreshWifiState();
            root.refreshWifiKnown();
            root.refreshWifiDetails();
        }
    }
    Process {
        id: wifiConnectProc
        running: false
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: (code, status) => {
          root.wifiConnectError = code === 0 && status === 0 ? "" : root.wifiConnectingSSID;
          root.wifiConnectingSSID = "";
          if (root.wifiConnectError) wifiConnectErrorTimer.restart();
          root.refreshWifiState();
          root.refreshWifiKnown();
          root.refreshWifiDetails();
          wifiPostConnectTimer.restart();
        }
    }
    Process {
        id: wifiForgetProc
        running: false
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: {
          root.refreshWifiKnown();
          root.refreshWifiState();
        }
    }
    Process {
      id: wifiControlProc
      stdout: StdioCollector {}
      stderr: StdioCollector {}
      onExited: {
        root.refreshWifiState();
        root.refreshWifiDetails();
        wifiPostConnectTimer.restart();
      }
    }
    Timer {
        id: wifiConnectErrorTimer
        interval: 3000
        repeat: false
        onTriggered: { root.wifiConnectError = ""; }
    }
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
        root.run("bluetoothctl connect " + mac);
        btPostActionTimer.restart();
    }
    function btPairAndConnect(mac) {
        if (!/^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$/.test(mac)) return;
        if (root.btPairingMac !== "") return;
        root.btPairingMac = mac;
        root.btPairError = "";
        btPairConnectProc.command = ["bash", "-lc",
            "bluetoothctl pair " + mac + " && bluetoothctl connect " + mac];
        btPairConnectProc.running = false;
        btPairConnectProc.running = true;
    }
    function btDisconnect(mac) {
        if (!mac) return;
        root.run("bluetoothctl disconnect " + mac);
        btPostActionTimer.restart();
    }
    function btTogglePower() {
        root.btPowered = !root.btPowered;
        root.run("bluetoothctl power " + (root.btPowered ? "on" : "off"));
        btPostActionTimer.restart();
    }
    function btToggleScan() {
        root.btScanning = !root.btScanning;
        if (root.btScanning) {
            root.run("setsid -f bluetoothctl --timeout 15 scan on >/dev/null 2>&1");
            btScanStopTimer.restart();
        } else {
            root.run("bluetoothctl scan off");
            btScanStopTimer.stop();
        }
        btPostActionTimer.restart();
    }
    Timer {
        id: btPostActionTimer
        interval: 600
        repeat: false
        onTriggered: root.refreshBluetooth()
    }
    Timer {
        // Clear the "scanning" flag once the bluetoothctl --timeout expires.
        id: btScanStopTimer
        interval: 15000
        repeat: false
        onTriggered: root.btScanning = false
    }
    Timer {
        id: btPairErrorTimer
        interval: 3000
        repeat: false
        onTriggered: root.btPairError = ""
    }
    Process {
        id: btPairConnectProc
        running: false
        command: ["true"]
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: function(code) {
            const mac = root.btPairingMac;
            root.btPairingMac = "";
            if (code !== 0 && mac !== "") {
                root.btPairError = mac;
                btPairErrorTimer.restart();
            }
            btPostActionTimer.restart();
        }
    }
    property string audioIcon: ""
    property int    audioVol: 0
    property bool   audioMuted: false
    // List of PipeWire/Pulse output sinks with the current default flagged.
    // Each entry: { id, name, description, isDefault }. Populated by the
    // audioSinks probe on demand (refreshed when the Audio quick panel opens).
    property var    audioSinks: []
    property string audioDefaultSink: ""
    property string _audioSinksSer: ""
    property var    audioStreams: []        // [{index, name, vol, muted}, ...]
    property var    audioInputSources: []  // [{id, srcName, name, vol, muted, isDefault}]
    property var    audioInputStreams: []  // [{index, name, vol, muted}]
    readonly property var audioDefaultSource: root.audioInputSources.find(s => s.isDefault) || null

    function setDefaultSink(id) {
        if (!id) return;
        root.audioDefaultSink = id;
        root.run("wpctl set-default " + id);
        // Re-probe so the badge re-evaluates after wpctl applies.
        audioSinksProbe.running = false;
        audioSinksProbe.running = true;
    }
    function refreshAudioSinks() {
        audioSinksProbe.running = false;
        audioSinksProbe.running = true;
    }
    function refreshAudioStreams() {
        audioStreamsProbe.running = false;
        audioStreamsProbe.running = true;
    }
    function setStreamVolume(index, pct) {
        root.run("pactl set-sink-input-volume " + index + " " + Math.max(0, Math.min(100, pct)) + "%");
        audioStreamsRefreshTimer.restart();
    }
    function toggleStreamMute(index) {
        root.run("pactl set-sink-input-mute " + index + " toggle");
        audioStreamsRefreshTimer.restart();
    }
    function refreshAudioInputs() {
        audioInputSourcesProbe.running = false;
        audioInputSourcesProbe.running = true;
        audioInputStreamsProbe.running = false;
        audioInputStreamsProbe.running = true;
    }
    function setDefaultSource(srcName) {
        if (!srcName) return;
        root.run("pactl set-default-source " + JSON.stringify(srcName));
        audioInputSourcesRefreshTimer.restart();
    }
    function setSourceVolume(srcName, pct) {
        if (!srcName) return;
        root.run("pactl set-source-volume " + JSON.stringify(srcName) + " " + Math.max(0, Math.min(100, pct)) + "%");
        audioInputSourcesRefreshTimer.restart();
    }
    function toggleSourceMute(srcName) {
        if (!srcName) return;
        root.run("pactl set-source-mute " + JSON.stringify(srcName) + " toggle");
        audioInputSourcesRefreshTimer.restart();
    }
    function setInputStreamVolume(index, pct) {
        root.run("pactl set-source-output-volume " + index + " " + Math.max(0, Math.min(100, pct)) + "%");
        audioInputStreamsRefreshTimer.restart();
    }
    function toggleInputStreamMute(index) {
        root.run("pactl set-source-output-mute " + index + " toggle");
        audioInputStreamsRefreshTimer.restart();
    }

    // power-profiles-daemon's current profile, if available. Empty when
    // powerprofilesctl isn't installed or no profile is set — keeps the
    // Quick detail panel's selector hidden in that case.
    property string powerProfile: ""
    property var    powerProfiles: []  // list of available profiles

    function setPowerProfile(name) {
        if (!name) return;
        root.powerProfile = name;
        root.run("powerprofilesctl set " + name);
        // Re-probe so the chip reflects the daemon's actual state in
        // case it rejected the request (e.g. on AC-only machines).
        powerProfileRefreshTimer.restart();
    }
    Timer {
        id: powerProfileRefreshTimer
        interval: 400
        repeat: false
        onTriggered: root.refreshPowerProfile()
    }

    // zanken-update-available exits 0 when the local zanken clone is
    // behind the latest tag. The bar surfaces a small refresh glyph next
    // to the battery for as long as that's the case; click → launch the
    // floating update terminal.
    property bool   zankenUpdateAvailable: false
    property string zankenLatestTag: ""

    function openOmarchyUpdate() {
        root.run("zanken-launch-floating-terminal-with-presentation zanken-update --fetch");
    }
    function refreshOmarchyUpdateCheck() {
        zankenUpdateProbe.running = false;
        zankenUpdateProbe.running = true;
    }

    property string hh: "--"
    property string mm: "--"
    property string dd: "--"
    property string mon: "---"

    // ---------- Screenshots popup state ----------
    property bool screenshotsVisible: false
    property int screenshotPage: 0
    readonly property int screenshotsPerPage: 12
    property var screenshotFiles: []
    property int selectedScreenshot: -1
    // True while the OmniMenu Screenshots tile shows the grid, so the page
    // slice (and its thumbnails) exists outside the popup too.
    property bool screenshotsEmbedded: false
    readonly property bool screenshotsShown: screenshotsVisible || screenshotsEmbedded

    function openScreenshots() {
        root.closeAllCards();
        root.screenshotPage = 0;
        root.selectedScreenshot = 0;
        screenshotProbe.running = false;
        screenshotProbe.running = true;
        root.screenshotsVisible = true;
    }

    function refreshScreenshots() {
        screenshotProbe.running = false;
        screenshotProbe.running = true;
    }

    // Move selection by `delta` thumbs along the grid's reading order;
    // wraps across pages when stepping off either edge.
    function moveScreenshotSelection(delta) {
        if (root.screenshotFiles.length === 0) return;
        const visible = root.visibleScreenshots;
        const next = root.selectedScreenshot + delta;
        if (next < 0 && root.screenshotPage > 0) {
            root.screenshotPage--;
            root.selectedScreenshot = Math.min(
                root.screenshotsPerPage - 1,
                root.screenshotFiles.length - root.screenshotPage * root.screenshotsPerPage - 1
            );
        } else if (next >= visible.length && root.screenshotPage < root.screenshotPageCount - 1) {
            root.screenshotPage++;
            root.selectedScreenshot = 0;
        } else if (next >= 0 && next < visible.length) {
            root.selectedScreenshot = next;
        }
    }

    // Row step (±4). Stays within the current page.
    function moveScreenshotRow(delta) {
        const visible = root.visibleScreenshots;
        const next = root.selectedScreenshot + delta * 4;
        if (next >= 0 && next < visible.length) root.selectedScreenshot = next;
    }

    function pageScreenshots(delta) {
        const next = root.screenshotPage + delta;
        if (next >= 0 && next < root.screenshotPageCount) {
            root.screenshotPage = next;
            root.selectedScreenshot = 0;
        }
    }

    function formatScreenshotLabel(path) {
        const m = String(path).match(/screenshot-(\d{4}-\d{2}-\d{2})_(\d{2})-(\d{2})-\d{2}\.[A-Za-z0-9]+$/);
        if (m) return m[1] + " " + m[2] + ":" + m[3];
        const parts = String(path).split("/");
        return parts[parts.length - 1];
    }

    // Empty slice while no grid is shown so the Repeater delegates'
    // Image bindings drop their sources and stop holding decoded thumbs.
    readonly property var visibleScreenshots: {
        if (!root.screenshotsShown) return [];
        const start = root.screenshotPage * root.screenshotsPerPage;
        return root.screenshotFiles.slice(start, start + root.screenshotsPerPage);
    }

    readonly property var selectedScreenshotEntry:
        root.selectedScreenshot >= 0 ? (root.visibleScreenshots[root.selectedScreenshot] || null) : null

    readonly property int screenshotPageCount: {
        if (root.screenshotFiles.length === 0) return 1;
        return Math.ceil(root.screenshotFiles.length / root.screenshotsPerPage);
    }

    // ---------- Videos popup state ----------
    property bool videosVisible: false
    property int videoPage: 0
    readonly property int videosPerPage: 12
    property var videoFiles: []
    property int selectedVideo: -1
    property bool videosEmbedded: false
    readonly property bool videosShown: videosVisible || videosEmbedded

    function openVideos() {
        root.closeAllCards();
        root.videoPage = 0;
        root.selectedVideo = 0;
        videoProbe.running = false;
        videoProbe.running = true;
        root.videosVisible = true;
    }

    function refreshVideos() {
        videoProbe.running = false;
        videoProbe.running = true;
    }

    function moveVideoSelection(delta) {
        if (root.videoFiles.length === 0) return;
        const visible = root.visibleVideos;
        const next = root.selectedVideo + delta;
        if (next < 0 && root.videoPage > 0) {
            root.videoPage--;
            root.selectedVideo = Math.min(
                root.videosPerPage - 1,
                root.videoFiles.length - root.videoPage * root.videosPerPage - 1
            );
        } else if (next >= visible.length && root.videoPage < root.videoPageCount - 1) {
            root.videoPage++;
            root.selectedVideo = 0;
        } else if (next >= 0 && next < visible.length) {
            root.selectedVideo = next;
        }
    }

    function moveVideoRow(delta) {
        const visible = root.visibleVideos;
        const next = root.selectedVideo + delta * 4;
        if (next >= 0 && next < visible.length) root.selectedVideo = next;
    }

    function pageVideos(delta) {
        const next = root.videoPage + delta;
        if (next >= 0 && next < root.videoPageCount) {
            root.videoPage = next;
            root.selectedVideo = 0;
        }
    }

    function formatVideoLabel(path) {
        const parts = String(path).split("/");
        return parts[parts.length - 1];
    }

    function formatVideoDuration(secs) {
        const s = Math.max(0, Math.floor(Number(secs) || 0));
        if (s <= 0) return "";
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const ss = s % 60;
        const pad = (n) => String(n).padStart(2, "0");
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(ss))
                     : (m + ":" + pad(ss));
    }

    function formatVideoSize(bytes) {
        const b = Number(bytes) || 0;
        if (b >= 1073741824) return (b / 1073741824).toFixed(1) + " GB";
        if (b >= 1048576)    return (b / 1048576).toFixed(0) + " MB";
        if (b >= 1024)       return (b / 1024).toFixed(0) + " KB";
        return b + " B";
    }

    function formatVideoMtime(secs) {
        if (!secs) return "";
        return Qt.formatDateTime(new Date(Number(secs) * 1000), "yyyy-MM-dd hh:mm");
    }

    readonly property var visibleVideos: {
        if (!root.videosShown) return [];
        const start = root.videoPage * root.videosPerPage;
        return root.videoFiles.slice(start, start + root.videosPerPage);
    }

    readonly property var selectedVideoEntry:
        root.selectedVideo >= 0 ? (root.visibleVideos[root.selectedVideo] || null) : null

    readonly property int videoPageCount: {
        if (root.videoFiles.length === 0) return 1;
        return Math.ceil(root.videoFiles.length / root.videosPerPage);
    }

    // ---------- Aether popup state ----------
    // Lightweight quick-handle: a list of saved Aether blueprints with
    // colour-swatch previews. Click applies via `aether --apply-blueprint`
    // then zanken-theme-set-aether (Aether alone only targets Omarchy),
    // so the heavy GUI only opens when explicitly requested.
    property bool aetherVisible: false
    property var  aetherBlueprints: []
    property int  selectedAether: -1
    property bool aetherLoading: false
    property string aetherQuery: ""

    // Case-insensitive substring filter on blueprint name. With 100+ saved
    // themes a small inline search is the only way to land on one in a
    // single keystroke or two.
    readonly property var aetherFiltered: {
        const q = root.aetherQuery.toLowerCase();
        if (q === "") return root.aetherBlueprints;
        return root.aetherBlueprints.filter(b =>
            String(b.name || "").toLowerCase().indexOf(q) !== -1
        );
    }

    function openAether() {
        root.closeAllCards();
        root.aetherQuery = "";
        root.selectedAether = 0;
        refreshAetherBlueprints();
        root.aetherVisible = true;
    }
    // Re-runs the blueprints probe without surfacing the standalone
    // popup, so embedded views (Quick panel) can hydrate their cache
    // without doubling up the UI.
    function refreshAetherBlueprints() {
        root.aetherLoading = true;
        aetherProbe.running = false;
        aetherProbe.running = true;
    }

    function moveAetherSelection(delta, wrap) {
        const n = root.aetherFiltered.length;
        if (n === 0) { root.selectedAether = -1; return; }
        const cur = root.selectedAether < 0 ? 0 : root.selectedAether;
        let next = cur + delta;
        if (wrap) {
            next = ((next % n) + n) % n;
        } else {
            if (next < 0) next = 0;
            else if (next >= n) next = n - 1;
        }
        root.selectedAether = next;
    }

    function applyAetherBlueprint(name) {
        if (!name) return;
        root.run("aether --apply-blueprint " + JSON.stringify(name) + " && zanken-theme-set-aether");
        root.aetherVisible = false;
    }

    // Snap selection back to the top whenever the filter changes, so the
    // first match is always primed for Enter without a fresh j-press.
    onAetherQueryChanged: {
        root.selectedAether = root.aetherFiltered.length > 0 ? 0 : -1;
    }

    // ---------- Calendar popup state ----------
    property bool calendarVisible: false
    property int calendarMonthOffset: 0
    // Bumped on each open so the cells/title bindings below re-evaluate
    // (new Date() is opaque to QML's dependency tracker — touching this
    // int forces a recompute even when calendarMonthOffset is unchanged).
    property int calendarTick: 0

    // Easter Sunday for any Gregorian year via Butcher's anonymous algorithm.
    // Pure arithmetic, no loops; returns a Date in local time.
    function easterDate(year) {
        const a = year % 19;
        const b = Math.floor(year / 100);
        const c = year % 100;
        const d = Math.floor(b / 4);
        const e = b % 4;
        const f = Math.floor((b + 8) / 25);
        const g = Math.floor((b - f + 1) / 3);
        const h = (19 * a + b - d - g + 15) % 30;
        const i = Math.floor(c / 4);
        const k = c % 4;
        const l = (32 + 2 * e + 2 * i - h - k) % 7;
        const mm = Math.floor((a + 11 * h + 22 * l) / 451);
        const month = Math.floor((h + l - 7 * mm + 114) / 31);   // 3=Mar, 4=Apr
        const day = ((h + l - 7 * mm + 114) % 31) + 1;
        return new Date(year, month - 1, day);
    }

    // Norwegian red days. Caller passes precomputed `easter` (Date) so the
    // outer loop in calendarCells doesn't recompute it per day.
    function norwegianHoliday(year, month, day, easter) {
        if (month === 0  && day === 1)  return "Nyttårsdag";
        if (month === 4  && day === 1)  return "Arbeidernes dag";
        if (month === 4  && day === 17) return "Grunnlovsdagen";
        if (month === 11 && day === 25) return "Første juledag";
        if (month === 11 && day === 26) return "Andre juledag";

        const target = new Date(year, month, day);
        const offset = Math.round((target.getTime() - easter.getTime()) / 86400000);

        if (offset === -3) return "Skjærtorsdag";
        if (offset === -2) return "Langfredag";
        if (offset === 0)  return "Første påskedag";
        if (offset === 1)  return "Andre påskedag";
        if (offset === 39) return "Kristi himmelfartsdag";
        if (offset === 49) return "Første pinsedag";
        if (offset === 50) return "Andre pinsedag";

        return "";
    }

    readonly property var calendarCells: {
        root.calendarTick;  // forces recompute on same-month re-open
        const now = new Date();
        const first = new Date(now.getFullYear(), now.getMonth() + root.calendarMonthOffset, 1);
        const year = first.getFullYear();
        const month = first.getMonth();
        const lastDay = new Date(year, month + 1, 0).getDate();
        // Monday-first week: shift Sunday (0) to slot 6.
        const startDay = (first.getDay() + 6) % 7;
        const today = new Date();
        const isCurrentMonth = year === today.getFullYear() && month === today.getMonth();
        const easter = root.easterDate(year);
        const cells = [];
        for (let i = 0; i < startDay; i++) cells.push({day: 0, today: false, holiday: ""});
        for (let d = 1; d <= lastDay; d++) {
            cells.push({
                day: d,
                today: isCurrentMonth && d === today.getDate(),
                holiday: root.norwegianHoliday(year, month, d, easter)
            });
        }
        while (cells.length < 42) cells.push({day: 0, today: false, holiday: ""});
        return cells;
    }

    readonly property string calendarMonthName: {
        const months = ["JANUARY","FEBRUARY","MARCH","APRIL","MAY","JUNE",
                        "JULY","AUGUST","SEPTEMBER","OCTOBER","NOVEMBER","DECEMBER"];
        const now = new Date();
        return months[(now.getMonth() + root.calendarMonthOffset + 12000) % 12];
    }

    readonly property string calendarYear: {
        const now = new Date();
        const d = new Date(now.getFullYear(), now.getMonth() + root.calendarMonthOffset, 1);
        return String(d.getFullYear());
    }

    // Selected day-of-month within the displayed month; 0 = none. Reset
    // on month nav since the selection only makes sense within the
    // visible month.
    property int selectedDay: 0

    readonly property string selectedDayDetail: {
        if (root.selectedDay <= 0) return "";
        const days   = ["SUNDAY","MONDAY","TUESDAY","WEDNESDAY","THURSDAY","FRIDAY","SATURDAY"];
        const months = ["JAN","FEB","MAR","APR","MAY","JUN","JUL","AUG","SEP","OCT","NOV","DEC"];
        const now = new Date();
        const d = new Date(now.getFullYear(), now.getMonth() + root.calendarMonthOffset, root.selectedDay);
        return days[d.getDay()] + " · " + root.selectedDay + " " + months[d.getMonth()] + " " + d.getFullYear();
    }

    readonly property string selectedDayHoliday: {
        if (root.selectedDay <= 0) return "";
        const cells = root.calendarCells;
        for (let i = 0; i < cells.length; i++) {
            if (cells[i].day === root.selectedDay) return cells[i].holiday;
        }
        return "";
    }

    function openCalendar() {
        root.closeAllCards();
        if (root.calendarAnchorItem) root.anchorPopupTo(root.calendarAnchorItem);
        root.calendarMonthOffset = 0;
        root.calendarTick++;
        root.selectedDay = (new Date()).getDate();
        root.calendarVisible = true;
    }

    // ---------- Display popup state ----------
    // Warmth and gamma are applied by wlsunset (wlr-gamma-control, which
    // niri supports), the same tool zanken-toggle-nightlight uses. The
    // display probe reads them back from wlsunset's command line.
    property bool  displayVisible: false
    property real  warmthK: 6500
    property int   brightnessPct: 100
    property real  gammaPct: 100
    property string monitorName: ""
    property string monitorRes:  ""
    property real  monitorRate:  0
    property real  monitorScale: 1.0
    readonly property var displayPresets: [
        { label: "DAY",     warmth: 6500, gamma: 100, bright: 100 },
        { label: "READING", warmth: 4500, gamma: 95,  bright: 60  },
        { label: "NIGHT",   warmth: 3000, gamma: 85,  bright: 30  },
        { label: "CANDLE",  warmth: 2000, gamma: 80,  bright: 15  }
    ]
    property int  selectedPreset: 0
    // ↑/↓ moves; ←/→ nudges sliders (0..2) or cycles the preset row (3).
    // Rows 4..6 are EDIT / BLANK / RESET — Enter activates.
    property int  displayRow: 0

    // Brightness goes through brightnessctl; warmth and gamma through
    // wlsunset, restarted (debounced) with a fixed tint whenever they change.
    Timer {
        id: sunsetApply
        interval: 250
        repeat: false
        onTriggered: {
            const k = Math.round(root.warmthK);
            const g = (root.gammaPct / 100).toFixed(2);
            if (k >= 6500 && Math.round(root.gammaPct) === 100) {
                root.run("pkill -x wlsunset");
                return;
            }
            // A 1 K spread (wlsunset rejects equal temperatures) and a
            // one-minute "day" give a constant tint at -t without needing a
            // location.
            root.run("pkill -x wlsunset; sleep 0.1; setsid -f wlsunset -t " + k + " -T " + (k + 1)
                     + " -g " + g + " -S 00:00 -s 00:01 >/dev/null 2>&1");
        }
    }

    function openDisplay() {
        root.closeAllCards();
        if (root.displayAnchorItem) root.anchorPopupTo(root.displayAnchorItem);
        displayProbe.running = true;
        root.displayRow = 0;
        root.displayVisible = true;
    }

    function setWarmth(k) {
        k = Math.max(1000, Math.min(6500, Math.round(k / 50) * 50));
        root.warmthK = k;
        sunsetApply.restart();
    }
    function setBrightness(pct) {
        pct = Math.max(1, Math.min(100, Math.round(pct)));
        root.brightnessPct = pct;
        root.run("brightnessctl set " + pct + "%");
    }
    function setVolume(pct) {
        pct = Math.max(0, Math.min(150, Math.round(pct)));
        root.audioVol = pct;
        // --allow-boost lets values above 100 land; pamixer caps at 150
        // anyway, matching the visible range on most distros.
        root.run("pamixer --allow-boost --set-volume " + pct);
    }
    function toggleMute() {
        root.audioMuted = !root.audioMuted;
        root.run("pamixer -t");
    }
    function setGamma(pct) {
        pct = Math.max(50, Math.min(150, Math.round(pct)));
        root.gammaPct = pct;
        sunsetApply.restart();
    }
    function applyPreset(p) {
        root.warmthK = p.warmth;
        root.gammaPct = p.gamma;
        root.brightnessPct = p.bright;
        root.run("brightnessctl set " + p.bright + "%");
        sunsetApply.restart();
    }
    function blankScreen() {
        root.run("sleep 0.25 && niri msg action power-off-monitors");
        root.displayVisible = false;
    }
    function resetDisplay() {
        root.warmthK = 6500;
        root.gammaPct = 100;
        root.brightnessPct = 100;
        root.run("brightnessctl set 100%");
        sunsetApply.restart();
    }

    // ---------- Display probe ----------
    // `niri msg --json outputs` is an object keyed by output name, and
    // current_mode is an index into modes (refresh_rate in mHz).
    Process {
        id: displayProbe
        running: false
        command: ["bash", "-c",
            "m=$(niri msg --json outputs 2>/dev/null"
            + " | jq -r '[.[]][0] | [.name,(\"\\(.logical.width)x\\(.logical.height)\"),(.modes[.current_mode].refresh_rate / 1000 | round | tostring),(.logical.scale | tostring)] | join(\"|\")' 2>/dev/null);"
            + " b=$(brightnessctl get 2>/dev/null);"
            + " mb=$(brightnessctl max 2>/dev/null);"
            + " pct=100;"
            + " if [ -n \"$b\" ] && [ -n \"$mb\" ] && [ \"$mb\" -gt 0 ]; then pct=$(( b * 100 / mb )); fi;"
            + " w=$(pgrep -ax wlsunset | head -1);"
            + " printf '%s|%d|%s' \"$m\" \"$pct\" \"$w\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim().split("|");
                if (p.length < 5) return;
                root.monitorName   = p[0] || "";
                root.monitorRes    = p[1] || "";
                root.monitorRate   = parseFloat(p[2]) || 60.0;
                root.monitorScale  = parseFloat(p[3]) || 1.0;
                root.brightnessPct = parseInt(p[4]) || 100;
                // wlsunset running → its -t / -g are the live warmth/gamma;
                // not running → the screen is untinted.
                const w = p[5] || "";
                const t = w.match(/ -t (\d+)/);
                const gm = w.match(/ -g ([0-9.]+)/);
                root.warmthK  = t ? parseInt(t[1]) : 6500;
                root.gammaPct = gm ? Math.round(parseFloat(gm[1]) * 100) : 100;
            }
        }
    }

    // ---------- Weather state ----------
    // Single curl to wttr.in?format=j1 backs both the bar glyph and the
    // popup. Refreshed every 30 minutes; right-click the bar icon to
    // force-refresh. The location is read from
    //   ~/.config/zanken/weather/location
    // (a single line, e.g. "Oslo" or "lat,lon"). Empty file / missing
    // file means wttr.in falls back to IP geolocation. Click the place
    // name in the popup to open that file in the editor.
    readonly property string weatherLocationPath: Quickshell.env("HOME") + "/.config/zanken/weather/location"
    property string weatherLocation: ""
    property bool   weatherVisible: false
    property bool   weatherLoaded: false
    property bool   weatherUnavailable: false
    property string weatherPlace: ""
    property real   weatherTempC: 0
    property real   weatherFeelsC: 0
    property int    weatherWindKmh: 0
    property string weatherWindDir: ""
    property int    weatherHumidity: 0
    property int    weatherUv: 0
    property string weatherDesc: ""
    property int    weatherCode: 0
    property string weatherSunrise: ""
    property string weatherSunset: ""
    property real   weatherHighC: 0
    property real   weatherLowC: 0
    property var    weatherForecast: []
    property string weatherUpdatedAt: ""

    // Mirrors zanken-weather-icon's case statement so the bar glyph stays
    // honest when a manual location overrides IP geolocation. `night`
    // swaps the variants for codes that have one.
    function weatherGlyph(code, night) {
        const n = parseInt(code) || 0;
        if (n === 113) return String.fromCodePoint(night ? 0xe32b : 0xe30d);
        if (n === 116) return String.fromCodePoint(night ? 0xe32e : 0xe302);
        if (n === 119 || n === 122) return String.fromCodePoint(0xe33d);
        if (n === 143 || n === 248 || n === 260) return String.fromCodePoint(0xe313);
        if (n === 176 || n === 263 || n === 353) return String.fromCodePoint(night ? 0xe333 : 0xe308);
        if ([179,227,230,323,326,368].indexOf(n) !== -1) return String.fromCodePoint(night ? 0xe327 : 0xe30a);
        if ([182,185,281,284,311,314,317,320,350,362,365,374,377].indexOf(n) !== -1) return String.fromCodePoint(0xe3ad);
        if ([200,386,389,392,395].indexOf(n) !== -1) return String.fromCodePoint(0xe31d);
        if ([266,293,296,299,302,305,308,356,359].indexOf(n) !== -1) return String.fromCodePoint(0xe318);
        if ([329,332,335,338,371].indexOf(n) !== -1) return String.fromCodePoint(0xe31a);
        return String.fromCodePoint(0xe33d);
    }

    function parseClock(s) {
        const m = String(s).match(/^(\d{1,2}):(\d{2})\s*(AM|PM)?\s*$/i);
        if (!m) return -1;
        let h = parseInt(m[1]);
        const min = parseInt(m[2]);
        if (m[3]) {
            const pm = m[3].toUpperCase() === "PM";
            if (h === 12) h = pm ? 12 : 0;
            else if (pm) h += 12;
        }
        return h * 60 + min;
    }

    // Touching root.mm — the minute string from the 1Hz telemetry tick —
    // forces this binding to recompute when the clock rolls a minute, so
    // dusk flips the glyph without a fresh wttr fetch.
    readonly property bool weatherIsNight: {
        root.mm;
        const sr = root.parseClock(root.weatherSunrise);
        const ss = root.parseClock(root.weatherSunset);
        if (sr < 0 || ss < 0) return false;
        const now = new Date();
        const cur = now.getHours() * 60 + now.getMinutes();
        return cur < sr || cur >= ss;
    }
    readonly property string weatherIcon: root.weatherLoaded
        ? root.weatherGlyph(root.weatherCode, root.weatherIsNight)
        : ""

    function fmtTemp(c) {
        const v = Math.round(c);
        return (v > 0 ? "+" : "") + v + "°";
    }

    // Wi-Fi signal-bars glyph from a 0-100% strength reading. Same ramp
    // the netProbe uses to drive the bar icon — shared so the Quick
    // panel rows render identical iconography.
    readonly property var _wifiBarsRamp: ["󰤯","󰤟","󰤢","󰤥","󰤨"]
    function wifiBarsGlyph(pct) {
        const idx = pct >= 80 ? 4 : pct >= 60 ? 3 : pct >= 40 ? 2 : pct >= 20 ? 1 : 0;
        return _wifiBarsRamp[idx];
    }

    function closeAllCards() {
        root.calendarVisible      = false;
        root.weatherVisible       = false;
        root.wifiVisible          = false;
        root.bluetoothVisible     = false;
        root.audioVisible         = false;
        root.audioInputVisible    = false;
        root.musicVisible         = false;
        root.batteryVisible       = false;
        root.notificationsVisible = false;
        root.clipboardVisible     = false;
        root.trayVisible          = false;
        root.powerVisible         = false;
        root.systemVisible        = false;
        root.screenshotsVisible   = false;
        root.videosVisible        = false;
        root.displayVisible       = false;
        root.aetherVisible        = false;
        root.cardsVisible         = false;
    }

    function openBattery() {
        root.closeAllCards();
        if (root.batteryAnchorItem) root.anchorPopupTo(root.batteryAnchorItem);
        root.batteryVisible = true;
        root.refreshPowerProfile();
    }

    function openWeather() {
        root.closeAllCards();
        if (root.weatherAnchorItem) root.anchorPopupTo(root.weatherAnchorItem);
        root.weatherVisible = true;
    }
    function openWifi() {
        root.closeAllCards();
        if (root.wifiAnchorItem) root.anchorPopupTo(root.wifiAnchorItem);
        root.wifiVisible = true;
        root.refreshWifiState();
        root.refreshWifiKnown();
        root.requestWifiScan(false);
        root.refreshWifiDetails();
    }
    function openBluetooth() {
        root.closeAllCards();
        if (root.bluetoothAnchorItem) root.anchorPopupTo(root.bluetoothAnchorItem);
        root.bluetoothVisible = true;
        root.refreshBluetooth();
    }
    function openAudio() {
        root.closeAllCards();
        if (root.audioAnchorItem) root.anchorPopupTo(root.audioAnchorItem);
        root.audioVisible = true;
        root.refreshAudioSinks();
        root.refreshAudioStreams();
    }
    function openAudioInput() {
        root.closeAllCards();
        if (root.microphoneAnchorItem) root.anchorPopupTo(root.microphoneAnchorItem);
        root.audioInputVisible = true;
        root.refreshAudioInputs();
    }
    function refreshWeather() { weatherProbe.running = false; weatherProbe.running = true; }
    function editWeatherLocation() {
        root.run("mkdir -p \"$(dirname " + JSON.stringify(root.weatherLocationPath) + ")\""
                 + " && touch " + JSON.stringify(root.weatherLocationPath)
                 + " && zanken-launch-editor " + JSON.stringify(root.weatherLocationPath));
        root.weatherVisible = false;
    }

    // ---------- Weather location file ----------
    FileView {
        id: weatherLocFile
        path: root.weatherLocationPath
        watchChanges: true
        onFileChanged: reload()
        // No location file = auto-geo; still show the cached forecast.
        onLoadFailed: root.loadWeatherCache()
        onLoaded: {
            root.weatherLocation = weatherLocFile.text().trim();
            root.loadWeatherCache();
            // false→true edge so an in-flight probe doesn't swallow the
            // new URL on a runtime location edit.
            if (!root.modules.weather) return;
            weatherProbe.running = false;
            weatherProbe.running = true;
        }
    }

    // ---------- Weather probe ----------
    // wttr.in rate-limits; we cap at one fetch per 30 minutes plus
    // refresh-on-demand. The location segment is empty for auto-geo and
    // a URL-encoded city otherwise. encodeURIComponent keeps spaces and
    // diacritics safe so "São Paulo" or "New York" work without escaping
    // by hand.
    readonly property string weatherUrl: {
        const loc = root.weatherLocation;
        return "https://wttr.in/" + (loc ? encodeURIComponent(loc) : "") + "?format=j1";
    }
    Process {
        id: weatherProbe
        running: false
        command: ["bash", "-c",
            "URL=" + JSON.stringify(root.weatherUrl) + ";"
            + " j=$(curl -fsS --max-time 5 \"$URL\" 2>/dev/null);"
            + " if [ -z \"$j\" ]; then printf 'ERR'; exit 0; fi;"
            + " data=$(printf '%s' \"$j\" | jq -r '"
            + "  .current_condition[0] as $c"
            + "  | .weather as $w"
            + "  | .nearest_area[0] as $a"
            + "  | [$a.areaName[0].value, $c.temp_C, $c.FeelsLikeC,"
            + "     $c.windspeedKmph, $c.winddir16Point, $c.humidity, $c.uvIndex,"
            + "     $c.weatherDesc[0].value, $c.weatherCode,"
            + "     $w[0].astronomy[0].sunrise, $w[0].astronomy[0].sunset,"
            + "     $w[0].maxtempC, $w[0].mintempC,"
            + "     $w[1].date, $w[1].maxtempC, $w[1].mintempC, $w[1].hourly[4].weatherCode,"
            + "     $w[2].date, $w[2].maxtempC, $w[2].mintempC, $w[2].hourly[4].weatherCode]"
            + "  | map(tostring) | join(\"|\")');"
            + " printf 'OK|%s' \"$data\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const txt = this.text.trim();
                const now = Date.now();
                if (root.applyWeather(txt, now)) {
                    // Keep it for the next start, tagged with time and place.
                    weatherCache.setText(now + "\t" + root.weatherUrl + "\t" + txt);
                } else {
                    // Offline: whatever is shown (maybe from the cache) stays,
                    // marked unavailable so the card can say so.
                    root.weatherUnavailable = true;
                }
            }
        }
    }

    // Last good forecast, replayed at start so the card is never empty
    // while wttr.in is slow or unreachable. Ignored if the place changed.
    FileView {
        id: weatherCache
        path: StandardPaths.writableLocation(StandardPaths.CacheLocation) + "/weather.txt"
        blockLoading: true
    }
    function loadWeatherCache() {
        if (root.weatherLoaded) return;
        const parts = (weatherCache.text() || "").split("\t");
        if (parts.length < 3 || parts[1] !== root.weatherUrl) return;
        root.applyWeather(parts.slice(2).join("\t"), parseInt(parts[0]) || 0);
    }

    // When the shown forecast was fetched (ms); 0 = never.
    property real weatherFetchedAt: 0
    // Parses one `OK|…` probe line into the weather properties. Returns
    // false (changing nothing) for anything else.
    function applyWeather(txt, fetchedAt) {
                if (!txt.startsWith("OK|")) return false;
                const p = txt.substring(3).split("|");
                if (p.length < 21) return false;
                root.weatherPlace    = p[0];
                root.weatherTempC    = parseFloat(p[1]);
                root.weatherFeelsC   = parseFloat(p[2]);
                root.weatherWindKmh  = parseInt(p[3]);
                root.weatherWindDir  = p[4];
                root.weatherHumidity = parseInt(p[5]);
                root.weatherUv       = parseInt(p[6]);
                root.weatherDesc     = p[7];
                root.weatherCode     = parseInt(p[8]);
                root.weatherSunrise  = p[9];
                root.weatherSunset   = p[10];
                root.weatherHighC    = parseFloat(p[11]);
                root.weatherLowC     = parseFloat(p[12]);
                const days = [];
                for (let i = 0; i < 2; i++) {
                    const off = 13 + i * 4;
                    days.push({
                        day:  Qt.formatDate(new Date(p[off]), "ddd").toUpperCase(),
                        high: parseFloat(p[off + 1]),
                        low:  parseFloat(p[off + 2]),
                        code: parseInt(p[off + 3])
                    });
                }
                root.weatherForecast = days;
                root.weatherFetchedAt = fetchedAt;
                root.weatherUpdatedAt = root.weatherAge(fetchedAt);
                root.weatherLoaded = true;
                root.weatherUnavailable = false;
                return true;
    }
    // "08:42" for today, "9 DEC 08:42" for older fetches.
    function weatherAge(ms) {
        if (!ms) return "";
        const d = new Date(ms);
        const hm = Qt.formatTime(d, "hh:mm");
        return d.toDateString() === new Date().toDateString()
            ? hm : Qt.formatDate(d, "d MMM").toUpperCase() + " " + hm;
    }

    // Initial fetch is driven by weatherLocFile.onLoaded — this timer only
    // handles the half-hourly refresh once the bar is settled.
    Timer {
        interval: 1800000
        running: root.modules.weather
        repeat: true
        onTriggered: { weatherProbe.running = false; weatherProbe.running = true; }
    }

    // ---------- Generic launcher ----------
    Process { id: runner; running: false }
    function run(cmd) {
        runner.command = ["bash", "-lc", cmd];
        runner.running = false;
        runner.running = true;
    }

    // ---------- One-time system info ----------
    Process {
        id: sysProbe
        running: false
        command: ["bash", "-c",
            "h=$(cat /etc/hostname 2>/dev/null | tr -d '\\n' || uname -n 2>/dev/null); "
            + "os=$(. /etc/os-release 2>/dev/null && printf '%s' \"$PRETTY_NAME\"); "
            + "k=$(uname -r 2>/dev/null); "
            + "u=$(uptime -p 2>/dev/null); "
            + "printf '%s|%s|%s|%s' \"$h\" \"$os\" \"$k\" \"$u\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim().split("|");
                if (p.length >= 4) {
                    root.sysHostname = p[0];
                    root.sysOs       = p[1];
                    root.sysKernel   = p[2];
                    root.sysUptime   = p[3];
                }
            }
        }
    }

    // ---------- Telemetry (1 Hz) ----------
    // Read straight from /proc and sysfs. This replaced a shell pipeline that
    // started ~15 processes every second (bash, grep, sleep, awk, cat, df,
    // date…). CPU % keeps the old formula — busy (user+nice+system) over
    // busy+idle — but measured across the whole second since the previous
    // tick instead of a 150 ms sample.
    property string batDir: ""
    property var _cpuPrev: null
    readonly property var _months: ["JAN", "FEB", "MAR", "APR", "MAY", "JUN",
                                    "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    FileView { id: procStat; path: "/proc/stat"; blockLoading: true }
    FileView { id: procMem;  path: "/proc/meminfo"; blockLoading: true }
    FileView { id: batCapacity; path: root.batDir ? root.batDir + "/capacity" : ""; blockLoading: true; printErrors: false }
    FileView { id: batStatusFile; path: root.batDir ? root.batDir + "/status" : ""; blockLoading: true; printErrors: false }
    FileView { id: batPowerFile; path: root.batDir ? root.batDir + "/power_now" : ""; blockLoading: true; printErrors: false }

    function _pad2(n) { return n < 10 ? "0" + n : "" + n; }
    function readTelemetry() {
        procStat.reload();
        const f = ((procStat.text() || "").split("\n")[0] || "").trim().split(/\s+/).slice(1).map(Number);
        if (f.length >= 4) {
            const busy = f[0] + f[1] + f[2];
            const total = busy + f[3];
            const prev = root._cpuPrev;
            if (prev) {
                const dt = total - prev.total;
                root.cpuVal = dt > 0 ? Math.floor((busy - prev.busy) * 100 / dt) : 0;
            }
            root._cpuPrev = { busy: busy, total: total };
        }

        procMem.reload();
        const mem = procMem.text() || "";
        const mt = /MemTotal:\s+(\d+)/.exec(mem), ma = /MemAvailable:\s+(\d+)/.exec(mem);
        if (mt && ma) root.memVal = Math.floor((mt[1] - ma[1]) * 100 / mt[1]);

        if (root.batDir) {
            batCapacity.reload(); batStatusFile.reload(); batPowerFile.reload();
            root.batVal = parseInt(batCapacity.text()) || 0;
            root.batState = (batStatusFile.text() || "").trim() || "Unknown";
            // Some kernels prefix '-' on discharge; the sign comes from batState.
            root.batPower = Math.abs(parseInt(batPowerFile.text()) || 0) / 1e6;
        }

        const d = new Date();
        root.hh = root._pad2(d.getHours());
        root.mm = root._pad2(d.getMinutes());
        root.dd = root._pad2(d.getDate());
        root.mon = root._months[d.getMonth()];
    }
    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.readTelemetry() }

    // Disk use changes slowly; once a minute is plenty.
    Process {
        id: diskProbe
        command: ["df", "--output=pcent", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = /(\d+)%/.exec(this.text);
                if (m) root.diskVal = parseInt(m[1]);
            }
        }
    }
    Timer { interval: 60000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: { diskProbe.running = false; diskProbe.running = true; } }

    // Which battery (if any) the kernel exposes; laptops differ (BAT0/BAT1).
    Process {
        running: true
        command: ["sh", "-c", "for b in BAT0 BAT1; do [ -d /sys/class/power_supply/$b ] && { echo /sys/class/power_supply/$b; exit; }; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.batDir = this.text.trim();
                root.hasBattery = root.batDir.length > 0;
            }
        }
    }

    // ---------- Workspaces (niri event stream) ----------
    // niri sends the full workspace list when the stream opens and a message
    // on every change, so the indicator follows instantly with no polling
    // (this replaced a 2 Hz `niri msg | jq` shell-out).
    property var _wsById: ({})
    function _applyWorkspaces() {
        const list = Object.values(root._wsById);
        if (list.length === 0) return;
        const focused = list.find(w => w.is_focused);
        const next = focused ? focused.idx : 1;
        // Set direction first; the Workspace delegates read it inside their
        // onActiveChanged handlers, which fire as soon as activeWs changes.
        if (next > root.activeWs) root.lastDirection = 1;
        else if (next < root.activeWs) root.lastDirection = -1;
        root.activeWs = next;
        const have = [...new Set([...list.map(w => w.idx), 1])].sort((a, b) => a - b).slice(0, 9);
        if (JSON.stringify(have) !== JSON.stringify(root.existingWs)) root.existingWs = have;
        const out = focused ? focused.output : null;
        const names = {};
        for (const w of list) if (w.name && (!out || w.output === out)) names[w.idx] = w.name;
        if (JSON.stringify(names) !== JSON.stringify(root.wsNames)) {
            root.wsNames = names;
            // A name appears when a project is saved or opened: re-read them.
            root.loadProjects();
        }
        root._releaseEmptyProjects(list);
    }

    // niri keeps a named workspace even when empty. Once a project's
    // workspace has no windows and is not focused (all closed, then moved
    // away), drop its name so niri removes it like any empty workspace.
    // The focused one is left alone: "zanken project open" names a
    // workspace a moment before its terminal appears.
    function _releaseEmptyProjects(list) {
        for (const w of (list || Object.values(root._wsById))) {
            if (w.name && root.projectAccents[w.name] !== undefined
                    && w.active_window_id === null && !w.is_focused)
                Quickshell.execDetached(["niri", "msg", "action", "unset-workspace-name", w.name]);
        }
    }

    // ---------- Projects (zanken project) ----------
    Binding {
        target: root.theme
        property: "projectAccent"
        value: root.currentProject !== "" ? root.projectAccents[root.currentProject] : ""
    }
    function loadProjects() { projectsReader.running = false; projectsReader.running = true; }
    Process {
        id: projectsReader
        running: true
        command: ["sh", "-c", "cat \"$HOME\"/.config/zanken/projects/*.toml 2>/dev/null; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const acc = {};
                let name = "";
                for (const line of this.text.split("\n")) {
                    const m = line.match(/^\s*(name|accent)\s*=\s*"(.*)"\s*$/);
                    if (!m) continue;
                    if (m[1] === "name") { name = m[2]; acc[name] = ""; }
                    else if (name && /^#[0-9a-fA-F]{6}$/.test(m[2])) acc[name] = m[2];
                }
                if (JSON.stringify(acc) !== JSON.stringify(root.projectAccents)) {
                    root.projectAccents = acc;
                    root._releaseEmptyProjects(null);
                }
            }
        }
    }
    Process {
        id: wsEvents
        running: true
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                let ev;
                try { ev = JSON.parse(line); } catch (e) { return; }
                if (ev.WorkspacesChanged) {
                    const byId = {};
                    for (const w of ev.WorkspacesChanged.workspaces) byId[w.id] = w;
                    root._wsById = byId;
                } else if (ev.WorkspaceActiveWindowChanged) {
                    const w = root._wsById[ev.WorkspaceActiveWindowChanged.workspace_id];
                    if (!w) return;
                    w.active_window_id = ev.WorkspaceActiveWindowChanged.active_window_id;
                } else if (ev.WorkspaceActivated) {
                    const act = ev.WorkspaceActivated;
                    const byId = root._wsById;
                    const target = byId[act.id];
                    if (!target) return;
                    for (const id in byId) {
                        const w = byId[id];
                        if (w.output === target.output) w.is_active = (w.id === act.id);
                        if (act.focused) w.is_focused = (w.id === act.id);
                    }
                } else {
                    return;
                }
                root._applyWorkspaces();
            }
        }
        // niri restarting (or a broken pipe) ends the stream; reconnect.
        onExited: wsReconnect.restart()
    }
    Timer {
        id: wsReconnect
        interval: 1000
        onTriggered: { wsEvents.running = false; wsEvents.running = true; }
    }

    // Optional VPN proof provider shared with the local controls app.
    property alias vpnStatus: vpnStatusProvider
    VPNStatus { id: vpnStatusProvider }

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
                    root.netIcon = "󰀂"; root.netKind = "eth";
                } else if (t.startsWith("wifi:")) {
                    // Split on the first two colons: signal pct, then SSID
                    // (which may itself contain colons, so a naive split
                    // would truncate networks like "Foo:Bar").
                    const rest = t.slice(5);
                    const c = rest.indexOf(":");
                    const sig = parseInt(c < 0 ? rest : rest.slice(0, c)) || 0;
                    const ssid = c < 0 ? "" : rest.slice(c + 1);
                    root.netIcon = root.wifiBarsGlyph(sig); root.netKind = "wifi";
                } else {
                    root.netIcon = "󰤮"; root.netKind = "none";
                }
            }
        }
    }
    // Connects, disconnects and roaming arrive as `nmcli monitor` events
    // (wifiEventTimer below re-runs this probe), so the timer only has to
    // keep the signal-strength bars fresh.
    Timer { interval: 10000; running: root.modules.network; repeat: true; triggeredOnStart: true
        onTriggered: { netProbe.running = false; netProbe.running = true; } }

    // ---------- Network burst detection ----------
    // Samples cumulative rx+tx bytes from /proc/net/dev once per second.
    // When the per-second delta crosses the threshold and the burst is
    // armed, emits netBurst() and disarms for `burstCooldown.interval` ms
    // so a sustained download doesn't keep retriggering — this should read
    // as a rare event, not a continuous activity light.
    signal netBurst()
    property real netPrevBytes: -1
    property bool burstArmed: false
    // First sample after startup seeds netPrevBytes; arm only after a
    // settling beat, otherwise the initial delta (counter vs 0) would
    // always fire.
    Timer { interval: 2500; running: true; repeat: false
        onTriggered: root.burstArmed = true }

    Process {
        id: netBurstProbe
        running: false
        // $2 is rx_bytes, $10 is tx_bytes per /proc/net/dev's column layout.
        // Skip loopback so localhost chatter doesn't count as "network".
        // Direct argv (no shell) — saves the per-poll login-shell startup.
        command: ["awk", "NR>2 && $1!~/^lo:/ {s+=$2+$10} END {print s+0}",
                  "/proc/net/dev"]
        stdout: StdioCollector {
            onStreamFinished: {
                const cur = parseFloat(this.text.trim());
                if (isNaN(cur)) return;
                if (root.netPrevBytes < 0) { root.netPrevBytes = cur; return; }
                const delta = cur - root.netPrevBytes;
                root.netPrevBytes = cur;
                // ~1.5 MB in a 1s sample window. Low enough that an active
                // download or stream paints the arc regularly, high enough
                // that idle browser chatter doesn't.
                if (root.burstArmed && delta > 1.5 * 1024 * 1024) {
                    root.burstArmed = false;
                    root.netBurst();
                    burstCooldown.restart();
                }
            }
        }
    }
    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: { netBurstProbe.running = false; netBurstProbe.running = true; } }
    Timer { id: burstCooldown; interval: 2000; repeat: false
        onTriggered: root.burstArmed = true }

    // ---------- Idle dim ----------
    // Wayland ext-idle-notify-v1 via Quickshell. The compositor counts
    // pointer AND keyboard activity, so typing keeps the bar bright even
    // when the mouse hasn't moved. Once idle the rectangle eases to 0.7
    // opacity over 6s; the next input snaps it back over 60ms — slow
    // fade reads ambient, fast restore reads responsive.
    IdleMonitor {
        id: idleMonitor
        enabled: true
        timeout: 60
        respectInhibitors: true
    }
    readonly property bool isIdle: idleMonitor.isIdle

    // ---------- Bluetooth status ----------
    // bluez-tools path: bt-adapter --info for power state only — the
    // per-device connected count is updated by btDevicesProbe which
    // runs on-demand from the Quick panel. Keeping the 5s loop here
    // single-shell-out avoids N+1 forks on machines with several
    // paired devices.
    Process {
        id: btProbe
        running: false
        command: ["bash", "-c",
            "p=$(bluetoothctl show 2>/dev/null | awk '/Powered:/{print $2; exit}');"
            + " if [ \"$p\" = 'yes' ]; then echo on; else echo off; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = this.text.trim();
                const powered = (s === "on");
                if (root.btPowered !== powered) root.btPowered = powered;
                if (!powered) {
                    if (root.btIcon !== "󰂲") root.btIcon = "󰂲";
                    if (root.btCount !== 0)  root.btCount = 0;
                } else {
                    const icon = root.btCount > 0 ? "󰂱" : root.icoBtOn;
                    if (root.btIcon !== icon) root.btIcon = icon;
                }
            }
        }
    }
    Timer { interval: 5000; running: root.modules.bluetooth; repeat: true; triggeredOnStart: true
        onTriggered: { btProbe.running = false; btProbe.running = true; } }

    // ---------- Audio status ----------
    // Icon ramps with volume: muted → icoMute, 0 → off, <50 → low, ≥50 → high.
    Process {
        id: audioProbe
        running: false
        command: ["sh", "-c",
            "v=$(pamixer --get-volume 2>/dev/null || echo 0); "
            + "m=$(pamixer --get-mute 2>/dev/null || echo false); "
            + "printf '%s|%s' \"$v\" \"$m\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.split("|");
                if (p.length !== 2) return;
                const v = parseInt(p[0]);
                const m = p[1].trim() === "true";
                root.audioVol = isNaN(v) ? 0 : v;
                root.audioMuted = m;
                if (m) {
                    root.audioIcon = root.icoMute;
                } else if (isNaN(v) || v <= 0) {
                    root.audioIcon = root.icoVol1;
                } else if (v < 50) {
                    root.audioIcon = root.icoVol2;
                } else {
                    root.audioIcon = root.icoVol3;
                }
            }
        }
    }
    // Volume and mute changes arrive through `pactl subscribe` below (sink
    // and server events), so this is only a slow safety net in case the
    // subscription is restarting.
    Timer { interval: 30000; running: root.modules.audio || root.modules.microphone; repeat: true; triggeredOnStart: true
        onTriggered: { audioProbe.running = false; audioProbe.running = true; } }
    Timer {
        id: audioRefreshSoon
        interval: 60
        onTriggered: { audioProbe.running = false; audioProbe.running = true; }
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
                if (serialised === root._btDevicesSer) return;
                root._btDevicesSer = serialised;
                root.btDevices = devs;
                const connCount = devs.filter(d => d.connected).length;
                if (root.btCount !== connCount) root.btCount = connCount;
            }
        }
    }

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
        root.refreshWifiState();
        root.refreshWifiKnown();
      }
    }
    Timer {
      id: wifiEventTimer
      interval: 120
      onTriggered: {
        root.refreshWifiState();
        root.refreshWifiKnown();
        if (root.wifiVisible) root.refreshWifiDetails();
        if (root.modules.network) { netProbe.running = false; netProbe.running = true; }
      }
    }
    Timer {
      interval: 3000
      repeat: true
      running: root.wifiVisible
      onTriggered: {
        root.refreshWifiState();
        root.refreshWifiDetails();
      }
    }
    Timer {
      interval: 15000
      repeat: true
      running: root.wifiVisible
      onTriggered: root.requestWifiScan(false)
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
            "wifi-details", root.wifiDevice ]
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = root.wifiRadioOn && root.wifiSsid
                  ? this.text.replace(/\n$/, "").split("\t") : [];
                root.wifiConnectionDetails = ({
                    address: fields[0] || "",
                    gateway: fields[1] || "",
                    band: fields[2] || ""
                });
                root.wifiDetailsLoading = false;
            }
        }
        onExited: {
          root.wifiDetailsLoading = false;
          if (root._wifiDetailsPending) root.refreshWifiDetails();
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
          root.wifiDevice ? ["ifname", root.wifiDevice] : [])
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: {
          root.wifiScanning = false;
          root.refreshWifiState();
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
            const scan = root.parseWifiNetworks(wifiQuickOut.text);
            root.wifiRadioOn = scan.radioOn;
            const deviceLine = wifiQuickOut.text.split("\n").find(s => s.startsWith("DEVICE|"));
            root.wifiDevice = deviceLine ? deviceLine.slice(7) : "";
            const ser = JSON.stringify(scan.networks);
            if (ser !== root._wifiNetworksSer) {
              root._wifiNetworksSer = ser;
              root.wifiNetworks = scan.networks;
            }
            const active = scan.networks.find(n => n.inUse);
            const nextSsid = active ? active.ssid : "";
            const changed = root.wifiSsid !== nextSsid;
            root.wifiSsid = nextSsid;
            root.wifiSignal = active ? active.signal : 0;
            if (!nextSsid) root.wifiConnectionDetails = ({address: "", gateway: "", band: ""});
            else if (changed) root.refreshWifiDetails();
          }
          if (root._wifiQuickPending) root.refreshWifiState();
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
            root._wifiProfiles = wifiKnownOut.text.split("\n").filter(Boolean).map(line => {
              const f = root.splitWifiFields(line);
              return {uuid: f[0], ssid: f[1] || ""};
            }).filter(p => p.ssid.length > 0);
            const known = [...new Set(root._wifiProfiles.map(p => p.ssid))];
            if (JSON.stringify(known) !== JSON.stringify(root.wifiKnownSsids)) root.wifiKnownSsids = known;
          }
          if (root._wifiKnownPending) root.refreshWifiKnown();
        }
    }
    Timer {
        id: wifiKnownRefreshTimer
        interval: 30000
        repeat: true
        running: root.modules.network
        onTriggered: root.refreshWifiKnown()
    }

    // ---------- Audio sinks probe ----------
    // wpctl status's structured form: lines like
    //   "*    52. WH-1000XM4              [vol: 0.45]"
    // The leading "*" flags the current default; we capture id, label, and
    // default state. Skipped automatically when wireplumber isn't around.
    Process {
        id: audioSinksProbe
        running: false
        // Tracks the Audio top-level section AND the Sinks subsection (`sect`; `sub`
        // is an awk builtin, and using it as a variable broke this parser)
        // separately so we don't pick up Sources, Filters, or Video's
        // Sinks. Section header lines start with `├─` or `└─`; the Audio
        // section ends at the next top-level label (Video / Settings).
        command: ["bash", "-c",
            "wpctl status 2>/dev/null | awk '"
            + "  /^Audio$/                                    {sec=\"audio\"; sect=\"\"; next}"
            + "  /^[A-Z][a-zA-Z]+$/                           {sec=\"\";      sect=\"\"; next}"
            + "  /^[[:space:]]*[├└]─[[:space:]]*Sinks:/       {sect=\"sinks\"; next}"
            + "  /^[[:space:]]*[├└]─/                          {sect=\"\";      next}"
            + "  sec==\"audio\" && sect==\"sinks\" {"
            + "    star=(index($0,\"*\")>0 && index($0,\"*\")<index($0,\".\")) ? 1 : 0;"
            + "    line=$0;"
            + "    sub(/^[ │├─└*]+/, \"\", line);"
            + "    if (match(line, /^([0-9]+)\\. (.+)\\[/, m)) {"
            + "      gsub(/[ \\t]+$/, \"\", m[2]);"
            + "      printf \"%s\\t%s\\t%d\\n\", m[1], m[2], star;"
            + "    }"
            + "  }'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(s => s.length > 0);
                const sinks = lines.map(line => {
                    const f = line.split("\t");
                    return {
                        id: f[0] || "",
                        name: (f[1] || "").trim(),
                        isDefault: f[2] === "1"
                    };
                });
                const ser = JSON.stringify(sinks);
                if (ser !== root._audioSinksSer) {
                    root._audioSinksSer = ser;
                    root.audioSinks = sinks;
                }
                const def = sinks.find(s => s.isDefault);
                if (def && root.audioDefaultSink !== def.id) root.audioDefaultSink = def.id;
            }
        }
    }

    // ---------- Audio streams probe ----------
    // pactl list sink-inputs → per-app playback stream list.
    // Each output line: index\tname\tvol\tmuted
    Process {
        id: audioStreamsProbe
        running: false
        command: ["bash", "-c",
            "pactl list sink-inputs 2>/dev/null | awk '"
            + "BEGIN{idx=0;name=\"\";vol=0;muted=0}"
            + "/^Sink Input #/{if(idx>0)printf \"%s\\t%s\\t%s\\t%s\\n\",idx,name,vol,muted;idx=substr($0,index($0,\"#\")+1)+0;name=\"\";vol=0;muted=0}"
            + "/^\\tMute: /{muted=($2==\"yes\")?1:0}"
            + "/^\\tVolume: /{match($0,/[0-9]+%/);vol=int(substr($0,RSTART,RLENGTH-1))}"
            + "/application\\.name =/{n=$0;sub(/.*= /,\"\",n);sub(/^\"/,\"\",n);sub(/\"$/,\"\",n);name=n}"
            + "END{if(idx>0)printf \"%s\\t%s\\t%s\\t%s\\n\",idx,name,vol,muted}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(l => l.length > 0);
                root.audioStreams = lines.map(l => {
                    const f = l.split("\t");
                    return { index: parseInt(f[0]) || 0, name: f[1] || "Unknown", vol: parseInt(f[2]) || 0, muted: f[3] === "1" };
                });
            }
        }
    }
    Timer {
        id: audioStreamsRefreshTimer
        interval: 400
        repeat: false
        onTriggered: { audioStreamsProbe.running = false; audioStreamsProbe.running = true; }
    }

    // ---------- Audio input sources probe ----------
    // pactl list sources → mic/capture devices, skipping .monitor (loopback) sources.
    // Each output line: id\tsrcName\tfriendlyName\tvol\tmuted\tisDefault
    Process {
        id: audioInputSourcesProbe
        running: true
        command: ["bash", "-c",
            "DEF=$(pactl info 2>/dev/null | awk '/Default Source:/{print $NF}');"
            + " pactl list sources 2>/dev/null | awk -v def=\"$DEF\" '"
            + "BEGIN{idx=0;sn=\"\";name=\"\";vol=0;muted=0;isdef=0;skip=0}"
            + "/^Source #/{if(idx>0&&!skip)printf \"%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n\",idx,sn,name,vol,muted,isdef;idx=substr($0,index($0,\"#\")+1)+0;sn=\"\";name=\"\";vol=0;muted=0;isdef=0;skip=0}"
            + "/^\\tName: /{sn=$NF;if(sn~/\\.monitor$/)skip=1;if(sn==def)isdef=1}"
            + "/^\\tMute: /{muted=($2==\"yes\")?1:0}"
            + "/^\\tVolume: /{match($0,/[0-9]+%/);vol=int(substr($0,RSTART,RLENGTH-1))}"
            + "/^\\tDescription: /{n=$0;sub(/^\\tDescription: /,\"\",n);name=n}"
            + "END{if(idx>0&&!skip)printf \"%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n\",idx,sn,name,vol,muted,isdef}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(l => l.length > 0);
                root.audioInputSources = lines.map(l => {
                    const f = l.split("\t");
                    return { id: parseInt(f[0]) || 0, srcName: f[1] || "", name: f[2] || "Unknown", vol: parseInt(f[3]) || 0, muted: f[4] === "1", isDefault: f[5] === "1" };
                });
            }
        }
    }
    Timer {
        id: audioInputSourcesRefreshTimer
        interval: 400
        repeat: false
        onTriggered: { audioInputSourcesProbe.running = false; audioInputSourcesProbe.running = true; }
    }

    // Watches audio changes made anywhere (keybinds, pavucontrol, wpctl).
    // pactl subscribe emits "Event 'change' on source|sink|server #N".
    Process {
        id: pactlSourceWatcher
        running: true
        command: ["pactl", "subscribe"]
        onRunningChanged: if (!running) pactlSourceRestartTimer.start()
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(line) {
                if (line.indexOf("on source #") !== -1 || line.indexOf("on server #") !== -1)
                    audioInputSourcesRefreshTimer.restart();
                // Output volume/mute, or the default output switching.
                if ((line.indexOf("on sink #") !== -1 || line.indexOf("on server #") !== -1)
                        && (root.modules.audio || root.modules.microphone))
                    audioRefreshSoon.restart();
            }
        }
    }
    Timer {
        id: pactlSourceRestartTimer
        interval: 2000
        repeat: false
        onTriggered: pactlSourceWatcher.running = true
    }

    // ---------- Audio input streams probe ----------
    // pactl list source-outputs → per-app capture streams (e.g. OBS, Discord).
    // Each output line: index\tname\tvol\tmuted
    Process {
        id: audioInputStreamsProbe
        running: false
        command: ["bash", "-c",
            "pactl list source-outputs 2>/dev/null | awk '"
            + "BEGIN{idx=0;name=\"\";vol=0;muted=0}"
            + "/^Source Output #/{if(idx>0)printf \"%s\\t%s\\t%s\\t%s\\n\",idx,name,vol,muted;idx=substr($0,index($0,\"#\")+1)+0;name=\"\";vol=0;muted=0}"
            + "/^\\tMute: /{muted=($2==\"yes\")?1:0}"
            + "/^\\tVolume: /{match($0,/[0-9]+%/);vol=int(substr($0,RSTART,RLENGTH-1))}"
            + "/application\\.name =/{n=$0;sub(/.*= /,\"\",n);sub(/^\"/,\"\",n);sub(/\"$/,\"\",n);name=n}"
            + "END{if(idx>0)printf \"%s\\t%s\\t%s\\t%s\\n\",idx,name,vol,muted}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(l => l.length > 0);
                root.audioInputStreams = lines.map(l => {
                    const f = l.split("\t");
                    return { index: parseInt(f[0]) || 0, name: f[1] || "Unknown", vol: parseInt(f[2]) || 0, muted: f[3] === "1" };
                });
            }
        }
    }
    Timer {
        id: audioInputStreamsRefreshTimer
        interval: 400
        repeat: false
        onTriggered: { audioInputStreamsProbe.running = false; audioInputStreamsProbe.running = true; }
    }

    // ---------- Idle inhibitor ----------
    Process {
        id: idleInhibitProc
        running: root.idleInhibit
        command: ["systemd-inhibit", "--what=idle", "--who=zanken", "--why=Idle inhibitor active", "--mode=block", "sleep", "infinity"]
    }

    // Reset idle inhibitor before sleep (PrepareForSleep true) so it doesn't
    // persist across suspend/hibernate. gdbus monitor stays alive forever and
    // is restarted automatically by Quickshell if it dies.
    Process {
        id: sleepMonitor
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1",
                  "--object-path", "/org/freedesktop/login1"]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                if (line.indexOf("PrepareForSleep") !== -1 && line.indexOf("(true,)") !== -1)
                    root.idleInhibit = false;
            }
        }
    }

    // ---------- Power-profile probe ----------
    // Probe once at startup and after local changes. Also listen for daemon
    // property changes because laptop firmware keys can switch profiles
    // without going through this shell.
    function refreshPowerProfile() {
        powerProfileProbe.running = false;
        powerProfileProbe.running = true;
    }
    Process {
        id: powerProfileMonitor
        running: true
        command: ["gdbus", "monitor", "--system", "--dest", "net.hadess.PowerProfiles",
                  "--object-path", "/net/hadess/PowerProfiles"]
        stdout: SplitParser {
            onRead: function(line) {
                if (line.indexOf("PropertiesChanged") !== -1)
                    powerProfileRefreshTimer.restart();
            }
        }
    }
    Process {
        id: powerProfileProbe
        running: false
        command: ["bash", "-c",
            "cur=$(powerprofilesctl get 2>/dev/null); "
            + "if [ -z \"$cur\" ]; then echo '|'; exit 0; fi; "
            + "list=$(powerprofilesctl list 2>/dev/null | awk -F: '/^[ *]+[a-z-]+:/{gsub(/^[ *]+|:$/,\"\",$1); print $1}' | paste -sd,); "
            + "printf '%s|%s' \"$cur\" \"$list\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim().split("|");
                if (p.length !== 2) return;
                const cur = p[0] || "";
                const list = p[1] ? p[1].split(",").filter(Boolean) : [];
                if (root.powerProfile !== cur) root.powerProfile = cur;
                if (JSON.stringify(root.powerProfiles) !== JSON.stringify(list))
                    root.powerProfiles = list;
            }
        }
    }
    Component.onCompleted: {
        sysProbe.running = true;
        refreshPowerProfile();
        root.refreshWifiKnown();
        root.refreshWifiState();
        try {
            const text = notifStore.text();
            if (text && text.length > 0) {
                const saved = JSON.parse(text);
                if (Array.isArray(saved))
                    root.cardItems = saved.map(function(d) {
                        return { appName: d.appName, summary: d.summary, body: d.body, time: d.time, notif: null };
                    });
            }
        } catch(e) {}
        const savedIdle = idleStateStore.text().trim();
        try {
            const text = barStateStore.text();
            if (text && text.length > 0) {
                const s = JSON.parse(text);
                if (typeof s.doNotDisturb === "boolean") root.doNotDisturb = s.doNotDisturb;
            }
        } catch(e) {}
        if (savedIdle === "1") root.idleInhibit = true;
    }

    // ---------- Omarchy update probe ----------
    // Mirrors waybar's custom/update: zanken-update-available exits 0 and
    // prints "Omarchy update available (<tag>)" when behind, exits non-zero
    // otherwise. Network-bound (ls-remote), so the cadence matches waybar
    // at 6h; refreshOmarchyUpdateCheck() retriggers on demand.
    Process {
        id: zankenUpdateProbe
        running: false
        command: ["zanken-update-available"]
        stdout: StdioCollector { id: zankenUpdateOut }
        onExited: (code, status) => {
            if (code === 1) {
                const m = zankenUpdateOut.text.match(/\(([^)]+)\)/);
                root.zankenLatestTag = m ? m[1] : "";
                root.zankenUpdateAvailable = true;
            } else {
                root.zankenUpdateAvailable = false;
                root.zankenLatestTag = "";
            }
        }
    }
    Timer { interval: 21600000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.refreshOmarchyUpdateCheck() }

    // ---------- Screenshots list probe ----------
    // Cap at 60 entries (~5 pages) so a screenshot-heavy ~/Pictures
    // doesn't keep dozens of decoded thumbs hot.
    Process {
        id: screenshotProbe
        running: false
        command: ["sh", "-c",
            "ls -t " + Quickshell.env("HOME") + "/Pictures/Screenshots/screenshot-*.png 2>/dev/null | head -60"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(s => s.length > 0);
                root.screenshotFiles = lines.map(p => ({
                    path: p,
                    label: root.formatScreenshotLabel(p)
                }));
                if (root.screenshotPage >= root.screenshotPageCount)
                    root.screenshotPage = 0;
                root.selectedScreenshot = root.visibleScreenshots.length > 0 ? 0 : -1;
            }
        }
    }

    // copiedPath stores the path (not the index) so the ack survives
    // paging or a list refresh that lands mid-flash.
    Process { id: shotCopier; running: false }
    property string copiedPath: ""
    Timer {
        id: copiedReset
        interval: 1400
        repeat: false
        onTriggered: root.copiedPath = ""
    }
    // Hold the popup open long enough for the seal-wash flash to bloom
    // in (~80ms snap + a beat of read time) before dismissing.
    Timer {
        id: copiedDismiss
        interval: 260
        repeat: false
        onTriggered: root.screenshotsVisible = false
    }
    function copyScreenshotToClipboard(path) {
        // -t image/png so GTK/Electron paste it as an image, not a path.
        shotCopier.command = ["sh", "-c", "wl-copy -t image/png < " + JSON.stringify(path)];
        shotCopier.running = false;
        shotCopier.running = true;
        root.copiedPath = path;
        copiedReset.restart();
        if (root.screenshotsVisible) copiedDismiss.restart();
    }

    // ---------- Videos list probe ----------
    // Cache layout: ~/.cache/quickshell-desktop/video-thumbs/<md5-of-path>.{jpg,meta}
    // where .meta holds the integer duration in seconds. Both are
    // re-generated when the source is newer (`-nt`); meta is what lets warm
    // opens skip the ffprobe spawn-storm. ffmpeg/ffprobe absence is tolerated
    // (badge hides at duration 0; cell falls back to the play glyph).
    //
    // Two passes: pass 1 fans out missing thumb/meta generation in parallel
    // via xargs -P; pass 2 emits one tab-separated row per video in mtime
    // order. Cold-open of 60 fresh videos drops from minutes to seconds on
    // any multi-core box; warm-open is just 60 stat+cat round-trips.
    Process {
        id: videoProbe
        running: false
        command: ["bash", "-c",
            "CDIR=\"$HOME/.cache/quickshell-desktop/video-thumbs\"; "
          + "mkdir -p \"$CDIR\" 2>/dev/null; "
          + "PATHS=$(find \"$HOME/Videos\" -maxdepth 3 -type f "
              + "\\( -iname '*.mp4' -o -iname '*.mkv' -o -iname '*.webm' "
              + "  -o -iname '*.mov' -o -iname '*.avi' -o -iname '*.m4v' \\) "
              + "-printf '%T@\\t%p\\n' 2>/dev/null | sort -rn | head -60 | cut -f2-); "
          + "printf '%s\\n' \"$PATHS\" | xargs -r -d '\\n' -P \"$(nproc 2>/dev/null || echo 4)\" -I{} "
              + "sh -c '"
                + "path=\"$1\"; cdir=\"$2\"; "
                + "key=$(printf %s \"$path\" | md5sum | cut -c1-32); "
                + "thumb=\"$cdir/$key.jpg\"; meta=\"$cdir/$key.meta\"; "
                + "if [ ! -f \"$thumb\" ] || [ \"$path\" -nt \"$thumb\" ]; then "
                  + "command -v ffmpeg >/dev/null 2>&1 && "
                  + "ffmpeg -y -ss 1 -i \"$path\" -frames:v 1 -vf scale=320:-1 -q:v 6 \"$thumb\" </dev/null >/dev/null 2>&1 || true; "
                + "fi; "
                + "if [ ! -f \"$meta\" ] || [ \"$path\" -nt \"$meta\" ]; then "
                  + "dur=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 \"$path\" 2>/dev/null | awk \"{printf \\\"%d\\\",\\$1+0}\"); "
                  + "printf %s \"${dur:-0}\" > \"$meta\"; "
                + "fi"
              + "' _ {} \"$CDIR\"; "
          + "printf '%s\\n' \"$PATHS\" | while IFS= read -r path; do "
              + "[ -z \"$path\" ] && continue; "
              + "key=$(printf %s \"$path\" | md5sum | cut -c1-32); "
              + "thumb=\"$CDIR/$key.jpg\"; "
              + "dur=$(cat \"$CDIR/$key.meta\" 2>/dev/null); "
              + "mtime=$(stat -c %Y \"$path\" 2>/dev/null); "
              + "size=$(stat -c %s \"$path\" 2>/dev/null); "
              + "printf '%s\\t%s\\t%s\\t%s\\t%s\\n' \"$path\" \"$thumb\" \"${dur:-0}\" \"${mtime:-0}\" \"${size:-0}\"; "
          + "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(s => s.length > 0);
                root.videoFiles = lines.map(line => {
                    const f = line.split("\t");
                    return {
                        path: f[0] || "",
                        thumb: f[1] || "",
                        duration: parseInt(f[2] || "0", 10),
                        mtime: parseInt(f[3] || "0", 10),
                        size: parseInt(f[4] || "0", 10),
                        label: root.formatVideoLabel(f[0] || "")
                    };
                });
                if (root.videoPage >= root.videoPageCount)
                    root.videoPage = 0;
                root.selectedVideo = root.visibleVideos.length > 0 ? 0 : -1;
            }
        }
    }

    Process { id: vidCopier; running: false }

    // Blueprint list for the Aether popup. `aether --list-blueprints --json`
    // emits {blueprints: [{name, colors[16], lightMode, wallpaper, timestamp}]}.
    // Sorted newest-first so freshly-saved themes surface at the top.
    Process {
        id: aetherProbe
        running: false
        command: ["aether", "--list-blueprints", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let arr = [];
                try {
                    const obj = JSON.parse(this.text);
                    arr = (obj.blueprints || []).slice();
                } catch (_) { arr = []; }
                arr.sort((a, b) => (Number(b.timestamp) || 0) - (Number(a.timestamp) || 0));
                root.aetherBlueprints = arr;
                root.aetherLoading = false;
                root.selectedAether = arr.length > 0 ? 0 : -1;
            }
        }
    }
    // copiedVideo = which path is flashing on the grid; copiedVideoMode tells
    // the footer which payload landed (file URI vs raw bytes).
    property string copiedVideo: ""
    property string copiedVideoMode: ""
    Timer {
        id: copiedVideoReset
        interval: 1400
        repeat: false
        onTriggered: { root.copiedVideo = ""; root.copiedVideoMode = ""; }
    }
    Timer {
        id: copiedVideoDismiss
        interval: 260
        repeat: false
        onTriggered: root.videosVisible = false
    }

    // URI-list copy. Targets: Kdenlive (Project Bin paste), file managers,
    // GIMP, OBS, Discord/Slack/Telegram *native* (not web). wl-copy auto-
    // promotes the payload to text/plain alongside text/uri-list, so plain
    // text fields also receive the file URI in one call.
    //
    // Re-trigger vidCopier with `cmd`, then trip the cell-flash / dismiss
    // timers under the given mode. Centralised so a future third copy
    // mode can't forget a timer restart.
    function _runVideoCopy(cmd, path, mode) {
        vidCopier.command = ["sh", "-c", cmd];
        vidCopier.running = false;
        vidCopier.running = true;
        root.copiedVideo = path;
        root.copiedVideoMode = mode;
        copiedVideoReset.restart();
        if (root.videosVisible) copiedVideoDismiss.restart();
    }

    // `-n` is load-bearing: without it, wl-copy appends an LF after our CRLF,
    // and strict text/uri-list parsers (Kdenlive) read the trailing empty
    // line as a phantom second URI and reject the whole payload.
    function copyVideoUri(path) {
        const uri = "file://" + encodeURI(path);
        root._runVideoCopy(
            "printf '%s\\r\\n' " + JSON.stringify(uri) + " | wl-copy -n --type text/uri-list",
            path, "file");
    }

    // Byte copy under the auto-detected MIME (video/mp4, video/webm, …).
    // Targets: web apps that accept clipboard file paste — Discord/Slack/
    // Telegram *web*, GitHub issue editor, Notion. wl-copy holds the file
    // bytes resident until something else replaces the clipboard, so the
    // selection memory cost is the video's file size.
    function copyVideoBytes(path) {
        root._runVideoCopy("wl-copy < " + JSON.stringify(path), path, "bytes");
    }

    // ---------- Battery icon helper ----------
    // Charging needs its own glyph while the battery is gaining energy. Once
    // charging has stopped, including the briefly-stable Charging→Full edge,
    // the plug glyph communicates that AC remains connected.
    function batteryIcon() {
        if (root.batState === "Charging") {
            return root.batPower >= 0.05 ? root.icoCharging : root.icoPlug;
        }
        if (root.batState === "Full" || root.batState === "Not charging") return root.icoPlug;
        const c = root.batVal;
        const r = ["󰁺","󰁻","󰁼","󰁽","󰁾","󰁿","󰂀","󰂁","󰂂","󰁹"];
        return r[Math.min(9, Math.floor(c / 10))];
    }

    // ---------- Surfaces ----------
    Bar              { root: root }
    TooltipOverlay   { root: root }
    CalendarPopup    { root: root }
    ScreenshotsPopup { root: root }
    VideosPopup      { root: root }
    AetherPopup      { root: root }
    DisplayPopup     { root: root }
    WeatherPopup     { root: root }
    WifiPopup        { root: root }
    BluetoothPopup   { root: root }
    AudioPopup       { root: root }
    AudioInputPopup  { root: root }
    MusicPopup       { root: root }
    BatteryPopup     { root: root }
    PowerPopup       { root: root }
    SystemPopup      { root: root }
    CardsPopup       { root: root }

  IpcHandler {
    target: "vpn-status"
    function status(): string {
      return JSON.stringify({state: root.vpnStatus.state, enabled: root.vpnStatus.enabled,
        background_active: root.vpnStatus.backgroundActive,
        protected: root.vpnStatus.isProtected, uplink: root.vpnStatus.uplinkKind});
    }
    function open(): void { root.vpnStatus.open(); }
    function refresh(): void { root.vpnStatus.poll(); }
  }

    // ---------- IPC ----------
    // Lets external keybinds drive the screenshots popup. Wire up in
    // hyprland with e.g.:
    //   bind = SUPER, P, exec, qs ipc call screenshots toggle
    IpcHandler {
        target: "screenshots"
        function toggle(): void {
            if (root.screenshotsVisible) root.screenshotsVisible = false;
            else root.openScreenshots();
        }
        function open(): void { root.openScreenshots(); }
        function close(): void { root.screenshotsVisible = false; }
    }

    // bind = SUPER, V, exec, qs ipc call videos toggle
    IpcHandler {
        target: "videos"
        function toggle(): void {
            if (root.videosVisible) root.videosVisible = false;
            else root.openVideos();
        }
        function open(): void { root.openVideos(); }
        function close(): void { root.videosVisible = false; }
    }

    // bind = SUPER, W, exec, qs ipc call weather toggle
    IpcHandler {
        target: "weather"
        function toggle(): void {
            if (root.weatherVisible) root.weatherVisible = false;
            else root.openWeather();
        }
        function open(): void    { root.openWeather(); }
        function close(): void   { root.weatherVisible = false; }
        function refresh(): void { root.refreshWeather(); }
    }

    // bind = SUPER, A, exec, qs ipc call aether toggle
    IpcHandler {
        target: "aether"
        function toggle(): void {
            if (root.aetherVisible) root.aetherVisible = false;
            else root.openAether();
        }
        function open(): void  { root.openAether(); }
        function close(): void { root.aetherVisible = false; }
    }

    // bind = SUPER, D, exec, qs ipc call display toggle
    IpcHandler {
        target: "display"
        function toggle(): void {
            if (root.displayVisible) root.displayVisible = false;
            else root.openDisplay();
        }
        function open(): void  { root.openDisplay(); }
        function close(): void { root.displayVisible = false; }
        function reset(): void { root.resetDisplay(); }
        function blank(): void { root.blankScreen(); }
    }

    // bind = SUPER, C, exec, qs ipc call calendar toggle
    IpcHandler {
        target: "calendar"
        function toggle(): void {
            if (root.calendarVisible) root.calendarVisible = false;
            else root.openCalendar();
        }
        function open(): void  { root.openCalendar(); }
        function close(): void { root.calendarVisible = false; }
    }

    IpcHandler {
        target: "wifi"
        function toggle(): void {
            if (root.wifiVisible) root.wifiVisible = false;
            else root.openWifi();
        }
        function open(): void  { root.openWifi(); }
        function close(): void { root.wifiVisible = false; }
    }

    IpcHandler {
        target: "bluetooth"
        function toggle(): void {
            if (root.bluetoothVisible) root.bluetoothVisible = false;
            else root.openBluetooth();
        }
        function open(): void  { root.openBluetooth(); }
        function close(): void { root.bluetoothVisible = false; }
    }

    IpcHandler {
        target: "idle"
        function toggle(): void  { root.toggleIdleInhibit(); }
        function disable(): void { root.idleInhibit = false; }
        function enable(): void  { root.idleInhibit = true; }
    }

    IpcHandler {
        target: "notifications"
        function toggle(): void {
            if (root.notificationsVisible) root.notificationsVisible = false;
            else root.openNotifications();
        }
        function open(): void  { root.openNotifications(); }
        function close(): void { root.notificationsVisible = false; }
        function dismiss(): void {
            if (root.cardItems.length > 0)
                root.removeFromCard(root.cardItems[root.cardItems.length - 1]);
        }
        function dismissAll(): void { root.dismissAllNotifications(); }
        function toggleDnd(): void { root.doNotDisturb = !root.doNotDisturb; }
    }

    IpcHandler {
        target: "tray"
        function toggle(): void {
            if (root.trayVisible) root.trayVisible = false;
            else root.openTray();
        }
        function open(): void  { root.openTray(); }
        function close(): void { root.trayVisible = false; }
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            if (root.clipboardVisible) root.clipboardVisible = false;
            else root.openClipboard();
        }
        function open(): void  { root.openClipboard(); }
        function close(): void { root.clipboardVisible = false; }
        function clear(): void { root.clearClipHistory(); }
    }

    IpcHandler {
        target: "system"
        function toggle(): void {
            if (root.systemVisible) root.systemVisible = false;
            else root.openSystem();
        }
        function open(): void  { root.openSystem(); }
        function close(): void { root.systemVisible = false; }
    }

    // Mod+Alt+Z: the cards list under the bar logo
    IpcHandler {
        target: "cards"
        function toggle(): void {
            if (root.cardsVisible) root.cardsVisible = false;
            else root.openCards();
        }
    }

    // Mod+Escape: power menu
    IpcHandler {
        target: "power"
        function toggle(): void {
            if (root.powerVisible) root.powerVisible = false;
            else root.openPower();
        }
        function open(): void  { root.openPower(); }
        function close(): void { root.powerVisible = false; }
    }

    // ---------- MPRIS (now playing) ----------
    // Mpris.players is a live list of every player that has registered on
    // the bus. We don't bind to a single "active" one — instead the hidden
    // Repeater below subscribes to each player's signals, and on any track
    // or playback change we recompute which player to surface in the bar.
    // Prefer the registered Kaze service in every playback state. Without
    // Kaze, preserve the existing player ranking and browser exclusions.
    property MprisPlayer musicPlayer: null
    property string musicTitle: ""
    property string musicArtist: ""
    property bool   musicPlaying: false

    readonly property var _browserEntries: [
        "firefox", "chromium", "chromium-browser", "google-chrome",
        "brave-browser", "microsoft-edge", "opera", "vivaldi", "waterfox",
        "librewolf", "zen-browser", "thorium-browser"
    ]

    function refreshMusic() {
        const players = Mpris.players ? Mpris.players.values : [];
        let kazePlayer = null;
        for (let i = 0; i < players.length; i++) {
            const p = players[i];
            if (!p) continue;
            // Match the service we own, not a title/identity or a similar name.
            if (p.dbusName === "org.mpris.MediaPlayer2.kaze") {
                kazePlayer = p;
                break;
            }
        }

        let best = null;
        if (kazePlayer) {
            // While Kaze is open, Kaze remains preferred whether Playing, Paused, or Stopped.
            best = kazePlayer;
        } else {
            // Normal existing player selection fallback when Kaze is closed.
            let bestRank = -1;
            for (let i = 0; i < players.length; i++) {
                const p = players[i];
                if (!p) continue;
                const entry = (p.desktopEntry || "").toLowerCase();
                if (root._browserEntries.indexOf(entry) !== -1) continue;
                const hasTitle = !!(p.trackTitle && p.trackTitle.length > 0);
                // 2 = playing with title, 1 = paused with title, 0 = anything else.
                // Ties broken by list order, which roughly tracks bus registration.
                let rank = 0;
                if (hasTitle && p.isPlaying) rank = 2;
                else if (hasTitle) rank = 1;
                if (rank > bestRank) { best = p; bestRank = rank; }
            }
        }

        root.musicPlayer  = best;
        root.musicTitle   = best ? (best.trackTitle  || (best === kazePlayer ? "Kaze" : "")) : "";
        root.musicArtist  = best ? (best.trackArtist || "") : "";
        root.musicPlaying = best ? !!best.isPlaying : false;
    }

    function musicToggle() {
        if (root.musicPlayer && root.musicPlayer.canTogglePlaying) root.musicPlayer.togglePlaying();
    }
    function musicNext() {
        if (root.musicPlayer && root.musicPlayer.canGoNext) root.musicPlayer.next();
    }
    function musicPrev() {
        if (root.musicPlayer && root.musicPlayer.canGoPrevious) root.musicPlayer.previous();
    }
    function musicStop() {
        if (root.musicPlayer) root.musicPlayer.stop();
    }
    IpcHandler {
        target: "music"
        function title(): string   { return root.musicTitle; }
        function artist(): string  { return root.musicArtist; }
        function playing(): bool   { return root.musicPlaying; }
        function player(): string  { return root.musicPlayer ? (root.musicPlayer.desktopEntry || root.musicPlayer.identity || "unknown") : "none"; }
        function toggle(): void    { root.musicToggle(); }
        function next(): void      { root.musicNext(); }
        function prev(): void      { root.musicPrev(); }
        function stop(): void      { root.musicStop(); }
        function open(): void      { root.openMusic(); }
    }

    function openMusic() {
        root.closeAllCards();
        if (root.musicAnchorItem) root.anchorPopupTo(root.musicAnchorItem);
        root.musicVisible = true;
    }

    Connections {
        target: Mpris.players
        // Defer until the model has completed additions/removals, including a
        // crashed player. No timer or polling is needed.
        function onValuesChanged() { Qt.callLater(root.refreshMusic); }
    }

    Item {
        visible: false
        Repeater {
            model: Mpris.players
            delegate: Item {
                required property MprisPlayer modelData
                Connections {
                    target: modelData
                    function onTrackChanged()         { root.refreshMusic(); }
                    function onPostTrackChanged()     { root.refreshMusic(); }
                    function onPlaybackStateChanged() { root.refreshMusic(); }
                }
                Component.onCompleted:   root.refreshMusic()
                Component.onDestruction: Qt.callLater(root.refreshMusic)
            }
        }
    }
}
