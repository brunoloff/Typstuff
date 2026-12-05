// Where LaTeX's names are defined, and what its labels mark (latex_ide.hpp).

#include "latex/latex_editing.hpp"
#include "latex/latex_ide.hpp"
#include "latex/latex_syntax.hpp"

#include <QFileInfo>
#include <QRegularExpression>

namespace typstuff::latex {
namespace {

// The texts in the order to search them: the one at path first.
std::vector<std::pair<QString, const QString *>> ordered(const Texts &texts, const QString &first) {
    std::vector<std::pair<QString, const QString *>> out;
    if (const auto found = texts.find(first); found != texts.end())
        out.emplace_back(found->first, &found->second);
    for (const auto &[path, text] : texts)
        if (path != first)
            out.emplace_back(path, &text);
    return out;
}

std::optional<document::Definition> defined(const Texts &texts, const QString &path,
                                            const QString &name, bool environment) {
    for (const auto &[file, text] : ordered(texts, path)) {
        if (!isLatexFile(file))
            continue;
        for (const Defined &d : definitions(*text))
            if (d.environment == environment && d.name == name)
                return document::Definition{QStringLiteral("place"), file, d.nameStart, d.nameEnd,
                                            name};
    }
    return std::nullopt;
}

std::optional<document::Definition> labelled(const Texts &texts, const QString &path,
                                             const QString &name) {
    for (const auto &[file, text] : ordered(texts, path)) {
        if (!isLatexFile(file))
            continue;
        for (const LabelName &label : labels(*text))
            if (label.definition && label.name == name)
                return document::Definition{QStringLiteral("place"), file, label.start, label.end,
                                            name};
    }
    return std::nullopt;
}

std::optional<document::Definition> bibEntry(const Texts &texts, const QString &key) {
    const QRegularExpression entry(QStringLiteral("@\\w+\\s*\\{\\s*(") +
                                   QRegularExpression::escape(key) + QStringLiteral(")\\s*,"));
    for (const auto &[file, text] : texts) {
        if (!file.endsWith(QStringLiteral(".bib")))
            continue;
        const QRegularExpressionMatch found = entry.match(text);
        if (found.hasMatch())
            return document::Definition{QStringLiteral("place"), file, found.capturedStart(1),
                                        found.capturedEnd(1), key};
    }
    return std::nullopt;
}

// The project file a name read by \input and its kin is: as written, else with an extension
// LaTeX adds; from the project's top folder or the reading file's.
std::optional<document::Definition> file(const Texts &texts, const QString &path,
                                         const QString &name) {
    const QString folder = QFileInfo(path).path();
    for (const QString &base :
         {name, folder == QStringLiteral(".") ? name : folder + QLatin1Char('/') + name})
        for (const QString &suffix :
             {QString(), QStringLiteral(".tex"), QStringLiteral(".bib"), QStringLiteral(".png"),
              QStringLiteral(".jpg"), QStringLiteral(".pdf")})
            if (texts.contains(base + suffix))
                return document::Definition{QStringLiteral("file"), base + suffix, 0, 0, name};
    return std::nullopt;
}

} // namespace

std::optional<document::Definition> definition(const Texts &texts, const QString &path,
                                               qsizetype position) {
    const auto found = texts.find(path);
    if (found == texts.end())
        return std::nullopt;
    const QString &text = found->second;
    const Context context = contextAt(text, position);
    if (context.command.size() > 1)
        return defined(texts, path, context.command, false);
    if (!context.argument)
        return std::nullopt;
    const Argument &argument = *context.argument;
    const auto [from, to] = keyAround(text, argument.start, argument.end, position);
    const QString key = text.mid(from, to - from).trimmed();
    const QString inside = text.mid(argument.start, argument.end - argument.start).trimmed();
    if (argument.role == QStringLiteral("environment"))
        return defined(texts, path, inside, true);
    if (argument.role == QStringLiteral("reference"))
        return labelled(texts, path, key);
    if (argument.role == QStringLiteral("citation"))
        return bibEntry(texts, key);
    if (argument.role == QStringLiteral("file"))
        return file(texts, path, key);
    return std::nullopt;
}

namespace {

// What a heading's level reads as.
QString headingKind(int level) {
    static const QStringList kinds{QStringLiteral("Part"),          QStringLiteral("Chapter"),
                                   QStringLiteral("Section"),       QStringLiteral("Subsection"),
                                   QStringLiteral("Subsubsection"), QStringLiteral("Paragraph"),
                                   QStringLiteral("Subparagraph"),  QStringLiteral("Slide")};
    return kinds.value(level - 1, QStringLiteral("Section"));
}

// What an environment's label marks: a float's kind, an equation, a theorem's title.
QString environmentKind(const QString &name, const std::map<QString, QString> &theorems) {
    const QString base = name.endsWith(QLatin1Char('*')) ? name.chopped(1) : name;
    if (base == QStringLiteral("figure") || base == QStringLiteral("table"))
        return base == QStringLiteral("figure") ? QStringLiteral("Figure")
                                                : QStringLiteral("Table");
    static const QStringList equations{QStringLiteral("equation"), QStringLiteral("align"),
                                       QStringLiteral("gather"), QStringLiteral("multline")};
    if (equations.contains(base))
        return QStringLiteral("Equation");
    const auto theorem = theorems.find(base);
    return theorem == theorems.end() ? QString() : theorem->second;
}

void readingsOf(const QString &text, const std::map<QString, QString> &theorems,
                std::vector<document::LabelReading> &out) {
    const std::vector<SyntaxEntry> entries = outline(text);
    for (const LabelName &label : labels(text)) {
        if (!label.definition)
            continue;
        const SyntaxEntry *heading = nullptr;
        const SyntaxEntry *caption = nullptr;
        for (const SyntaxEntry &e : entries)
            if (e.position <= label.command) {
                if (e.kind == SyntaxEntry::Kind::Heading)
                    heading = &e;
                else if (e.kind == SyntaxEntry::Kind::Figure)
                    caption = &e;
            }
        const QString kind = environmentKind(contextAt(text, label.command).environment, theorems);
        if (kind == QStringLiteral("Figure") || kind == QStringLiteral("Table"))
            out.push_back({label.name, kind, caption != nullptr ? caption->text : QString()});
        else if (!kind.isEmpty() || heading == nullptr)
            out.push_back({label.name, kind, {}});
        else
            out.push_back({label.name, headingKind(heading->level), heading->text});
    }
}

} // namespace

std::vector<document::LabelReading> labelReadings(const Texts &texts, const QString &mainFile) {
    std::map<QString, QString> theorems;
    for (const auto &[path, text] : texts)
        if (isLatexFile(path))
            for (const Defined &d : definitions(text))
                if (d.environment)
                    theorems[d.name] = d.detail;
    std::vector<document::LabelReading> readings;
    for (const auto &[path, text] : ordered(texts, mainFile))
        if (isLatexFile(path))
            readingsOf(*text, theorems, readings);
    return readings;
}

} // namespace typstuff::latex
