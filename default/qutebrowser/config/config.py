"""
Zanken qutebrowser config: Gruvbox theme, segmented bar (gruvbar.py), start page,
workspaces and lazy tabs. Installed by `zanken-setup-qutebrowser`.

This file is yours to edit; press `cs` to reload it. Running the setup command
again replaces it after saving a backup. Logins, bookmarks and history are never touched.
"""

config.load_autoconfig(False)

import json
import os

# ---- theme -------------------------------------------------------------------
# Pick one: "catppuccin" (Mocha), "gruvbox" (dark), or "noctalia" (wallpaper colors
# from ~/.config/noctalia/colors.json). After changing it, press `cs` to reload.
THEME = "gruvbox"

# Role names follow Noctalia's colors.json, so every theme plugs into the same rules.
PALETTES = {
    "catppuccin": {  # Catppuccin Mocha
        "mSurface": "#1e1e2e",          # base
        "mShadow": "#11111b",           # crust
        "mSurfaceVariant": "#313244",   # surface0
        "mHover": "#45475a",            # surface1
        "mOutline": "#6c7086",          # overlay0
        "mOnSurface": "#cdd6f4",        # text
        "mOnSurfaceVariant": "#a6adc8", # subtext0
        "mPrimary": "#cba6f7",          # mauve
        "mOnPrimary": "#11111b",
        "mSecondary": "#89b4fa",        # blue
        "mOnSecondary": "#11111b",
        "mTertiary": "#fab387",         # peach
        "mOnTertiary": "#11111b",
        "mError": "#f38ba8",            # red
        "mOnError": "#11111b",
        "mWarning": "#f9e2af",          # yellow
        "mSuccess": "#a6e3a1",          # green
    },
    "gruvbox": {  # Gruvbox dark (medium contrast)
        "mSurface": "#282828",          # bg0
        "mShadow": "#1d2021",           # bg0_h
        "mSurfaceVariant": "#3c3836",   # bg1
        "mHover": "#504945",            # bg2
        "mOutline": "#7c6f64",          # bg4
        "mOnSurface": "#ebdbb2",        # fg
        "mOnSurfaceVariant": "#a89984", # fg4
        "mPrimary": "#fabd2f",          # yellow
        "mOnPrimary": "#1d2021",
        "mSecondary": "#8ec07c",        # aqua
        "mOnSecondary": "#1d2021",
        "mTertiary": "#fe8019",         # orange
        "mOnTertiary": "#1d2021",
        "mError": "#fb4934",            # red
        "mOnError": "#1d2021",
        "mWarning": "#fe8019",          # orange
        "mSuccess": "#b8bb26",          # green
    },
}

n = None
if THEME in PALETTES:
    n = PALETTES[THEME]
else:
    noctalia_colors_path = os.path.expanduser("~/.config/noctalia/colors.json")
    if os.path.exists(noctalia_colors_path):
        with open(noctalia_colors_path) as f:
            n = json.load(f)
        n.setdefault("mWarning", n["mTertiary"])
        n.setdefault("mSuccess", n["mSecondary"])

