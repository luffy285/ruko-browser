# AGENTS.md

- Run with a static server: `python3 -m http.server 5173 --bind 127.0.0.1` (plain HTML/CSS/JS, no build step).
- The app is a TV browser start page. Navigation state (history/bookmarks) lives in localStorage; the last visited URL is restored on reload.
- Search suggestions come from DuckDuckGo's autocomplete endpoint (`/ac/?q=`); it may be blocked by CORS in some contexts — the UI degrades gracefully (no suggestions).
- Favicons are fetched from `https://www.google.com/s2/favicons?domain=...` with a first-letter fallback.
- The pre-built channel package `ruko-browser.zip` is committed at the repo root.
