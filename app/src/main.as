# just browse: a light reader for the web.
#
# `http.get` blocks the window, so navigating only marks the tab as loading:
# the window's timer makes the request at its next tick, after the
# "Loading…" frame is on screen.

import http
import html
import url
import store

let AGENT = "justbrowse/0.1 (justOS; text reader)"
let HOME = "about:home"
let HISTORY = "about:history"
let PAGE_STEP = 150     # blocks shown at a time
let MAX_TABS = 8
let MAX_CACHE = 10
let MAX_HISTORY = 200

struct Tab
    url = "about:home"
    title = "Home"
    page = nil
    back = []
    fwd = []
    error = ""
    loading = false
    fresh = false       # skip the cache
    record = false      # add to the history once loaded
    full = false        # show nav, footer and aside too
    found = nil         # the blocks matching "Find", when searching
    hops = 0            # redirects followed by the page itself
    limit = 150

let tabs = [Tab()]
let current = 0
let address = ""
let needle = ""         # what "Find" looks for
let zoom = 0            # added to every text size
let cache = {}          # url -> Page, the last MAX_CACHE ones
let cache_order = []
let bookmarks = store.read("bookmarks.json")
let history = store.read("history.json")

fn shown_address(target)
    if target == HOME
        return ""
    return target

# Points the tab at an address. `how`: "visit", "reload" or "back".
fn open(tab, target, how)
    tab.url = target
    tab.page = nil
    tab.error = ""
    tab.full = false
    tab.found = nil
    tab.hops = 0
    tab.limit = PAGE_STEP
    tab.loading = not starts_with(target, "about:")
    tab.fresh = how == "reload"
    if how != "reload"
        tab.record = how == "visit"
    tab.title = target
    if target == HOME
        tab.title = "Home"
    elif target == HISTORY
        tab.title = "History"
    address = shown_address(target)

fn navigate(target)
    let tab = tabs[current]
    if target != tab.url
        push(tab.back, tab.url)
        tab.fwd = []
    open(tab, target, "visit")

fn go()
    if trim(address) != ""
        navigate(url.from_input(address))

fn back()
    let tab = tabs[current]
    if len(tab.back) > 0
        push(tab.fwd, tab.url)
        open(tab, pop(tab.back), "back")

fn forward()
    let tab = tabs[current]
    if len(tab.fwd) > 0
        push(tab.back, tab.url)
        open(tab, pop(tab.fwd), "back")

fn reload()
    open(tabs[current], tabs[current].url, "reload")

fn home()
    navigate(HOME)

fn show_history()
    navigate(HISTORY)

fn follow(link)
    let tab = tabs[current]
    let base = tab.url
    if tab.page.base != ""
        base = url.resolve(base, tab.page.base)
    navigate(url.unwrap_redirect(url.resolve(base, link)))

fn submit(form)
    let query = [url.encode(form.name) + "=" + url.encode(form.value[0])]
    for h in form.hidden
        if h[0] != ""
            push(query, url.encode(h[0]) + "=" + url.encode(h[1]))
    let tab = tabs[current]
    let target = tab.url
    if form.action != ""
        let base = target
        if tab.page.base != ""
            base = url.resolve(base, tab.page.base)
        target = url.resolve(base, form.action)
    navigate(split(target + "?", "?")[0] + "?" + join(query, "&"))

fn select(i)
    current = i
    address = shown_address(tabs[i].url)

fn new_tab()
    if len(tabs) < MAX_TABS
        push(tabs, Tab())
        select(len(tabs) - 1)

fn close_tab()
    if len(tabs) > 1
        remove(tabs, current)
        select(min(current, len(tabs) - 1))

fn more()
    tabs[current].limit += PAGE_STEP

fn toggle_full()
    tabs[current].full = not tabs[current].full
    tabs[current].found = nil

fn blocks_of(tab)
    if tab.full
        return tab.page.all
    return tab.page.reader