if n:
    bg, bg2, bg3 = n["mSurface"], n["mSurfaceVariant"], n.get("mHover", n["mSurfaceVariant"])
    fg, fg2 = n["mOnSurface"], n["mOnSurfaceVariant"]
    accent, on_accent = n["mPrimary"], n["mOnPrimary"]
    ok, warn, err = n["mSuccess"], n["mWarning"], n["mError"]
    outline = n.get("mOutline", fg2)

    # completion (the :open / command popup)
    c.colors.completion.fg = fg
    c.colors.completion.odd.bg = bg
    c.colors.completion.even.bg = bg
    c.colors.completion.category.bg = bg2
    c.colors.completion.category.fg = accent
    c.colors.completion.category.border.top = bg2
    c.colors.completion.category.border.bottom = bg2
    c.colors.completion.item.selected.bg = accent
    c.colors.completion.item.selected.fg = on_accent
    c.colors.completion.item.selected.border.top = accent
    c.colors.completion.item.selected.border.bottom = accent
    c.colors.completion.item.selected.match.fg = on_accent
    c.colors.completion.match.fg = n["mTertiary"]
    c.colors.completion.scrollbar.bg = bg
    c.colors.completion.scrollbar.fg = outline

    # statusbar
    # vim-style bar like the start page design: grey bar, mode shown by its colour
    c.colors.statusbar.normal.bg = bg2
    c.colors.statusbar.normal.fg = fg
    c.colors.statusbar.insert.bg = bg2
    c.colors.statusbar.insert.fg = fg
    c.colors.statusbar.command.bg = bg2
    c.colors.statusbar.command.fg = fg
    c.colors.statusbar.passthrough.bg = bg2
    c.colors.statusbar.passthrough.fg = fg
    c.colors.statusbar.caret.bg = bg2
    c.colors.statusbar.caret.fg = fg
    c.colors.statusbar.caret.selection.bg = bg2
    c.colors.statusbar.caret.selection.fg = fg
    c.colors.statusbar.private.bg = bg3
    c.colors.statusbar.private.fg = fg
    c.colors.statusbar.progress.bg = accent
    c.colors.statusbar.url.fg = fg
    c.colors.statusbar.url.hover.fg = n["mSecondary"]
    c.colors.statusbar.url.success.http.fg = fg
    c.colors.statusbar.url.success.https.fg = ok
    c.colors.statusbar.url.warn.fg = warn
    c.colors.statusbar.url.error.fg = err

    # tabs
    c.colors.tabs.bar.bg = bg
    c.colors.tabs.even.bg = bg
    c.colors.tabs.odd.bg = bg
    c.colors.tabs.even.fg = fg2
    c.colors.tabs.odd.fg = fg2
    c.colors.tabs.selected.even.bg = accent
    c.colors.tabs.selected.odd.bg = accent
    c.colors.tabs.selected.even.fg = on_accent
    c.colors.tabs.selected.odd.fg = on_accent
    c.colors.tabs.pinned.even.bg = bg2
    c.colors.tabs.pinned.odd.bg = bg2
    c.colors.tabs.pinned.even.fg = fg
    c.colors.tabs.pinned.odd.fg = fg
    c.colors.tabs.pinned.selected.even.bg = accent
    c.colors.tabs.pinned.selected.odd.bg = accent
    c.colors.tabs.pinned.selected.even.fg = on_accent
    c.colors.tabs.pinned.selected.odd.fg = on_accent
    c.colors.tabs.indicator.start = n["mSecondary"]
    c.colors.tabs.indicator.stop = ok
    c.colors.tabs.indicator.error = err

    # hints (f / F link labels)
    # solid accent tag + dark bold text: readable on any page, even over video
    c.colors.hints.bg = accent
    c.colors.hints.fg = on_accent
    c.colors.hints.match.fg = outline          # letters already typed fade out
    c.hints.border = "1px solid " + n.get("mShadow", on_accent)
    c.hints.radius = 4
    c.fonts.hints = "bold 11pt monospace"

    # keyhint popup, messages, prompts, downloads, right-click menu
    c.colors.keyhint.bg = bg
    c.colors.keyhint.fg = fg
    c.colors.keyhint.suffix.fg = accent
    c.colors.messages.info.bg = bg
    c.colors.messages.info.fg = fg
    c.colors.messages.info.border = bg2
    c.colors.messages.warning.bg = warn
    c.colors.messages.warning.fg = on_accent
    c.colors.messages.warning.border = warn
    c.colors.messages.error.bg = err
    c.colors.messages.error.fg = n.get("mOnError", on_accent)
    c.colors.messages.error.border = err
    c.colors.prompts.bg = bg2
    c.colors.prompts.fg = fg
    c.colors.prompts.border = "1px solid " + accent
    c.colors.prompts.selected.bg = accent
    c.colors.prompts.selected.fg = on_accent
    c.colors.downloads.bar.bg = bg
    c.colors.downloads.start.bg = n["mSecondary"]
    c.colors.downloads.start.fg = on_accent
    c.colors.downloads.stop.bg = ok
    c.colors.downloads.stop.fg = on_accent
    c.colors.downloads.error.bg = err
    c.colors.downloads.error.fg = on_accent
    c.colors.contextmenu.menu.bg = bg
    c.colors.contextmenu.menu.fg = fg
    c.colors.contextmenu.selected.bg = accent
    c.colors.contextmenu.selected.fg = on_accent
    c.colors.contextmenu.disabled.bg = bg
    c.colors.contextmenu.disabled.fg = outline

    # page background shown before a site paints (avoids white flashes)
    c.colors.webpage.bg = bg


# set Dark-Mode
# config.set("colors.webpage.darkmode.enabled", True)

# developer tools and qutebrowser's own pages need these
for _p in ('chrome-devtools://*', 'devtools://*'):
    config.set('content.cookies.accept', 'all', _p)
    config.set('content.images', True, _p)
    config.set('content.javascript.enabled', True, _p)
for _p in ('chrome://*/*', 'qute://*/*'):
    config.set('content.javascript.enabled', True, _p)

# Google refuses to sign in with the default user agent
config.set('content.headers.user_agent', 'Mozilla/5.0 ({os_info}; rv:162.0) Gecko/20100101 Firefox/162.0', 'https://accounts.google.com/*')

# qutebrowser reports a config error on every start when this directory is missing.
os.makedirs(os.path.expanduser('~/Downloads'), exist_ok=True)
c.downloads.location.directory = '~/Downloads'

