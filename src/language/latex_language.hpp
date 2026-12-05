#pragma once

#include "language/language.hpp"

namespace typstuff::language {

// LaTeX (.tex, .sty, .cls), so far a stub: its marks and how a main file is recognised. It reads
// nothing of its text yet (the syntax tree comes in phase 3) and has none of the features.
class LatexLanguage final : public Language {
  public:
    [[nodiscard]] QString id() const override { return QStringLiteral("latex"); }
    [[nodiscard]] QString extension() const override { return QStringLiteral("tex"); }
    [[nodiscard]] Features features() const override { return {}; }
    [[nodiscard]] QString commentMarker() const override { return QStringLiteral("%"); }
    [[nodiscard]] QString bracketPairs() const override { return QStringLiteral("{}[]$$"); }
    [[nodiscard]] QString completionTriggers() const override { return {}; }
    [[nodiscard]] bool incremental() const override { return false; }
    [[nodiscard]] QString usualMainFile() const override { return QStringLiteral("main.tex"); }
    // A file with a \documentclass (not a chapter it inputs, nor a package).
    [[nodiscard]] bool canBeMain(const QString &text) const override;
    [[nodiscard]] std::vector<document::Highlight> highlight(const QString &) const override {
        return {};
    }
    [[nodiscard]] std::vector<text::OutlineEntry> outline(const QString &,
                                                          const QString &) const override {
        return {};
    }
    [[nodiscard]] std::vector<text::OutlineEntry>
    documentOutline(const std::map<QString, QString> &, const QString &) const override {
        return {};
    }
    [[nodiscard]] std::vector<Range> prose(const QString &) const override { return {}; }
    [[nodiscard]] QString writtenIn(const QString &) const override { return {}; }
    // What \label{…} takes: anything but braces, backslashes and white space.
    [[nodiscard]] bool isLabelName(const QString &name) const override;
    [[nodiscard]] std::vector<text::TextEdit> labelRenames(const QString &, const QString &,
                                                           const QString &) const override {
        return {};
    }
    [[nodiscard]] std::vector<LabelUse> labelUses(const QString &, const QString &) const override {
        return {};
    }
    [[nodiscard]] std::vector<text::AiCall> aiCalls(const QString &) const override { return {}; }
    // The engine's own, as they are.
    [[nodiscard]] std::vector<document::Diagnostic>
    explained(const std::vector<document::Diagnostic> &all,
              const std::map<QString, QString> &) const override {
        return all;
    }
};

} // namespace typstuff::language
