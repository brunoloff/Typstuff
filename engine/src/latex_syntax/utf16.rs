//! UTF-16 positions, as the C++ side counts them, for the tree's byte ones.

/// Byte positions of one text to UTF-16 ones, for positions in increasing order or not.
pub struct Utf16 {
    /// The UTF-16 position of each byte position that starts a character (and the end).
    starts: Vec<(usize, usize)>,
}

impl Utf16 {
    pub fn new(text: &str) -> Self {
        let mut starts = Vec::with_capacity(text.len() + 1);
        let mut unit = 0;
        for (byte, c) in text.char_indices() {
            starts.push((byte, unit));
            unit += c.len_utf16();
        }
        starts.push((text.len(), unit));
        Self { starts }
    }

    /// The byte position of a UTF-16 position (one inside a character counts as its start; one
    /// past the end, the end).
    pub fn byte(&self, unit: usize) -> usize {
        match self.starts.binary_search_by_key(&unit, |&(_, u)| u) {
            Ok(i) => self.starts[i].0,
            Err(i) => self.starts[i.saturating_sub(1)].0,
        }
    }

    /// The UTF-16 position of a byte position (one inside a character counts as its start).
    pub fn at(&self, byte: usize) -> usize {
        match self.starts.binary_search_by_key(&byte, |&(b, _)| b) {
            Ok(i) => self.starts[i].1,
            Err(i) => self.starts[i.saturating_sub(1)].1,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn counts_utf16_units() {
        let map = Utf16::new("aü😀b");
        assert_eq!(map.at(0), 0);
        assert_eq!(map.at(1), 1); // ü
        assert_eq!(map.at(3), 2); // 😀, two units
        assert_eq!(map.at(7), 4); // b
        assert_eq!(map.at(8), 5);
        assert_eq!(map.at(99), 5);
        assert_eq!(map.byte(2), 3);
        assert_eq!(map.byte(3), 3, "inside 😀: its start");
        assert_eq!(map.byte(4), 7);
        assert_eq!(map.byte(99), 8);
    }
}