#Startup Page
startpage = "file://" + os.path.expanduser("~/.config/qutebrowser/startPage/start.html")
c.url.start_pages = [startpage]
c.url.default_page = startpage

c.tabs.title.format = "{audio}{current_title}"
c.fonts.web.size.default = 14

# tabs and statusbar default visibility
c.tabs.show = "never"
c.statusbar.show = "always"   # xb still toggles it
c.statusbar.padding = {"top": 0, "bottom": 0, "left": 0, "right": 0}
c.statusbar.widgets = []      # gruvbar draws its own blocks
c.fonts.statusbar = "10pt JetBrainsMono Nerd Font"

# gruvbar: segmented vim-style bar from the start page design (see gruvbar.py).
# [ MODE ][ page ][ key hints / :command ][ theme ][ time ]. Falls back to the
# stock bar if a qutebrowser update breaks it.
if n:
    if THEME == "gruvbox":
        _bar = {"yellow": "#fabd2f", "aqua": "#8ec07c", "blue": "#83a598", "purple": "#d3869b",
                "orange": "#fe8019", "dark": "#1d2021", "bg2": "#3c3836", "bg3": "#504945", "fg": "#ebdbb2",
                "fg2": "#a89984", "muted": "#7c6f64"}
    else:
        _bar = {"yellow": n["mPrimary"], "aqua": n["mSecondary"], "blue": n["mSecondary"],
                "purple": n["mTertiary"], "orange": n["mTertiary"], "dark": n.get("mShadow", n["mOnPrimary"]),
                "bg2": n["mSurfaceVariant"], "bg3": n.get("mHover", n["mSurfaceVariant"]), "fg": n["mOnSurface"],
                "fg2": n["mOnSurfaceVariant"], "muted": n.get("mOutline", n["mOnSurfaceVariant"])}
    try:
        import importlib, gruvbar
        importlib.reload(gruvbar)
        gruvbar.install(_bar, THEME)
    except Exception as _e:  # keep the browser usable with the stock bar
        c.statusbar.widgets = ["keypress", "search_match", "url", "scroll", "history", "tabs", "progress", "clock:%H:%M"]
        c.statusbar.padding = {"top": 6, "bottom": 6, "left": 12, "right": 12}
        print("gruvbar disabled:", repr(_e))

# typing just a shortcut (e.g. `!yt`) opens that site's homepage instead of searching for it
c.url.open_base_url = True
c.url.searchengines = {
    'DEFAULT': 'https://www.google.com/search?q={}',   # used when you type words, not a URL
    '!ddg': 'https://duckduckgo.com/?q={}',
    '!am': 'https://www.amazon.com/s?k={}',
    '!aw': 'https://wiki.archlinux.org/?search={}',
    '!goog': 'https://www.google.com/search?q={}',
    '!hoog': 'https://hoogle.haskell.org/?hoogle={}',
    '!re': 'https://www.reddit.com/r/{}',
    '!ub': 'https://www.urbandictionary.com/define.php?term={}',
    '!wiki': 'https://en.wikipedia.org/wiki/{}',
    '!yt': 'https://www.youtube.com/results?search_query={}',
    '!gh': 'https://github.com/search?q={}'
}

c.completion.open_categories = ['searchengines', 'quickmarks', 'bookmarks', 'history', 'filesystem']

c.auto_save.session = True  # reopen last tabs after quit/restart (like Zen)
c.session.lazy_restore = True
# lazytabs.py: restored tabs only load when opened (qutebrowser's own placeholder
# fired for every tab during restore, so everything loaded in the background)
try:
    import importlib, lazytabs
    importlib.reload(lazytabs)
    lazytabs.install()
except Exception as _e:
    print("lazytabs disabled:", _e)

# hint configuration
c.hints.chars = "asdfghjkl"
c.hints.min_chars = 1

c.hints.padding = {"top": 1, "bottom": 1, "left": 5, "right": 5}

c.hints.scatter = True
c.hints.auto_follow = "unique-match"
# c.hints.selectors = {
#     "all": [
#         "a[href]",          # links only
#         "button",           # buttons
#         "input:not([type=hidden])",  # visible inputs
#         "textarea",
#         "select"
#     ]
# }

