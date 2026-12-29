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

let WIDTH = 1000.0
let HEIGHT = 700.0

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

fn absolute(link)
    if starts_with(link, "http://") or starts_with(link, "https://") or link == ""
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
        blocked += 1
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
    let t1 = clock()
    let parsed = dom.parse(source)
    let root = parsed[0]
    prune(root)
    forms = form.collect(root, -1, form.Forms())
    typed = map(forms.controls, |c| c.value)
    let screen = values.Screen(WIDTH, HEIGHT)
    let sheet = css.Sheet()
    for node in find_all(root, "link", [])
        if lower(get(node.attrs, "rel").unwrap_or("")) == "stylesheet" and not contains(node.attrs, "media")
            let href = absolute(get(node.attrs, "href").unwrap_or(""))
            if not contains(href, "fonts.googleapis.com")
                css.parse(sheet, download(href), WIDTH)
    css.parse(sheet, parsed[1], WIDTH)
    for e in extensions
        if e.on and e.css != ""
            css.parse(sheet, e.css, WIDTH)
    status = ""
    let t2 = clock()
    style.compute(root, [], {"font-size-px": 16.0, "color": "#000000"}, sheet, ext.hidden(extensions, WIDTH), screen)
    let t3 = clock()
    let painter = layout.Painter(screen)
    let height = layout.block(painter, root_of(root), 0.0, 0.0, WIDTH, false)
    let t4 = clock()
    # Pictures named by the styles are checked too.
    ops = filter(painter.ops + painter.above, |op| op.kind != "image" or not stopped(absolute(op.text)))
    shown = target
    page_height = max(height, HEIGHT)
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
    print("fetch {t1 - t0} parse {t2 - t1} style {t3 - t2} layout {t4 - t3} rules {sheet.count} ops {len(ops)} height {height}")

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
    if not starts_with(link, "#")
        address = absolute(link)
        visit()

fn submit(pressed)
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
            input typed[i] x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h, password: true
        else
            input typed[i] x: max(0.0, op.x), y: max(0.0, op.y), width: op.w, height: op.h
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
        if op.href == ""
            label op.text x: max(0.0, op.x), y: max(0.0, op.y), size: size, weight: op.weight, color: ink
        else
            label op.text x: max(0.0, op.x), y: max(0.0, op.y), size: size, weight: op.weight, color: ink -> follow(op.href)

visit()

view
    window title width: 1040, height: 760, gap: 8
        row gap: 6
            button "" icon: "arrow-left", tooltip: "Back", enabled: len(back) > 0 -> step(back, forward)
            button "" icon: "arrow-right", tooltip: "Forward", enabled: len(forward) > 0 -> step(forward, back)
            button "" icon: "rotate-cw", tooltip: "Reload" -> go()
            input address width: 640
            button "Go" enter: true, style: "primary" -> visit()
            button "{blocked}" icon: "shield", tooltip: "Extensions and what they blocked here", selected: settings -> show_settings()
        if status != ""
            alert status tone: "danger"
        if settings
            label "Extensions" size: 20, weight: "bold"
            for i in 0..len(extensions)
                switch extensions[i].on text: extensions[i].name, description: extensions[i].about -> toggle(i)
            label "Add yours in " + ext.FOLDER + "/extensions" size: 12, color: "muted"
        else
            canvas width: WIDTH, height: page_height, fill: background
                for op in ops
                    draw(op)
