//! jhost <app folder> <pages folder> <action>...
//!
//! With `JHOST_SHOT=1` each tree also gets a picture (`.png`), and the time
//! justOS's renderer takes to draw it is printed.
//!
//! An action is an address (typed in the first `input`, then `Go` is
//! clicked), `click:Name` (the element with that text or tooltip) or
//! `type:Placeholder=text` (typed in the `input` with that placeholder). After
//! each action the window's timer handler runs until `every` is 0, and the
//! view's tree is written to `<pages>/out_<n>_<action>.txt`.
//!
//! A page is the file named as the address without its scheme, with
//! `/ ? = .` turned into `_`; `<name>.404` answers 404 and a missing file
//! is a server that can't be reached; `<name>.txt` is plain text. The app's HOME is `$JHOST_HOME`, or
//! an empty temporary folder.

extern crate alloc;

mod shot;
#[path = "../../../system/apps/justscript/src/view.rs"]
#[allow(dead_code, unused_imports)]
mod view;

use arc_vm::system::{FileKind, Response, System};
use arc_vm::ui::{Attr, UiEvent, UiKind, UiNode, UiValue};
use arc_vm::{Host, Vm};
use arcc_core::CompileOptions;
use std::path::{Path, PathBuf};
use std::time::Instant;

struct Out;
impl Host for Out {
    fn print(&mut self, text: &str) {
        println!("  | {text}");
    }
}

struct Sys {
    pages: PathBuf,
    home: String,
    start: Instant,
}

fn page_name(url: &str) -> String {
    let rest = url.split_once("://").map_or(url, |(_, r)| r);
    rest.chars().map(|c| if "/?=.".contains(c) { '_' } else { c }).collect()
}

impl System for Sys {
    fn os_name(&self) -> &str {
        "justos"
    }
    fn read(&mut self, path: &str) -> Result<Vec<u8>, String> {
        std::fs::read(path).map_err(|e| format!("{path}: {e}"))
    }
    fn write(&mut self, path: &str, data: &[u8], _append: bool) -> Result<(), String> {
        std::fs::write(path, data).map_err(|e| format!("{path}: {e}"))
    }
    fn kind(&mut self, path: &str) -> Option<FileKind> {
        let m = std::fs::metadata(path).ok()?;
        Some(if m.is_dir() { FileKind::Dir } else { FileKind::File })
    }
    fn make_dir(&mut self, path: &str) -> Result<(), String> {
        std::fs::create_dir_all(path).map_err(|e| format!("{path}: {e}"))
    }
    fn env(&mut self, name: &str) -> Option<String> {
        (name == "HOME").then(|| self.home.clone())
    }
    fn now(&mut self) -> f64 {
        std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(0.0, |d| d.as_secs_f64())
    }
    fn clock_ms(&mut self) -> u64 {
        self.start.elapsed().as_millis() as u64
    }
    fn http(&mut self, method: &str, url: &str, _body: Option<&str>, _headers: &[(String, String)]) -> Result<Response, String> {
        println!("  {method} {url}");
        let name = page_name(url);
        for n in [name.as_str(), name.trim_end_matches('_')] {
            for (suffix, status, kind) in [("", 200, "text/html"), (".404", 404, "text/html"), (".txt", 200, "text/plain")] {
                if let Ok(data) = std::fs::read(self.pages.join(format!("{n}{suffix}"))) {
                    let headers = vec![("Content-Type".to_string(), kind.to_string())];
                    return Ok((status, String::from_utf8_lossy(&data).into_owned(), headers));
                }
            }
        }
        Err(format!("{url}: the server can't be reached"))
    }
}

fn find<'a>(nodes: &'a [UiNode], want: &dyn Fn(&UiNode) -> bool) -> Option<&'a UiNode> {
    nodes.iter().flat_map(UiNode::iter).find(|n| want(n))
}

struct App {
    vm: Vm,
    nodes: Vec<UiNode>,
    view_ms: f64,
}

impl App {
    fn render(&mut self) {
        let t = Instant::now();
        self.nodes = self.vm.render_view().unwrap_or_else(|e| fail(&format!("view: {e}")));
        self.view_ms = t.elapsed().as_secs_f64() * 1000.0;
    }

    fn send(&mut self, event: UiEvent) -> f64 {
        let t = Instant::now();
        self.vm.dispatch(event).unwrap_or_else(|e| fail(&format!("handler: {e}")));
        let ms = t.elapsed().as_secs_f64() * 1000.0;
        self.render();
        ms
    }

