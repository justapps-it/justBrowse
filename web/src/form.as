# Forms: their controls, and what is sent when one is submitted.
import dom

struct Control
    form         # index of its form
    name
    value
    kind         # "text", "password", "hidden", "submit", "check"
    sent = true

struct Form
    action
    method

struct Forms
    forms = []
    controls = []

fn text_of(node)
    if node.tag == "#text"
        return node.text
    return join(map(node.kids, |k| text_of(k)), "")

fn options(node, out)
    for k in node.kids
        if k.tag == "option"
            push(out, k)
        else
            options(k, out)
    return out

fn control(node, form)
    let a = node.attrs
    let name = get(a, "name").unwrap_or("")
    let value = get(a, "value").unwrap_or("")
    let kind = lower(get(a, "type").unwrap_or("text"))
    if node.tag == "button"
        if kind == "button" or kind == "reset"
            return nil
        return Control(form, name, value, "submit", false)
    if node.tag == "textarea"
        return Control(form, name, text_of(node), "text")
    if node.tag == "select"
        let all = options(node, [])
        if len(all) == 0
            return nil
        let chosen = filter(all, |o| contains(o.attrs, "selected"))
        let option = all[0]
        if len(chosen) > 0
            option = chosen[0]
        return Control(form, name, get(option.attrs, "value").unwrap_or(trim(text_of(option))), "hidden")
    if kind == "submit" or kind == "image"
        return Control(form, name, value, "submit", false)
    if kind == "hidden"
        return Control(form, name, value, "hidden")
    if kind == "checkbox" or kind == "radio"
        let out = Control(form, name, value, "check", contains(a, "checked"))
        if value == ""
            out.value = "on"
        return out
    if kind == "button" or kind == "reset" or kind == "file"
        return nil
    if kind == "password"
        return Control(form, name, value, "password")
    return Control(form, name, value, "text")

# Finds every form, and tells each control's element which one it is.
fn collect(node, form, out)
    if node.tag == "form"
        form = len(out.forms)
        push(out.forms, Form(get(node.attrs, "action").unwrap_or(""), lower(get(node.attrs, "method").unwrap_or("get"))))
    if form >= 0 and (node.tag == "input" or node.tag == "button" or node.tag == "textarea" or node.tag == "select")
        let c = control(node, form)
        if c != nil
            node.attrs["data-jw"] = str(len(out.controls))
            node.attrs["data-jw-kind"] = c.kind
            push(out.controls, c)
    for k in node.kids
        collect(k, form, out)
    return out

let HEX = "0123456789ABCDEF"

fn hex_byte(b)
    return "%" + slice(HEX, b / 16, b / 16 + 1) + slice(HEX, b % 16, b % 16 + 1)

# Percent-encoding of UTF-8, spaces as "+".
fn encode(text)
    let out = []
    for c in chars(text)
        let code = ord(c)
        if c == " "
            push(out, "+")
        elif (code >= 48 and code < 58) or (code >= 65 and code < 91) or (code >= 97 and code < 123) or contains("-_.*", c)
            push(out, c)
        elif code < 128
            push(out, hex_byte(code))
        elif code < 2048
            push(out, hex_byte(192 + code / 64) + hex_byte(128 + code % 64))
        elif code < 65536
            push(out, hex_byte(224 + code / 4096) + hex_byte(128 + code / 64 % 64) + hex_byte(128 + code % 64))
        else
            push(out, hex_byte(240 + code / 262144) + hex_byte(128 + code / 4096 % 64) + hex_byte(128 + code / 64 % 64) + hex_byte(128 + code % 64))
    return join(out, "")

# "a=1&b=2": the form's values, with what was typed and the button pressed.
fn data(all, pressed, typed)
    let form = all.controls[pressed].form
    let pairs = []
    for i in 0..len(all.controls)
        let c = all.controls[i]
        if c.form != form or c.name == ""
            continue
        if c.sent or i == pressed
            push(pairs, encode(c.name) + "=" + encode(typed[i]))
    return join(pairs, "&")
