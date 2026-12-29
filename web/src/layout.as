# Boxes and lines: turns the styled tree into things to draw.
import values

# kind: "box", "text" or "image".
struct Op
    kind
    x
    y
    w = 0.0
    h = 0.0
    color = ""
    text = ""
    size = 14.0
    weight = "regular"
    radius = 0.0
    href = ""

# Advances of Google Sans Flex for ASCII 32..126, per 1000 of the size.
let REGULAR = [225, 328, 323, 641, 602, 830, 628, 180, 328, 328, 427, 558, 238, 338, 238, 300, 645, 368, 526, 535, 593, 563, 557, 496, 551, 557, 238, 238, 558, 558, 558, 478, 884, 670, 606, 736, 703, 551, 531, 789, 698, 245, 530, 626, 509, 866, 708, 824, 576, 824, 586, 550, 538, 653, 631, 944, 636, 595, 572, 380, 300, 380, 465, 562, 450, 535, 602, 542, 602, 563, 379, 597, 561, 226, 226, 505, 211, 875, 561, 596, 602, 602, 375, 472, 365, 561, 514, 777, 486, 513, 482, 394, 237, 394, 558]
let BOLD = [220, 362, 430, 678, 620, 864, 702, 257, 366, 366, 467, 594, 281, 330, 281, 388, 661, 424, 569, 570, 614, 588, 594, 524, 590, 594, 281, 281, 594, 594, 594, 558, 892, 704, 648, 712, 724, 596, 562, 792, 748, 308, 568, 692, 558, 949, 744, 814, 633, 814, 658, 593, 585, 690, 688, 1006, 700, 670, 600, 414, 412, 414, 514, 550, 440, 597, 648, 572, 646, 588, 390, 644, 622, 285, 285, 592, 278, 952, 622, 621, 648, 646, 436, 514, 415, 622, 570, 817, 548, 563, 510, 404, 313, 404, 594]

struct Painter
    screen
    ops = []
    above = []      # sticky and fixed boxes, painted over the rest
    widths = {}

    fn measure(self, text, size, weight)
        let key = weight + text
        if not contains(self.widths, key)
            let table = REGULAR
            if weight == "bold"
                table = BOLD
            let total = 0
            for c in chars(text)
                let code = ord(c)
                if code >= 32 and code < 127
                    total += table[code - 32]
                else
                    total += 560
            self.widths[key] = total
        # The renderer draws at a whole number of points.
        return float(self.widths[key]) * float(int(size + 0.5)) / 1000.0

    fn px(self, node, name, whole, fallback)
        let v = get(node.style, name).unwrap_or("")
        if v == ""
            return fallback
        return values.length(v, whole, node.style["font-size-px"], self.screen, fallback)

fn weight_of(style)
    let w = get(style, "font-weight").unwrap_or("400")
    if w == "bold"
        return "bold"
    let n = parse_int(w).unwrap_or(400)
    if n >= 650
        return "bold"
    if n >= 500
        return "medium"
    return "regular"

fn shown(node)
    if node.tag == "#text"
        return node.text != ""
    let s = node.style
    # Text kept only for screen readers is one pixel wide.
    if get(s, "width").unwrap_or("") == "1px" and get(s, "position").unwrap_or("") == "absolute"
        return false
    return get(s, "display").unwrap_or("") != "none" and get(s, "opacity").unwrap_or("1") != "0" and get(s, "visibility").unwrap_or("") != "hidden"

fn label_of(node)
    let text = ""
    for k in node.kids
        if k.tag == "#text"
            text += k.text
        else
            text += label_of(k)
    if trim(text) == ""
        text = get(node.attrs, "value").unwrap_or("")
    if trim(text) == ""
        return "Submit"
    return trim(text)

fn control_width(p, node, width)
    let fixed = p.px(node, "width", width, -1.0)
    if fixed > 0.0
        return fixed
    if node.attrs["data-jw-kind"] == "submit"
        return p.measure(label_of(node), 15.0, "medium") + 48.0
    if node.attrs["data-jw-kind"] == "check"
        return 0.0
    return 240.0

# Only the spaces between elements.
fn blank(node)
    return node.tag == "#text" and trim(node.text) == ""

fn rows_of(node, out)
    for k in node.kids
        if k.tag == "tr" and shown(k)
            push(out, k)
        elif k.tag == "tbody" or k.tag == "thead" or k.tag == "tfoot"
            rows_of(k, out)
    return out

