//! LaTeX's syntax as typstuff reads it, without a TeX engine: an approximate, lossless syntax
//! tree (its leaves in order are the text), and what the editor reads from it: colours, the
//! outline, labels, prose and the document's language.
//!
//! It is an editor's reading, not TeX's: a command takes the `*`, `[...]` and `{...}` right
//! after it, `@` is a letter between `\makeatletter` and `\makeatother` (and in packages and
//! classes), and verbatim environments and `\verb` are text as it is. Catcode changes made by
//! packages are not followed.

pub mod around;
mod cache;
pub mod catalog;
mod commands;
pub use commands::argument_role;
pub mod context;
pub mod definitions;
pub mod format;
mod format_blocks;
pub mod highlight;
pub mod labels;
pub mod language;
mod lexer;
mod node;
pub mod outline;
pub mod params;
mod parser;
pub mod preamble;
pub mod prose;
mod text;
pub mod utf16;

pub use node::{Kind, Node};
pub use parser::parse;

#[cfg(test)]
mod tests;
