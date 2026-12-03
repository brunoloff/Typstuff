#include "text/search.hpp"

#include <gtest/gtest.h>

using namespace peertype::text;

TEST(Search, MatchCaseAndWholeWord) {
    const QString text = QStringLiteral("Phi phi alphi phi_2 (phi)");
    EXPECT_EQ(matchesIn(text, QStringLiteral("phi")), (std::vector<qsizetype>{0, 4, 10, 14, 21}));
    EXPECT_EQ(matchesIn(text, QStringLiteral("phi"), {.matchCase = true}),
              (std::vector<qsizetype>{4, 10, 14, 21}));
    EXPECT_EQ(matchesIn(text, QStringLiteral("phi"), {.wholeWord = true}),
              (std::vector<qsizetype>{0, 4, 21}))
        << "not in alphi nor phi_2";
    EXPECT_EQ(matchesIn(text, QStringLiteral("phi"), {}, 2).size(), 2U) << "the limit";
    EXPECT_TRUE(matchesIn(text, QString()).empty());
    EXPECT_TRUE(matchesIn(QString(), QStringLiteral("phi")).empty());
}

// Overlapping matches count once, from the left.
TEST(Search, MatchesDoNotOverlap) {
    EXPECT_EQ(matchesIn(QStringLiteral("aaaa"), QStringLiteral("aa")),
              (std::vector<qsizetype>{0, 2}));
}

// Every match, for replacing: two on one line are two hits; the options apply.
TEST(Search, EveryMatchAndOptions) {
    const std::map<QString, QString> texts{{QStringLiteral("a.typ"), QStringLiteral("x X\nx")}};
    EXPECT_EQ(search(texts, QStringLiteral("x")).size(), 2U) << "one per line";
    const auto every = search(texts, QStringLiteral("x"), 200, {}, {}, true);
    ASSERT_EQ(every.size(), 3U);
    EXPECT_EQ(every[1].position, 2);
    EXPECT_EQ(every[1].line, 1);
    EXPECT_EQ(every[2].line, 2);
    EXPECT_EQ(search(texts, QStringLiteral("x"), 200, {}, {.matchCase = true}, true).size(), 2U);
}

// One hit per line counts the matches it stands for, so that the rows add up to the counts.
TEST(Search, ALineOfSeveralCountsThem) {
    const std::map<QString, QString> texts{{QStringLiteral("a.typ"), QStringLiteral("x X x\nx")}};
    const auto hits = search(texts, QStringLiteral("x"));
    ASSERT_EQ(hits.size(), 2U);
    EXPECT_EQ(hits[0].onLine, 3);
    EXPECT_EQ(hits[1].onLine, 1);
    for (const SearchHit &hit : search(texts, QStringLiteral("x"), 200, {}, {}, true))
        EXPECT_EQ(hit.onLine, 1) << "every match listed: each stands for itself";
}

// The preview is cut at words: before the match (not inside "look") and after it.
TEST(Search, PreviewsAreCutAtWords) {
    const QString longLine = QStringLiteral("a long line before the word we look for: tensor ") +
                             QString(20, QLatin1Char('w')) +
                             QStringLiteral(" and then a great many more words after it here");
    const auto hits = search({{QStringLiteral("a.typ"), longLine}}, QStringLiteral("tensor"));
    ASSERT_EQ(hits.size(), 1U);
    EXPECT_TRUE(hits[0].preview.startsWith(QStringLiteral("…for: tensor")))
        << hits[0].preview.toStdString();
    EXPECT_TRUE(hits[0].preview.endsWith(QStringLiteral(" after…")))
        << hits[0].preview.toStdString();
    EXPECT_EQ(hits[0].preview.mid(hits[0].matchStart, 6), QStringLiteral("tensor"));
    // A word running into the match: cut at the match itself.
    const auto glued = search({{QStringLiteral("b.typ"), QStringLiteral("abcdefghijklmnoptensor")}},
                              QStringLiteral("tensor"));
    ASSERT_EQ(glued.size(), 1U);
    EXPECT_EQ(glued[0].preview, QStringLiteral("…tensor"));
    EXPECT_EQ(glued[0].matchStart, 1);
}

TEST(Search, CountsPerFile) {
    const std::map<QString, QString> texts{{QStringLiteral("a.typ"), QStringLiteral("x x\nx")},
                                           {QStringLiteral("b.typ"), QStringLiteral("y")},
                                           {QStringLiteral("c.typ"), QStringLiteral("X")}};
    const auto counts = matchCounts(texts, QStringLiteral("x"));
    EXPECT_EQ(counts,
              (std::map<QString, int>{{QStringLiteral("a.typ"), 3}, {QStringLiteral("c.typ"), 1}}));
    EXPECT_TRUE(matchCounts(texts, QStringLiteral(" ")).empty());
}

