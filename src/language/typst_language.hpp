#pragma once

#include "language/language.hpp"

namespace typstuff::language {

// Typst: today's parsers and rules, unchanged.
class TypstLanguage : public Language {
  public:
    [[nodiscard]] QString id() const override { return QStringLiteral("typst"); }
    [[nodiscard]] QString extension() const override { return QStringLiteral("typ"); }
    [[nodiscard]] Features features() const override;
    [[nodiscard]] QString commentMarker() const override { return QStringLiteral("//"); }
    [[nodiscard]] QString bracketPairs() const override;
    [[nodiscard]] QString completionTriggers() const override { return QStringLiteral("#@"); }
    [[nodiscard]] bool incremental() const override { return true; }
    [[nodiscard]] QString usualMainFile() const override { return QStringLiteral("main.typ"); }
    [[nodiscard]] bool canBeMain(const QString &) const override { return true; }
    [[nodiscard]] std::vector<document::Highlight> highlight(const QString &text) const override;
    [[nodiscard]] std::vector<text::OutlineEntry> outline(const QString &path,
                                                          const QString &text) const override;
    [[nodiscard]] std::vector<text::OutlineEntry>
    documentOutline(const std::map<QString, QString> &texts,
                    const QString &mainFile) const override;
    [[nodiscard]] std::vector<Range> prose(const QString &text) const override;
    [[nodiscard]] QString writtenIn(const QString &text) const override;
    [[nodiscard]] bool isLabelName(const QString &name) const override;
    [[nodiscard]] std::vector<text::TextEdit> labelRenames(const QString &text, const QString &from,
                                                           const QString &to) const override;
    [[nodiscard]] std::vector<LabelUse> labelUses(const QString &text,
                                                  const QString &name) const override;
    [[nodiscard]] std::vector<text::AiCall> aiCalls(const QString &text) const override;
    [[nodiscard]] QString aiPartText(const QString &text) const override {
        return text::aiPartText(text);
    }
    [[nodiscard]] QString aiCallText(text::AiCall::Kind kind,
                                     const QStringList &parts) const override {
        return text::aiCallText(kind, parts);
    }
    [[nodiscard]] std::vector<document::Diagnostic>
    explained(const std::vector<document::Diagnostic> &all,
              const std::map<QString, QString> &texts) const override;
};

// Any other file (a bibliography, data, notes): edited and read as before, with Typst's tools,
// but without a document's features, and never the document itself.
class PlainLanguage final : public TypstLanguage {
  public:
    [[nodiscard]] QString id() const override { return QStringLiteral("plain"); }
    [[nodiscard]] QString extension() const override { return {}; }
    [[nodiscard]] Features features() const override { return {}; }
    [[nodiscard]] bool incremental() const override { return false; }
    [[nodiscard]] QString usualMainFile() const override { return {}; }
    [[nodiscard]] bool canBeMain(const QString &) const override { return false; }
};

} // namespace typstuff::language
