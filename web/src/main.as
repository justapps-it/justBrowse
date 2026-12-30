# just web: a small CSS layout engine drawn on a canvas.
import http
import os
import dom
import css
import values
import style
import layout
import ext
import form
import json
import js
import pagejs

let WIDTH = 1000.0
let HEIGHT = 700.0
let TALLEST = 100000.0   # the runtime's limit for a length; longer pages are cut

let given = os.args()          # an address to open at once: a link of the system
let address = os.env("JUSTWEB_URL").unwrap_or("https://justos.dev")
let ops = []
let page_height = 0.0
let background = "#ffffff"
let base = ""
let status = ""
let title = "just web"
let extensions = ext.load()
let blocked = 0          # requests and elements stopped on this page
let settings = false     # the list of extensions is showing
let back = []
let forward = []
let shown = ""           # the address of the page on screen
let forms = form.Forms()
let typed = []           # what each control of the forms holds
let stops = {}           # what was blocked, counted once
let can_script = is_ok(js.eval("1"))   # not every system's runtime has it
let javascript = can_script and os.env("JUSTWEB_JS").unwrap_or("1") != "0"
let scripted = false     # the page on screen has scripts running
let root = nil           # the page on screen
let sheet = css.Sheet()  # its styles, and what they were made from
let sheet_key = ""
let css_files = {}       # stylesheets already downloaded, by address
let links = {}           # click id -> the address it would follow
let jumps = 0            # pages a script moved on to, in a row
let control_ids = {}     # form control -> click id
let goto = ""            # where a script asked to go
let wake = 0.0           # milliseconds to the next timer of the page
if len(given) > 0
    address = given[0]

fn absolute(link)
    if starts_with(link, "http://") or starts_with(link, "https://") or starts_with(link, "data:") or link == ""
        return link
    if starts_with(link, "//")
        return "https:" + link
    let parts = split(split(base, "?")[0], "/")
    if starts_with(link, "/")
        return join(slice(parts, 0, 3), "/") + link
    if len(parts) > 3
        parts = slice(parts, 0, -1)
    let out = join(parts, "/") + "/" + link
    return replace(out, "/./", "/")

fn stopped(address)
    if ext.blocked(extensions, address)
        stops[address] = true
        blocked = len(stops)
        return true
    return false

# Elements that would fetch something blocked are not there at all.
fn prune(node)
    let src = get(node.attrs, "src").unwrap_or("")
    if src != "" and stopped(absolute(src))
        node.attrs["hidden"] = ""
    for kid in node.kids
        prune(kid)

# `Some(reply)`, or `None` with the reason in `status`. `sent` is a form's
# data for a POST.
fn request(target, sent)
    if stopped(target)
        return None
    let headers = {"User-Agent": "justweb/0.1 (text and CSS)"}
    let reply = nil
    if sent == nil
        reply = http.get(target, headers)
    else
        headers["Content-Type"] = "application/x-www-form-urlencoded"
        reply = http.post(target, sent, headers)
    match reply
        Ok(r) =>
            if r["status"] < 400
                return Some(r)
            status = "HTTP " + str(r["status"]) + ": " + target
        Err(e) => status = e
    return None

fn stylesheet(href)
    if contains(css_files, href)
        return css_files[href]
    let text = download(href)
    if text != ""
        css_files[href] = text
    return text

fn download(target)
    let reply = request(target, nil)
    if is_none(reply)
        return ""
    return reply.unwrap()["body"]

fn go()
    open(nil)

fn open(sent)
    let target = trim(address)
    if not contains(target, "://")
        target = "https://" + target
    target = ext.redirected(extensions, target)
    address = target
    status = ""
    stops = {}
    blocked = 0
    let t0 = clock()
    let reply = request(target, sent)
    if is_none(reply)
        return
    let source = reply.unwrap()["body"]
    # Where redirects led: links are relative to it.
    target = reply.unwrap()["url"]
    address = target
    base = target
    shown = target
    let t1 = clock()
    root = dom.parse(source)
    typed = []
    forms = form.Forms()
    # A page without styles has an empty key: the last page's must go too.
    sheet = css.Sheet()
    sheet_key = ""
    # Asking for the page on screen again fetches its styles again.
    if address == shown or len(css_files) > 100
        css_files = {}
    scripted = false
    wake = 0.0
    goto = ""
    js.reset()
    if javascript and contains(lower(source), "<script")
        run_page()
    let t2 = clock()
    render()
    print("fetch {t1 - t0} scripts {t2 - t1} render {clock() - t2} rules {sheet.count} ops {len(ops)} height {page_height}")
    if goto != ""
        jump(goto)
    else
        jumps = 0