    /// Runs the window's timer while it is on; returns the handler's time.
    fn settle(&mut self) -> f64 {
        let mut total = 0.0;
        for _ in 0..200 {
            let window = self.nodes.iter().find(|n| n.kind == UiKind::Window);
            let Some((every, Some(action))) = window.map(|w| (w.number(Attr::Every).unwrap_or(0.0), w.action)) else { break };
            if every < 1.0 {
                return total;
            }
            total += self.send(UiEvent::Click(action));
        }
        total
    }
}

fn fail(message: &str) -> ! {
    eprintln!("FAILED {message}");
    std::process::exit(1)
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [app, pages, actions @ ..] = args.as_slice() else { fail("usage: jhost <app> <pages> <action>...") };
    let src = Path::new(app).join("src");
    let main = std::fs::read_to_string(src.join("main.as")).unwrap_or_else(|e| fail(&e.to_string()));
    let mut load = |m: &str| std::fs::read_to_string(src.join(format!("{m}.as"))).map(|t| (format!("{m}.as"), t)).map_err(|e| e.to_string());
    let out = arcc_core::compile_with_modules("main.as", &main, CompileOptions::DEBUG, &mut load).unwrap_or_else(|f| fail(&f.render()));
    for w in &out.warnings {
        println!("warning: {}", w.message);
    }
    let home = std::env::var("JHOST_HOME").unwrap_or_else(|_| {
        let dir = std::env::temp_dir().join(format!("jhost-{}", std::process::id()));
        std::fs::create_dir_all(&dir).ok();
        dir.to_string_lossy().into_owned()
    });
    let mut vm = Vm::with_host(out.program, Box::new(Out)).unwrap_or_else(|e| fail(&format!("{e:?}")));
    vm.set_system(Box::new(Sys { pages: PathBuf::from(pages), home, start: Instant::now() }));
    let t = Instant::now();
    vm.run_main().unwrap_or_else(|e| fail(&e.to_string()));
    let mut app = App { vm, nodes: Vec::new(), view_ms: 0.0 };
    app.render();
    println!("start: {:.1} ms", t.elapsed().as_secs_f64() * 1000.0);
    let mut shot = std::env::var_os("JHOST_SHOT").map(|_| {
        let window = app.nodes.iter().find(|n| n.kind == UiKind::Window);
        let size = |a, d: f32| std::env::var(if a == Attr::Width { "JHOST_W" } else { "JHOST_H" }).ok().and_then(|v| v.parse().ok()).unwrap_or_else(|| window.and_then(|w| w.number(a)).unwrap_or(d) as i32);
        shot::Shot::new(size(Attr::Width, 520.0), size(Attr::Height, 420.0))
    });
    for (i, action) in actions.iter().enumerate() {
        println!("> {action}");
        let mut ms;
        if let Some(name) = action.strip_prefix("click:") {
            let node = find(&app.nodes, &|n| n.action.is_some() && n.kind != UiKind::Window && (n.text == name || n.text_attr(Attr::Tooltip) == Some(name)));
            let Some(a) = node.and_then(|n| n.action) else { fail(&format!("nothing to click named {name}")) };
            ms = app.send(UiEvent::Click(a));
        } else if let Some((name, text)) = action.strip_prefix("type:").and_then(|a| a.split_once('=')) {
            let field = find(&app.nodes, &|n| n.kind == UiKind::Input && n.text_attr(Attr::Placeholder) == Some(name));
            let Some(a) = field.and_then(|n| n.action) else { fail(&format!("no input named {name}")) };
            ms = app.send(UiEvent::Change(a, UiValue::Text(text.to_string())));
        } else {
            let input = find(&app.nodes, &|n| n.kind == UiKind::Input).and_then(|n| n.action).unwrap_or_else(|| fail("no input"));
            app.send(UiEvent::Change(input, UiValue::Text(action.clone())));
            let go = find(&app.nodes, &|n| n.kind == UiKind::Button && n.text == "Go").and_then(|n| n.action).unwrap_or_else(|| fail("no Go button"));
            ms = app.send(UiEvent::Click(go));
        }
        ms += app.settle();
        let clean: String = action.chars().map(|c| if c.is_ascii_alphanumeric() { c } else { '_' }).take(60).collect();
        let file = Path::new(pages).join(format!("out_{i:02}_{clean}.txt"));
        std::fs::write(&file, UiNode::render_text(&app.nodes)).unwrap_or_else(|e| fail(&e.to_string()));
        println!("  work {ms:.1} ms, view {:.2} ms -> {}", app.view_ms, file.display());
        if let Some(s) = &mut shot {
            let t = Instant::now();
            s.draw(&app.nodes);
            println!("  draw {:.1} ms", t.elapsed().as_secs_f64() * 1000.0);
            s.save(&file.with_extension("png"));
        }
    }
}