# Matches are collected on the click, not in the view.
fn find()
    let tab = tabs[current]
    let low = lower(trim(needle))
    tab.found = nil
    tab.limit = PAGE_STEP
    if low != ""
        tab.found = filter(blocks_of(tab), |b| contains(lower(b.text), low) or any(b.links, |l| contains(lower(l[0]), low)))

fn clear_find()
    needle = ""
    tabs[current].found = nil

fn resize_text(step)
    zoom = max(-3, min(9, zoom + step))

# --------------------------------------------------------------- loading

fn content_type(headers)
    for name in headers
        if lower(name) == "content-type"
            return lower(headers[name])
    return ""

fn fetch(target)
    match http.get(target, {"Accept": "text/html,text/plain;q=0.8", "User-Agent": AGENT})
        Err(message) => return Err(message)
        Ok(reply) =>
            if reply["status"] >= 400
                return Err("The server answered with error {reply["status"]}.")
            let kind = content_type(reply["headers"])
            if starts_with(kind, "text/plain")
                return Ok(html.plain(reply["body"]))
            if kind != "" and not contains(kind, "html") and not starts_with(kind, "text/")
                return Err("This is not a page that can be read ({kind}).")
            return Ok(html.parse(reply["body"]))

fn remember(target, page)
    if contains(cache, target)
        remove(cache_order, index_of(cache_order, target).unwrap())
    push(cache_order, target)
    cache[target] = page
    if len(cache_order) > MAX_CACHE
        remove(cache, cache_order[0])
        remove(cache_order, 0)

fn add_history(target, title)
    if len(history) > 0 and history[0]["url"] == target
        return
    insert(history, 0, {"url": target, "title": title})
    while len(history) > MAX_HISTORY
        pop(history)
    store.write("history.json", history)

fn load(tab)
    tab.loading = false
    let page = nil
    if not tab.fresh and contains(cache, tab.url)
        page = cache[tab.url]
    else
        match fetch(tab.url)
            Ok(p) => page = p
            Err(message) =>
                tab.error = message
                return
    remember(tab.url, page)
    if page.refresh != "" and html.weight(page.all) < 200 and tab.hops < 3
        let target = url.resolve(tab.url, page.refresh)
        if target != tab.url
            tab.url = target
            address = target
            tab.hops += 1
            tab.loading = true
            return
    tab.page = page
    if page.title != ""
        tab.title = page.title
    if tab.record
        tab.record = false
        add_history(tab.url, tab.title)

fn tick()
    for tab in tabs
        if tab.loading
            load(tab)
            return

# The timer runs only while something is loading: each tick redraws.
fn period()
    if any(tabs, |t| t.loading)
        return 30
    return 0

# ------------------------------------------------------------- bookmarks

fn marked(target)
    return any(bookmarks, |b| b["url"] == target)

fn toggle_bookmark()
    let tab = tabs[current]
    if marked(tab.url)
        bookmarks = filter(bookmarks, |b| b["url"] != tab.url)
    else
        push(bookmarks, {"url": tab.url, "title": tab.title})
    store.write("bookmarks.json", bookmarks)

# ------------------------------------------------------------------ view

fn short(text, n)
    if len(text) <= n
        return text
    return slice(text, 0, n - 1) + "…"

fn toolbar(tab)
    let letters = max(4, 80 / len(tabs) - 4)
    row gap: 4
        for i in 0..len(tabs)
            button short(tabs[i].title, letters) selected: i == current, size: 12, tooltip: tabs[i].title -> select(i)
        if len(tabs) > 1
            button "" icon: "x", tooltip: "Close tab" -> close_tab()
        if len(tabs) < MAX_TABS
            button "" icon: "plus", tooltip: "New tab" -> new_tab()
    row gap: 6
        button "" icon: "arrow-left", tooltip: "Back", enabled: len(tab.back) > 0 -> back()
        button "" icon: "arrow-right", tooltip: "Forward", enabled: len(tab.fwd) > 0 -> forward()
        button "" icon: "rotate-cw", tooltip: "Reload" -> reload()
        button "" icon: "house", tooltip: "Home" -> home()
        input address placeholder: "Address or search", width: 540
        button "Go" style: "primary" -> go()
        button "" icon: "star", tooltip: "Bookmark", selected: marked(tab.url), enabled: tab.page != nil -> toggle_bookmark()
        button "" icon: "history", tooltip: "History" -> show_history()

