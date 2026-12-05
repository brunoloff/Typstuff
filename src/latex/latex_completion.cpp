// LaTeX's completions (latex_ide.hpp): commands, environments, labels, citation keys and files.

#include "latex/latex_editing.hpp"
#include "latex/latex_ide.hpp"
#include "latex/latex_syntax.hpp"
#include "text/bibtex.hpp"

#include <QSet>

namespace typstuff::latex {
namespace {

// The icons' kinds (the popup only singles out fonts).
constexpr int syntaxKind = 0;
constexpr int functionKind = 1;
constexpr int constantKind = 4;

const QString *textOf(const Texts &texts, const QString &path) {
    const auto found = texts.find(path);
    return found == texts.end() ? nullptr : &found->second;
}

// The catalog's commands (not math's in prose) and those the project defines, once each.
std::vector<document::Completion> commandItems(const Texts &texts, bool math) {
    std::vector<document::Completion> items;
    QSet<QString> seen;
    for (const auto &[path, text] : texts) {
        if (!isLatexFile(path))
            continue;
        for (const Defined &d : definitions(text)) {
            if (d.environment || seen.contains(d.name))
                continue;
            seen.insert(d.name);
            QString apply = d.name;
            for (int i = 0; i < d.arguments; ++i)
                apply += QStringLiteral("{${}}");
            items.push_back({d.name, apply, d.detail, functionKind, false});
        }
    }
    for (const CatalogCommand &c : catalog().commands)
        if ((math || !c.math) && !seen.contains(c.name))
            items.push_back({c.name, c.apply, c.detail, functionKind, false});
    return items;
}

// The leading white space of the line a position is on.
QString indentAt(const QString &text, qsizetype position) {
    const qsizetype start = text.lastIndexOf(QLatin1Char('\n'), position - 1) + 1;
    qsizetype end = start;
    while (end < text.size() && (text[end] == QLatin1Char(' ') || text[end] == QLatin1Char('\t')))
        ++end;
    return text.mid(start, end - start);
}

// What choosing an environment writes in \begin{…}: with its body and \end when the name is
// the last thing in the braces (the closing brace already there or not), else the name alone.
QString beginApply(const QString &name, const QString &line, const QString &text,
                   const Argument &argument, qsizetype position) {
    const bool closer = argument.end < text.size() && text[argument.end] == QLatin1Char('}');
    if (position != argument.end)
        return name;
    const QString indent = indentAt(text, position);
    return name + QStringLiteral("}\n") + indent + QStringLiteral("  ") + line +
           QStringLiteral("${}\n") + indent + QStringLiteral("\\end{") + name +
           (closer ? QString() : QStringLiteral("}"));
}

std::vector<document::Completion> environmentItems(const Texts &texts, const Context &context,
                                                   const QString &text, qsizetype position) {
    const Argument &argument = *context.argument;
    const bool begin = argument.command == QStringLiteral("\\begin");
    const bool closer = argument.end < text.size() && text[argument.end] == QLatin1Char('}');
    std::vector<document::Completion> items;
    QSet<QString> seen;
    const auto add = [&](const QString &name, const QString &detail, const QString &line) {
        if (name.isEmpty() || seen.contains(name))
            return;
        seen.insert(name);
        const QString apply = begin ? beginApply(name, line, text, argument, position)
                                    : name + (closer ? QString() : QStringLiteral("}"));
        items.push_back({name, apply, detail, syntaxKind, false});
    };
    if (!begin)
        add(context.environment, QStringLiteral("The environment open here"), {});
    for (const auto &[path, other] : texts)
        if (isLatexFile(path))
            for (const Defined &d : definitions(other))
                if (d.environment)
                    add(d.name, d.detail, {});
    for (const CatalogEnvironment &e : catalog().environments)
        add(e.name, e.detail, e.line);
    return items;
}

std::vector<document::Completion> labelItems(const Texts &texts) {
    std::vector<document::Completion> items;
    QSet<QString> seen;
    for (const auto &[path, text] : texts)
        if (isLatexFile(path))
            for (const LabelName &label : labels(text))
                if (label.definition && !seen.contains(label.name)) {
                    seen.insert(label.name);
                    items.push_back({label.name, label.name, path, constantKind, true});
                }
    return items;
}

std::vector<document::Completion> citationItems(const Texts &texts) {
    std::vector<document::Completion> items;
    for (const auto &[path, text] : texts)
        if (path.endsWith(QStringLiteral(".bib")))
            for (const text::BibEntry &entry : text::bibEntries(text))
                items.push_back({entry.key, entry.key, entry.title, constantKind, true});
    return items;
}

// The project's files a command reads: images for \includegraphics, .bib files for the
// bibliography's (\bibliography without the extension), LaTeX files for the others (without it).
std::vector<document::Completion> fileItems(const Texts &texts, const QString &command) {
    static const QStringList images{QStringLiteral(".png"), QStringLiteral(".jpg"),
                                    QStringLiteral(".jpeg"), QStringLiteral(".pdf"),
                                    QStringLiteral(".eps")};
    std::vector<document::Completion> items;
    for (const auto &[path, text] : texts) {
        QString name = path;
        if (command == QStringLiteral("\\includegraphics")) {
            if (!std::any_of(images.begin(), images.end(),
                             [&path](const QString &e) { return path.endsWith(e); }))
                continue;
        } else if (command == QStringLiteral("\\addbibresource") ||
                   command == QStringLiteral("\\bibliography")) {
            if (!path.endsWith(QStringLiteral(".bib")))
                continue;
            if (command == QStringLiteral("\\bibliography"))
                name.chop(4);
        } else if (path.endsWith(QStringLiteral(".tex"))) {
            name.chop(4);
        } else {
            continue;
        }
        items.push_back({name, name, path, syntaxKind, false});
    }
    return items;
}

} // namespace

bool isLatexFile(const QString &path) {
    return path.endsWith(QStringLiteral(".tex")) || path.endsWith(QStringLiteral(".sty")) ||
           path.endsWith(QStringLiteral(".cls"));
}

std::pair<qsizetype, qsizetype> keyAround(const QString &text, qsizetype start, qsizetype end,
                                          qsizetype position) {
    qsizetype from = text.lastIndexOf(QLatin1Char(','), position - 1);
    from = from < start ? start : from + 1;
    while (from < position && text[from].isSpace())
        ++from;
    qsizetype to = text.indexOf(QLatin1Char(','), position);
    to = to < 0 || to > end ? end : to;
    return {from, to};
}

document::Completions complete(const Texts &texts, const QString &path, qsizetype position) {
    const QString *text = textOf(texts, path);
    if (text == nullptr)
        return {position, {}};
    const Context context = contextAt(*text, position);
    if (context.mode == Context::Mode::Comment || context.mode == Context::Mode::Verbatim)
        return {position, {}};
    // A command's name typed up to the cursor (or a lone backslash, whatever follows it), not
    // a symbol's (\\, \$).
    const QString typed = context.command.left(position - context.commandStart);
    const bool word = typed == QStringLiteral("\\") || (typed.size() > 1 && typed.at(1).isLetter());
    if (!context.command.isEmpty() && word && context.commandEnd >= position)
        return {context.commandStart, commandItems(texts, context.mode == Context::Mode::Math)};
    if (!context.argument)
        return {position, {}};
    const Argument &argument = *context.argument;
    const qsizetype from = keyAround(*text, argument.start, argument.end, position).first;
    if (argument.role == QStringLiteral("environment"))
        return {argument.start, environmentItems(texts, context, *text, position)};
    if (argument.role == QStringLiteral("reference"))
        return {from, labelItems(texts)};
    if (argument.role == QStringLiteral("citation"))
        return {from, citationItems(texts)};
    if (argument.role == QStringLiteral("file"))
        return {argument.start, fileItems(texts, argument.command)};
    return {position, {}};
}

} // namespace typstuff::latex
