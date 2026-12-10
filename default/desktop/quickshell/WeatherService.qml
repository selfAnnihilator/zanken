import QtQuick
import QtCore
import Quickshell
import Quickshell.Io

// Weather for the bar icon and the weather card, from one wttr.in
// ?format=j1 fetch every 30 minutes (right-click the bar icon to force
// one). The place comes from ~/.config/zanken/weather/location, a single
// line such as "Oslo" or "lat,lon"; no file means wttr.in's IP
// geolocation. The last good forecast is cached so the card is filled at
// start and kept when offline. Navbar creates this as `root.weather`.
Item {
    id: weather

    required property var nav

    readonly property string locationPath: Quickshell.env("HOME") + "/.config/zanken/weather/location"
    property string location: ""
    property bool   loaded: false
    // A refresh failed; whatever is shown is from an earlier fetch.
    property bool   unavailable: false
    property string place: ""
    property real   tempC: 0
    property real   feelsC: 0
    property int    windKmh: 0
    property string windDir: ""
    property int    humidity: 0
    property int    uv: 0
    property string desc: ""
    property int    code: 0
    property string sunrise: ""
    property string sunset: ""
    property real   highC: 0
    property real   lowC: 0
    property var    forecast: []
    property string updatedAt: ""
    // When the shown forecast was fetched (ms); 0 = never.
    property real   fetchedAt: 0

    // Mirrors zanken-weather-icon's case statement so the bar glyph stays
    // honest when a manual location overrides IP geolocation. `night`
    // swaps the variants for codes that have one.
    function glyph(code, night) {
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

    // Reading nav.mm (the minute from the 1 Hz telemetry tick) makes this
    // recompute when the minute rolls, so dusk flips the glyph without a
    // fresh fetch.
    readonly property bool isNight: {
        weather.nav.mm;
        const sr = weather.parseClock(weather.sunrise);
        const ss = weather.parseClock(weather.sunset);
        if (sr < 0 || ss < 0) return false;
        const now = new Date();
        const cur = now.getHours() * 60 + now.getMinutes();
        return cur < sr || cur >= ss;
    }
    readonly property string icon: weather.loaded ? weather.glyph(weather.code, weather.isNight) : ""

    function fmtTemp(c) {
        const v = Math.round(c);
        return (v > 0 ? "+" : "") + v + "°";
    }

    function refresh() { probe.running = false; probe.running = true; }
    function editLocation() {
        weather.nav.run("mkdir -p \"$(dirname " + JSON.stringify(weather.locationPath) + ")\""
                 + " && touch " + JSON.stringify(weather.locationPath)
                 + " && zanken-launch-editor " + JSON.stringify(weather.locationPath));
        weather.nav.weatherVisible = false;
    }

    // ---------- Location file ----------
    FileView {
        id: locFile
        path: weather.locationPath
        watchChanges: true
        onFileChanged: reload()
        // No location file = auto-geo; still show the cached forecast.
        onLoadFailed: weather.loadCache()
        onLoaded: {
            weather.location = locFile.text().trim();
            weather.loadCache();
            // false→true edge so an in-flight probe doesn't swallow the
            // new URL on a runtime location edit.
            if (!weather.nav.modules.weather) return;
            weather.refresh();
        }
    }

    // ---------- Fetch ----------
    // wttr.in rate-limits; we cap at one fetch per 30 minutes plus
    // refresh-on-demand. The location segment is empty for auto-geo and
    // a URL-encoded city otherwise, so "São Paulo" or "New York" work
    // without escaping by hand.
    readonly property string url: {
        const loc = weather.location;
        return "https://wttr.in/" + (loc ? encodeURIComponent(loc) : "") + "?format=j1";
    }
    Process {
        id: probe
        running: false
        command: ["bash", "-c",
            "URL=" + JSON.stringify(weather.url) + ";"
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
                if (weather.apply(txt, now)) {
                    // Keep it for the next start, tagged with time and place.
                    cache.setText(now + "\t" + weather.url + "\t" + txt);
                } else {
                    // Offline: whatever is shown (maybe from the cache) stays,
                    // marked unavailable so the card can say so.
                    weather.unavailable = true;
                }
            }
        }
    }

    // Initial fetch is driven by locFile.onLoaded; this only handles the
    // half-hourly refresh once the bar is settled.
    Timer {
        interval: 1800000
        running: weather.nav.modules.weather
        repeat: true
        onTriggered: weather.refresh()
    }

    // ---------- Cache ----------
    // Last good forecast, replayed at start so the card is never empty
    // while wttr.in is slow or unreachable. Ignored if the place changed.
    FileView {
        id: cache
        path: StandardPaths.writableLocation(StandardPaths.CacheLocation) + "/weather.txt"
        blockLoading: true
    }
    function loadCache() {
        if (weather.loaded) return;
        const parts = (cache.text() || "").split("\t");
        if (parts.length < 3 || parts[1] !== weather.url) return;
        weather.apply(parts.slice(2).join("\t"), parseInt(parts[0]) || 0);
    }

    // Parses one `OK|…` probe line into the properties above. Returns
    // false (changing nothing) for anything else.
    function apply(txt, at) {
        if (!txt.startsWith("OK|")) return false;
        const p = txt.substring(3).split("|");
        if (p.length < 21) return false;
        weather.place    = p[0];
        weather.tempC    = parseFloat(p[1]);
        weather.feelsC   = parseFloat(p[2]);
        weather.windKmh  = parseInt(p[3]);
        weather.windDir  = p[4];
        weather.humidity = parseInt(p[5]);
        weather.uv       = parseInt(p[6]);
        weather.desc     = p[7];
        weather.code     = parseInt(p[8]);
        weather.sunrise  = p[9];
        weather.sunset   = p[10];
        weather.highC    = parseFloat(p[11]);
        weather.lowC     = parseFloat(p[12]);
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
        weather.forecast = days;
        weather.fetchedAt = at;
        weather.updatedAt = weather.age(at);
        weather.loaded = true;
        weather.unavailable = false;
        return true;
    }
    // "08:42" for today, "9 DEC 08:42" for older fetches.
    function age(ms) {
        if (!ms) return "";
        const d = new Date(ms);
        const hm = Qt.formatTime(d, "hh:mm");
        return d.toDateString() === new Date().toDateString()
            ? hm : Qt.formatDate(d, "d MMM").toUpperCase() + " " + hm;
    }
}
