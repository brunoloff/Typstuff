#include "text/bibtex.hpp"

#include "text/labels.hpp"

#include <QRegularExpression>

namespace typstuff::text {
namespace {

const QRegularExpression entryStart(QStringLiteral("@(\\w+)\\s*[{(]\\s*([^,\\s]+)\\s*,"));
const QRegularExpression fieldName(QStringLiteral("\\G[\\s,]*([A-Za-z][\\w-]*)\\s*=\\s*"));

// Where the brace (or parenthesis) opened just before `from` closes, or the text's end.
qsizetype closingOf(const QString &text, qsizetype from) {
    int depth = 1;
    for (qsizetype i = from; i < text.size(); ++i) {
        const QChar c = text[i];
        if (c == QLatin1Char('{') || c == QLatin1Char('('))
            ++depth;
        else if ((c == QLatin1Char('}') || c == QLatin1Char(')')) && --depth == 0)
            return i;
    }
    return text.size();
}

// A field's value starting at `at`: braced, quoted or bare; `at` moves past it.
QString valueAt(const QString &body, qsizetype &at) {
    if (at >= body.size())
        return {};
    qsizetype end = at;
    if (body[at] == QLatin1Char('{')) {
        end = closingOf(body, at + 1);
        const QString value = body.mid(at + 1, end - at - 1);
        at = end + 1;
        return value;
    }
    if (body[at] == QLatin1Char('"')) {
        end = body.indexOf(QLatin1Char('"'), at + 1);
        end = end < 0 ? body.size() : end;
        const QString value = body.mid(at + 1, end - at - 1);
        at = end + 1;
        return value;
    }
    while (end < body.size() && body[end] != QLatin1Char(','))
        ++end;
    const QString value = body.mid(at, end - at).trimmed();
    at = end;
    return value;
}

// A value as plain text: no braces, one space between words.
QString plain(QString value) {
    value.remove(QLatin1Char('{')).remove(QLatin1Char('}'));
    return value.simplified();
}

// The fields read and written, in the order they are written.
const std::pair<QLatin1StringView, QString BibEntry::*> fields[] = {
    {QLatin1StringView("author"), &BibEntry::author},
    {QLatin1StringView("title"), &BibEntry::title},
    {QLatin1StringView("journal"), &BibEntry::journal},
    {QLatin1StringView("booktitle"), &BibEntry::booktitle},
    {QLatin1StringView("publisher"), &BibEntry::publisher},
    {QLatin1StringView("pages"), &BibEntry::pages},
    {QLatin1StringView("year"), &BibEntry::year}};

void readFields(const QString &body, BibEntry &entry) {
    qsizetype at = 0;
    for (auto name = fieldName.match(body, at); name.hasMatch(); name = fieldName.match(body, at)) {
        at = name.capturedEnd();
        const QString field = name.captured(1).toLower();
        const QString value = plain(valueAt(body, at));
        for (const auto &[known, member] : fields)
            if (field == known)
                entry.*member = value;
    }
}

} // namespace

std::vector<BibEntry> bibEntries(const QString &text) {
    static const QStringList skipped{QStringLiteral("string"), QStringLiteral("preamble"),
                                     QStringLiteral("comment")};
    std::vector<BibEntry> entries;
    qsizetype at = 0;
    for (auto start = entryStart.match(text, at); start.hasMatch();
         start = entryStart.match(text, at)) {
        const qsizetype end = closingOf(text, start.capturedEnd());
        at = end;
        const QString type = start.captured(1).toLower();
        if (skipped.contains(type))
            continue;
        BibEntry entry{start.captured(2), type, {}, {}, {}};
        readFields(text.mid(start.capturedEnd(), end - start.capturedEnd()), entry);
        entries.push_back(entry);
    }
    return entries;
}

bool isBibKey(const QString &key) { return isLabelName(key); }

QString citationReading(const QString &author, const QString &year) {
    static const QRegularExpression andWord(QStringLiteral("\\s+and\\s+"));
    QStringList surnames;
    for (const QString &name : author.split(andWord, Qt::SkipEmptyParts)) {
        const QString trimmed = name.trimmed();
        surnames.append(trimmed.contains(QLatin1Char(','))
                            ? trimmed.section(QLatin1Char(','), 0, 0).trimmed()
                            : trimmed.section(QLatin1Char(' '), -1, -1, QString::SectionSkipEmpty));
    }
    const QString who = surnames.size() > 2    ? surnames.first() + QStringLiteral(" et al.")
                        : surnames.size() == 2 ? surnames.join(QStringLiteral(" and "))
                                               : surnames.value(0);
    return QStringList{who, year.trimmed()}.filter(QRegularExpression(QStringLiteral("\\S"))).join(QLatin1Char(' '));
}

QString bibtexOf(const BibEntry &entry) {
    const QString type = entry.type.trimmed().isEmpty() ? QStringLiteral("misc")
                                                        : entry.type.trimmed().toLower();
    QString text = QStringLiteral("@%1{%2,\n").arg(type, entry.key.trimmed());
    for (const auto &[name, member] : fields) {
        QString shown = (entry.*member).simplified();
        shown.remove(QLatin1Char('{')).remove(QLatin1Char('}'));
        if (!shown.isEmpty())
            text += QStringLiteral("  %1 = {%2},\n").arg(name, shown);
    }
    return text + QStringLiteral("}\n");
}

} // namespace typstuff::text
