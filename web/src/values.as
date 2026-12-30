# CSS values: lengths with their functions, and colors.

struct Screen
    width
    height

# Splits at `sep` outside parentheses.
fn top_split(text, sep)
    let out = []
    let current = []
    let depth = 0
    for piece in split(text, sep)
        push(current, piece)
        depth += len(split(piece, "(")) - len(split(piece, ")"))
        if depth <= 0
            let joined = trim(join(current, sep))
            if joined != ""
                push(out, joined)
            current = []
    return out

# The length in points, or `fallback`. `whole` is what 100% means.
fn length(value, whole, font, screen, fallback)
    let v = trim(value)
    if v == "" or v == "auto" or v == "none" or v == "normal"
        return fallback
    let open = index_of(v, "(")
    if is_some(open) and ends_with(v, ")")
        let name = slice(v, 0, open.unwrap())
        let inner = slice(v, open.unwrap() + 1, -1)
        if name == "calc" or name == ""
            return sum_of(inner, whole, font, screen, fallback)
        let args = map(top_split(inner, ","), |a| sum_of(a, whole, font, screen, fallback))
        if name == "min" and len(args) > 0
            return min(args)
        if name == "max" and len(args) > 0
            return max(args)
        if name == "clamp" and len(args) == 3
            return max(args[0], min(args[1], args[2]))
        return fallback
    for unit in [["rem", 16.0], ["pt", 4.0 / 3.0], ["px", 1.0], ["em", font], ["svh", screen.height / 100.0], ["dvh", screen.height / 100.0], ["vh", screen.height / 100.0], ["vw", screen.width / 100.0], ["ch", font * 0.55], ["%", whole / 100.0]]
        if ends_with(v, unit[0])
            let n = parse_float(slice(v, 0, -len(unit[0])))
            if is_some(n)
                return n.unwrap() * unit[1]
            return fallback
    return parse_float(v).unwrap_or(fallback)

# a + b - c * d, as inside calc().
fn sum_of(text, whole, font, screen, fallback)
    # "*" and "/" need no spaces around them.
    let spaced = replace(replace(text, "*", " * "), "/", " / ")
    let tokens = top_split(spaced, " ")
    if len(tokens) == 1
        return length(tokens[0], whole, font, screen, fallback)
    let total = 0.0
    let term = 0.0
    let sign = 1.0
    let op = ""
    for t in tokens
        if t == "+" or t == "-"
            total += sign * term
            sign = 1.0
            if t == "-"
                sign = -1.0
            op = ""
        elif t == "*" or t == "/"
            op = t
        else
            let n = length(t, whole, font, screen, 0.0)
            if op == "*"
                term *= n
            elif op == "/" and n != 0.0
                term /= n
            else
                term = n
    return total + sign * term

let NAMED = {"white": "#ffffff", "black": "#000000", "red": "#ff0000", "gray": "#808080", "grey": "#808080", "orange": "#ffa500", "blue": "#0000ff", "green": "#008000", "yellow": "#ffff00"}
let DIGITS = "0123456789abcdef"

fn hex(n)
    let v = max(0, min(255, int(n)))
    return slice(DIGITS, v / 16, v / 16 + 1) + slice(DIGITS, v % 16, v % 16 + 1)

# "#rrggbb[aa]", or "" when there is nothing to paint.
fn color(value)
    let v = lower(trim(value))
    if starts_with(v, "#")
        let h = slice(split(v)[0], 1)
        if len(h) == 3 or len(h) == 4
            h = join(map(chars(h), |c| c + c), "")
        if len(h) == 6 or len(h) == 8
            return "#" + h
        return ""
    if contains(NAMED, v)
        return NAMED[v]
    if starts_with(v, "rgb")
        let inner = split(split(v, "(")[1], ")")[0]
        let n = split(replace(replace(inner, ",", " "), "/", " "))
        if len(n) < 3
            return ""
        let out = "#" + hex(parse_float(n[0]).unwrap_or(0.0)) + hex(parse_float(n[1]).unwrap_or(0.0)) + hex(parse_float(n[2]).unwrap_or(0.0))
        if len(n) > 3
            let a = parse_float(replace(n[3], "%", "")).unwrap_or(1.0)
            if ends_with(n[3], "%")
                a = a / 100.0
            out += hex(a * 255.0)
        return out
    # A gradient or a mix: its first color.
    let open = index_of(v, "(")
    if is_some(open)
        for arg in top_split(slice(v, open.unwrap() + 1, -1), ",")
            let c = color(split(arg)[0])
            if c != ""
                return c
            if starts_with(arg, "rgb")
                return color(arg)
    return ""
