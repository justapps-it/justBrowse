# Stylesheets: rules indexed by the last part of their selector, and the cascade.
import values

struct Rule
    parts
    links
    weight
    decls
    pseudo

struct Sheet
    index = {}
    count = 0

    fn add(self, selector, decls)
        let tokens = split(replace(replace(selector, ">", " > "), "\n", " "))
        let parts = []
        let links = []     # links[i]: how parts[i] is joined to parts[i + 1]
        let child = false
        let pseudo = ""
        let weight = 0
        for t in tokens
            # Every link here is one not visited yet.
            t = replace(t, ":link", "")
            if t == ""
                continue
            if t == ">"
                child = true
                continue
            if t == ":root"
                t = "html"
            for name in ["::before", "::after", ":before", ":after"]
                if ends_with(t, name)
                    pseudo = replace(name, ":", "")
                    t = slice(t, 0, -len(name))
                    if t == ""
                        t = "*"
            # States, other pseudo elements, attributes and siblings are not supported.
            # :not(a,b): the alternatives that must not fit.
            let nots = []
            while contains(t, ":not(")
                let pieces = split(t, ":not(")
                let closed = split(pieces[1], ")")
                if len(closed) < 2 or contains(closed[0], "(")
                    return
                for other in split(closed[0], ",")
                    # States such as :focus never hold here.
                    if not contains(split(other, "[")[0], ":")
                        push(nots, compound(other))
                t = pieces[0] + join(slice(closed, 1), ")")
                if len(pieces) > 2
                    t += ":not(" + join(slice(pieces, 2), ":not(")
            if t == ""
                t = "*"
            let plain = replace(replace(t, ":first-child", ""), ":last-child", "")
            if contains(split(plain, "[")[0], ":") or t == "+" or t == "~"
                return
            let c = compound(t)
            c.nots = nots
            for other in nots
                weight += len(other.classes) * 100 + len(other.attrs) * 100
            weight += (len(c.classes) + len(c.attrs)) * 100
            if c.place != ""
                weight += 100
            if c.id != ""
                weight += 10000
            if c.tag != ""
                weight += 1
            if len(parts) > 0
                push(links, child)
            push(parts, c)
            child = false
        if len(parts) == 0
            return
        let last = parts[-1]
        let key = "*"
        if last.id != ""
            key = "#" + last.id
        elif len(last.classes) > 0
            key = "." + last.classes[0]
        elif last.tag != ""
            key = last.tag
        self.count += 1
        if not contains(self.index, key)
            self.index[key] = []
        push(self.index[key], Rule(parts, links, weight * 100000 + self.count, decls, pseudo))

struct Compound
    tag
    id
    classes
    attrs        # [name, operator, value]
    place        # "first", "last" or ""
    nots         # compounds that must not fit

fn compound(t)
    let attrs = []
    let place = ""
    if contains(t, ":first-child")
        place = "first"
        t = replace(t, ":first-child", "")
    elif contains(t, ":last-child")
        place = "last"
        t = replace(t, ":last-child", "")
    if contains(t, "[")
        let pieces = split(t, "[")
        t = pieces[0]
        for piece in slice(pieces, 1)
            let closed = split(piece, "]")
            t += join(slice(closed, 1), "")
            let test = closed[0]
            let op = ""
            for o in ["*=", "^=", "$=", "~=", "="]
                if contains(test, o)
                    op = o
                    break
            if op == ""
                push(attrs, [lower(test), "", ""])
            else
                let kv = split(test, op)
                push(attrs, [lower(kv[0]), op, replace(replace(kv[1], "\"", ""), "'", "")])
    let by_class = split(t, ".")
    let head = split(by_class[0], "#")
    let id = ""
    if len(head) > 1
        id = head[1]
    let classes = slice(by_class, 1)
    for i in 0..len(classes)
        let sub = split(classes[i], "#")
        if len(sub) > 1
            classes[i] = sub[0]
            id = sub[1]
    let tag = lower(head[0])
    if tag == "*"
        tag = ""
    return Compound(tag, id, classes, attrs, place, [])

