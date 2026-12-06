//! The last texts' trees, kept per thread: the editor asks a text several questions a keystroke
//! (what is around the cursor, its context, a link there), each of which parsed it whole, and
//! asks them of two texts in turn (the one typed and the one the pages were built from).

use std::cell::RefCell;
use std::rc::Rc;

use super::node::Node;
use super::parser::parse;

/// How many texts' trees are kept.
const KEPT: usize = 2;

thread_local! {
    static LAST: RefCell<Vec<(String, Rc<Node>)>> = const { RefCell::new(Vec::new()) };
}

/// The tree of a text: one of the last parsed on this thread when the text is the same, else a
/// new parse, kept in place of the one asked for longest ago.
pub fn parsed(text: &str) -> Rc<Node> {
    LAST.with(|last| {
        let mut last = last.borrow_mut();
        if let Some(i) = last.iter().position(|(kept, _)| kept == text) {
            let found = last.remove(i);
            let root = found.1.clone();
            last.insert(0, found);
            return root;
        }
        let root = Rc::new(parse(text));
        last.insert(0, (text.to_owned(), root.clone()));
        last.truncate(KEPT);
        root
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_same_text_is_parsed_once() {
        let a = parsed("\\section{A} text");
        assert!(Rc::ptr_eq(&a, &parsed("\\section{A} text")));
        let b = parsed("\\section{B} text");
        assert!(!Rc::ptr_eq(&a, &b));
        assert_eq!(*b, parse("\\section{B} text"));
        assert!(
            Rc::ptr_eq(&a, &parsed("\\section{A} text")),
            "two texts in turn"
        );
        parsed("a third");
        parsed("\\section{A} text");
        assert!(
            !Rc::ptr_eq(&b, &parsed("\\section{B} text")),
            "the oldest gone"
        );
    }
}