fn span_of(cell)
    return max(1, min(20, parse_int(get(cell.attrs, "colspan").unwrap_or("1")).unwrap_or(1)))

# Columns as wide as their widest cell, then stretched or shrunk to the room.
fn table(p, node, x, y, width)
    let rows = rows_of(node, [])
    let cells = map(rows, |r| filter(r.kids, |k| (k.tag == "td" or k.tag == "th") and shown(k)))
    let wanted = []
    for row in cells
        let column = 0
        for cell in row
            let span = span_of(cell)
            while len(wanted) < column + span
                push(wanted, 0.0)
            if span == 1
                wanted[column] = max(wanted[column], natural(p, cell, width) + 1.0)
            column += span
    if len(wanted) == 0
        return 0.0
    let total = sum(wanted)
    let widths = copy(wanted)
    if total > width
        # Narrow columns keep their size; the wide ones share what is left.
        let fair = width / float(len(wanted))
        let small = sum(filter(wanted, |w| w <= fair))
        let large = total - small
        for i in 0..len(widths)
            if widths[i] > fair
                widths[i] = widths[i] * max(fair, width - small) / large
    elif get(node.style, "width").unwrap_or("") != ""
        widths[-1] += width - total
    let height = 0.0
    for r in 0..len(rows)
        let cx = x
        let column = 0
        let tallest = p.px(rows[r], "height", 0.0, 0.0)
        let start = len(p.ops)
        for cell in cells[r]
            let span = span_of(cell)
            let w = sum(slice(widths, column, column + span))
            tallest = max(tallest, block(p, cell, cx, y + height, w, false))
            cx += w
            column += span
        let paint = values.color(get(rows[r].style, "background-color").unwrap_or(""))
        if paint != ""
            insert(p.ops, start, Op("box", x, y + height, sum(widths), tallest, paint))
        height += tallest
    return height

# Text and inline elements without a box of their own flow in lines.
fn is_inline(node)
    if node.tag == "#text"
        return true
    let s = node.style
    let d = s["display"]
    if d != "inline" or node.tag == "img" or contains(node.attrs, "data-jw")
        return false
    if len(node.kids) == 0 and node.tag != "br"
        return true
    return not contains(s, "background-color") and not contains(s, "padding-left") and all(node.kids, |k| is_inline(k) or not shown(k))

struct Word
    text
    size
    weight
    color
    href
    line_height
    space

fn collect(p, node, href, words)
    if node.tag == "#text"
        let s = node.style
        let size = s["font-size-px"]
        let color = values.color(get(s, "color").unwrap_or("#ffffff"))
        let height = size * 1.25
        let lh = get(s, "line-height").unwrap_or("")
        if lh != ""
            if is_some(parse_float(lh))
                height = size * parse_float(lh).unwrap()
            else
                height = values.length(lh, size, size, p.screen, height)
        let text = replace(replace(replace(node.text, "\n", " "), "\t", " "), "\r", " ")
        if get(s, "text-transform").unwrap_or("") == "uppercase"
            text = upper(text)
        let pieces = split(text, " ")
        for i in 0..len(pieces)
            if pieces[i] != ""
                push(words, Word(pieces[i], size, weight_of(s), color, href, height, i > 0))
            elif i > 0 and len(words) > 0
                push(words, Word("", size, "regular", color, href, height, true))
        return
    if not shown(node)
        return
    if node.tag == "br"
        push(words, Word("\n", node.style["font-size-px"], "regular", "", "", node.style["font-size-px"] * 1.25, false))
        return
    let link = href
    if node.tag == "a"
        link = get(node.attrs, "href").unwrap_or("")
    for kid in node.kids
        collect(p, kid, link, words)

# Breaks words into lines; returns the height used. Consecutive words of one
# look are drawn as one run.
fn flow(p, words, x, y, width, align)
    let top = y
    let line = []
    let used = 0.0
    let space = false
    for w in words
        if w.text == ""
            space = true
            continue
        if w.text == "\n"
            y += place(p, line, x, y, width, used, align, w.line_height)
            line = []
            used = 0.0
            space = false
            continue
        let gap = 0.0
        if (space or w.space) and len(line) > 0
            gap = p.measure(" ", w.size, w.weight)
        let size = p.measure(w.text, w.size, w.weight)
        if used + gap + size > width + 0.5 and len(line) > 0
            y += place(p, line, x, y, width, used, align, 0.0)
            line = []
            used = 0.0
            gap = 0.0
        push(line, [w, used + gap, size, gap > 0.0])
        used += gap + size
        space = false
    if len(line) > 0
        y += place(p, line, x, y, width, used, align, 0.0)
    return y - top

