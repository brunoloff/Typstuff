#include "text/article.hpp"

#include <gtest/gtest.h>

using namespace peertype::text;

TEST(ArticleSetup, APlainArticleHasNothing) {
    const ArticleSetup setup = articleSetup({{QStringLiteral("main.typ"), QStringLiteral(
        "= Intro\nText, and a theorem written out: *Theorem.* Let x.\n")}});
    EXPECT_EQ(setup, ArticleSetup{});
}

TEST(ArticleSetup, FindsTheoremsDefinedOrImportedByName) {
    const ArticleSetup setup = articleSetup(
        {{QStringLiteral("main.typ"),
          QStringLiteral("#import \"@preview/ctheorems:1.1.3\": *\n"
                         "#let theorem = thmbox(\"theorem\", \"Theorem\")\n"
                         "#let proof(body) = block[_Proof._ #body]\n"
                         "#let (lemma, rules: thm-rules) = default-theorems(\"g\")\n"
                         "#let theorems = 3\n")},
         {QStringLiteral("other.typ"),
          QStringLiteral("#import \"defs.typ\": corollary, definition as def\n")}});
    EXPECT_EQ(setup.theorems,
              (QStringList{QStringLiteral("theorem"), QStringLiteral("proof"),
                           QStringLiteral("lemma"), QStringLiteral("corollary"),
                           QStringLiteral("definition")}));
}

TEST(ArticleSetup, TheorionImportedWholeHasThemAll) {
    const ArticleSetup setup = articleSetup(
        {{QStringLiteral("main.typ"),
          QStringLiteral("#import \"@preview/theorion:0.3.3\": *\n#show: show-theorion\n")}});
    EXPECT_EQ(setup.theorems.size(), 5);
    EXPECT_TRUE(setup.theorems.contains(QStringLiteral("proof")));
}

TEST(ArticleSetup, EquationNumberingAndTheBibliographyFile) {
    const ArticleSetup setup = articleSetup(
        {{QStringLiteral("chapters/end.typ"), QStringLiteral("#bibliography(\"../refs.bib\")\n")},
         {QStringLiteral("main.typ"),
          QStringLiteral("#set math.equation(numbering: \"(1)\")\n#include \"chapters/end.typ\"\n")},
         {QStringLiteral("refs.bib"), QStringLiteral("@book{a, title={A}}\n")},
         {QStringLiteral("old.bib"), QString()}});
    EXPECT_TRUE(setup.equationNumbering);
    EXPECT_EQ(setup.bibliography, QStringLiteral("refs.bib"));
    EXPECT_EQ(setup.bibFiles, (QStringList{QStringLiteral("old.bib"), QStringLiteral("refs.bib")}));
}

TEST(ArticleSetup, ABibliographyFromTheRootAndNoneWithoutTheCall) {
    const auto rooted = articleSetup(
        {{QStringLiteral("a/b.typ"), QStringLiteral("#bibliography(\"/lit/x.bib\", style: \"apa\")")}});
    EXPECT_EQ(rooted.bibliography, QStringLiteral("lit/x.bib"));
    const auto none = articleSetup({{QStringLiteral("refs.bib"), QString()},
                                    {QStringLiteral("main.typ"), QStringLiteral("@key\n")}});
    EXPECT_EQ(none.bibliography, QString());
    EXPECT_FALSE(none.equationNumbering);
}

// A theorem function of the project's own: its parameters (those before the statement, one
// naming the kind) and whether it makes something @label can refer to.
TEST(ArticleSetup, HowTheProjectsOwnTheoremsAreCalled) {
    const ArticleSetup setup = articleSetup(
        {{QStringLiteral("defs.typ"),
          QStringLiteral("#let theorem(name: none, body) = block(fill: luma(240), inset: 8pt)"
                         "[*Theorem.* #if name != none [(#name)] #body]\n"
                         "#let proof(body) = block[_Proof._ #body #h(1fr) $square$]\n"
                         "#let lemma(title, body, ..rest) = figure(kind: \"lemma\", supplement: [Lemma], body)\n"
                         "#let corollary(kind: \"corollary\", fill: rgb(\"eee\"), body) = figure(body)\n")}});
    EXPECT_EQ(setup.theorems, (QStringList{QStringLiteral("theorem"), QStringLiteral("proof"),
                                           QStringLiteral("lemma"), QStringLiteral("corollary")}));
    const TheoremHelper theorem = setup.helpers.at(QStringLiteral("theorem"));
    EXPECT_TRUE(theorem.before.isEmpty());
    EXPECT_TRUE(theorem.kind.isEmpty()) << "a theorem's name is not its kind";
    EXPECT_FALSE(theorem.referable) << "a block: no number to refer to";
    EXPECT_EQ(theorem.named, QStringLiteral("name")) << "its own name, for Tab to go to";
    const TheoremHelper lemma = setup.helpers.at(QStringLiteral("lemma"));
    EXPECT_EQ(lemma.before, QStringList{QStringLiteral("title")});
    EXPECT_TRUE(lemma.referable);
    const TheoremHelper corollary = setup.helpers.at(QStringLiteral("corollary"));
    EXPECT_EQ(corollary.kind, QStringLiteral("kind"));
    EXPECT_FALSE(corollary.capitalKind);
    EXPECT_TRUE(corollary.before.isEmpty()) << "named parameters are not before the statement";
    EXPECT_TRUE(corollary.named.isEmpty()) << "a fill is not a name";
    EXPECT_TRUE(setup.helpers.at(QStringLiteral("proof")).named.isEmpty());
}

// Packages' theorems (an alias, an import) are called plainly and can be referred to.
TEST(ArticleSetup, PackagesTheoremsHaveNoHelperReading) {
    const ArticleSetup setup = articleSetup(
        {{QStringLiteral("main.typ"),
          QStringLiteral("#import \"@preview/ctheorems:1.1.3\": *\n"
                         "#let theorem = thmbox(\"theorem\", \"Theorem\")\n"
                         "#import \"defs.typ\": lemma\n")}});
    EXPECT_EQ(setup.theorems.size(), 2);
    EXPECT_TRUE(setup.helpers.empty());
}
