# justBrowse

A small browser written in [justScript](https://github.com/justapps-it/justScript).
It is not a replacement for Chrome or Firefox: it runs no JavaScript.

| Folder | What it is | Runs on |
|---|---|---|
| `app/` | **just browse**, a text reader: tabs, bookmarks, history, find in page | justOS |
| `web/` | **just web**, a partial CSS layout engine, with an ad blocker and extensions | Linux, with justScript's `main` |
| `tester/`, `pages/` | headless checks of `app/` | inside a justOS checkout, as `justos/justbrowse/` |

```sh
arcc run web                                    # just web
JUSTWEB_URL=https://news.ycombinator.com arcc run web
```

## Extensions of just web

Files in `~/.justweb/extensions/`. They are data: no code runs.

- `name.json`: `{"about": "", "block": [], "hide": [], "css": "", "redirect": [["from", "to"]]}`
- `name.txt`: a filter list; only `||host^`, plain fragments of addresses and `##selector`

## Limits

CSS is supported only in part: many pages look different from a full browser.
The limits of `app/` are in [LIMITS.md](LIMITS.md) (in Italian).
