#include "text/speller.hpp"
#include "text/spelling.hpp"
#include "typst/inspect.hpp"

#include <QDir>
#include <QFile>
#include <QTemporaryDir>

#include <gtest/gtest.h>

using namespace typstuff::text;

namespace {

// The words of a span list, as text.
QStringList wordsOf(const QString &text, const std::vector<Span> &spans) {
    QStringList words;
    for (const Span &span : spans)
        words << text.mid(span.start, span.end - span.start);
    return words;
}

std::vector<Span> proseOf(const QString &text) {
    std::vector<Span> spans;
    for (const auto &[start, end] : typstuff::typst::proseOf(text))
        spans.push_back({start, end});
    return spans;
}

bool touch(const QString &file) {
    QFile out(file);
    return out.open(QIODevice::WriteOnly);
}

} // namespace

TEST(Spelling, WordsOfTheProseOnly) {
    const QString text = QStringLiteral(
        "= Intro\n\nWe don't check `raw wrods`, $alpha + bta$, #lett(x), <lbl> or @rfe.\n"
        "// a coment\nNor PDF, GitHub, x, mp3, snake_case, e.g. or example.com/pth.\n");
    const QStringList words = wordsOf(text, proseWords(text, proseOf(text)));
    EXPECT_TRUE(words.contains(QStringLiteral("Intro"))) << words.join(u'|').toStdString();
    EXPECT_TRUE(words.contains(QStringLiteral("don't")));
    EXPECT_TRUE(words.contains(QStringLiteral("Nor")));
    for (const char *left : {"wrods", "bta", "lett", "lbl", "rfe", "coment", "PDF", "GitHub", "x",
                             "mp", "snake", "pth", "example"})
        EXPECT_FALSE(words.contains(QLatin1StringView(left))) << left;
}

TEST(Spelling, MisspeltAsTheDictionaryJudges) {
    const QString text = QStringLiteral("A sentense with one mistake.");
    const auto known = [](QStringView word) { return word != u"sentense"; };
    const std::vector<Span> wrong = misspelt(text, proseOf(text), known);
    ASSERT_EQ(wrong.size(), 1U);
    EXPECT_EQ(text.mid(wrong[0].start, wrong[0].end - wrong[0].start), QStringLiteral("sentense"));
    EXPECT_TRUE(misspelt(QString(), {}, known).empty());
}

TEST(Spelling, LanguageFromTheSetRule) {
    EXPECT_EQ(documentLanguage(u"#set text(font: \"X\", lang: \"de\")\nHallo"),
              QStringLiteral("de"));
    EXPECT_EQ(documentLanguage(u"#set text(lang: \"pt\", region: \"br\")"),
              QStringLiteral("pt_BR"));
    EXPECT_EQ(documentLanguage(u"#set text(size: 11pt)\n#set par(justify: true)"), QString());
    EXPECT_EQ(documentLanguage(u"No rule at all"), QString());
    EXPECT_EQ(documentLanguage(u"#set text(lang: \"en-gb\")"), QStringLiteral("en_GB"));
    EXPECT_EQ(documentLanguage(u"#set text(lang: \"en_GB\", size: 11pt)"), QStringLiteral("en_GB"));
    EXPECT_EQ(documentLanguage(u"#set text(lang: \"en-gb\", region: \"au\")"), QStringLiteral("en_AU"))
        << "a region said apart wins";
}

// A British text checked with an American dictionary is not covered (the app says so); any
// English one covers "en", and a text that sets no language takes any.
TEST(Spelling, WhetherADictionaryCoversTheLanguage) {
    EXPECT_FALSE(dictionaryCovers(QStringLiteral("en_GB"), QStringLiteral("en_US")));
    EXPECT_TRUE(dictionaryCovers(QStringLiteral("en_GB"), QStringLiteral("en_GB")));
    EXPECT_TRUE(dictionaryCovers(QStringLiteral("en"), QStringLiteral("en_US-large")));
    EXPECT_TRUE(dictionaryCovers(QStringLiteral("en_US"), QStringLiteral("en_US-large")));
    EXPECT_FALSE(dictionaryCovers(QStringLiteral("de"), QStringLiteral("en_US")));
    EXPECT_TRUE(dictionaryCovers(QString(), QStringLiteral("en_US")));
}

