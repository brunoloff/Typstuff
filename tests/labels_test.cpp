#include "text/bibtex.hpp"
#include "text/labels.hpp"

#include <gtest/gtest.h>

using namespace peertype::text;

TEST(BibTeX, ReadsKeysTitlesAuthorsAndYears) {
    const QString text = QStringLiteral(
        "@string{x = \"y\"}\n"
        "@article{knuth84,\n  author = {Donald E. Knuth},\n  title = {Literate {P}rogramming},\n"
        "  year = 1984,\n}\n"
        "% a comment\n"
        "@Book{lamport, title = \"LaTeX\", author = \"Leslie Lamport\", year = {1994}}\n"
        "@misc{broken");
    const std::vector<BibEntry> entries = bibEntries(text);
    ASSERT_EQ(entries.size(), 2U);
    EXPECT_EQ(entries[0], (BibEntry{QStringLiteral("knuth84"), QStringLiteral("article"),
                                    QStringLiteral("Literate Programming"),
                                    QStringLiteral("Donald E. Knuth"), QStringLiteral("1984")}));
    EXPECT_EQ(entries[1].key, QStringLiteral("lamport"));
    EXPECT_EQ(entries[1].type, QStringLiteral("book"));
    EXPECT_EQ(entries[1].year, QStringLiteral("1994"));
    EXPECT_TRUE(bibEntries(QString()).empty());
}

// SY-08: a citation's key reads as its authors and year in completions.
TEST(BibTeX, CitationReadingIsAuthorsAndYear) {
    EXPECT_EQ(citationReading(QStringLiteral("Knuth, Donald"), QStringLiteral("1968")), QStringLiteral("Knuth 1968"));
    EXPECT_EQ(citationReading(QStringLiteral("Peter G. Doyle and Snell, J. Laurie"), QStringLiteral("1984")),
              QStringLiteral("Doyle and Snell 1984"));
    EXPECT_EQ(citationReading(QStringLiteral("Levin, David A. and Peres, Yuval and Wilmer, Elizabeth L."), QStringLiteral("2009")),
              QStringLiteral("Levin et al. 2009"));
    EXPECT_EQ(citationReading(QString(), QStringLiteral(" 2001 ")), QStringLiteral("2001")) << "no author";
    EXPECT_EQ(citationReading(QStringLiteral("Anon"), QString()), QStringLiteral("Anon")) << "no year";
    EXPECT_TRUE(citationReading(QString(), QString()).isEmpty()) << "nothing to say";
}

TEST(BibTeX, WritesAnEntryThatReadsBack) {
    const BibEntry entry{QStringLiteral("loff26"), QStringLiteral("Article"),
                         QStringLiteral("Gaps in {S}pectra"), QStringLiteral("Bruno  Loff and A. B."),
                         QStringLiteral("2026")};
    const QString text = bibtexOf(entry);
    EXPECT_EQ(text, QStringLiteral("@article{loff26,\n  author = {Bruno Loff and A. B.},\n"
                                   "  title = {Gaps in Spectra},\n  year = {2026},\n}\n"));
    const std::vector<BibEntry> back = bibEntries(QStringLiteral("@book{x, title={X}}\n") + text);
    ASSERT_EQ(back.size(), 2U);
    EXPECT_EQ(back[1], (BibEntry{QStringLiteral("loff26"), QStringLiteral("article"),
                                 QStringLiteral("Gaps in Spectra"),
                                 QStringLiteral("Bruno Loff and A. B."), QStringLiteral("2026")}));
}

// Where it appeared, written after the title and read back.
TEST(BibTeX, JournalBooktitlePublisherAndPages) {
    BibEntry entry{.key = QStringLiteral("aks79"), .type = QStringLiteral("inproceedings"),
                   .title = QStringLiteral("Random walks"), .author = QStringLiteral("R. Aleliunas"),
                   .year = QStringLiteral("1979")};
    entry.booktitle = QStringLiteral("FOCS");
    entry.pages = QStringLiteral("218--223");
    const QString text = bibtexOf(entry);
    EXPECT_EQ(text, QStringLiteral("@inproceedings{aks79,\n  author = {R. Aleliunas},\n"
                                   "  title = {Random walks},\n  booktitle = {FOCS},\n"
                                   "  pages = {218--223},\n  year = {1979},\n}\n"));
    const std::vector<BibEntry> back = bibEntries(text);
    ASSERT_EQ(back.size(), 1U);
    EXPECT_EQ(back[0], entry);
    EXPECT_TRUE(back[0].journal.isEmpty() && back[0].publisher.isEmpty());
}

TEST(BibTeX, EmptyFieldsAreLeftOutAndKeysChecked) {
    EXPECT_EQ(bibtexOf({QStringLiteral("k"), QString(), QString(), QString(), QString()}),
              QStringLiteral("@misc{k,\n}\n"));
    EXPECT_TRUE(isBibKey(QStringLiteral("knuth:84-a")));
    EXPECT_FALSE(isBibKey(QStringLiteral("two words")));
    EXPECT_FALSE(isBibKey(QStringLiteral("a,b")));
    EXPECT_FALSE(isBibKey(QString()));
}

TEST(Labels, NamesThatCanBeLabels) {
    EXPECT_TRUE(isLabelName(QStringLiteral("fig:plot-2")));
    EXPECT_TRUE(isLabelName(QStringLiteral("x")));
    EXPECT_FALSE(isLabelName(QStringLiteral("")));
    EXPECT_FALSE(isLabelName(QStringLiteral("ends.")));
    EXPECT_FALSE(isLabelName(QStringLiteral("two words")));
}

TEST(Labels, RenamesTheLabelAndItsReferences) {
    const QString text = QStringLiteral(
        "= Intro <intro>\nSee @intro. And @intro[Ch.], #ref(<intro>), @intro-2, a@intro, @introx");
    const std::vector<TextEdit> edits =
        labelRenames(text, QStringLiteral("intro"), QStringLiteral("start"));
    ASSERT_EQ(edits.size(), 4U);
    QString renamed = text;
    for (auto it = edits.rbegin(); it != edits.rend(); ++it)
        renamed.replace(it->start, it->end - it->start, it->text);
    EXPECT_EQ(renamed, QStringLiteral("= Intro <start>\nSee @start. And @start[Ch.], "
                                      "#ref(<start>), @intro-2, a@intro, @introx"));
    EXPECT_TRUE(labelRenames(text, QStringLiteral("intro"), QStringLiteral("bad name")).empty());
}
