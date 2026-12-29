pub const PANE_GAP: i32 = 9;

#[derive(Clone, Copy, PartialEq)]
pub enum Key {
    Char(char),
    Enter,
    Escape,
    Tab,
    Backspace,
    PageUp,
    PageDown,
    Home,
    End,
}

#[derive(Clone, Copy)]
pub struct KeyEvent {
    pub key: Key,
    pub shift: bool,
    pub ctrl: bool,
    pub alt: bool,
}

pub enum Event {
    Press { x: i32, y: i32, double: bool },
    Release,
    Move { x: i32, y: i32, held: bool },
    Leave,
    Key(KeyEvent),
    Scroll(i32),
    Resize { w: i32, h: i32 },
    Close,
}