TEST(Spelling, FindsTheDictionaryOfALanguage) {
    QTemporaryDir folder;
    ASSERT_TRUE(folder.isValid());
    const QDir dir(folder.path());
    for (const char *name : {"de_AT", "de_DE", "en_GB", "en_US", "fr_CA"})
        for (const char *suffix : {".aff", ".dic"})
            ASSERT_TRUE(touch(dir.filePath(QLatin1StringView(name) + QLatin1StringView(suffix))));
    ASSERT_TRUE(touch(dir.filePath(QStringLiteral("it_IT.aff")))); // no .dic: not a dictionary
    const QStringList folders{QStringLiteral("/nonexistent"), folder.path()};
    EXPECT_EQ(findDictionary(QStringLiteral("de_AT"), folders),
              dir.filePath(QStringLiteral("de_AT")));
    EXPECT_EQ(findDictionary(QStringLiteral("de"), folders), dir.filePath(QStringLiteral("de_DE")));
    EXPECT_EQ(findDictionary(QStringLiteral("en"), folders), dir.filePath(QStringLiteral("en_US")));
    EXPECT_EQ(findDictionary(QStringLiteral("fr"), folders), dir.filePath(QStringLiteral("fr_CA")));
    EXPECT_EQ(findDictionary(QStringLiteral("it"), folders), QString());
    EXPECT_EQ(findDictionary(QString(), folders), QString());
}

TEST(Spelling, WordListKeepsEachWordOnce) {
    QTemporaryDir folder;
    ASSERT_TRUE(folder.isValid());
    const QString file = QDir(folder.path()).filePath(QStringLiteral("sub/words.txt"));
    EXPECT_TRUE(readWordList(file).isEmpty());
    EXPECT_TRUE(addToWordList(file, QStringLiteral("Typst")));
    EXPECT_TRUE(addToWordList(file, QStringLiteral(" Typst ")));
    EXPECT_TRUE(addToWordList(file, QStringLiteral("typstuff")));
    EXPECT_FALSE(addToWordList(file, QStringLiteral("  ")));
    EXPECT_EQ(readWordList(file),
              (QStringList{QStringLiteral("Typst"), QStringLiteral("typstuff")}));
}

// With Hunspell and the system's en_US dictionary (skipped where either is missing).
TEST(Speller, ChecksSuggestsAndLearns) {
    const QString base =
        findDictionary(QStringLiteral("en_US"), {QStringLiteral("/usr/share/hunspell")});
    if (!Speller::available() || base.isEmpty())
        GTEST_SKIP() << "no Hunspell or no en_US dictionary";
    const auto speller = Speller::open(base);
    ASSERT_NE(speller, nullptr);
    EXPECT_TRUE(speller->correct(u"sentence"));
    EXPECT_TRUE(speller->correct(u"don't"));
    EXPECT_FALSE(speller->correct(u"sentense"));
    EXPECT_TRUE(speller->correct(u"rectangle's")) << "a possessive the dictionary leaves out";
    EXPECT_TRUE(speller->correct(u"rectangle\u2019s"));
    EXPECT_FALSE(speller->correct(u"rectangel's")) << "only of a word it has";
    EXPECT_FALSE(speller->correct(u"'s"));
    EXPECT_TRUE(
        speller->suggestions(QStringLiteral("sentense")).contains(QStringLiteral("sentence")));
    EXPECT_FALSE(speller->correct(u"Typstish"));
    speller->add(QStringLiteral("Typstish"));
    EXPECT_TRUE(speller->correct(u"Typstish"));
    EXPECT_EQ(Speller::open(QStringLiteral("/nonexistent/xx_XX")), nullptr);
}
