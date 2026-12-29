# HTML to a tree of elements.

struct Node
    tag
    attrs
    classes
    kids = []
    text = ""
    style = {}
    first = false
    last = false

let VOID = {"area": 1, "base": 1, "br": 1, "col": 1, "embed": 1, "hr": 1, "img": 1, "input": 1, "link": 1, "meta": 1, "source": 1, "track": 1, "wbr": 1}
let HIDDEN = {"script": 1, "noscript": 1, "template": 1, "svg": 1, "iframe": 1}
let ENTITIES = [["&lt;", "<"], ["&gt;", ">"], ["&quot;", "\""], ["&#39;", "'"], ["&apos;", "'"], ["&nbsp;", " "], ["&copy;", "©"], ["&mdash;", "—"], ["&ndash;", "–"], ["&rarr;", "→"], ["&times;", "×"], ["&middot;", "·"], ["&hellip;", "…"], ["&amp;", "&"]]

fn decode(s)
    if not contains(s, "&")
        return s
    if contains(s, "&#")
        s = numbered(s)
    for e in ENTITIES
        s = replace(s, e[0], e[1])
    return s

# &#39; and &#x2F;
fn numbered(s)
    let parts = split(s, "&#")
    for i in 1..len(parts)
        let end = index_of(parts[i], ";")
        let code = 0
        if is_some(end) and end.unwrap() < 8
            let digits = lower(slice(parts[i], 0, end.unwrap()))
            if starts_with(digits, "x")
                for c in chars(slice(digits, 1))
                    code = code * 16 + index_of("0123456789abcdef", c).unwrap_or(0)
            else
                code = parse_int(digits).unwrap_or(0)
        if code > 0 and code < 55296
            parts[i] = chr(code) + slice(parts[i], end.unwrap() + 1)
        else
            parts[i] = "&#" + parts[i]
    return join(parts, "")

fn attributes(source)
    let out = {}
    let parts = split(source, "\"")
    let i = 0
    while i + 1 < len(parts)
        let before = trim(parts[i])
        if ends_with(before, "=")
            let words = split(slice(before, 0, -1))
            if len(words) > 0
                out[lower(words[-1])] = decode(parts[i + 1])
        i += 2
    return out

# The document node, and the text of its <style> elements.
fn parse(source)
    let root = Node("#root", {}, [])
    let stack = [root]
    let css = []
    let skip = ""      # inside this tag, nothing is markup
    let chunks = split(source, "<")
    for i in 0..len(chunks)
        let chunk = chunks[i]
        if skip != ""
            if starts_with(lower(slice(chunk, 0, len(skip) + 1)), "/" + skip)
                skip = ""
                let rest = split(chunk, ">")
                if len(rest) > 1
                    add_text(stack[-1], join(slice(rest, 1), ">"))
            elif skip == "style"
                push(css, "<" + chunk)
            continue
        if i == 0 or starts_with(chunk, "!")
            continue
        let parts = split(chunk, ">")
        let head = parts[0]
        let tail = join(slice(parts, 1), ">")
        if starts_with(head, "/")
            let name = lower(trim(slice(head, 1)))
            let k = len(stack) - 1
            while k > 0
                if stack[k].tag == name
                    while len(stack) > k
                        pop(stack)
                    break
                k -= 1
        else
            let words = split(replace(head, "\n", " "))
            if len(words) == 0
                continue
            let tag = lower(replace(words[0], "/", ""))
            if (tag == "p" or tag == "li") and stack[-1].tag == tag
                pop(stack)
            let attrs = attributes(slice(head, len(words[0])))
            let node = Node(tag, attrs, split(get(attrs, "class").unwrap_or("")))
            push(stack[-1].kids, node)
            if tag == "style" or contains(HIDDEN, tag)
                if not ends_with(head, "/")
                    skip = tag
                    if tag == "style"
                        push(css, tail)
                    continue
            if not contains(VOID, tag) and not ends_with(head, "/")
                push(stack, node)
        add_text(stack[-1], tail)
    wrap(root)
    number(root)
    return [root, join(css, "")]

# A page may leave out <html> and <body>: browsers add them, and styles
# count on it.
fn wrap(root)
    if any(root.kids, |k| k.tag == "html")
        return
    let body = root.kids
    if not any(root.kids, |k| k.tag == "body")
        body = [Node("body", {}, [], root.kids)]
    root.kids = [Node("html", {}, [], body)]

# Which elements are the first and last of their parent.
fn number(node)
    let elements = filter(node.kids, |k| k.tag != "#text")
    if len(elements) > 0
        elements[0].first = true
        elements[-1].last = true
    for k in elements
        number(k)

fn add_text(parent, text)
    if text != ""
        push(parent.kids, Node("#text", {}, [], [], decode(text)))
