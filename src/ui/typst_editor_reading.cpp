// TypstEditor's readings of its text at a place (what surrounds it, links, styles, the format
// commands): Typst's parser for a Typst file, LaTeX's syntax tree for a LaTeX one.

#include "language/language.hpp"
#include "latex/latex_editing.hpp"
#include "project/async.hpp"
#include "typst/formatting.hpp"
#include "typst/inspect.hpp"
#include "ui/typst_editor.hpp"

#include <QHash>

namespace typstuff::ui {
namespace {

bool latexFile(const QString &path) {
    return language::languageFor(path).id() == QStringLiteral("latex");
}

// The toolbar's view of the styles at a place.
QVariantMap stylesMap(const typst::Styles &s) {
    static const QStringList modes{QStringLiteral("markup"), QStringLiteral("math"),
                                   QStringLiteral("code"), QStringLiteral("raw")};
    return {{QStringLiteral("mode"), modes.value(static_cast<int>(s.mode))},
            {QStringLiteral("bold"), s.bold},
            {QStringLiteral("italic"), s.italic},
            {QStringLiteral("underline"), s.underline},
            {QStringLiteral("strike"), s.strike},
            {QStringLiteral("highlight"), s.highlight},
            {QStringLiteral("code"), s.code},
            {QStringLiteral("superscript"), s.superscript},
            {QStringLiteral("subscript"), s.subscript},
            {QStringLiteral("math"), s.math},
            {QStringLiteral("displayMath"), s.displayMath},
            {QStringLiteral("link"), s.link},
            {QStringLiteral("footnote"), s.footnote},
            {QStringLiteral("quote"), s.quote},
            {QStringLiteral("heading"), s.heading},
            {QStringLiteral("list"), s.list}};
}

// The styles at a place of a LaTeX text: only its mode (math, verbatim text or a comment as
// raw, else markup); the format bar's styles are Typst's.
typst::Styles latexStyles(const QString &text, qsizetype position) {
    typst::Styles styles;
    switch (latex::contextAt(text, position).mode) {
    case latex::Context::Mode::Math:
        styles.mode = typst::TextMode::Math;
        styles.math = true;
        break;
    case latex::Context::Mode::Verbatim:
    case latex::Context::Mode::Comment:
        styles.mode = typst::TextMode::Raw;
        break;
    case latex::Context::Mode::Prose:
        break;
    }
    return styles;
}

// LaTeX's link around a selection: \href{https://}{selection}, its address selected to type
// over, hyperref loaded first where the file's preamble lacks it.
QVariantMap latexLink(TypstEditor &editor, const QString &text, int start, int end) {
    const QString body = text.mid(start, end - start);
    const QString address = QStringLiteral("https://");
    editor.replaceRange(start, end, QStringLiteral("\\href{%1}{%2}").arg(address, body));
    int at = start + static_cast<int>(QStringLiteral("\\href{").size());
    const qsizetype begin = text.indexOf(QStringLiteral("\\begin{document}"));
    if (begin >= 0 && begin < start && !text.left(begin).contains(QStringLiteral("{hyperref}"))) {
        const QString package = QStringLiteral("\\usepackage{hyperref}\n");
        editor.replaceRange(static_cast<int>(begin), static_cast<int>(begin), package);
        at += static_cast<int>(package.size());
    }
    return {{QStringLiteral("start"), at},
            {QStringLiteral("end"), at + static_cast<int>(address.size())}};
}

} // namespace

QVariantMap TypstEditor::inspect(int position) const {
    if (textDocument() == nullptr)
        return {};
    return latexFile(path_) ? latex::inspectAt(editorText(), position)
                            : typst::inspectAt(editorText(), position);
}

// LaTeX's have none: its spacers and set rules are Typst's (WG-02, WG-09).
QVariantList TypstEditor::spacers() const {
    if (textDocument() == nullptr || latexFile(path_))
        return {};
    return typst::spacersOf(editorText());
}

QVariantList TypstEditor::setRules() const {
    if (textDocument() == nullptr || latexFile(path_))
        return {};
    return typst::setRulesOf(editorText());
}

QVariantMap TypstEditor::linkAt(int position) const {
    if (textDocument() == nullptr)
        return {};
    if (latexFile(path_))
        return latex::inspectAt(editorText(), position).value(QStringLiteral("link")).toMap();
    return typst::linkIn(editorText(), position);
}

void TypstEditor::requestStyles(int position) {
    if (textDocument() == nullptr)
        return;
    const int request = ++stylesRequest_;
    const bool latex = latexFile(path_);
    project::runAsync(
        this,
        [text = editorText(), position, latex] {
            return latex ? latexStyles(text, position) : typst::stylesAt(text, position);
        },
        [this, request](const typst::Styles &found) {
            if (request == stylesRequest_)
                emit stylesFound(stylesMap(found));
        });
}

QVariantMap TypstEditor::format(const QString &command, int start, int end) {
    using C = typst::FormatCommand;
    static const QHash<QString, std::pair<C, int>> commands{
        {QStringLiteral("bold"), {C::Bold, 0}},
        {QStringLiteral("italic"), {C::Italic, 0}},
        {QStringLiteral("underline"), {C::Underline, 0}},
        {QStringLiteral("strike"), {C::Strike, 0}},
        {QStringLiteral("highlight"), {C::Highlight, 0}},
        {QStringLiteral("code"), {C::Code, 0}},
        {QStringLiteral("superscript"), {C::Superscript, 0}},
        {QStringLiteral("subscript"), {C::Subscript, 0}},
        {QStringLiteral("math"), {C::Math, 0}},
        {QStringLiteral("displayMath"), {C::DisplayMath, 0}},
        {QStringLiteral("link"), {C::Link, 0}},
        {QStringLiteral("footnote"), {C::Footnote, 0}},
        {QStringLiteral("paragraph"), {C::Paragraph, 0}},
        {QStringLiteral("heading1"), {C::Heading, 1}},
        {QStringLiteral("heading2"), {C::Heading, 2}},
        {QStringLiteral("heading3"), {C::Heading, 3}},
        {QStringLiteral("bullet"), {C::Bullet, 0}},
        {QStringLiteral("numbered"), {C::Numbered, 0}},
        {QStringLiteral("quote"), {C::Quote, 0}}};
    if (textDocument() != nullptr && latexFile(path()))
        return command == QStringLiteral("link") ? latexLink(*this, editorText(), start, end)
                                                 : QVariantMap();
    const auto found = commands.find(command);
    if (found == commands.end() || textDocument() == nullptr)
        return {};
    const auto edit = typst::formatEdit(editorText(), start, end, found->first, found->second);
    if (!edit)
        return {};
    replaceRange(static_cast<int>(edit->start), static_cast<int>(edit->end), edit->text);
    return {{QStringLiteral("start"), static_cast<int>(edit->selectionStart)},
            {QStringLiteral("end"), static_cast<int>(edit->selectionEnd)}};
}

} // namespace typstuff::ui
