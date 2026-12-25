"""gruvbar: a vim-style, segmented qutebrowser status bar.

Recreates the start page design's bottom bar in the real browser:

    [ MODE ][ page name ][ 1 tab  [2 tab]  3 tab ... / :command line ][ workspace ][ time ]

qutebrowser's own status bar is a single coloured strip, so this patches its
StatusBar class (qutebrowser.mainwindow.statusbar.bar) to add the blocks. It
relies on qutebrowser internals, so a qutebrowser update can break it; if that
happens install() raises, config.py catches it, and the stock bar is used.

Loaded from config.py:  import gruvbar; gruvbar.install(palette, theme_name)
"""
import datetime
import html

from qutebrowser.mainwindow.statusbar import bar
from qutebrowser.qt.core import Qt, QTimer
from qutebrowser.qt.gui import QFont, QFontMetrics
from qutebrowser.qt.widgets import QApplication, QHBoxLayout, QLabel, QSizePolicy, QWidget
from qutebrowser.utils import objreg, standarddir

import os

FONT = '"JetBrains Mono", "JetBrainsMono Nerd Font", monospace'
HEIGHT = 35  # px, as in the design
GRAIN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "grain.png")  # Figma noise, sampled from the design
SB = bar.StatusBar
CFG = {}  # filled by install(): colours + theme name


def _block(bg, fg, bold=False):
    grain = f" background-image: url({GRAIN});" if os.path.exists(GRAIN) else ""
    return (f"QLabel {{ background-color: {bg};{grain} color: {fg}; font-family: {FONT};"
            f" font-size: 13px; font-weight: {'bold' if bold else 'normal'};"
            f" padding: 0px 18px; }}")


# mode -> (label, background colour key)
MODES = {
    "normal": ("NORMAL", "yellow"),
    "insert": ("INSERT", "aqua"),
    "command": ("COMMAND", "blue"),
    "prompt": ("PROMPT", "purple"),
    "passthrough": ("PASSTHROUGH", "orange"),
    "caret": ("CARET", "purple"),
    "visual": ("VISUAL", "purple"),
}


TAB_PAD = 12      # px left/right inside each tab block (Figma: 12)
TAB_GAP = 8       # px between number and name
MAX_NAME = 22     # chars before a site name is shortened


def _tab_block(active):
    c = CFG
    if active:
        return _block(c["yellow"], c["dark"], bold=True).replace("padding: 0px 18px", f"padding: 0px {TAB_PAD}px")
    return (f"QLabel {{ background: transparent; color: {c['fg']}; font-family: {FONT};"
            f" font-size: 13px; padding: 0px {TAB_PAD}px; }}")


def _tab_html(n, name, active):
    c = CFG
    num_col = c["dark"] if active else c["yellow"]
    gap = "&nbsp;" * 1
    return f'<span style="color:{num_col}">{n}</span>'  # number only: the page block + ,T picker show names


def _tab_list(sb):
    """[(name, active)] for the window this bar belongs to."""
    try:
        tb = objreg.get("tabbed-browser", scope="window", window=sb._win_id)
        tabs = tb.widgets()
        cur = tb.widget.currentIndex()
    except Exception:
        return []
    out = []
    for i, tab in enumerate(tabs):
        try:
            name = _url_name(tab.url())
        except Exception:
            name = "?"
        if len(name) > MAX_NAME:
            name = name[:MAX_NAME - 1] + "…"
        out.append((name, i == cur))
    return out