fn place(p, line, x, y, width, used, align, empty)
    if len(line) == 0
        return empty
    let shift = 0.0
    if align == "center"
        shift = max(0.0, (width - used) / 2.0)
    elif align == "right" or align == "end"
        shift = max(0.0, width - used)
    let height = max(map(line, |item| item[0].line_height))
    let run = nil
    for item in line
        let w = item[0]
        if run != nil and run.size == w.size and run.weight == w.weight and run.color == w.color and run.href == w.href
            if item[3]
                run.text += " "
            run.text += w.text
            run.w = x + shift + item[1] + item[2] - run.x
        else
            run = Op("text", x + shift + item[1], y + (height - w.size * 1.25) / 2.0, item[2], height, w.color, w.text, w.size, w.weight, 0.0, w.href)
            push(p.ops, run)
    return height

# The width the content would take on one line, padding included.
fn natural(p, node, limit)
    if node.tag == "#text"
        let words = []
        collect(p, node, "", words)
        return sum(map(words, |w| p.measure(w.text + " ", w.size, w.weight)))
    if not shown(node)
        return 0.0
    let fixed = p.px(node, "width", limit, -1.0)
    if fixed >= 0.0
        return fixed
    if contains(node.attrs, "data-jw")
        return min(limit, p.px(node, "padding-left", limit, 0.0) + p.px(node, "padding-right", limit, 0.0) + control_width(p, node, limit))
    if node.tag == "img"
        return parse_float(get(node.attrs, "width").unwrap_or("")).unwrap_or(limit)
    let pad = p.px(node, "padding-left", limit, 0.0) + p.px(node, "padding-right", limit, 0.0)
    if node.tag == "table"
        let most = 0.0
        for r in rows_of(node, [])
            let cells = filter(r.kids, |k| (k.tag == "td" or k.tag == "th") and shown(k))
            most = max(most, sum(map(cells, |c| natural(p, c, limit) + 1.0)))
        return min(limit, pad + most)
    let kids = filter(node.kids, |k| shown(k))
    let each = map(kids, |k| natural(p, k, limit))
    if len(each) == 0
        return pad
    let d = node.style["display"]
    let row = ends_with(d, "flex") and not starts_with(get(node.style, "flex-direction").unwrap_or("row"), "column")
    if row
        return min(limit, pad + sum(each) + p.px(node, "gap", limit, 0.0) * float(len(each) - 1))
    if all(kids, |k| is_inline(k))
        return min(limit, pad + sum(each))
    return min(limit, pad + max(each))

fn columns_of(p, node, width, gap)
    let spec = get(node.style, "grid-template-columns").unwrap_or("")
    if spec == ""
        return [width]
    let tracks = []
    for t in values.top_split(spec, " ")
        if starts_with(t, "repeat(")
            let args = values.top_split(slice(t, 7, -1), ",")
            let count = parse_int(args[0])
            if is_some(count)
                for i in 0..count.unwrap()
                    push(tracks, args[1])
            else
                let least = 200.0
                if starts_with(args[1], "minmax(")
                    least = values.length(values.top_split(slice(args[1], 7, -1), ",")[0], width, 16.0, p.screen, 200.0)
                for i in 0..max(1, int((width + gap) / (least + gap)))
                    push(tracks, "1fr")
        else
            push(tracks, t)
    let fixed = map(tracks, |t| values.length(t, width, node.style["font-size-px"], p.screen, -1.0))
    let shares = map(tracks, |t| parse_float(replace(t, "fr", "")).unwrap_or(1.0))
    let free = width - gap * float(len(tracks) - 1)
    let total = 0.0
    for i in 0..len(tracks)
        if fixed[i] >= 0.0 and not contains(tracks[i], "fr")
            free -= fixed[i]
        else
            total += shares[i]
    let out = []
    for i in 0..len(tracks)
        if fixed[i] >= 0.0 and not contains(tracks[i], "fr")
            push(out, fixed[i])
        else
            push(out, max(0.0, free) * shares[i] / max(total, 1.0))
    return out

