(() => {
  "use strict";

  // Ruko Browser — remote-friendly TV browser start page.
  // State (history/bookmarks) lives in localStorage; the last URL is restored on reload.
  // Search suggestions: DuckDuckGo autocomplete (degrades gracefully if blocked).
  // Favicons: Google favicon service with first-letter fallback.

  const HISTORY_KEY = "ruko-browser-history";
  const BOOKMARKS_KEY = "ruko-browser-bookmarks";
  const SESSION_KEY = "ruko-browser-session";
  const MAX_HISTORY = 20;
  const SEARCH_ENGINES = {
    bing: {
      label: "Bing",
      search: "https://www.bing.com/search?q=",
      suggest: "https://api.bing.com/osjson.aspx?query=",
      titleHost: "www.bing.com",
    },
    google: {
      label: "Google",
      search: "https://www.google.com/search?q=",
      suggest: "https://suggestqueries.google.com/complete/search?client=firefox&q=",
      titleHost: "www.google.com",
    },
    duckduckgo: {
      label: "DuckDuckGo",
      search: "https://duckduckgo.com/?q=",
      suggest: "https://duckduckgo.com/ac/?q=",
      titleHost: "duckduckgo.com",
    },
  };
  const SEARCH_ENGINE_KEY = "ruko-browser-search-engine";
  const DEFAULT_ENGINE = "bing";

  const elements = {
    address: document.querySelector("#address"),
    searchEngine: document.querySelector("#search-engine"),
    form: document.querySelector("#address-form"),
    startPage: document.querySelector("#start-page"),
    pageView: document.querySelector("#page-view"),
    frame: document.querySelector("#web-page"),
    loading: document.querySelector("#loading-bar"),
    pageError: document.querySelector("#page-error"),
    back: document.querySelector("#back"),
    forward: document.querySelector("#forward"),
    home: document.querySelector("#home"),
    reload: document.querySelector("#reload"),
    bookmark: document.querySelector("#bookmark"),
    openExternal: document.querySelector("#open-external"),
    errorOpen: document.querySelector("#error-open"),
    bookmarksList: document.querySelector("#bookmarks-list"),
    historyList: document.querySelector("#history-list"),
    bookmarkCount: document.querySelector("#bookmark-count"),
    clearHistory: document.querySelector("#clear-history"),
    suggestions: document.querySelector("#suggestions"),
    toast: document.querySelector("#toast"),
  };

  let history = readStorage(HISTORY_KEY, []);
  let bookmarks = readStorage(BOOKMARKS_KEY, []);
  let currentUrl = "";
  let navigation = [];
  let navigationIndex = -1;
  let toastTimer;
  let loadTimer;
  let suggestController;
  let navCache = [];
  let searchEngine = readSearchEngine();
  if (!SEARCH_ENGINES[searchEngine]) searchEngine = DEFAULT_ENGINE;

  function readStorage(key, fallback) {
    try {
      const value = JSON.parse(localStorage.getItem(key) || "null");
      return Array.isArray(value)
        ? value.filter((item) => {
            if (!item || typeof item.url !== "string") return false;
            try {
              return ["http:", "https:"].includes(new URL(item.url).protocol);
            } catch {
              return false;
            }
          })
        : fallback;
    } catch {
      return fallback;
    }
  }

  function readSession() {
    try {
      const value = localStorage.getItem(SESSION_KEY);
      return typeof value === "string" ? value : "";
    } catch {
      return "";
    }
  }

  function saveStorage(key, value) {
    try {
      localStorage.setItem(key, JSON.stringify(value));
    } catch {
      showToast("Couldn’t save changes. Check this browser’s storage settings.");
    }
  }

  function readSearchEngine() {
    try {
      const value = localStorage.getItem(SEARCH_ENGINE_KEY);
      return typeof value === "string" && SEARCH_ENGINES[value] ? value : DEFAULT_ENGINE;
    } catch {
      return DEFAULT_ENGINE;
    }
  }

  function writeSearchEngine(value) {
    try {
      localStorage.setItem(SEARCH_ENGINE_KEY, value);
    } catch {
      showToast("Couldn’t save search engine. Check this browser’s storage settings.");
    }
  }

  function normalizeInput(raw) {
    if (typeof raw !== "string") return null;
    const value = raw.trim();
    if (!value) return null;
    if (/\s/.test(value) || (!value.includes(".") && !/^(https?:\/\/|localhost\b)/i.test(value))) {
      return `${SEARCH_ENGINES[searchEngine].search}${encodeURIComponent(value)}`;
    }
    const candidate = /^[a-z][a-z\d+.-]*:\/\//i.test(value) ? value : `https://${value}`;
    try {
      const url = new URL(candidate);
      if (url.protocol !== "http:" && url.protocol !== "https:") return null;
      return url.href;
    } catch {
      return null;
    }
  }

  function titleFor(url) {
    try {
      const parsed = new URL(url);
      const engine = Object.values(SEARCH_ENGINES).find((e) => parsed.hostname === e.titleHost);
      if (engine && parsed.searchParams.has("q")) {
        return parsed.searchParams.get("q") || "Web search";
      }
      return parsed.hostname.replace(/^www\./, "");
    } catch {
      return url;
    }
  }

  function showToast(message) {
    clearTimeout(toastTimer);
    elements.toast.textContent = message;
    elements.toast.classList.add("visible");
    toastTimer = setTimeout(() => elements.toast.classList.remove("visible"), 2800);
  }

  function showLoading() {
    elements.loading.classList.add("active");
  }

  function hideLoading() {
    elements.loading.classList.remove("active");
  }

  function hideSuggestions() {
    if (suggestController) { suggestController.abort(); suggestController = null; }
    elements.suggestions.hidden = true;
    elements.suggestions.replaceChildren();
  }

  function setPage(url, { record = true } = {}) {
    currentUrl = url;
    if (record) {
      navigation = navigation.slice(0, navigationIndex + 1);
      navigation.push(url);
      navigationIndex = navigation.length - 1;
      try { localStorage.setItem(SESSION_KEY, url); } catch {}
    }
    elements.back.disabled = navigationIndex <= 0;
    elements.forward.disabled = navigationIndex < 0 || navigationIndex >= navigation.length - 1;
    elements.address.value = url;
    elements.startPage.hidden = true;
    elements.pageView.hidden = false;
    elements.pageError.hidden = true;
    elements.frame.hidden = false;
    elements.bookmark.disabled = false;
    elements.openExternal.disabled = false;
    const isBookmarked = bookmarks.some((item) => item.url === url);
    elements.bookmark.setAttribute("aria-pressed", String(isBookmarked));
    elements.bookmark.setAttribute("aria-label", isBookmarked ? "Remove bookmark" : "Bookmark this page");

    if (record) {
      history = [{ url, title: titleFor(url) }, ...history.filter((item) => item.url !== url)].slice(0, MAX_HISTORY);
      saveStorage(HISTORY_KEY, history);
      renderSavedItems();
    }

    hideSuggestions();
    navCache = [];
    clearTimeout(loadTimer);
    showLoading();
    elements.frame.src = url;
    loadTimer = setTimeout(() => {
      if (currentUrl === url && !elements.frame.hidden) {
        hideLoading();
        elements.pageError.hidden = false;
      }
    }, 10000);
  }

  function go(raw) {
    const url = normalizeInput(raw);
    if (!url) {
      showToast("Enter a valid website address or search term.");
      elements.address.focus();
      return;
    }
    setPage(url);
  }

  function showStartPage() {
    elements.pageView.hidden = true;
    elements.startPage.hidden = false;
    elements.pageError.hidden = true;
    elements.frame.hidden = true;
    elements.frame.src = "about:blank";
    hideLoading();
    currentUrl = "";
    elements.bookmark.disabled = true;
    elements.openExternal.disabled = true;
    elements.back.disabled = navigationIndex <= 0;
    elements.forward.disabled = navigationIndex < 0 || navigationIndex >= navigation.length - 1;
    refreshNavCache();
  }

  function renderSavedItems() {
    renderList(elements.bookmarksList, bookmarks, "No bookmarks yet.");
    renderList(elements.historyList, history.slice(0, 5), "Your recent pages will appear here.");
    elements.bookmarkCount.textContent = bookmarks.length ? `${bookmarks.length}` : "";
    elements.clearHistory.hidden = history.length === 0;
    refreshNavCache();
  }

  function fallbackIcon(host) {
    const span = document.createElement("span");
    span.className = "saved-favicon";
    span.setAttribute("aria-hidden", "true");
    span.textContent = (host.replace(/^www\./, "").charAt(0) || "W").toUpperCase();
    return span;
  }

  function renderList(container, items, emptyText) {
    container.replaceChildren();
    if (!items.length) {
      const empty = document.createElement("p");
      empty.className = "empty-label";
      empty.textContent = emptyText;
      container.append(empty);
      return;
    }
    for (const item of items) {
      const button = document.createElement("button");
      button.className = "saved-item";
      button.type = "button";
      button.addEventListener("click", () => setPage(item.url));

      let host;
      try { host = new URL(item.url).hostname; } catch { host = item.url; }

      const favicon = document.createElement("img");
      favicon.className = "saved-favicon";
      favicon.alt = "";
      favicon.loading = "lazy";
      favicon.decoding = "async";
      favicon.src = `${FAVICON_URL}${encodeURIComponent(host)}&sz=32`;
      favicon.addEventListener("error", () => {
        favicon.replaceWith(fallbackIcon(host));
      });

      const text = document.createElement("span");
      text.className = "saved-text";
      const title = document.createElement("span");
      title.className = "saved-title";
      title.textContent = item.title || titleFor(item.url);
      const url = document.createElement("span");
      url.className = "saved-url";
      url.textContent = host;
      text.append(title, url);
      button.append(favicon, text);
      container.append(button);
    }
  }

  function toggleBookmark() {
    if (!currentUrl) return;
    const existing = bookmarks.findIndex((item) => item.url === currentUrl);
    if (existing >= 0) {
      bookmarks.splice(existing, 1);
      showToast("Bookmark removed.");
    } else {
      bookmarks.unshift({ url: currentUrl, title: titleFor(currentUrl) });
      showToast("Page bookmarked.");
    }
    saveStorage(BOOKMARKS_KEY, bookmarks);
    renderSavedItems();
    elements.bookmark.setAttribute("aria-pressed", String(existing < 0));
    elements.bookmark.setAttribute("aria-label", existing < 0 ? "Remove bookmark" : "Bookmark this page");
  }

  function goBack() {
    if (navigationIndex <= 0) return;
    navigationIndex -= 1;
    setPage(navigation[navigationIndex], { record: false });
  }

  function chooseSuggestion(phrase) {
    elements.address.value = phrase;
    hideSuggestions();
    go(phrase);
  }

  function highlightMatches(label, query, phrase) {
    label.replaceChildren();
    const q = query.toLowerCase();
    const p = phrase.toLowerCase();
    let i = 0;
    let found = false;
    while (i < phrase.length) {
      const idx = p.indexOf(q, i);
      if (idx === -1) {
        label.append(document.createTextNode(phrase.slice(i)));
        break;
      }
      if (idx > i) label.append(document.createTextNode(phrase.slice(i, idx)));
      const b = document.createElement("b");
      b.textContent = phrase.slice(idx, idx + q.length);
      label.append(b);
      i = idx + q.length;
      found = true;
    }
    if (!found) label.textContent = phrase;
  }

  function renderSuggestions(query, phrases) {
    elements.suggestions.replaceChildren();
    if (!phrases.length) { elements.suggestions.hidden = true; return; }
    for (const phrase of phrases) {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "suggestion";
      const icon = document.createElement("span");
      icon.className = "suggestion-icon";
      icon.setAttribute("aria-hidden", "true");
      icon.textContent = "⌕";
      const label = document.createElement("span");
      label.className = "suggestion-text";
      highlightMatches(label, query, phrase);
      btn.append(icon, label);
      btn.addEventListener("mousedown", (e) => { e.preventDefault(); chooseSuggestion(phrase); });
      btn.addEventListener("click", () => chooseSuggestion(phrase));
      elements.suggestions.append(btn);
    }
    elements.suggestions.hidden = false;
  }

  async function updateSuggestions(raw) {
    if (suggestController) suggestController.abort();
    const value = raw.trim();
    const looksLikeUrl = !/\s/.test(value) && (value.includes(".") || /^(https?:\/\/|localhost\b)/i.test(value));
    if (!value || looksLikeUrl) { hideSuggestions(); return; }
    suggestController = new AbortController();
    try {
      const res = await fetch(SEARCH_ENGINES[searchEngine].suggest + encodeURIComponent(value), {
        signal: suggestController.signal,
      });
      if (!res.ok) throw new Error("bad");
      const data = await res.json();
      if (!Array.isArray(data)) throw new Error("shape");
      const phrases = data.map((d) => d && d.phrase).filter(Boolean).slice(0, 7);
      renderSuggestions(value, phrases);
    } catch (err) {
      if (err.name !== "AbortError") hideSuggestions();
    }
  }

  function refreshNavCache() {
    if (!elements.pageView.hidden) { navCache = []; return; }
    const controls = [...document.querySelectorAll("button:not(:disabled), a[href], input:not(:disabled)")]
      .filter((el) => el.getClientRects().length && !el.closest("[hidden]") && !el.closest(".suggestions"));
    navCache = controls.map((el) => ({ el, rect: el.getBoundingClientRect() }));
  }

  function bestTarget(direction) {
    const [dx, dy] = direction;
    const current = document.activeElement;
    if (!navCache.length) refreshNavCache();
    const source = current.getBoundingClientRect();
    const sx = source.left + source.width / 2;
    const sy = source.top + source.height / 2;
    let best;
    let bestScore = Infinity;
    for (const { el, rect } of navCache) {
      if (el === current) continue;
      const x = rect.left + rect.width / 2;
      const y = rect.top + rect.height / 2;
      const primary = dx ? (x - sx) * dx : (y - sy) * dy;
      if (primary <= 2) continue;
      const secondary = dx ? Math.abs(y - sy) : Math.abs(x - sx);
      const score = primary + secondary * 2.5;
      if (score < bestScore) { best = el; bestScore = score; }
    }
    return best;
  }

  elements.form.addEventListener("submit", (event) => {
    event.preventDefault();
    hideSuggestions();
    go(elements.address.value);
  });
  elements.address.addEventListener("input", () => {
    void updateSuggestions(elements.address.value);
  });
  elements.address.addEventListener("blur", () => {
    setTimeout(hideSuggestions, 150);
  });
  elements.back.addEventListener("click", goBack);
  elements.forward.addEventListener("click", () => {
    if (navigationIndex >= navigation.length - 1) return;
    navigationIndex += 1;
    setPage(navigation[navigationIndex], { record: false });
  });
  elements.home.addEventListener("click", showStartPage);
  elements.reload.addEventListener("click", () => {
    if (currentUrl) {
      elements.pageError.hidden = true;
      hideLoading();
      showLoading();
      elements.frame.src = currentUrl;
    } else {
      elements.address.focus();
    }
  });
  elements.bookmark.addEventListener("click", toggleBookmark);
  const openExternal = () => {
    if (currentUrl) window.open(currentUrl, "_blank", "noopener,noreferrer");
  };
  elements.openExternal.addEventListener("click", openExternal);
  elements.errorOpen.addEventListener("click", openExternal);
  elements.frame.addEventListener("load", () => {
    clearTimeout(loadTimer);
    hideLoading();
    elements.pageError.hidden = true;
    elements.frame.hidden = false;
    if (!elements.pageView.hidden) elements.frame.focus();
  });
  elements.clearHistory.addEventListener("click", () => {
    history = [];
    saveStorage(HISTORY_KEY, history);
    renderSavedItems();
    showToast("Recent pages cleared.");
  });
  document.querySelectorAll(".site-card").forEach((card) => {
    card.addEventListener("click", (event) => {
      const url = card.dataset.url || card.getAttribute("href");
      if (!url) return;
      event.preventDefault();
      go(url);
    });
  });

  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape") {
      if (!elements.suggestions.hidden) { hideSuggestions(); return; }
      if (!elements.pageView.hidden) {
        showStartPage();
        elements.address.focus();
        return;
      }
    }
    if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === "l") {
      event.preventDefault();
      elements.address.focus();
      elements.address.select();
      return;
    }
    if (event.altKey && event.key === "ArrowLeft") {
      event.preventDefault();
      goBack();
      return;
    }
    if (event.altKey && event.key === "ArrowRight") {
      event.preventDefault();
      elements.forward.click();
      return;
    }
    if (event.key === "/" && !["INPUT", "TEXTAREA"].includes(document.activeElement.tagName)) {
      event.preventDefault();
      elements.address.focus();
      return;
    }

    const direction = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[event.key];
    if (!direction || event.altKey || event.ctrlKey || event.metaKey) return;
    if (document.activeElement === elements.address && event.key === "ArrowDown") {
      event.preventDefault();
      elements.form.querySelector("button[type=submit]").focus();
      return;
    }
    if (document.activeElement === elements.form.querySelector("button[type=submit]") && event.key === "ArrowDown") {
      const firstShortcut = document.querySelector(".quick-links a[href], .quick-links button");
      if (firstShortcut) {
        event.preventDefault();
        firstShortcut.focus();
        return;
      }
    }
    if (["INPUT", "TEXTAREA"].includes(document.activeElement.tagName)) return;
    const target = bestTarget(direction);
    if (target) {
      event.preventDefault();
      target.focus();
    }
  });

  let refreshRaf;
  window.addEventListener("resize", () => {
    cancelAnimationFrame(refreshRaf);
    refreshRaf = requestAnimationFrame(refreshNavCache);
  });
  elements.startPage.addEventListener("scroll", () => {
    cancelAnimationFrame(refreshRaf);
    refreshRaf = requestAnimationFrame(refreshNavCache);
  }, { passive: true });

  function restoreSession() {
    const url = readSession();
    if (url) {
      const clean = normalizeInput(url);
      if (clean) { setPage(clean); return true; }
    }
    return false;
  }

  renderSavedItems();
  elements.searchEngine.value = searchEngine;
  elements.searchEngine.addEventListener("change", (event) => {
    searchEngine = event.target.value;
    writeSearchEngine(searchEngine);
  });
  if (!restoreSession()) {
    elements.address.focus();
  }
})();