TEST(Search, ReplacementEditsLastFirst) {
    const QString text = QStringLiteral("phi and phi and Phi");
    const auto edits =
        replacementEdits(text, {0, 16, 8}, QStringLiteral("phi"), QStringLiteral("psi"));
    ASSERT_EQ(edits.size(), 3U);
    EXPECT_EQ(edits[0], (TextEdit{16, 19, QStringLiteral("Psi")})); // the match's case
    EXPECT_EQ(edits[2].start, 0);
    // Match case: "Phi" is not one of them.
    EXPECT_EQ(replacementEdits(text, {0, 16}, QStringLiteral("phi"), QStringLiteral("psi"),
                               {.matchCase = true})
                  .size(),
              1U);
}

// Positions where the text no longer matches (it changed since the search), repeated or
// overlapping ones, are left alone.
TEST(Search, ReplacementEditsSkipStaleMatches) {
    const QString text = QStringLiteral("aaaa phi");
    const auto edits =
        replacementEdits(text, {5, 5, 2, 0, 1, 100, -1}, QStringLiteral("aa"), QStringLiteral("b"));
    ASSERT_EQ(edits.size(), 2U);
    EXPECT_EQ(edits[0].start, 2);
    EXPECT_EQ(edits[1].start, 0);
    EXPECT_TRUE(replacementEdits(text, {5}, QString(), QStringLiteral("b")).empty());
}

// Letter case aside, the replacement takes the match's: capitalised, in capitals, or as typed.
TEST(Search, ReplacementsTakeTheMatchsCase) {
    const QString text = QStringLiteral("Hitting times. hitting times. HITTING TIMES.");
    const QString query = QStringLiteral("hitting times");
    const auto edits = replacementEdits(text, {0, 15, 30}, query, QStringLiteral("passage times"));
    ASSERT_EQ(edits.size(), 3U);
    EXPECT_EQ(edits[0].text, QStringLiteral("PASSAGE TIMES"));
    EXPECT_EQ(edits[1].text, QStringLiteral("passage times"));
    EXPECT_EQ(edits[2].text, QStringLiteral("Passage times"));
    // Match case: as typed, whatever the match.
    const auto exact = replacementEdits(text, {0}, QStringLiteral("Hitting times"),
                                        QStringLiteral("passage times"), {.matchCase = true});
    ASSERT_EQ(exact.size(), 1U);
    EXPECT_EQ(exact[0].text, QStringLiteral("passage times"));
}

// A lowercase match takes a plain replacement in lowercase ("designer-prover" stays lowercase
// when "Prover" becomes "Refuter"); a replacement with capitals inside is a name, kept as typed.
TEST(Search, CaseLikeLowercaseMatch) {
    EXPECT_EQ(caseLike(QStringLiteral("prover"), QStringLiteral("Refuter")),
              QStringLiteral("refuter"));
    EXPECT_EQ(caseLike(QStringLiteral("walk"), QStringLiteral("Path")), QStringLiteral("path"));
    EXPECT_EQ(caseLike(QStringLiteral("prover"), QStringLiteral("refuter")),
              QStringLiteral("refuter"));
    EXPECT_EQ(caseLike(QStringLiteral("tex"), QStringLiteral("LaTeX")), QStringLiteral("LaTeX"));
    EXPECT_EQ(caseLike(QStringLiteral("circuits"), QStringLiteral("AC")), QStringLiteral("AC"));
    EXPECT_EQ(caseLike(QStringLiteral("prover"), QStringLiteral("42")), QStringLiteral("42"));
    EXPECT_EQ(caseLike(QStringLiteral("Prover"), QStringLiteral("refuter")),
              QStringLiteral("Refuter"));
}

TEST(Search, CaseLikeEdgeCases) {
    EXPECT_EQ(caseLike(QStringLiteral("A"), QStringLiteral("the")), QStringLiteral("The"));
    EXPECT_EQ(caseLike(QStringLiteral("$x$"), QStringLiteral("$y$")), QStringLiteral("$y$"));
    EXPECT_EQ(caseLike(QStringLiteral("_Walk"), QStringLiteral("_path")), QStringLiteral("_Path"));
    EXPECT_EQ(caseLike(QStringLiteral("iPhone"), QStringLiteral("Path")), QStringLiteral("Path"));
    EXPECT_EQ(caseLike(QStringLiteral("Walk"), QStringLiteral("42")), QStringLiteral("42"));
    EXPECT_EQ(caseLike(QStringLiteral("Walk"), QString()), QString());
}
