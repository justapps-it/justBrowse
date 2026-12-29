# The computed style of every element.
import css
import dom
import values

let BLOCK = {"html": 1, "body": 1, "div": 1, "p": 1, "h1": 1, "h2": 1, "h3": 1, "h4": 1, "h5": 1, "h6": 1, "ul": 1, "ol": 1, "li": 1, "section": 1, "article": 1, "header": 1, "footer": 1, "nav": 1, "main": 1, "aside": 1, "figure": 1, "figcaption": 1, "blockquote": 1, "pre": 1, "table": 1, "tr": 1, "form": 1, "details": 1, "textarea": 1, "center": 1, "tbody": 1, "thead": 1, "tfoot": 1, "summary": 1, "dl": 1, "dt": 1, "dd": 1, "hr": 1}
let NONE = {"head": 1, "style": 1, "script": 1, "noscript": 1, "template": 1, "meta": 1, "link": 1, "title": 1}
let SIZES = {"h1": 2.0, "h2": 1.5, "h3": 1.17, "small": 0.83}
let INHERITED = ["color", "font-size", "font-weight", "line-height", "text-align", "white-space", "text-transform", "visibility", "list-style", "list-style-type"]
let SIDES = ["top", "right", "bottom", "left"]

fn url_of(value)
    let parts = split(value, "url(")
    if len(parts) < 2
        return ""
    return replace(replace(split(parts[-1], ")")[0], "\"", ""), "'", "")

fn expand(style, name, value, screen)
    if name == "margin" or name == "padding"
        let v = values.top_split(value, " ")
        if len(v) == 0
            return
        let right = v[min(1, len(v) - 1)]
        let four = [v[0], right, v[0], right]
        if len(v) > 2
            four[2] = v[2]
        if len(v) > 3
            four[3] = v[3]
        for i in 0..4
            style[name + "-" + SIDES[i]] = four[i]
    elif name == "margin-block" or name == "padding-block" or name == "margin-inline" or name == "padding-inline"
        let v = values.top_split(value, " ")
        let base = split(name, "-")
        let pair = ["top", "bottom"]
        if base[1] == "inline"
            pair = ["left", "right"]
        style[base[0] + "-" + pair[0]] = v[0]
        style[base[0] + "-" + pair[1]] = v[-1]
    elif name == "background"
        style["background-color"] = value
        style["background-image"] = url_of(value)
    elif name == "mask" or name == "-webkit-mask"
        style["mask"] = value
    else
        style[name] = value

fn resolve(style, value)
    let guard = 0
    while contains(value, "var(") and guard < 20
        guard += 1
        let parts = split(value, "var(")
        let last = parts[-1]
        # The end of the innermost var(): the first ")" that closes it.
        let pieces = split(last, ")")
        let depth = 0
        let n = 0
        while n < len(pieces)
            depth += len(split(pieces[n], "(")) - 1
            if depth == 0
                break
            depth -= 1
            n += 1
        let inner = join(slice(pieces, 0, n + 1), ")")
        let rest = join(slice(pieces, n + 1), ")")
        let args = split(inner, ",")
        let fallback = trim(join(slice(args, 1), ","))
        let found = get(style, trim(args[0])).unwrap_or(fallback)
        value = join(slice(parts, 0, -1), "var(") + found + rest
    return value

fn compute(node, parents, inherited, sheet, hide, screen)
    let style = copy(inherited)
    let tag = node.tag
    if contains(NONE, tag)
        style["display"] = "none"
        node.style = style
        return
    if contains(BLOCK, tag)
        style["display"] = "block"
    else
        style["display"] = "inline"
    let size = style["font-size-px"]
    if contains(SIZES, tag)
        style["font-size"] = "{SIZES[tag]}em"
    if tag == "h1" or tag == "h2" or tag == "h3" or tag == "strong" or tag == "b"
        style["font-weight"] = "700"
    if tag == "p" or tag == "h2" or tag == "h3" or tag == "ul" or tag == "ol"
        style["margin-top"] = "1em"
        style["margin-bottom"] = "1em"
    if tag == "ul" or tag == "ol"
        style["padding-left"] = "40px"
    if tag == "body"
        style["margin-left"] = "8px"
        style["margin-right"] = "8px"
    if tag == "a"
        style["color"] = "#6ea8ff"

    let a = node.attrs
    if tag == "input" or tag == "button" or tag == "select" or tag == "textarea"
        style["display"] = "inline-block"
    if tag == "input" and get(a, "type").unwrap_or("") == "hidden"
        style["display"] = "none"
    if contains(a, "bgcolor")
        style["background-color"] = a["bgcolor"]
    if tag == "font" and contains(a, "color")
        style["color"] = a["color"]
    if contains(a, "width") and (tag == "table" or tag == "td" or tag == "th")
        style["width"] = a["width"]
        if not ends_with(a["width"], "%")
            style["width"] = a["width"] + "px"
    if tag == "center" or get(a, "align").unwrap_or("") == "center"
        style["text-align"] = "center"
    if get(a, "align").unwrap_or("") == "right"
        style["text-align"] = "right"
    # A centered parent centers a table, not the text in its cells.
    if tag == "table"
        if get(inherited, "text-align").unwrap_or("") == "center"
            style["margin-left"] = "auto"
        style["text-align"] = "left"
    if tag == "th"
        style["font-weight"] = "700"
    if tag == "td" or tag == "th"
        style["padding-left"] = "2px"
        style["padding-right"] = "2px"
    if tag == "hr"
        style["border-top"] = "1px solid #808080"
        style["margin-top"] = "8px"
        style["margin-bottom"] = "8px"

    let declared = []
    let generated = {"before": [], "after": []}
    for rule in css.matching(sheet, node, parents)
        if rule.pseudo == ""
            extend(declared, rule.decls)
        else
            extend(generated[rule.pseudo], rule.decls)
    if contains(node.attrs, "style")
        extend(declared, css.declarations(node.attrs["style"]))
    # Custom properties first: any declaration may use them.
    for d in declared
        if starts_with(d[0], "--")
            style[d[0]] = resolve(style, d[1])
    for d in declared
        if not starts_with(d[0], "--")
            let value = resolve(style, d[1])
            if value != "inherit"
                expand(style, d[0], value, screen)
    if len(css.matching(hide, node, parents)) > 0
        style["display"] = "none"
    if contains(node.attrs, "hidden")
        style["display"] = "none"

    let own = get(style, "font-size").unwrap_or("")
    if own != get(inherited, "font-size").unwrap_or("")
        size = values.length(own, size, size, screen, size)
        # A computed size is what the children inherit.
        style["font-size"] = "{size}px"
    style["font-size-px"] = size
    node.style = style

    let down = {"font-size-px": size}
    for key in INHERITED
        if contains(style, key)
            down[key] = style[key]
    for key in keys(style)
        if starts_with(key, "--")
            down[key] = style[key]
    # ::before and ::after with an empty content are boxes of their own.
    for side in ["before", "after"]
        let empty = any(generated[side], |d| d[0] == "content" and len(d[1]) == 2)
        if empty
            let extra = dom.Node("::" + side, {}, [])
            extra.style = copy(down)
            extra.style["display"] = "block"
            for d in generated[side]
                expand(extra.style, d[0], resolve(style, d[1]), screen)
            if side == "before"
                insert(node.kids, 0, extra)
            else
                push(node.kids, extra)
    push(parents, node)
    for kid in node.kids
        if starts_with(kid.tag, "::")
            continue
        if kid.tag == "#text"
            kid.style = down
        else
            compute(kid, parents, down, sheet, hide, screen)
    pop(parents)