# A script asked for another address.
fn jump(where)
    goto = ""
    if jumps < 3 and (starts_with(where, "http://") or starts_with(where, "https://")) and where != shown
        jumps += 1
        address = where
        open(nil)

# Styles, layout and the drawing list of the page as it is now.
fn render()
    prune(root)
    forms = form.collect(root, -1, form.Forms())
    form.link_labels(root)
    typed = map(forms.controls, |c| c.value)
    links = {}
    control_ids = {}
    find_links(root, "")
    let screen = values.Screen(WIDTH, HEIGHT)
    let linked = []
    for node in find_all(root, "link", [])
        if lower(get(node.attrs, "rel").unwrap_or("")) == "stylesheet" and not contains(node.attrs, "media")
            let href = absolute(get(node.attrs, "href").unwrap_or(""))
            if not contains(href, "fonts.googleapis.com")
                push(linked, href)
    let styles = find_all(root, "style", [])
    let inline = join(map(filter(styles, |k| not contains(k.attrs, "data-scope")), |k| k.text), "\n")
    # Each component's styles once, however many times it is on the page.
    let parts = {}
    for k in styles
        if contains(k.attrs, "data-scope")
            parts[k.attrs["data-scope"] + "\n" + k.text] = [k.attrs["data-scope"], k.text]
    let key = join(linked, " ") + inline + join(keys(parts), "")
    for e in extensions
        if e.on
            key += e.css
    # The styles are read again only when they change.
    if key != sheet_key
        sheet_key = key
        sheet = css.Sheet()
        for href in linked
            css.parse(sheet, stylesheet(href), WIDTH)
        css.parse(sheet, inline, WIDTH)
        for k in keys(parts)
            css.parse_scoped(sheet, parts[k][1], WIDTH, parts[k][0])
        for e in extensions
            if e.on and e.css != ""
                css.parse(sheet, e.css, WIDTH)
    style.compute(root, [], {}, {"font-size-px": 16.0, "color": "#000000", "font-family": "serif"}, {}, sheet, ext.hidden(extensions, WIDTH), screen)
    let painter = layout.Painter(screen)
    let height = layout.block(painter, root_of(root), 0.0, 0.0, WIDTH, false)
    # Pictures named by the styles are checked too.
    ops = filter(painter.ops + painter.above, |op| op.y < TALLEST and (op.kind != "image" or not stopped(absolute(op.text))))
    for op in ops
        op.h = min(op.h, TALLEST)
    # As tall as what is drawn: the canvas itself fills a taller window.
    let bottom = height
    for op in ops
        bottom = max(bottom, op.y + op.h)
    page_height = min(bottom, TALLEST)
    let page = find_all(root, "html", []) + find_all(root, "body", [])
    background = "#ffffff"
    for node in page
        let c = values.color(get(node.style, "background-color").unwrap_or(""))
        if c != ""
            background = c
    let titles = find_all(root, "title", [])
    title = "just web"
    if len(titles) > 0 and len(titles[0].kids) > 0
        title = trim(titles[0].kids[0].text)

# The address each clickable element would lead to.
fn find_links(node, href)
    if node.tag == "a"
        href = get(node.attrs, "href").unwrap_or("")
    let id = get(node.attrs, "data-jc").unwrap_or("")
    if id != ""
        links[id] = href
        if contains(node.attrs, "data-jw")
            control_ids[node.attrs["data-jw"]] = id
    for k in node.kids
        find_links(k, href)

# ---- JavaScript ----

fn quote(value)
    return json.stringify(value)

# Calls into the page's sandbox; `""` and a line on the console when it fails.
fn call(code)
    match js.eval(code)
        Ok(text) => return text
        Err(e) => print("js: " + e)
    return ""

fn state(code)
    let text = call(code)
    if text == ""
        return nil
    return json.parse(text).unwrap_or(nil)

fn source_of(src)
    let text = download(src)
    if len(text) > 1500000
        print("js: skipped, too large: " + src)
        return ""
    return text

fn run_script(code, name)
    if code != ""
        call("__page.run(" + quote(code) + ", " + quote(name) + ")")