# Lays out one element in a column of `width` at (x, y); returns the height it
# takes, margins included.
# position: absolute covering the whole of its parent.
fn covers(node)
    if node.tag == "#text" or get(node.style, "position").unwrap_or("") != "absolute"
        return false
    let s = node.style
    return get(s, "inset").unwrap_or("") == "0" or all(["top", "left", "right", "bottom"], |side| get(s, side).unwrap_or("") == "0")

# A background or a masked shape over the box (x, y, w, h).
fn overlay(p, node, x, y, w, h)
    if not shown(node)
        return nil
    let s = node.style
    let paint = get(s, "background-color").unwrap_or("")
    let color = values.color(paint)
    let picture = get(s, "background-image").unwrap_or("")
    let mask = get(s, "mask").unwrap_or("")
    # A picture with its own place and size, "url(..) 50% 35% / 800px auto":
    # a mask is filled with the color, a background is shown as it is.
    let spec = get(s, "background-color").unwrap_or("")
    if contains(mask, "url(")
        spec = mask
    let after = split(split(spec, "url(")[-1], ")")
    let placed = split(join(slice(after, 1), ")"), "/")
    if contains(spec, "url(") and len(placed) > 1 and not contains(placed[1], "cover")
        let wide = values.length(values.top_split(placed[1], " ")[0], w, 16.0, p.screen, w)
        let at = split(placed[0])
        let share = 0.5
        if len(at) > 1
            share = values.length(at[1], 1.0, 16.0, p.screen, 0.5)
        let src = replace(split(split(spec, "url(")[-1], ")")[0], "\"", "")
        let tint = ""
        if contains(mask, "url(")
            tint = color
        let op = Op("image", x + (w - wide) / 2.0, y, wide, h * share * 2.0, tint, src)
        op.weight = "contain"
        push(p.ops, op)
    elif contains(mask, "gradient")
        return nil      # fading layers are not supported
    elif picture != ""
        push(p.ops, Op("image", x, y, w, h, "", picture))
    elif color != "" and not starts_with(paint, "linear-gradient(transparent")
        push(p.ops, Op("box", x, y, w, h, color))
    for k in node.kids
        if covers(k)
            overlay(p, k, x, y, w, h)
    return nil

