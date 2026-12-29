pub mod time {
    pub fn uptime_ms() -> u64 {
        0
    }
    pub fn now() -> u64 {
        0
    }
    pub struct Date {
        pub year: u32,
        pub month: u32,
        pub day: u32,
    }
    pub fn date(_seconds: u64) -> Date {
        Date { year: 2000, month: 1, day: 1 }
    }
}
