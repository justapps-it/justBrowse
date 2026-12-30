<div align="center">

# justBrowse

### A small web browser written in [justScript](https://github.com/justapps-it/justScript).

[![License](https://img.shields.io/badge/license-GPL--3.0--or--later-171615?style=flat-square)](LICENSE)
[![Language](https://img.shields.io/badge/written_in-justScript-ff5a1f?style=flat-square)](https://github.com/justapps-it/justScript)
[![Status](https://img.shields.io/badge/status-experimental-171615?style=flat-square)](#what-does-not-work-yet)

<img src="docs/justweb.png" alt="just web showing justos.dev" width="820">

</div>

> [!IMPORTANT]
> justBrowse is an experiment, **not a replacement for Chrome or Firefox**.
> It supports only part of CSS and of what scripts expect from a browser.

## Two browsers in one repository

| | **just web** (`web/`) | **just browse** (`app/`) |
|---|---|---|
| What it is | a CSS layout engine that draws the page | a fast text reader |
| Runs on | Linux, with justScript's `main`; justOS | justOS, where it is called Point |
| Has | JavaScript, ad blocker, extensions, back and forward | tabs, bookmarks, history, find in page, text size |

## Try it

You need Rust and [justScript](https://github.com/justapps-it/justScript).

```sh
git clone https://github.com/justapps-it/justScript
git clone https://github.com/justapps-it/justBrowse
cd justScript && cargo build --release
./target/release/arcc run ../justBrowse/web
```

To open another page at start:

```sh
JUSTWEB_URL=https://news.ycombinator.com ./target/release/arcc run ../justBrowse/web
```

## What just web does

- **HTML and CSS**: selectors with classes, ids, attributes, `:not`, `:first-child`
  and `::before`; variables, `calc()`, `clamp()`, media queries.
- **Layout**: blocks, lines of text, flexbox, grids, tables, sticky bars.
- **Pictures**: PNG, JPEG, GIF, WebP and SVG files, backgrounds and masks.
- **Forms and logins**: text and password fields, GET and POST, cookies kept
  while the browser is open.
- **Ad blocker**: common ad and tracker hosts, ad boxes and cookie banners.

## JavaScript

The scripts of a page run in [QuickJS](https://bellard.org/quickjs/), through
justScript's `js` module. The browser's side of them (the DOM, events, timers,
`fetch`) is [`web/page.js`](web/page.js). After changing it, run
`arcc run embed` from `web/`. You can turn JavaScript off in the settings, or
start with `JUSTWEB_JS=0`.

- Scripts cannot read your files or run programs, and cannot send the
  browser's cookies to other sites. These rules are much simpler than a real
  browser's and nobody has audited them: do not rely on them for anything
  sensitive.
- ES modules (`type="module"`) do not run, so many modern sites stay as they
  are without scripts.
- Scripts cannot measure or animate what is on screen, and do not see scrolling.
- A click reaches a script only on the text or the control of an element.
- `localStorage` is kept only while the page is open.
- Each script has 2 seconds, and a page 8 seconds in all.
- While a script or a request runs, the window waits.

## Full mode

Video, Gmail and other large web apps are beyond just web. The window button in
the toolbar opens the current page with the system's own web engine instead
(WebKit on Linux and macOS, WebView2 on Windows), in a separate window. There
the page is not drawn by just web, its ad blocker and extensions do not apply,
and logins are saved on disk in `~/.arc/webview`.

Install the helper once, from the justScript directory (Linux needs
`libwebkit2gtk-4.1-dev`):

```sh
cargo install --locked --path tools/arc-webview
```

## On justOS

The browser of justOS is Point (just browse): links of the system open in it.
just web is a second app: open **just web** from the launcher. It has been tried only
in QEMU, on local pages, not on a real computer, and HTTPS to real sites from
justOS has not been tried. There:

- JavaScript runs on QuickJS; each run is stopped after 2 seconds and local
  time is UTC.
- Pictures are PNG, JPEG, GIF, WebP and SVG. SVG text, clip paths, masks,
  filters, dashes and embedded images are not drawn, and an `<svg>` written
  inside the HTML is not shown.
- A page is drawn 1000 units wide and scaled down to fit a smaller window.
- Full mode opens the page in Firefox, which justOS has in its Store, and says
  so when it is not installed.

## Extensions

<img src="docs/extensions.png" alt="The extensions of just web" width="620">

An extension is a file in `~/.justweb/extensions/`. It is data: **no code runs**,
and Chrome extensions do not work.

```json
{
  "about": "What it does",
  "block": ["||ads.example.com"],
  "hide": [".banner"],
  "css": "body { background: #111 }",
  "redirect": [["https://old.example.com/", "https://new.example.com/"]]
}
```

A `.txt` file is a filter list; only `||host^`, plain pieces of addresses and
`##selector` are read. There are examples in [`examples/extensions`](examples/extensions).

## What does not work yet

- Google's apps, and in general large web apps and their logins; video.
- Saved passwords, cookies kept after closing, file uploads.
- SVG written inside a page, shadows, most gradients, animations.
- Many pages look different from a full browser; large ones take a few seconds.
- Very long pages are cut at 100,000 pixels.

The limits of just browse are listed in [LIMITS.md](LIMITS.md) (in Italian).

## For developers

`tester/` and `pages/` check just browse without a window. The tester uses
justOS's own code, so it builds only inside a justOS checkout, as
`justos/justbrowse/`.

## License

Copyright (C) 2026 Matthias Peterlini <https://matthiaspeterlini.tech>\
Copyright (C) 2026 Andrea Di Giorgi <https://andreadigiorgi.tech>

justBrowse is free software under the GNU GPL, version 3 or later
([LICENSE](LICENSE)).
