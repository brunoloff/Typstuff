#pragma once

#include "doc/project_doc.hpp"

#include <QString>

#include <map>
#include <vector>

class QTextDocument;

namespace peertype::ui {

// Each file's undo steps, kept while another file is in the editor. The editor shows one file at
// a time in one QTextDocument, whose undo stack goes when the next file is loaded: before that,
// the steps are read back off the stack (undoing them one by one) and kept as edits; when the
// file comes back unchanged, they are replayed as separate steps, so that Ctrl+Z goes on where
// it left off.
class FileUndo {
  public:
    // Reads the undo steps of `path` out of `text` (which is left at its oldest state).
    void keep(const QString &path, QTextDocument *text);
    // Loads `current` into `text` with the steps kept for `path`, if `current` is what they lead
    // to; else loads it with no steps (the file changed meanwhile). True if the steps came back.
    bool load(const QString &path, QTextDocument *text, const QString &current);
    // An edit made to `path` while another file is shown (a replace across the project): one
    // more step, so that Ctrl+Z undoes it once the file is shown. The steps kept before go if
    // they do not lead to `before` (the file changed meanwhile).
    void record(const QString &path, const QString &before, const QString &after);
    void clear() { files_.clear(); }

    static constexpr std::size_t maxSteps = 200;

  private:
    struct History {
        QString oldest;                     // the text before the first step
        std::vector<doc::FileChange> steps; // oldest first
        QString latest;                     // the text after the last step
    };
    std::map<QString, History> files_;
};

// The document's text with plain newlines (QTextDocument keeps paragraph separators).
[[nodiscard]] QString plainText(const QTextDocument *text);

} // namespace peertype::ui