# Runs the page's scripts, in order, on a copy of the page in the sandbox.
fn run_page()
    match js.eval(pagejs.CODE)
        Ok(_) => scripted = true
        Err(e) =>
            status = "JavaScript: " + e
            return
    call("__page.load(" + quote(map(root.kids, |k| dom.data(k))) + ", " + quote(base) + ")")
    let started = clock()
    let skipped = 0
    for node in find_all(root, "script", [])
        let kind = lower(get(node.attrs, "type").unwrap_or(""))
        if kind == "module"
            skipped += 1
        if kind != "" and kind != "text/javascript" and kind != "application/javascript"
            continue
        if clock() - started > 8.0
            status = "Some scripts were not run: the page took too long"
            break
        let src = get(node.attrs, "src").unwrap_or("")
        if src == ""
            run_script(node.text, "inline")
        else
            run_script(source_of(absolute(src)), src)
    if skipped > 0
        print("js: {skipped} ES modules not run")
    # The tree always comes back once, with what the scripts changed.
    call("document.body && document.body.setAttribute('data-js', '1')")
    settle(state("__page.ready()"))

fn origin(address)
    let parts = split(address, "/")
    return lower(join(slice(parts, 0, 3), "/"))

# One `fetch` of the page. Its own site is asked as usual; another one only
# to read, without cookies, and only if it allows the page to.
fn fetch_for(item)
    let target = item["url"]
    let same = origin(target) == origin(base)
    let headers = {}
    if same
        for name in keys(item["headers"])
            if name != "cookie" and name != "host" and name != "origin"
                headers[name] = item["headers"][name]
    headers["User-Agent"] = "justweb/0.1 (text and CSS)"
    let why = ""
    if not (starts_with(target, "http://") or starts_with(target, "https://"))
        why = "not an http address"
    elif not same and item["method"] != "GET"
        why = "only GET to other sites"
    elif stopped(target)
        why = "blocked"
    if not same
        headers["Cookie"] = ""
    if why == ""
        let body = nil
        if item["method"] != "GET" and item["method"] != "HEAD"
            body = item["body"]
        match http.request(item["method"], target, body, headers)
            Ok(r) =>
                let allow = get(r["headers"], "access-control-allow-origin").unwrap_or("")
                if origin(r["url"]) == origin(base) or allow == "*" or lower(allow) == origin(base)
                    call("__page.answer({item["id"]}, {r["status"]}, {quote(r["body"])}, {quote(r["headers"])}, {quote(r["url"])})")
                    return
                why = "the other site does not allow it"
            Err(e) => why = e
    call("__page.answer({item["id"]}, 0, {quote(why)}, \{\}, \"\")")

# Takes what the sandbox answered: does its requests, runs the scripts it
# added, and keeps the newest tree. Returns whether the tree changed.
fn settle(reply)
    let tree = nil
    let rounds = 0
    while reply != nil and rounds < 8
        rounds += 1
        if contains(reply, "dom")
            tree = reply["dom"]
        if reply["go"] != nil
            goto = reply["go"]
        for e in reply["errors"]
            print("js: " + e)
        wake = float(reply["next"])
        if len(reply["fetch"]) == 0 and len(reply["scripts"]) == 0
            break
        for item in reply["fetch"]
            fetch_for(item)
        for s in reply["scripts"]
            if s["src"] == ""
                run_script(s["code"], "added")
            elif not stopped(s["src"])
                run_script(source_of(s["src"]), s["src"])
                call("__page.scriptDone({s["id"]}, true)")
        reply = state("__page.state()")
    if tree == nil
        return false
    root = dom.document(tree)
    return true

# What has been typed goes to the sandbox before its code runs.
fn send_values()
    let list = []
    let checks = []
    for i in 0..len(forms.controls)
        let id = get(control_ids, str(i)).unwrap_or("")
        if id == ""
            continue
        let c = forms.controls[i]
        if c.kind == "check" or c.kind == "radio"
            push(checks, [int(id), c.sent])
        elif typed[i] != c.value
            push(list, [int(id), typed[i]])
    if len(list) > 0 or len(checks) > 0
        call("__page.values(" + quote(list) + "," + quote(checks) + ")")

fn tick()
    if not scripted
        return
    send_values()
    if settle(state("__page.tick()"))
        render()
    if goto != ""
        jump(goto)