def _render_tabs(sb):
    g = getattr(sb, "_gb", None)
    if g is None:
        return
    box = g["hints"]
    tabs = [("", active) for _, active in _tab_list(sb)]  # names not shown; keeps redraws to tab changes
    avail = max(box.width() - 12, 200)
    sig = (tuple(tabs), avail)
    if g.get("tabsig") == sig:
        return
    g["tabsig"] = sig
    fm = QFontMetrics(g["mode"].font())
    font = QFont(g["mode"].font())
    font.setFamily("JetBrains Mono")
    font.setPixelSize(13)
    fm = QFontMetrics(font)
    widths = [fm.horizontalAdvance(str(i + 1)) + 2 * TAB_PAD + 4 for i in range(len(tabs))]
    more_w = fm.horizontalAdvance("…+99") + 20
    act = next((i for i, (_, a) in enumerate(tabs) if a), 0)
    # widen a window around the active tab until it is full
    lo = hi = act
    used = widths[act] if widths else 0
    while tabs:
        grew = False
        for side in (1, -1):
            j = hi + 1 if side == 1 else lo - 1
            if 0 <= j < len(tabs):
                reserve = (more_w if (j > 0 if side == -1 else lo > 0) else 0) + (more_w if (hi + 1 < len(tabs) - 1 if side == 1 else hi < len(tabs) - 1) else 0)
                if used + widths[j] + reserve <= avail:
                    used += widths[j]
                    if side == 1:
                        hi = j
                    else:
                        lo = j
                    grew = True
        if not grew:
            break
    items = []
    if tabs and lo > 0:
        items.append(("more", f"…+{lo}", False))
    for i in range(lo, hi + 1 if tabs else 0):
        items.append(("tab", (i + 1, tabs[i][0]), tabs[i][1]))
    if tabs and hi < len(tabs) - 1:
        items.append(("more", f"…+{len(tabs) - 1 - hi}", False))
    pool = g.setdefault("tablabels", [])
    lay = box.layout()
    while len(pool) < len(items):
        l = QLabel(box)
        l.setTextFormat(Qt.TextFormat.RichText)
        l.setFixedHeight(HEIGHT)
        l.setIndent(0)
        l.setMargin(0)
        l.setContentsMargins(0, 0, 0, 0)
        l.setSizePolicy(QSizePolicy.Policy.Fixed, QSizePolicy.Policy.Fixed)
        lay.insertWidget(lay.count() - 1, l)  # before the stretch
        pool.append(l)
    for l, (kind, val, active) in zip(pool, items):
        if kind == "more":
            l.setStyleSheet(_tab_block(False).replace(f"color: {CFG['fg']}", f"color: {CFG['muted']}"))
            l.setText(html.escape(val))
        else:
            l.setStyleSheet(_tab_block(active))
            l.setText(_tab_html(val[0], val[1], active))
        l.adjustSize()
        l.show()
    for l in pool[len(items):]:
        l.hide()


def _current_mode(sb):
    f = sb._color_flags
    if f.command:
        return "command"
    if f.prompt:
        return "prompt"
    if f.insert:
        return "insert"
    if f.passthrough:
        return "passthrough"
    caret = getattr(f, "caret", None)
    if caret is not None and caret != bar.ColorFlags.CaretMode.off:
        return "visual" if caret == bar.ColorFlags.CaretMode.selection else "caret"
    return "normal"


def _url_name(url):
    if url is None or not url.isValid() or url.isEmpty():
        return "new tab"
    scheme = url.scheme()
    if scheme == "file":
        return url.fileName() or url.path()
    if scheme in ("qute", "chrome", "about"):
        return f"{scheme}:{url.host() or url.path()}"
    host = url.host()
    return host[4:] if host.startswith("www.") else (host or url.toDisplayString())


def _page_name(sb):
    try:
        tab = sb._current_tab()
        url = tab.url() if tab is not None else None
    except Exception:
        return ""
    return _url_name(url)


def _refresh(sb):
    g = getattr(sb, "_gb", None)
    if g is None:
        return
    mode = _current_mode(sb)
    label, colkey = MODES[mode]
    g["mode"].setText(label)
    g["mode"].setStyleSheet(_block(CFG[colkey], CFG["dark"], bold=True))
    _tick(sb)


WS_STATE = os.path.join(standarddir.data(), "workspace")  # per copy: the work copy's says "work"


def _workspace():
    try:
        with open(WS_STATE) as f:
            return f.read().strip() or None
    except OSError:
        return None


def _tick(sb):
    try:
        g = getattr(sb, "_gb", None)
        if g is None:
            return
        g["theme"].setText(_workspace() or "main")  # current workspace (qb-workspace default: main)
        g["page"].setText(_page_name(sb))
        _render_tabs(sb)
        g["time"].setText(datetime.datetime.now().strftime("%H:%M"))
    except RuntimeError:  # window (and its bar) closed, e.g. during a workspace switch
        t = getattr(sb, "_gb", {}).get("timer") if not isinstance(sb, type(None)) else None
        try:
            t and t.stop()
        except RuntimeError:
            pass