fn block(p, node, x, y, width, shrink)
    if not shown(node)
        return 0.0
    let s = node.style
    let font = s["font-size-px"]
    let mt = p.px(node, "margin-top", width, 0.0)
    let mb = p.px(node, "margin-bottom", width, 0.0)
    let ml = p.px(node, "margin-left", width, 0.0)
    let mr = p.px(node, "margin-right", width, 0.0)
    let pt = p.px(node, "padding-top", width, 0.0)
    let pb = p.px(node, "padding-bottom", width, 0.0)
    let pl = p.px(node, "padding-left", width, 0.0)
    let pr = p.px(node, "padding-right", width, 0.0)
    let fit = get(s, "width").unwrap_or("") == "fit-content"
    let outer = p.px(node, "width", width, -1.0)
    if fit
        shrink = true
    if outer < 0.0
        outer = width - ml - mr
        if node.tag == "table"
            shrink = true
        if shrink
            outer = min(outer, natural(p, node, outer) + 1.0)
    outer = min(outer, p.px(node, "max-width", width, outer))
    let left = x + ml
    let parent_fit = fit and get(s, "margin-left").unwrap_or("auto") == "auto"
    if get(s, "margin-left").unwrap_or("") == "auto" or parent_fit
        left = x + max(0.0, (width - outer) / 2.0)
    let top = y + mt
    let inner = max(0.0, outer - pl - pr)

    let background = values.color(get(s, "background-color").unwrap_or(""))
    let line = get(s, "border").unwrap_or("")
    let border = ""
    if line != "" and line != "none" and line != "0"
        border = values.color(values.top_split(line, " ")[-1])
    let start = len(p.ops)
    let picture = get(s, "background-image").unwrap_or("")
    let back = nil
    if picture != ""
        back = Op("image", left, top, outer, 0.0, "", picture)
        push(p.ops, back)
    elif background != "" or border != ""
        back = Op("box", left, top, outer, 0.0, background, border)
        back.radius = min(512.0, p.px(node, "border-radius", outer, 0.0))
        push(p.ops, back)

    let height = 0.0
    if node.tag == "img"
        let src = get(node.attrs, "src").unwrap_or("")
        let w = parse_float(get(node.attrs, "width").unwrap_or("")).unwrap_or(inner)
        let h = parse_float(get(node.attrs, "height").unwrap_or("")).unwrap_or(w * 0.5625)
        let shown_w = min(inner, p.px(node, "width", width, w))
        height = p.px(node, "height", 0.0, h * shown_w / max(w, 1.0))
        # The image decoder reads PNG, JPEG and WebP only.
        if src != ""
            push(p.ops, Op("image", left + pl, top + pt, shown_w, height, "", src))
    elif contains(node.attrs, "data-jw")
        let wide = min(inner, control_width(p, node, inner))
        height = 40.0
        let kind = node.attrs["data-jw-kind"]
        if kind != "check" and kind != "hidden"
            let op = Op("field", left + pl, top + pt, wide, height, "", node.attrs["data-jw"])
            op.weight = kind
            if kind == "submit"
                op.href = label_of(node)
            push(p.ops, op)
    elif node.tag == "table"
        height = table(p, node, left + pl, top + pt, inner)
    else
        if node.tag == "li" and get(s, "list-style").unwrap_or("") != "none" and get(s, "list-style-type").unwrap_or("") != "none"
            let size = s["font-size-px"]
            push(p.ops, Op("text", left + pl - size, top + pt, size, size * 1.25, values.color(get(s, "color").unwrap_or("#000000")), "•", size))
        height = content(p, node, left + pl, top + pt, inner)

    let total = height + pt + pb
    total = max(total, p.px(node, "height", 0.0, total))
    total = max(total, p.px(node, "min-height", 0.0, 0.0))
    if back != nil
        back.h = total
        back.w = outer
    # align-content: end pushes the content to the bottom.
    if get(s, "align-content").unwrap_or("") == "end" and total > height + pt + pb
        let down = total - height - pt - pb
        let skip = 0
        if back != nil
            skip = 1
        for i in start + skip..len(p.ops)
            p.ops[i].y += down
    for k in node.kids
        if covers(k)
            # Painted under the content.
            let before = len(p.ops)
            overlay(p, k, left, top, outer, total)
            let added = slice(p.ops, before)
            while len(p.ops) > before
                pop(p.ops)
            let at = start
            if back != nil
                at += 1
            for op in added
                insert(p.ops, at, op)
                at += 1
    # Single sides of a border, drawn as thin boxes.
    for side in ["top", "bottom", "left", "right"]
        let edge = get(s, "border-" + side).unwrap_or("")
        if edge != "" and edge != "none" and edge != "0"
            let parts = values.top_split(edge, " ")
            let ink = values.color(parts[-1])
            let thick = values.length(parts[0], outer, font, p.screen, 1.0)
            if ink != "" and side == "top"
                push(p.ops, Op("box", left, top, outer, thick, ink))
            elif ink != "" and side == "bottom"
                push(p.ops, Op("box", left, top + total - thick, outer, thick, ink))
            elif ink != "" and side == "left"
                push(p.ops, Op("box", left, top, thick, total, ink))
            elif ink != ""
                push(p.ops, Op("box", left + outer - thick, top, thick, total, ink))
    let position = get(s, "position").unwrap_or("")
    if position == "sticky" or position == "fixed"
        let lifted = slice(p.ops, start)
        while len(p.ops) > start
            pop(p.ops)
        extend(p.above, lifted)
    return mt + total + mb

