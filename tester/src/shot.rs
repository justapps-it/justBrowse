//! A picture of the window, drawn by justOS's own renderer (`view.rs`) with
//! its fonts and icons. The window frame and the wallpaper are not drawn.

use crate::view::View;
use arc_vm::ui::UiNode;
use justgfx::{Canvas, Fonts};
use justkit::{Kit, Symbols};
use std::path::Path;

pub struct Shot {
    view: View,
    pub canvas: Canvas,
}

impl Shot {
    pub fn new(w: i32, h: i32) -> Shot {
        let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../..");
        let read = |p: &str| std::fs::read(root.join(p)).unwrap_or_else(|e| panic!("{p}: {e}"));
        let fonts: &'static Fonts = Box::leak(Box::new(Fonts::parse(read("system/kernel/assets/fonts.bin").leak()).expect("fonts")));
        let symbols = Symbols::parse(&read("rootfs/system/gui/symbols.bin")).map(|s| &*Box::leak(Box::new(s)));
        // As justui::fonts(): the other alphabets and symbols load on need.
        fn file(path: &str) -> Option<Vec<u8>> {
            std::fs::read(Path::new(env!("CARGO_MANIFEST_DIR")).join("../../rootfs").join(path.trim_start_matches('/'))).ok()
        }
        justkit::letters::PERSIAN.extra.on_need(|| {
            justkit::letters::PERSIAN.load(file);
        });
        justkit::letters::OTHERS.extra.on_need(|| {
            justkit::letters::OTHERS.load(file);
        });
        Shot { view: View::new(Kit::new(fonts, symbols), Box::new(|_| None)), canvas: Canvas::new(w, h, 0) }
    }

    pub fn draw(&mut self, nodes: &[UiNode]) {
        self.view.frame(&mut self.canvas, nodes);
    }

    /// The canvas over a dark background, as a PNG.
    pub fn save(&self, path: &Path) {
        let (w, h) = (self.canvas.w as usize, self.canvas.h as usize);
        let mut raw = Vec::with_capacity(h * (w * 3 + 1));
        for row in self.canvas.px.chunks(w) {
            raw.push(0);
            for &p in row {
                let a = p >> 24;
                for (shift, back) in [(16, 20), (8, 22), (0, 30)] {
                    let c = (p >> shift) & 0xFF;
                    raw.push((c + back * (255 - a) / 255).min(255) as u8);
                }
            }
        }
        // A zlib stream of stored blocks.
        let mut data = vec![0x78, 0x01];
        let blocks = raw.chunks(0xFFFF).count();
        for (i, b) in raw.chunks(0xFFFF).enumerate() {
            data.push((i + 1 == blocks) as u8);
            data.extend((b.len() as u16).to_le_bytes());
            data.extend((!(b.len() as u16)).to_le_bytes());
            data.extend(b);
        }
        let (mut a, mut b) = (1u32, 0u32);
        for &x in &raw {
            a = (a + x as u32) % 65521;
            b = (b + a) % 65521;
        }
        data.extend(((b << 16) | a).to_be_bytes());
        let mut png = b"\x89PNG\r\n\x1a\n".to_vec();
        let mut chunk = |kind: &[u8], body: &[u8]| {
            png.extend((body.len() as u32).to_be_bytes());
            let mut all = kind.to_vec();
            all.extend(body);
            png.extend(&all);
            png.extend(arcc_core::crc32::crc32(&all).to_be_bytes());
        };
        let mut head = Vec::new();
        head.extend((w as u32).to_be_bytes());
        head.extend((h as u32).to_be_bytes());
        head.extend([8, 2, 0, 0, 0]);
        chunk(b"IHDR", &head);
        chunk(b"IDAT", &data);
        chunk(b"IEND", &[]);
        std::fs::write(path, png).expect("png");
    }
}