fn link_rows(b)
    for line in b.rows
        row gap: 6
            if b.level > 0
                spacer 20 * b.level
            for i in line
                button b.links[i][0] size: 12, height: 28, tooltip: b.links[i][1] -> follow(b.links[i][1])

fn block(b)
    if b.kind == "p"
        label b.text size: 15 + zoom
    elif b.kind == "li"
        row gap: 8, align: "start"
            spacer 20 * b.level - 12
            label b.marker size: 15 + zoom, color: "muted"
            label b.text size: 15 + zoom
    elif b.kind == "h"
        label b.text size: [26, 22, 19, 17, 15, 15][b.level - 1] + zoom, weight: "bold"
    elif b.kind == "pre"
        card padding: 14
            label b.text mono: true, size: 13 + zoom
    elif b.kind == "quote"
        row gap: 8, align: "start"
            spacer 20
            label b.text size: 15 + zoom, italic: true, color: "secondary"
    elif b.kind == "row"
        label b.text size: 14 + zoom
    elif b.kind == "hr"
        divider
    elif b.kind == "form"
        row gap: 8
            input b.form.value[0] placeholder: b.form.name, width: 360
            button b.form.label -> submit(b.form)
    link_rows(b)

fn reader(tab)
    let page = tab.page
    let blocks = blocks_of(tab)
    row gap: 6
        if len(page.all) != len(page.reader)
            if tab.full
                button "Reader view" icon: "book-open", size: 12 -> toggle_full()
            else
                button "Show full page" icon: "panels-top-left", size: 12 -> toggle_full()
        input needle placeholder: "Find in page", width: 220
        button "Find" size: 12 -> find()
        button "A−" size: 12, tooltip: "Smaller text" -> resize_text(-2)
        button "A+" size: 12, tooltip: "Larger text" -> resize_text(2)
    if tab.found != nil
        blocks = tab.found
        row gap: 8
            label "{len(blocks)} matching blocks" color: "muted"
            button "Show all" size: 12 -> clear_find()
    if len(page.all) == 0
        empty "Nothing to read" icon: "file-x", description: "This page has no readable text: it may need JavaScript."
    for b in slice(blocks, 0, tab.limit)
        block(b)
    if len(blocks) > tab.limit
        row
            button "Show more" icon: "chevron-down" -> more()

fn home_page()
    header "just browse" description: "A light reader for the web: no JavaScript, images or logins."
    section "Bookmarks"
    if len(bookmarks) == 0
        empty "No bookmarks yet" icon: "star", description: "Open a page and press the star."
    list
        for b in bookmarks
            item short(b["title"], 80) icon: "star", description: short(b["url"], 90) -> navigate(b["url"])

fn history_page(tab)
    header "History"
    if len(history) == 0
        empty "No history yet" icon: "history"
    list
        for e in slice(history, 0, tab.limit)
            item short(e["title"], 80) description: short(e["url"], 90) -> navigate(e["url"])
    if len(history) > tab.limit
        row
            button "Show more" icon: "chevron-down" -> more()

view
    let tab = tabs[current]
    window "just browse" width: 1000, height: 700, gap: 10, every: period() -> tick()
        toolbar(tab)
        row gap: 0, align: "start"
            spacer 96
            column width: 760, gap: 10
                if tab.loading
                    spinner "Loading…"
                elif tab.error != ""
                    alert "Could not open the page" description: tab.error
                    label tab.url color: "muted"
                    row
                        button "Retry" icon: "rotate-cw", style: "primary" -> reload()
                elif tab.url == HOME
                    home_page()
                elif tab.url == HISTORY
                    history_page(tab)
                elif tab.page != nil
                    reader(tab)
