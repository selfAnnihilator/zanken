"""lazytabs: make session.lazy_restore actually lazy.

qutebrowser 3.7's QtWebEngine history loader (`_load_items_workaround`, a Qt
5.15 workaround) skips the qute://back placeholder and loads the real URL, so
every restored tab loaded at once (Figma, dashboards, ...) and
`session.lazy_restore` did nothing.

With this module, while a session is restored:
  * each tab remembers its real URL (`tab._lz_pending`) and saved session data
    (`tab._lz_saved`) and shows a qute://back placeholder instead;
  * a tab loads its real URL when it is the current tab and still is after
    SETTLE_MS (restoring makes every new tab current for an instant): the
    visible tab after startup / a workspace switch, or when you switch to it;
  * saving a session writes never-opened tabs from their stored data, so no
    URLs or history are lost.

Only SessionManager is patched at config time. qutebrowser drops modules first
imported while config.py runs, so the history loader is patched lazily, at the
first restore, and wake-up signals are connected per tab and per window.
"""
import copy
import sys
import urllib.parse

from qutebrowser.misc import sessions
from qutebrowser.qt.core import QTimer, QUrl

SM = sessions.SessionManager
SETTLE_MS = 600
WEBENGINETAB = "qutebrowser.browser.webengine.webenginetab"


def _orig(cls, name):
    key = f"_lz_orig_{name}"
    if key not in cls.__dict__:
        setattr(cls, key, getattr(cls, name))
    return cls.__dict__[key]


def _api(name):
    """Latest implementation (signal lambdas outlive :config-source reloads)."""
    return SM._lz_api[name]


# ---- history loader: remember instead of loading -------------------------

def _load_items_workaround(self, items):
    tab = self._tab
    from qutebrowser.config import config as qbconfig
    if not (items and getattr(tab, "_lz_restoring", False) and qbconfig.val.session.lazy_restore):
        hp = sys.modules[WEBENGINETAB].WebEngineHistoryPrivate
        return hp.__dict__["_lz_orig__load_items_workaround"](self, items)
    cur_idx = next((i for i, it in enumerate(items) if it.active), len(items) - 1)
    url = items[cur_idx].url
    if (url.scheme(), url.host()) == ("qute", "back") and cur_idx >= 1:
        cur_idx -= 1
        url = items[cur_idx].url
    tab._lz_pending = url
    title = items[cur_idx].title or url.toDisplayString()
    tab.load_url(QUrl("qute://back#" + urllib.parse.quote(title)))


def _blank_back(url):
    """qute://back as an empty page in the theme's page colour (no "Suspended" text),
    so the moment before the real page loads is barely visible."""
    import html
    from qutebrowser.config import config as qbconfig
    try:
        bg = qbconfig.val.colors.webpage.bg.name()
    except Exception:
        bg = "#1d2021"
    title = html.escape(urllib.parse.unquote(url.fragment()))
    return "text/html", (f"<!doctype html><html><head><meta charset='utf-8'><title>{title}</title>"
                         f"<style>html,body{{margin:0;height:100%;background:{bg}}}</style>"
                         f"</head><body></body></html>")


def _ensure_history_patch():
    from qutebrowser.browser import qutescheme  # runtime import: stays loaded
    if qutescheme._HANDLERS.get("back") is not _blank_back:
        qutescheme._HANDLERS["back"] = _blank_back
    from qutebrowser.browser.webengine import webenginetab  # runtime import: stays loaded
    hp = webenginetab.WebEngineHistoryPrivate
    _orig(hp, "_load_items_workaround")
    if hp.__dict__.get("_load_items_workaround") is not _load_items_workaround:
        hp._load_items_workaround = _load_items_workaround


# ---- wake-up ---------------------------------------------------------------

def _browser_of(tab):
    from qutebrowser.utils import objreg
    return objreg.get("tabbed-browser", scope="window", window=tab.win_id)


def _wake_if_current(tab):
    if tab is None or getattr(tab, "_lz_pending", None) is None:
        return

    def check():
        try:
            if getattr(tab, "_lz_pending", None) is None:
                return
            if tab is _browser_of(tab).widget.currentWidget():
                url = tab._lz_pending
                tab._lz_pending = None
                tab._lz_saved = None
                tab.load_url(url)
        except (RuntimeError, KeyError):  # tab or window closed meanwhile
            pass
    QTimer.singleShot(SETTLE_MS, check)


def _hook(tab):
    if not getattr(tab, "_lz_hooked", False):
        tab._lz_hooked = True
        tab.load_finished.connect(lambda ok, t=tab: _api("wake")(t))
    try:
        tb = _browser_of(tab)
    except KeyError:
        return
    if not getattr(tb, "_lz_hooked", False):
        tb._lz_hooked = True
        tb.widget.currentChanged.connect(
            lambda idx, b=tb: _api("wake")(b.widget.widget(idx)) if idx >= 0 else None)


# ---- SessionManager patches -----------------------------------------------

def _load_tab(self, new_tab, data):
    try:
        _ensure_history_patch()
        _hook(new_tab)
    except Exception as e:  # never break session loading
        print("lazytabs:", e)
    new_tab._lz_saved = copy.deepcopy(data)
    new_tab._lz_restoring = True
    try:
        return _orig(SM, "_load_tab")(self, new_tab, data)
    finally:
        new_tab._lz_restoring = False


def _save_tab(self, tab, active, with_history=True):
    if getattr(tab, "_lz_pending", None) is not None and getattr(tab, "_lz_saved", None):
        data = copy.deepcopy(tab._lz_saved)
        data.pop("active", None)
        if active:
            data["active"] = True
        return data
    return _orig(SM, "_save_tab")(self, tab, active, with_history)


def install():
    for name in ("_load_tab", "_save_tab"):
        if not callable(getattr(SM, name, None)):
            raise RuntimeError(f"SessionManager.{name} missing")
        _orig(SM, name)
    SM._lz_api = {"wake": _wake_if_current}
    SM._load_tab = _load_tab
    SM._save_tab = _save_tab
    if WEBENGINETAB in sys.modules:  # :config-source on a running browser
        _ensure_history_patch()