# A click a script answers; then what the element would have done anyway.
fn press(id)
    send_values()
    let answer = state("__page.click({id})")
    if settle(state("__page.state()"))
        render()
    if goto != ""
        jump(goto)
        return false
    return answer == nil or answer["proceed"]

fn root_of(root)
    let found = find_all(root, "body", [])
    if len(found) > 0
        return found[0]
    return root

fn find_all(node, tag, out)
    if node.tag == tag
        push(out, node)
    for k in node.kids
        find_all(k, tag, out)
    return out

# A new page: the one on screen goes to the history.
fn visit()
    let previous = shown
    go()
    if previous != "" and shown != previous
        push(back, previous)
        forward = []

fn follow(link)
    if starts_with(link, "jw:")
        check(parse_int(slice(link, 3)).unwrap_or(0))
        return
    elif starts_with(link, "js:")
        let id = slice(link, 3)
        let href = get(links, id).unwrap_or("")
        if press(id) and href != "" and not starts_with(href, "#") and not starts_with(href, "javascript:")
            address = absolute(href)
            visit()
        return
    if not starts_with(link, "#") and not starts_with(link, "javascript:")
        address = absolute(link)
        visit()

# A click on a checkbox or a radio button.
fn check(i)
    let c = forms.controls[i]
    if c.kind == "radio"
        # One of a group: those with its name, in its form.
        for other in forms.controls
            if other.kind == "radio" and other.form == c.form and other.name == c.name
                other.sent = false
        c.sent = true
    else
        c.sent = not c.sent
    let id = get(control_ids, str(i)).unwrap_or("")
    if scripted and id != ""
        press(id)

# A drop-down list: each click takes the next of its options.
fn choose(i)
    let all = forms.controls[i].choices
    let at = 0
    for n in 0..len(all)
        if all[n][0] == typed[i]
            at = (n + 1) % len(all)
    typed[i] = all[at][0]
    let id = get(control_ids, str(i)).unwrap_or("")
    if scripted and id != ""
        press(id)

fn chosen(i)
    for choice in forms.controls[i].choices
        if choice[0] == typed[i]
            return choice[1]
    return ""

fn submit(pressed)
    let id = get(control_ids, str(pressed)).unwrap_or("")
    if scripted and id != ""
        if not press(id) or pressed >= len(forms.controls)
            return
    if forms.controls[pressed].form < 0
        return
    let f = forms.forms[forms.controls[pressed].form]
    let data = form.data(forms, pressed, typed)
    let target = base
    if f.action != ""
        target = absolute(f.action)
    let previous = shown
    if f.method == "post"
        address = target
        open(data)
    else
        address = split(target, "?")[0] + "?" + data
        open(nil)
    if previous != "" and shown != previous
        push(back, previous)
        forward = []

fn step(from, to)
    if len(from) == 0
        return
    let previous = shown
    address = pop(from)
    go()
    push(to, previous)

fn toggle(i, on)
    extensions[i].on = on
    ext.save(extensions)
    address = shown
    go()

fn set_javascript(on)
    javascript = on
    address = shown
    go()

# The page in a window of the system's web engine, for what just web cannot
# draw: video, Gmail and other large web apps.
fn full_mode()
    let url = shown
    if url == ""
        url = address
    match os.webview(url)
        Ok(_) => status = ""
        Err(message) => status = message

fn show_settings()
    settings = not settings

