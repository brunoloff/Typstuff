#pragma once

#include <QString>

#include <optional>

namespace typstuff::ui {

// A message typed in the AI panel (docs/ai.md, "The conversation"), with where the person was:
// the file, the cursor and the selected text, if any. Pending until the agent answers it.
struct AiMessage {
    QString id;
    QString text;
    QString path;
    int position{0};
    QString selection;
};

// A change the agent proposed (propose_edit): old_text, which occurs once in the file, to be
// replaced by new_text once the person accepts it. Not applied until then.
struct AiEdit {
    QString id;
    QString path;
    QString oldText;
    QString newText;
    int position{0}; // where old_text was when it was proposed
    QString request; // the AI request (its id) that asked for it, or none: the panel's chat
};

// Why an edit cannot be proposed on a file's text (none when there is no such text file), or
// an empty string when it can: old_text must occur exactly once, and new_text differ from it.
[[nodiscard]] QString aiEditError(const std::optional<QString> &file, const QString &path,
                                  const QString &oldText, const QString &newText);

// Why an edit asked for by an AI request cannot replace old_text in the file the request is in
// (the call from start to end), or an empty string when it can: it must leave the call alone.
[[nodiscard]] QString aiRequestEditError(const QString &file, const QString &oldText,
                                         qsizetype start, qsizetype end);

} // namespace typstuff::ui
