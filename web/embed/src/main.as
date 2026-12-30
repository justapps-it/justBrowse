# Turns ../page.js into ../src/pagejs.as, so that the browser carries it.
# Run from this folder: arcc run .. or `arcc run embed` from web/.
import fs

fn quoted(line)
    let s = replace(line, "\\", "\\\\")
    s = replace(s, "\"", "\\\"")
    s = replace(s, "\{", "\\\{")
    s = replace(s, "\}", "\\\}")
    return "    \"" + s + "\","

let source = fs.read("page.js").expect("run this from web/: arcc run embed")
let out = ["# Made from page.js by `arcc run embed`: do not edit.", "", "let LINES = ["]
for line in split(source, "\n")
    if not starts_with(trim(line), "//")
        push(out, quoted(line))
push(out, "]")
push(out, "")
push(out, "let CODE = join(LINES, \"\\n\")")
push(out, "")
fs.write("src/pagejs.as", join(out, "\n")).expect("cannot write src/pagejs.as")
print("src/pagejs.as written")
