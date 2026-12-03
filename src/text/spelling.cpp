#include "text/spelling.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>

#include <algorithm>

namespace typstuff::text {
namespace {

bool isApostrophe(QChar c) { return c == QLatin1Char('\'') || c == QChar(0x2019); }

// Whether a token (text between spaces) is an address, a path or code rather than words.
bool notWords(QStringView token) {
    if (token.contains(u"://") || token.contains(u'@') || token.contains(u'/'))
        return true;
    for (qsizetype i = 0; i < token.size(); ++i) {
        const QChar c = token[i];
        if (c.isDigit() || c == QLatin1Char('_'))
            return true;
        if (c == QLatin1Char('.') && i > 0 && i + 1 < token.size() && token[i - 1].isLetter() &&
            token[i + 1].isLetter())
            return true;
    }
    return false;
}

// Whether a word is a name or an acronym rather than one to look up.
bool notChecked(QStringView word) {
    if (word.size() < 2)
        return true;
    const bool anyLower =
        std::any_of(word.begin(), word.end(), [](QChar c) { return c.isLower(); });
    const bool upperInside =
        std::any_of(word.begin() + 1, word.end(), [](QChar c) { return c.isUpper(); });
    return !anyLower || upperInside;
}

// The words of a token starting at `offset` in the text: letters, with apostrophes between them.
void wordsOfToken(QStringView token, qsizetype offset, std::vector<Span> &out) {
    qsizetype i = 0;
    while (i < token.size()) {
        if (!token[i].isLetter()) {
            ++i;
            continue;
        }
        qsizetype end = i;
        while (end < token.size() &&
               (token[end].isLetter() || token[end].isMark() ||
                (isApostrophe(token[end]) && end + 1 < token.size() && token[end + 1].isLetter())))
            ++end;
        if (!notChecked(token.mid(i, end - i)))
            out.push_back({offset + i, offset + end});
        i = end;
    }
}

} // namespace

std::vector<Span> proseWords(QStringView text, const std::vector<Span> &prose) {
    std::vector<Span> words;
    for (const Span &span : prose) {
        const qsizetype end = std::min(span.end, text.size());
        qsizetype i = std::max<qsizetype>(span.start, 0);
        while (i < end) {
            if (text[i].isSpace()) {
                ++i;
                continue;
            }
            qsizetype stop = i;
            while (stop < end && !text[stop].isSpace())
                ++stop;
            const QStringView token = text.mid(i, stop - i);
            if (!notWords(token))
                wordsOfToken(token, i, words);
            i = stop;
        }
    }
    return words;
}

std::vector<Span> misspelt(QStringView text, const std::vector<Span> &prose,
                           const std::function<bool(QStringView)> &correct) {
    std::vector<Span> wrong;
    for (const Span &word : proseWords(text, prose))
        if (!correct(text.mid(word.start, word.end - word.start)))
            wrong.push_back(word);
    return wrong;
}

QString documentLanguage(QStringView text) {
    static const QRegularExpression rule(QStringLiteral(R"(set\s+text\s*\(([^)]*)\))"));
    // A region may come with the language too ("en-GB"), as people write it.
    static const QRegularExpression lang(
        QStringLiteral(R"re(\blang\s*:\s*"([A-Za-z]{2,3})(?:[-_]([A-Za-z]{2}))?")re"));
    static const QRegularExpression region(QStringLiteral(R"re(\bregion\s*:\s*"([A-Za-z]{2})")re"));
    auto rules = rule.globalMatchView(text);
    while (rules.hasNext()) {
        const QString arguments = rules.next().captured(1);
        const auto language = lang.match(arguments);
        if (!language.hasMatch())
            continue;
        const auto where = region.match(arguments);
        const QString place = where.hasMatch() ? where.captured(1) : language.captured(2);
        return language.captured(1).toLower() +
               (place.isEmpty() ? QString() : QLatin1Char('_') + place.toUpper());
    }
    return {};
}

bool dictionaryCovers(const QString &language, const QString &dictionary) {
    if (language.isEmpty())
        return true;
    // "en_US-large" is an en_US dictionary.
    const QString name = dictionary.section(QLatin1Char('-'), 0, 0);
    return name == language || (!language.contains(QLatin1Char('_')) &&
                                name.section(QLatin1Char('_'), 0, 0) == language);
}

QString findDictionary(const QString &language, const QStringList &folders) {
    if (language.isEmpty())
        return {};
    const QString base = language.section(QLatin1Char('_'), 0, 0);
    // The region a language is mostly written with first (de_DE, en_US), then any other.
    const QString usual = base + QLatin1Char('_') +
                          (base == QStringLiteral("en") ? QStringLiteral("US") : base.toUpper());
    for (const QString &folder : folders) {
        const QDir dir(folder);
        const auto has = [&dir](const QString &name) {
            return dir.exists(name + QStringLiteral(".aff")) &&
                   dir.exists(name + QStringLiteral(".dic"));
        };
        for (const QString &name : {language, base, usual})
            if (has(name))
                return dir.filePath(name);
        const QStringList regional =
            dir.entryList({base + QStringLiteral("_*.aff")}, QDir::Files, QDir::Name);
        for (const QString &aff : regional)
            if (has(aff.chopped(4)))
                return dir.filePath(aff.chopped(4));
    }
    return {};
}

QStringList readWordList(const QString &file) {
    QFile in(file);
    if (!in.open(QIODevice::ReadOnly))
        return {};
    QStringList words;
    for (const QString &line : QString::fromUtf8(in.readAll()).split(QLatin1Char('\n'))) {
        const QString word = line.trimmed();
        if (!word.isEmpty())
            words << word;
    }
    return words;
}

bool addToWordList(const QString &file, const QString &word) {
    const QString clean = word.trimmed();
    if (clean.isEmpty() || clean.contains(QLatin1Char('\n')))
        return false;
    if (readWordList(file).contains(clean))
        return true;
    QDir().mkpath(QFileInfo(file).absolutePath());
    QFile out(file);
    if (!out.open(QIODevice::Append))
        return false;
    return out.write((clean + QLatin1Char('\n')).toUtf8()) >= 0;
}

} // namespace typstuff::text
