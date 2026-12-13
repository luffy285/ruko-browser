# Ruko Browser

A lightweight Roku channel for reading webpages as text and opening links with
the TV remote. The Roku app fetches the page HTML, strips scripts and styles,
wraps readable text for the screen, supports JPG/PNG images and direct MP4 or
HLS video links, and keeps a small list of saved websites in the device
registry. The on-screen remote keyboard handles URLs and basic GET text/search
fields.

---

## How to sideload the channel onto a Roku TV

Sideloading lets you install your own channel. You need the channel ZIP, your
TV's IP address, and a developer password.

### Step 1 — Enable Developer Mode on the TV

1. On the Roku remote, press:
   **Home** 3 times → **Up** twice → **Right, Left, Right, Left, Right**.
   - (Alternative: Settings → System → Advanced system settings → Developer options.)
2. A screen appears asking you to create a **developer password**. Enter any
   4-digit password you will remember.
3. Note the **IP address** shown on that screen (e.g. `192.168.1.50`) and your
   password. You will need both for the next steps.

### Step 2 — Build the channel package

You need Node.js installed. From the project folder, run:

```sh
npx --yes brighterscript --root-dir . --out-file ./ruko-browser.zip --files manifest 'source/**/*'
```

This creates `ruko-browser.zip` in the project folder.

> **Note:** a pre-built `ruko-browser.zip` is already included at the
> repository root, so if you just want to sideload the channel you can skip
> this step and go straight to Step 3.

### Step 3 — Install the package

Pick one of these two methods (your computer must be on the same network as the TV).

**Option A — Developer Installer web page (easiest):**
1. Open `http://<your-tv-ip>:8080` in a browser on your computer.
2. Enter your developer password when prompted.
3. Choose `ruko-browser.zip` and click **Install**.

**Option B — Command line (curl):**

```sh
curl -u ruku:<password> -F "mysubmit=Install" -F "archive=@ruko-browser.zip" http://<your-tv-ip>:8080/plugin_install
```

The channel installs and launches automatically, and it also appears in your
TV's channel list.

---

## Using the channel on the TV

- **Up/Down** move between items, **OK** opens a selected link, **Back**
  returns, and the **Options/asterisk** key returns to the saved-sites screen.
- Choose **Enter a website address** or select a saved website to start.

## What the channel supports

This is a deliberately small text browser, not Chromium. It does not execute
JavaScript or render CSS. Image and video playback depends on the Roku model
supporting the source format; scripted players, DRM, WebRTC, POST forms, and
JavaScript-driven sites (including GeForce NOW) are not supported.

---

## Web preview

`index.html`, `styles.css`, and `app.js` are a separate remote-friendly web
preview for a modern browser (e.g. a browser on a TV or tablet):

```sh
python3 -m http.server 5173 --bind 127.0.0.1
```

Open `http://127.0.0.1:5173/`. The preview keeps URL/search navigation,
bookmarks, recently visited pages, live search suggestions, and an embedded
page view. It is tuned for TV viewing: large targets, strong focus rings for
D-pad/arrow-key navigation, and a scaled-up layout on large screens.

---

## Repository contents

- `manifest` + `source/` — the Roku channel (BrightScript).
- `ruko-browser.zip` — the pre-built channel package for sideloading.
- `index.html`, `styles.css`, `app.js` — the remote-friendly web preview.
- `AGENTS.md` — developer notes for this project.

