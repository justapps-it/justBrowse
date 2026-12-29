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
> It runs no JavaScript and supports only part of CSS.

## Two browsers in one repository

| | **just web** (`web/`) | **just browse** (`app/`) |
|---|---|---|
| What it is | a CSS layout engine that draws the page | a fast text reader |
| Runs on | Linux, with justScript's `main` | justOS |
| Has | ad blocker, extensions, back and forward | tabs, bookmarks, history, find in page, text size |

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
- **Pictures**: PNG, JPEG, WebP and SVG files, backgrounds and masks.
- **Forms and logins**: text and password fields, GET and POST, cookies kept
  while the browser is open. Only on sites that work without JavaScript.
- **Ad blocker**: common ad and tracker hosts, ad boxes and cookie banners.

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

- JavaScript, so Google's apps and most large sites' logins; video.
- Saved passwords, cookies kept after closing, file uploads.
- SVG written inside a page, shadows, most gradients, animations.
- Many pages look different from a full browser; large ones take a few seconds.
- just web does not run on justOS yet.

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