fn draw(op)
    if op.kind == "box"
        if op.text != "" and op.color != ""
            column x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h, radius: op.radius, fill: op.color, border: op.text
        elif op.color != ""
            column x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h, radius: op.radius, fill: op.color
        else
            column x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h, radius: op.radius, border: op.text
    elif op.kind == "field"
        let i = int(op.text)
        if op.weight == "submit"
            button op.href x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h, enter: true -> submit(i)
        elif op.weight == "password"
            input typed[i] x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h, password: true, placeholder: op.color, fill: "#00000000", border: "#00000000"
        elif op.weight == "textarea"
            input typed[i] x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h, lines: max(2, int(op.h / 18.0)), placeholder: op.color, fill: "#00000000", border: "#00000000"
        else
            input typed[i] x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h, placeholder: op.color, fill: "#00000000", border: "#00000000"
    elif op.kind == "check" or op.kind == "radio"
        let i = int(op.text)
        let round = 2.0
        if op.kind == "radio"
            round = 7.0
        let x = max(0.0, op.x)
        let y = max(0.0, op.y)
        let on = i < len(forms.controls) and forms.controls[i].sent
        if on and op.kind == "check"
            column x: x, y: y, width: op.w, height: op.h, radius: round, fill: "#0075ff"
            # The tick, drawn: not every font has one.
            for dot in [[3, 6], [4, 7], [5, 8], [6, 7], [7, 6], [8, 5], [9, 4]]
                column x: x + float(dot[0]) - 0.5, y: y + float(dot[1]) - 1.0, width: 2.0, height: 2.0, fill: "#ffffff"
        elif on
            column x: x, y: y, width: op.w, height: op.h, radius: round, fill: "#ffffff", border: "#0075ff"
            column x: x + 3.0, y: y + 3.0, width: 7.0, height: 7.0, radius: 4.0, fill: "#0075ff"
        else
            column x: x, y: y, width: op.w, height: op.h, radius: round, fill: "#ffffff", border: "#767676"
        # An unseen mark takes the clicks.
        label "●" x: x + 2.0, y: y - 1.0, width: op.w, size: 11.0, color: "#00000000" -> check(i)
    elif op.kind == "select"
        let i = int(op.text)
        let x = max(0.0, op.x)
        let y = max(0.0, op.y)
        if i < len(forms.controls)
            column x: x, y: y, width: op.w, height: op.h, radius: 3.0, fill: "#ffffff", border: "#767676"
            label chosen(i) x: x + 6.0, y: y + 1.0, width: op.w - 24.0, size: 13.0, color: "#000000"
            for row in 0..4
                column x: x + op.w - 14.0 + float(row), y: y + 8.0 + float(row), width: float(7 - 2 * row), height: 1.0, fill: "#000000"
            # An unseen mark over the whole list takes the clicks.
            label "●" x: x, y: y + 1.0, width: op.w, size: 13.0, color: "#00000000" -> choose(i)
    elif op.kind == "image"
        let fit = "cover"
        if op.weight == "contain"
            fit = "contain"
        if op.color != ""
            image absolute(op.text) x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h, fit: fit, tint: op.color
        else
            image absolute(op.text) x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h, fit: fit
    else
        let size = max(4.0, min(512.0, float(int(op.size + 0.5))))
        let ink = op.color
        if ink == ""
            ink = "#000000"
        let weight = op.weight
        let italic = op.italic
        let serif = starts_with(weight, "serif")
        if serif
            if weight == "serif-bold"
                weight = "bold"
            else
                weight = "regular"
        let mono = weight == "mono"
        if mono
            weight = "regular"
        if op.href == "" or starts_with(op.href, "jw:")
            label op.text x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, size: size, weight: weight, mono: mono, italic: italic, serif: serif, color: ink
            if op.href != ""
                # The text of a form label takes clicks without looking like a link.
                label op.text x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, size: size, weight: weight, mono: mono, italic: italic, serif: serif, color: "#00000000" -> follow(op.href)
        else
            label op.text x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, size: size, weight: weight, mono: mono, italic: italic, serif: serif, color: ink -> follow(op.href)

visit()

view
    window title width: 1040, height: 760, gap: 8, every: wake -> tick()
        row gap: 6
            button "" icon: "arrow-left", tooltip: "Back", enabled: len(back) > 0 -> step(back, forward)
            button "" icon: "arrow-right", tooltip: "Forward", enabled: len(forward) > 0 -> step(forward, back)
            button "" icon: "rotate-cw", tooltip: "Reload" -> go()
            input address width: 560
            button "Go" enter: true, style: "primary" -> visit()
            button "" icon: "app-window", tooltip: "Full mode: open in the system's web browser" -> full_mode()
            button "{blocked}" icon: "shield", tooltip: "Extensions and what they blocked here", selected: settings -> show_settings()
        if status != ""
            alert status tone: "danger"
        if settings
            if can_script
                switch javascript text: "JavaScript", description: "Run the scripts of the pages" -> set_javascript()
            else
                label "JavaScript is not available on this system: pages that need it open in full mode." size: 12, color: "muted"
            label "Extensions" size: 20, weight: "bold"
            for i in 0..len(extensions)
                switch extensions[i].on text: extensions[i].name, description: extensions[i].about -> toggle(i)
            label "Add yours in " + ext.FOLDER + "/extensions" size: 12, color: "muted"
        else
            canvas width: WIDTH, height: page_height, fill: background, stretch: true
                for op in ops
                    draw(op)