def _style(sb):
    g = sb._gb
    for k in ("mode", "page", "hints", "theme", "time"):
        g[k].setFixedHeight(HEIGHT)
    g["page"].setStyleSheet(_block(CFG["bg3"], CFG["fg"]))
    g["hints"].setObjectName("gbtabs")
    g["hints"].setAttribute(Qt.WidgetAttribute.WA_StyledBackground, True)
    g["hints"].setStyleSheet(f"QWidget#gbtabs {{ background-color: {CFG['bg2']}; background-image: url({GRAIN}); }}")
    g.pop("tabsig", None)
    if g["hints"].layout() is not None:
        g["hints"].layout().setContentsMargins(0, 0, 0, 0)
    g["theme"].setStyleSheet(_block(CFG["bg3"], CFG["fg"]))
    g["theme"].setText(_workspace() or "main")
    g["time"].setStyleSheet(_block(CFG["aqua"], CFG["dark"], bold=True))
    _refresh(sb)


def _build(sb):
    if getattr(sb, "_gb", None) is not None:
        # :config-source imports a fresh copy of this module; rewire the old timer to it
        t = sb._gb.get("timer")
        if t is not None:
            try:
                t.timeout.disconnect()
            except TypeError:
                pass
            t.timeout.connect(lambda: _tick(sb))
        _style(sb)
        return
    hb = sb._hbox
    hb.setSpacing(0)
    hb.setContentsMargins(0, 0, 0, 0)
    mk = lambda: QLabel(sb)
    g = sb._gb = {"mode": mk(), "page": mk(), "hints": QWidget(sb), "theme": mk(), "time": mk()}
    for k, w in g.items():
        if k == "hints":
            w.setFixedHeight(HEIGHT)
            w.setContentsMargins(0, 0, 0, 0)
            continue
        w.setSizePolicy(QSizePolicy.Policy.Fixed, QSizePolicy.Policy.Fixed)
        w.setFixedHeight(HEIGHT)
        w.setIndent(0)     # Qt adds ~4px per side by default; the design has exactly 18px
        w.setMargin(0)
        w.setContentsMargins(0, 0, 0, 0)
    g["hints"].setSizePolicy(QSizePolicy.Policy.Ignored, QSizePolicy.Policy.Fixed)
    tl = QHBoxLayout(g["hints"])
    tl.setContentsMargins(0, 0, 0, 0)  # flush with the page block, like the other blocks
    tl.setSpacing(0)
    tl.addStretch(1)
    # [mode][page] [stack: hints | :command] [theme][time]
    hb.insertWidget(0, g["mode"])
    hb.insertWidget(1, g["page"])
    sb._stack.addWidget(g["hints"])
    sb._stack.setContentsMargins(0, 0, 0, 0)
    sb._stack.setCurrentWidget(g["hints"])
    hb.setStretch(2, 1)
    hb.addWidget(g["theme"])
    hb.addWidget(g["time"])
    t = QTimer(sb)
    t.timeout.connect(lambda: _tick(sb))
    t.start(1000)
    g["timer"] = t
    _style(sb)


def _wrap(name, after):
    """Replace SB.<name> with orig + after(self).

    The wrapper looks up `after` at call time in SB._gb_afters, because Qt
    signal connections made when a window opened keep pointing at whatever
    wrapper existed then; a fixed closure would keep running old code after
    :config-source (seen as tab names flashing in the bar).
    """
    origs = SB.__dict__.get("_gb_origs") or {}
    SB._gb_origs = origs
    afters = SB.__dict__.get("_gb_afters") or {}
    SB._gb_afters = afters
    afters[name] = after
    if getattr(SB.__dict__.get(name), "_gb_dynamic", False):
        return  # already a dynamic wrapper: it will call the new `after`
    orig = origs.setdefault(name, getattr(SB, name))

    def wrapper(self, *a, **kw):
        r = orig(self, *a, **kw)
        try:
            SB._gb_afters[name](self)
        except Exception:
            pass
        return r
    wrapper.__name__ = orig.__name__
    wrapper.__wrapped__ = orig
    wrapper._gb_dynamic = True
    setattr(SB, name, wrapper)


def _show_hints(self):
    g = getattr(self, "_gb", None)
    if g is not None:
        self._stack.setCurrentWidget(g["hints"])


def install(palette, theme):
    CFG.clear()
    CFG.update(palette)
    CFG["theme"] = theme
    _wrap("__init__", _build)
    _wrap("set_mode_active", _refresh)
    _wrap("on_caret_selection_toggled", _refresh)
    _wrap("on_tab_changed", _tick)
    _wrap("_hide_cmd_widget", _show_hints)
    _wrap("_set_hbox_padding", lambda self: self._hbox.setContentsMargins(0, 0, 0, 0))
    # :config-source on a running browser: upgrade/restyle bars that already exist
    app = QApplication.instance()
    if app is not None:
        for w in app.allWidgets():
            if isinstance(w, SB):
                _build(w)
