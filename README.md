# Ruko Browser

A lightweight Roku channel for reading webpages as text and opening links with
the TV remote. The Roku app fetches the page HTML, strips scripts and styles,
wraps readable text for the screen, supports JPG/PNG images and direct MP4 or
HLS video links, and keeps a small list of saved websites in the device
registry. The on-screen remote keyboard handles URLs and basic GET text/search
fields.

## Roku channel

The channel is in `manifest` and `source/`. Build a sideloadable package with
BrighterScript:

```sh
npx --yes brighterscript --root-dir . --out-file ./ruko-browser.zip --files manifest 'source/**/*'
```

Sideload the ZIP through the Roku developer installer. On the TV, choose
**Enter a website address** or select a saved website. Use Up/Down to move,
OK to open a selected link, Back to return, and the Options/asterisk key to
return to the saved-sites screen.

This is a deliberately small text browser, not Chromium. It does not execute
JavaScript or render CSS. Image and video playback depends on the Roku model
supporting the source format; scripted players, DRM, WebRTC, POST forms, and
JavaScript-driven sites (including GeForce NOW) are not supported.

## Web preview

`index.html`, `styles.css`, and `app.js` are a separate remote-friendly web
preview for a modern browser:

```sh
python3 -m http.server 8000
```

Open `http://localhost:8000`. The preview keeps URL/search navigation,
bookmarks, recently visited pages, and an embedded page view.
