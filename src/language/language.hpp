#pragma once

// What typstuff knows of a file's language: how it is edited, read and compiled. Each kind of
// file has one Language (languageFor), so that neutral code asks it rather than checking for
// ".typ" and calling Typst's parsers itself.

#include "document/document_types.hpp"
#include "text/ai_calls.hpp"
#include "text/labels.hpp"
#include "text/outline.hpp"
#include "typst/typst_world.hpp"

#include <QString>

#include <map>
#include <utility>
#include <vector>

namespace typstuff::language {

// The parts of the interface a file of the language has; the others are hidden or greyed.
struct Features {
    bool formatBar{false};    // the format bar's styles (FM)
    bool cards{false};        // the cards on the pages and the call inspector (WG)
    bool slides{false};       // slide keys, the slide map and the slide commands (SL)
    bool pageTyping{false};   // moving blocks from the pages' menu (PG)
    bool labels{false};       // renaming labels, finding their references (ED-22)
    bool sectionMoves{false}; // moving sections from the outline (NV-20)
    bool operator==(const Features &) const = default;
};

// A range of a text: [start, end), UTF-16.
using Range = std::pair<qsizetype, qsizetype>;

// Where a text names a label: its definition or a reference to it, from the mark that starts
// it (Typst's `<` or `@`).
struct LabelUse {
    qsizetype start{0};
    bool definition{false};
    bool operator==(const LabelUse &) const = default;
};

class Language {
  public:
    Language() = default;
    virtual ~Language() = default;
    Language(const Language &) = delete;
    Language &operator=(const Language &) = delete;

    // "typst", "plain".
    [[nodiscard]] virtual QString id() const = 0;
    // A new file's extension ("typ"); empty when the language has no files of its own.
    [[nodiscard]] virtual QString extension() const = 0;
    [[nodiscard]] virtual Features features() const = 0;

    // Editing: the line comment's marker ("//"), the brackets typed in pairs (opener then
    // closer: "()[]{}"; a backslash and the character after it are one: "\(\)"), and the
    // characters that open the completion list.
    [[nodiscard]] virtual QString commentMarker() const = 0;
    [[nodiscard]] virtual QString bracketPairs() const = 0;
    [[nodiscard]] virtual QString completionTriggers() const = 0;

    // The document: whether the compiler gets the file edit by edit rather than as bytes, the
    // main file a project usually has (none: the language has no documents), and whether a
    // text can be the document's entry point.
    [[nodiscard]] virtual bool incremental() const = 0;
    [[nodiscard]] virtual QString usualMainFile() const = 0;
    [[nodiscard]] virtual bool canBeMain(const QString &text) const = 0;

    // Reading the text.
    [[nodiscard]] virtual std::vector<document::Highlight> highlight(const QString &text) const = 0;
    [[nodiscard]] virtual std::vector<text::OutlineEntry> outline(const QString &path,
                                                                  const QString &text) const = 0;
    // The outline of the document whose entry point is mainFile, over the project's texts.
    [[nodiscard]] virtual std::vector<text::OutlineEntry>
    documentOutline(const std::map<QString, QString> &texts, const QString &mainFile) const = 0;
    // The ranges of prose (what spelling checks).
    [[nodiscard]] virtual std::vector<Range> prose(const QString &text) const = 0;
    // The human language the text says it is written in ("de"); empty when it does not say.
    [[nodiscard]] virtual QString writtenIn(const QString &text) const = 0;
    // Whether a name can be a label that references can name.
    [[nodiscard]] virtual bool isLabelName(const QString &name) const = 0;
    // The edits renaming label from to to, at its definitions and references.
    [[nodiscard]] virtual std::vector<text::TextEdit>
    labelRenames(const QString &text, const QString &from, const QString &to) const = 0;
    // Where the text defines and references a label, in order.
    [[nodiscard]] virtual std::vector<LabelUse> labelUses(const QString &text,
                                                          const QString &name) const = 0;
    // The AI requests written in a text, and how one is written: a part's text made safe in it,
    // a call of its parts.
    [[nodiscard]] virtual std::vector<text::AiCall> aiCalls(const QString &text) const = 0;
    [[nodiscard]] virtual QString aiPartText(const QString &text) const = 0;
    [[nodiscard]] virtual QString aiCallText(text::AiCall::Kind kind,
                                             const QStringList &parts) const = 0;

    // A compile's diagnostics as the editor shows them: those an earlier slip caused dropped,
    // each placed where the slip more likely is, with what to do in its hints. texts: the
    // project's.
    [[nodiscard]] virtual std::vector<document::Diagnostic>
    explained(const std::vector<document::Diagnostic> &all,
              const std::map<QString, QString> &texts) const = 0;
};

// The language of a file, by its name.
[[nodiscard]] const Language &languageFor(const QString &path);
// Each language, for code that knows which it wants (a backend's).
[[nodiscard]] const Language &typstLanguage();
[[nodiscard]] const Language &latexLanguage();
[[nodiscard]] const Language &plainLanguage();

} // namespace typstuff::language
