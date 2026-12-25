# qutebrowser start page (Gruvbox)

Built from the Figma design "qutebrowser start — gruvbox".
Pairs with `../gruvbar.py`, which draws the design's bottom bar as the browser's
real status bar, so the page itself has no status line.

- `start.html` — markup + script (clock, greeting, date, search, chips, keys)
- `style.css` — layout; `colors.css` — Gruvbox palette
- `assets/grain.png` — the design's Figma noise, sampled from an export

Live data: the network chip checks `cloudflare.com/cdn-cgi/trace` for WARP (cached
5 min) and the weather chip uses `wttr.in` (location from IP, cached 30 min). Both
hide or fall back quietly when offline.

In normal mode type `,` + group + number: `,g1` github, `,w2` linkedin, `,s4` youtube
(bindings in `../config.py` call `startOpen()` in `start.html`).

The bare keys (`g`/`w`/`s` pick a group, `1`–`5` open, `/` search, `esc` clear) only reach
the page when qutebrowser is not in normal mode (insert or passthrough), because
qutebrowser handles those keys itself in normal mode (`/` there is find-in-page).
In normal mode use `gi` to jump into the search box (shown on its badge) and `f` hints for links.
