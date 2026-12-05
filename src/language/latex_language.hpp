#pragma once

#include "language/language.hpp"

namespace typstuff::language {

// LaTeX (.tex, .sty, .cls), read with typstuff's LaTeX syntax tree (latex/latex_syntax): colours,
// the outline across \input and \include, labels, prose and the document's language.
class LatexLanguage final : public Language {
  public:
    [[nodiscard]] QString id() const override { return QStringLiteral("latex"); }
    [[nodiscard]] QString extension() const override { return QStringLiteral("tex"); }
    [[nodiscard]] Features features() const override {
        return {.formatBar = true,
                .cards = true,
                .slides = true,
                .pageTyping = true,
                .labels = true,
                .sectionMoves = true};
    }
    [[nodiscard]] QString commentMarker() const override { return QStringLiteral("%"); }
    [[nodiscard]] QString bracketPairs() const override {
        return QStringLiteral("{}[]$$\\(\\)\\[\\]");
    }
    [[nodiscard]] QString completionTriggers() const override { return QStringLiteral("\\{,"); }
    [[nodiscard]] bool incremental() const override { return false; }
    [[nodiscard]] QString usualMainFile() const override { return QStringLiteral("main.tex"); }
    // A file with a \documentclass (not a chapter it inputs, nor a package).
    [[nodiscard]] bool canBeMain(const QString &text) const override;
    [[nodiscard]] std::vector<document::Highlight> highlight(const QString &text) const override;
    // Headings ranked from 1 by the highest the file has.
    [[nodiscard]] std::vector<text::OutlineEntry> outline(const QString &path,
                                                          const QString &text) const override;
    // The main file's, each \input, \include or \subfile file's where it is brought in, then the
    // LaTeX files nothing brings in (not documents nor packages); headings ranked from 1 by the
    // highest the document has.
    [[nodiscard]] std::vector<text::OutlineEntry>
    documentOutline(const std::map<QString, QString> &texts,
                    const QString &mainFile) const override;
    [[nodiscard]] std::vector<Range> prose(const QString &text) const override;
    [[nodiscard]] QString writtenIn(const QString &text) const override;
    // What \label{…} takes: anything but braces, backslashes, %, # and white space.
    [[nodiscard]] bool isLabelName(const QString &name) const override;
    [[nodiscard]] std::vector<text::TextEdit> labelRenames(const QString &text, const QString &from,
                                                           const QString &to) const override;
    // From the command naming it: \label defines it, \ref and its kin refer to it.
    [[nodiscard]] std::vector<LabelUse> labelUses(const QString &text,
                                                  const QString &name) const override;
    // typstuff.sty's \ai{…}… and \aiconversation{…}… (text::latexAiCalls).
    [[nodiscard]] std::vector<text::AiCall> aiCalls(const QString &text) const override {
        return text.contains(QStringLiteral("\\ai")) ? text::latexAiCalls(text)
                                                     : std::vector<text::AiCall>();
    }
    [[nodiscard]] QString aiPartText(const QString &text) const override {
        return text::latexAiPartText(text);
    }
    [[nodiscard]] QString aiCallText(text::AiCall::Kind kind,
                                     const QStringList &parts) const override {
        return text::latexAiCallText(kind, parts);
    }
    // The engine's own; "Missing $ inserted" where a $ left open caused it (CP-19) is placed at
    // that $, with what to do.
    [[nodiscard]] std::vector<document::Diagnostic>
    explained(const std::vector<document::Diagnostic> &all,
              const std::map<QString, QString> &texts) const override;
};

} // namespace typstuff::language
