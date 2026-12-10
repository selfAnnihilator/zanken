import QtQuick
import Quickshell
import Quickshell.Io

// Screenshots and screen recordings for their cards and OmniMenu's
// tiles: the file lists, paging and selection for the grids, labels, and
// copy-to-clipboard actions. The cards' visibility, the OmniMenu-embedded
// flags and the open functions stay in Navbar. Navbar creates this as
// `root.captures`.
Item {
    id: cap

    required property var nav

    property int screenshotPage: 0
    readonly property int screenshotsPerPage: 12
    property var screenshotFiles: []
    property int selectedScreenshot: -1

    function refreshScreenshots() {
        screenshotProbe.running = false;
        screenshotProbe.running = true;
    }

    // Move selection by `delta` thumbs along the grid's reading order;
    // wraps across pages when stepping off either edge.
    function moveScreenshotSelection(delta) {
        if (cap.screenshotFiles.length === 0) return;
        const visible = cap.visibleScreenshots;
        const next = cap.selectedScreenshot + delta;
        if (next < 0 && cap.screenshotPage > 0) {
            cap.screenshotPage--;
            cap.selectedScreenshot = Math.min(
                cap.screenshotsPerPage - 1,
                cap.screenshotFiles.length - cap.screenshotPage * cap.screenshotsPerPage - 1
            );
        } else if (next >= visible.length && cap.screenshotPage < cap.screenshotPageCount - 1) {
            cap.screenshotPage++;
            cap.selectedScreenshot = 0;
        } else if (next >= 0 && next < visible.length) {
            cap.selectedScreenshot = next;
        }
    }

    // Row step (±4). Stays within the current page.
    function moveScreenshotRow(delta) {
        const visible = cap.visibleScreenshots;
        const next = cap.selectedScreenshot + delta * 4;
        if (next >= 0 && next < visible.length) cap.selectedScreenshot = next;
    }

    function pageScreenshots(delta) {
        const next = cap.screenshotPage + delta;
        if (next >= 0 && next < cap.screenshotPageCount) {
            cap.screenshotPage = next;
            cap.selectedScreenshot = 0;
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
        if (!cap.nav.screenshotsShown) return [];
        const start = cap.screenshotPage * cap.screenshotsPerPage;
        return cap.screenshotFiles.slice(start, start + cap.screenshotsPerPage);
    }

    readonly property var selectedScreenshotEntry:
        cap.selectedScreenshot >= 0 ? (cap.visibleScreenshots[cap.selectedScreenshot] || null) : null

    readonly property int screenshotPageCount: {
        if (cap.screenshotFiles.length === 0) return 1;
        return Math.ceil(cap.screenshotFiles.length / cap.screenshotsPerPage);
    }

    property int videoPage: 0
    readonly property int videosPerPage: 12
    property var videoFiles: []
    property int selectedVideo: -1

    function refreshVideos() {
        videoProbe.running = false;
        videoProbe.running = true;
    }

    function moveVideoSelection(delta) {
        if (cap.videoFiles.length === 0) return;
        const visible = cap.visibleVideos;
        const next = cap.selectedVideo + delta;
        if (next < 0 && cap.videoPage > 0) {
            cap.videoPage--;
            cap.selectedVideo = Math.min(
                cap.videosPerPage - 1,
                cap.videoFiles.length - cap.videoPage * cap.videosPerPage - 1
            );
        } else if (next >= visible.length && cap.videoPage < cap.videoPageCount - 1) {
            cap.videoPage++;
            cap.selectedVideo = 0;
        } else if (next >= 0 && next < visible.length) {
            cap.selectedVideo = next;
        }
    }

    function moveVideoRow(delta) {
        const visible = cap.visibleVideos;
        const next = cap.selectedVideo + delta * 4;
        if (next >= 0 && next < visible.length) cap.selectedVideo = next;
    }

    function pageVideos(delta) {
        const next = cap.videoPage + delta;
        if (next >= 0 && next < cap.videoPageCount) {
            cap.videoPage = next;
            cap.selectedVideo = 0;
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
        if (!cap.nav.videosShown) return [];
        const start = cap.videoPage * cap.videosPerPage;
        return cap.videoFiles.slice(start, start + cap.videosPerPage);
    }

    readonly property var selectedVideoEntry:
        cap.selectedVideo >= 0 ? (cap.visibleVideos[cap.selectedVideo] || null) : null

    readonly property int videoPageCount: {
        if (cap.videoFiles.length === 0) return 1;
        return Math.ceil(cap.videoFiles.length / cap.videosPerPage);
    }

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
                cap.screenshotFiles = lines.map(p => ({
                    path: p,
                    label: cap.formatScreenshotLabel(p)
                }));
                if (cap.screenshotPage >= cap.screenshotPageCount)
                    cap.screenshotPage = 0;
                cap.selectedScreenshot = cap.visibleScreenshots.length > 0 ? 0 : -1;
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
        onTriggered: cap.copiedPath = ""
    }
    // Hold the popup open long enough for the seal-wash flash to bloom
    // in (~80ms snap + a beat of read time) before dismissing.
    Timer {
        id: copiedDismiss
        interval: 260
        repeat: false
        onTriggered: cap.nav.screenshotsVisible = false
    }
    function copyScreenshotToClipboard(path) {
        // -t image/png so GTK/Electron paste it as an image, not a path.
        shotCopier.command = ["sh", "-c", "wl-copy -t image/png < " + JSON.stringify(path)];
        shotCopier.running = false;
        shotCopier.running = true;
        cap.copiedPath = path;
        copiedReset.restart();
        if (cap.nav.screenshotsVisible) copiedDismiss.restart();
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
                cap.videoFiles = lines.map(line => {
                    const f = line.split("\t");
                    return {
                        path: f[0] || "",
                        thumb: f[1] || "",
                        duration: parseInt(f[2] || "0", 10),
                        mtime: parseInt(f[3] || "0", 10),
                        size: parseInt(f[4] || "0", 10),
                        label: cap.formatVideoLabel(f[0] || "")
                    };
                });
                if (cap.videoPage >= cap.videoPageCount)
                    cap.videoPage = 0;
                cap.selectedVideo = cap.visibleVideos.length > 0 ? 0 : -1;
            }
        }
    }

    Process { id: vidCopier; running: false }

    // copiedVideo = which path is flashing on the grid; copiedVideoMode tells
    // the footer which payload landed (file URI vs raw bytes).
    property string copiedVideo: ""
    property string copiedVideoMode: ""
    Timer {
        id: copiedVideoReset
        interval: 1400
        repeat: false
        onTriggered: { cap.copiedVideo = ""; cap.copiedVideoMode = ""; }
    }
    Timer {
        id: copiedVideoDismiss
        interval: 260
        repeat: false
        onTriggered: cap.nav.videosVisible = false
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
        cap.copiedVideo = path;
        cap.copiedVideoMode = mode;
        copiedVideoReset.restart();
        if (cap.nav.videosVisible) copiedVideoDismiss.restart();
    }

    // `-n` is load-bearing: without it, wl-copy appends an LF after our CRLF,
    // and strict text/uri-list parsers (Kdenlive) read the trailing empty
    // line as a phantom second URI and reject the whole payload.
    function copyVideoUri(path) {
        const uri = "file://" + encodeURI(path);
        cap._runVideoCopy(
            "printf '%s\\r\\n' " + JSON.stringify(uri) + " | wl-copy -n --type text/uri-list",
            path, "file");
    }

    // Byte copy under the auto-detected MIME (video/mp4, video/webm, …).
    // Targets: web apps that accept clipboard file paste — Discord/Slack/
    // Telegram *web*, GitHub issue editor, Notion. wl-copy holds the file
    // bytes resident until something else replaces the clipboard, so the
    // selection memory cost is the video's file size.
    function copyVideoBytes(path) {
        cap._runVideoCopy("wl-copy < " + JSON.stringify(path), path, "bytes");
    }
}