# keybinding changes
_videos = os.path.expanduser('~/Videos')
config.bind('=', 'cmd-set-text -s :open')
# config.bind('h', 'history')
config.bind('cc', 'hint images spawn sh -c "cliphist link {hint-url}"')
config.bind('cs', 'cmd-set-text -s :config-source')
config.bind('M', 'hint links spawn mpv {hint-url}')
config.bind('Z', 'hint links spawn -d foot -e yt-dlp -P ' + _videos + ' {hint-url}')  # pick a link -> download
config.bind('t', 'cmd-set-text -s :open -t')
config.bind('xb', 'config-cycle statusbar.show always never')
config.bind('xt', 'config-cycle tabs.show always never')
config.bind('xx', 'config-cycle statusbar.show always never;; config-cycle tabs.show always never')
config.bind('T', 'hint links tab')
config.bind('pP', 'open -- {primary}')
config.bind('pp', 'open -- {clipboard}')
config.bind('pt', 'open -t -- {clipboard}')
config.bind('qm', 'macro-record')
config.bind('<ctrl-y>', 'spawn -d foot -e yt-dlp -P ' + _videos + ' {url}')  # download the current page
config.bind('tT', 'config-cycle tabs.position top left')
config.bind('gJ', 'tab-move +')
config.bind('gK', 'tab-move -')
config.bind('gm', 'tab-move')
config.bind(',h', 'history')
config.bind(',ba', 'bookmark-add')
# Isolated "work" workspace = this same config run as a second copy with
# --basedir ~/.local/share/qutebrowser-work (own cookies/logins/history).
# Its window title ends in [work] so qb-workspace can find it with niri.
IS_WORK = config.datadir.parent.name == "qutebrowser-work"
if IS_WORK:
    c.window.title_format = "{perc}{current_title}{title_sep}qutebrowser [work]"

# workspaces (Zen-style): ~/.local/share/qutebrowser/userscripts/qb-workspace
# shared ones are session tab-groups; 'work' is the isolated copy above
# ,1-,4 switch to the names in workspaces.txt; ,W pick or create one; ,M move this tab to another
_ws = [l.strip() for l in open(os.path.join(config.configdir, "workspaces.txt")) if l.strip()] \
    if os.path.exists(os.path.join(config.configdir, "workspaces.txt")) else ["main", "work", "study", "social"]
for _i, _name in enumerate(_ws[:9], start=1):
    config.bind(f",{_i}", f"spawn --userscript qb-workspace switch {_name}")
config.bind(",W", "spawn --userscript qb-workspace pick")
config.bind(",M", "spawn --userscript qb-workspace movepick")
config.bind(",T", "spawn --userscript qb-tabs")   # tab picker (wofi); Alt+1-9 jumps directly

# start page cards: ,g1 = general #1 (github), ,w2 = work #2, ,s4 = social #4 ...
# calls startOpen() defined in startPage/start.html; does nothing on other pages
for _grp, _count in (("g", 5), ("w", 4), ("s", 4)):
    for _i in range(1, _count + 1):
        config.bind(f",{_grp}{_i}", f"jseval -q -w main window.startOpen && startOpen('{_grp}', {_i})")

# unbind
# config.unbind('h')

# dark mode setup
# ask sites for their own dark theme; don't force-invert sites that lack one
c.colors.webpage.preferred_color_scheme = 'dark'
c.colors.webpage.darkmode.enabled = False
# QtWebEngine tells page scripts "dark" but still sends "light" in this request
# header, and Google picks its theme from the header. Send the right value there.
config.set('content.headers.custom', {'Sec-CH-Prefers-Color-Scheme': 'dark'}, 'https://www.google.com/*')

# styles, cosmetics
c.tabs.padding = {'top': 5, 'bottom': 5, 'left': 9, 'right': 9}
c.tabs.indicator.width = 0 # no tab indicators
# c.window.transparent = True # apparently not needed
c.tabs.width = '7%'

# fonts
c.fonts.default_family = []
c.fonts.default_size = '13pt'
c.fonts.web.family.fixed = 'monospace'
c.fonts.web.family.sans_serif = 'monospace'
c.fonts.web.family.serif = 'monospace'
c.fonts.web.family.standard = 'monospace'


# privacy - adjust these settings based on your preference
# config.set("completion.cmd_history_max_items", 0)
# config.set("content.private_browsing", True)
config.set("content.webgl", False, "*")
config.set("content.canvas_reading", False)
# ...except on sites that need them: Figma is a WebGL app and crashes on load
# ("Tainted canvases may not be exported") without canvas reading.
# Add sites to this tuple if another web app stays blank.
WEBAPP_SITES = (
    "*://*.figma.com/*", "*://figma.com/*",
)
for _site in WEBAPP_SITES:
    config.set("content.webgl", True, _site)
    config.set("content.canvas_reading", True, _site)
config.set("content.geolocation", False)
config.set("content.webrtc_ip_handling_policy", "default-public-interface-only")
config.set("content.cookies.accept", "all")
config.set("content.cookies.store", True)
# config.set("content.javascript.enabled", False) # tsh keybind to toggle
c.content.local_content_can_access_remote_urls = True

# blocks ads and trackers; run :adblock-update once to download the filter lists
c.content.blocking.enabled = True
c.content.blocking.method = 'auto'   # python-adblock when installed, else a hosts list

c.messages.timeout = 5000
c.downloads.remove_finished = 5000