fn content(p, node, x, y, width)
    let s = node.style
    let d = s["display"]
    let align = get(s, "text-align").unwrap_or("left")
    let gap = p.px(node, "gap", width, 0.0)
    let flows = []      # in-flow children
    for k in node.kids
        if not shown(k)
            continue
        let position = get(k.style, "position").unwrap_or("")
        if covers(k) or (position == "absolute" and p.px(k, "left", width, 0.0) < -1000.0)
            continue
        if k.tag != "#text" and position == "absolute"
            # Out of the flow: placed against this box, taking no room.
            let ax = x + p.px(k, "left", width, 0.0)
            let ay = y + p.px(k, "top", 0.0, 0.0)
            block(p, k, ax, ay, width, true)
            continue
        push(flows, k)

    if d == "grid" or d == "inline-grid"
        let tracks = columns_of(p, node, width, gap)
        let row_gap = p.px(node, "row-gap", width, gap)
        let height = 0.0
        let tallest = 0.0
        let cx = x
        let column = 0
        for k in filter(flows, |k| k.tag != "#text")
            if column >= len(tracks)
                height += tallest + row_gap
                tallest = 0.0
                column = 0
                cx = x
            let at = cx
            let narrow = get(s, "justify-items").unwrap_or("") == "center" or get(s, "place-items").unwrap_or("") == "center"
            if narrow
                at = cx + max(0.0, (tracks[column] - natural(p, k, tracks[column])) / 2.0)
            tallest = max(tallest, block(p, k, at, y + height, tracks[column], narrow))
            cx += tracks[column] + gap
            column += 1
        return height + tallest

    let flex = d == "flex" or d == "inline-flex"
    let direction = get(s, "flex-direction").unwrap_or("row")
    if flex and not starts_with(direction, "column")
        return row(p, node, flows, x, y, width, gap)

    let centered = get(s, "align-items").unwrap_or("") == "center" or get(s, "place-items").unwrap_or("") == "center" or get(s, "justify-items").unwrap_or("") == "center"
    let height = 0.0
    let words = []
    for k in flows
        if is_inline(k) and not flex
            collect(p, k, link_of(node), words)
            continue
        if len(words) > 0
            height += flow(p, words, x, y + height, width, align)
            words = []
        if k.tag == "#text"
            collect(p, k, link_of(node), words)
            continue
        let inline = starts_with(k.style["display"], "inline")
        let shrink = inline or ((flex or d == "grid") and centered)
        let left = x
        if shrink and (centered or align == "center")
            left = x + max(0.0, (width - min(width, natural(p, k, width))) / 2.0)
        height += block(p, k, left, y + height, width, shrink)
        if flex
            height += gap
    if len(words) > 0
        height += flow(p, words, x, y + height, width, align)
    return height

fn link_of(node)
    if node.tag == "a"
        return get(node.attrs, "href").unwrap_or("")
    return ""

fn row(p, node, flows, x, y, width, gap)
    let s = node.style
    let kids = filter(flows, |k| shown(k) and not blank(k))
    if len(kids) == 0
        return 0.0
    let wraps = get(s, "flex-wrap").unwrap_or("") == "wrap"
    let justify = get(s, "justify-content").unwrap_or("")
    let sizes = map(kids, |k| min(width, natural(p, k, width) + 1.0))
    let grows = map(kids, |k| k.tag != "#text" and get(k.style, "flex").unwrap_or("0") != "0" and get(k.style, "flex").unwrap_or("0") != "none")
    let lines = [[]]
    let used = 0.0
    for i in 0..len(kids)
        if wraps and used + sizes[i] > width and len(lines[-1]) > 0
            push(lines, [])
            used = 0.0
        push(lines[-1], i)
        used += sizes[i] + gap
    let height = 0.0
    for line in lines
        let total = sum(map(line, |i| sizes[i])) + gap * float(len(line) - 1)
        let scale = 1.0
        if total > width
            scale = width / total
        let free = max(0.0, width - total)
        let growing = len(filter(line, |i| grows[i]))
        let extra = 0.0
        if growing > 0
            extra = free / float(growing)
            free = 0.0
        let cx = x
        let between = gap
        if justify == "center"
            cx += free / 2.0
        elif justify == "flex-end" or justify == "end"
            cx += free
        elif justify == "space-between" and len(line) > 1
            between += free / float(len(line) - 1)
        let tallest = 0.0
        let spans = []     # where each item's drawing starts, and its height
        for i in line
            let first = len(p.ops)
            let w = sizes[i] * scale
            if grows[i]
                w += extra
            let h = 0.0
            if kids[i].tag == "#text"
                let words = []
                collect(p, kids[i], link_of(node), words)
                h = flow(p, words, cx, y + height, w, "left")
            else
                h = block(p, kids[i], cx, y + height, w, false)
            tallest = max(tallest, h)
            push(spans, [first, len(p.ops), h])
            cx += w + between
        let align = get(s, "align-items").unwrap_or("")
        if align == "center" or align == "flex-end"
            let room = max(tallest, p.px(node, "height", 0.0, 0.0))
            for span in spans
                let down = room - span[2]
                if align == "center"
                    down = down / 2.0
                for n in span[0]..span[1]
                    p.ops[n].y += down
        height += tallest + gap
    return height - gap