fn declarations(body)
    let out = []
    for d in split(body, ";")
        let at = index_of(d, ":")
        if is_some(at)
            let name = trim(slice(d, 0, at.unwrap()))
            if not starts_with(name, "--")
                name = lower(name)
            let value = trim(replace(slice(d, at.unwrap() + 1), "!important", ""))
            if value != ""
                push(out, [name, value])
    return out

fn media_matches(query, width)
    # The window is wider than tall, has a mouse and no forced colors.
    for no in ["forced-colors", "prefers-contrast", "orientation: portrait", "max-aspect-ratio: 1", "hover: none", "pointer: coarse"]
        if contains(query, no)
            return false
    if contains(query, "print") or contains(query, "prefers-reduced-motion: reduce") or contains(query, "prefers-color-scheme: light")
        return false
    for part in split(query, "(")
        let inner = split(part, ")")[0]
        let kv = split(inner, ":")
        if len(kv) == 2
            let px = parse_float(replace(replace(trim(kv[1]), "px", ""), "em", "")).unwrap_or(0.0)
            if contains(kv[1], "em")
                px = px * 16.0
            if trim(kv[0]) == "min-width" and width < px
                return false
            if trim(kv[0]) == "max-width" and width > px
                return false
    return true

fn parse(sheet, source, width)
    # Comments first.
    let pieces = split(source, "/*")
    for i in 1..len(pieces)
        let end = split(pieces[i], "*/")
        pieces[i] = join(slice(end, 1), "*/")
    let blocks = split(join(pieces, ""), "\}")
    let skipping = 0    # depth inside an at-rule that does not apply
    let inside = 0      # depth inside @media that applies
    for block in blocks
        let opens = split(block, "\{")
        if len(opens) == 1
            # The end of an at-rule.
            if skipping > 0
                skipping -= 1
            elif inside > 0
                inside -= 1
            continue
        # All but the last "\{" open at-rules; the last one holds declarations.
        for i in 0..len(opens) - 1
            let head = trim(split(opens[i], ";")[-1])
            if skipping > 0
                if i < len(opens) - 2
                    skipping += 1
                continue
            if starts_with(head, "@")
                # @font-face and the like hold declarations: the "\}" that
                # ends this piece closes them.
                if i == len(opens) - 2
                    continue
                if starts_with(head, "@media") and media_matches(head, width)
                    inside += 1
                else
                    skipping += 1
            elif i == len(opens) - 2
                let decls = declarations(opens[-1])
                for selector in values.top_split(head, ",")
                    sheet.add(trim(selector), decls)

fn fits(c, node)
    if any(c.nots, |other| fits(other, node))
        return false
    if c.place == "first" and node.first != true
        return false
    if c.place == "last" and node.last != true
        return false
    for a in c.attrs
        if not contains(node.attrs, a[0])
            return false
        let v = node.attrs[a[0]]
        if a[1] == "=" and v != a[2]
            return false
        if a[1] == "*=" and not contains(v, a[2])
            return false
        if a[1] == "^=" and not starts_with(v, a[2])
            return false
        if a[1] == "$=" and not ends_with(v, a[2])
            return false
        if a[1] == "~=" and not contains(split(v), a[2])
            return false
    if c.tag != "" and c.tag != node.tag
        return false
    if c.id != "" and get(node.attrs, "id").unwrap_or("") != c.id
        return false
    for name in c.classes
        if not contains(node.classes, name)
            return false
    return true

fn matches(rule, node, parents)
    if not fits(rule.parts[-1], node)
        return false
    let p = len(parents) - 1
    let i = len(rule.parts) - 2
    while i >= 0
        if rule.links[i]
            if p < 0 or not fits(rule.parts[i], parents[p])
                return false
        else
            while p >= 0 and not fits(rule.parts[i], parents[p])
                p -= 1
            if p < 0
                return false
        p -= 1
        i -= 1
    return true

# The declarations that apply to `node`, weakest first.
fn matching(sheet, node, parents)
    let keys = ["*", node.tag]
    if contains(node.attrs, "id")
        push(keys, "#" + node.attrs["id"])
    for c in node.classes
        push(keys, "." + c)
    let found = []
    for k in keys
        if contains(sheet.index, k)
            for rule in sheet.index[k]
                if matches(rule, node, parents)
                    push(found, rule)
    sort(found, |r| r.weight)
    return found
