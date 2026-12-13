(() => {
  "use strict";

  const HISTORY_KEY = "ruko-browser-history";
  const BOOKMARKS_KEY = "ruko-browser-bookmarks";
  const MAX_HISTORY = 20;
  const SEARCH_URL = "https://duckduckgo.com/?q=";

  const elements = {
    address: document.querySelector("#address"),
    form: document.querySelector("#address-form"),
    startPage: document.querySelector("#start-page"),
    pageView: document.querySelector("#page-view"),
    frame: document.querySelector("#web-page"),
    pageError: document.querySelector("#page-error"),
    back: document.querySelector("#back"),
    forward: document.querySelector("#forward"),
    reload: document.querySelector("#reload"),
    bookmark: document.querySelector("#bookmark"),
    openExternal: document.querySelector("#open-external"),
    errorOpen: document.querySelector("#error-open"),
    bookmarksList: document.querySelector("#bookmarks-list"),
    historyList: document.querySelector("#history-list"),
    bookmarkCount: document.querySelector("#bookmark-count"),
    clearHistory: document.querySelector("#clear-history"),
    toast: document.querySelector("#toast"),
  };

  let history = readStorage(HISTORY_KEY, []);
  let bookmarks = readStorage(BOOKMARKS_KEY, []);
  let currentUrl = "";
  let navigation = [];
  let navigationIndex = -1;
  let toastTimer;
  let loadTimer;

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

  function saveStorage(key, value) {
    try {
      localStorage.setItem(key, JSON.stringify(value));
    } catch {
      showToast("Couldn’t save changes. Check this browser’s storage settings.");
    }
  }

  function normalizeInput(raw) {
    if (typeof raw !== "string") return null;
    const value = raw.trim();
    if (!value) return null;

    if (/\s/.test(value) || (!value.includes(".") && !/^(https?:\/\/|localhost\b)/i.test(value))) {
      return `${SEARCH_URL}${encodeURIComponent(value)}`;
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
      if (parsed.hostname === "duckduckgo.com" && parsed.searchParams.has("q")) {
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

  function setPage(url, { record = true } = {}) {
    currentUrl = url;
    if (record) {
      navigation = navigation.slice(0, navigationIndex + 1);
      navigation.push(url);
      navigationIndex = navigation.length - 1;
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
    elements.bookmark.setAttribute("aria-pressed", String(bookmarks.some((item) => item.url === url)));
    elements.bookmark.setAttribute("aria-label", bookmarks.some((item) => item.url === url) ? "Remove bookmark" : "Bookmark this page");

    if (record) {
      history = [{ url, title: titleFor(url) }, ...history.filter((item) => item.url !== url)].slice(0, MAX_HISTORY);
      saveStorage(HISTORY_KEY, history);
      renderSavedItems();
    }

    clearTimeout(loadTimer);
    elements.frame.src = url;
    loadTimer = setTimeout(() => {
      if (currentUrl === url && !elements.frame.hidden) {
        elements.pageError.hidden = false;
      }
    }, 12000);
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

  function renderSavedItems() {
    renderList(elements.bookmarksList, bookmarks, "No bookmarks yet.");
    renderList(elements.historyList, history.slice(0, 5), "Your recent pages will appear here.");
    elements.bookmarkCount.textContent = bookmarks.length ? `${bookmarks.length}` : "";
    elements.clearHistory.hidden = history.length === 0;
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

      const favicon = document.createElement("span");
      favicon.className = "saved-favicon";
      favicon.setAttribute("aria-hidden", "true");
      favicon.textContent = (new URL(item.url).hostname.replace(/^www\./, "").charAt(0) || "W").toUpperCase();

      const text = document.createElement("span");
      text.className = "saved-text";
      const title = document.createElement("span");
      title.className = "saved-title";
      title.textContent = item.title || titleFor(item.url);
      const url = document.createElement("span");
      url.className = "saved-url";
      url.textContent = new URL(item.url).hostname;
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

  elements.form.addEventListener("submit", (event) => {
    event.preventDefault();
    go(elements.address.value);
  });
  elements.back.addEventListener("click", goBack);
  elements.forward.addEventListener("click", () => {
    if (navigationIndex >= navigation.length - 1) return;
    navigationIndex += 1;
    setPage(navigation[navigationIndex], { record: false });
  });
  elements.reload.addEventListener("click", () => {
    if (currentUrl) {
      elements.pageError.hidden = true;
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
    if (event.key === "Escape" && !elements.pageView.hidden) {
      elements.pageView.hidden = true;
      elements.startPage.hidden = false;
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
    const controls = [...document.querySelectorAll("button:not(:disabled), a[href], input:not(:disabled)")]
      .filter((element) => element.getClientRects().length && !element.closest("[hidden]"));
    const current = document.activeElement;
    if (!controls.includes(current)) return;

    const [dx, dy] = direction;
    const source = current.getBoundingClientRect();
    const sx = source.left + source.width / 2;
    const sy = source.top + source.height / 2;
    let best;
    let bestScore = Infinity;
    for (const target of controls) {
      if (target === current) continue;
      const rect = target.getBoundingClientRect();
      const x = rect.left + rect.width / 2;
      const y = rect.top + rect.height / 2;
      const primary = dx ? (x - sx) * dx : (y - sy) * dy;
      if (primary <= 2) continue;
      const secondary = dx ? Math.abs(y - sy) : Math.abs(x - sx);
      const score = primary + secondary * 2.5;
      if (score < bestScore) { best = target; bestScore = score; }
    }
    if (best) {
      event.preventDefault();
      best.focus();
    }
  });

  renderSavedItems();
  elements.address.focus();
})();
