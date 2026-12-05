#include "text/ai_calls.hpp"
#include "text/conflicts.hpp"
#include "text/edit_map.hpp"
#include "text/line_diff.hpp"
#include "text/outline.hpp"
#include "text/search.hpp"
#include "text/stray_dollar.hpp"
#include "text/unknown_names.hpp"

#include <gtest/gtest.h>

using namespace typstuff::text;
using Kind = DiffLine::Kind;

namespace {

// Typst files are the document's (the multi-file outline's isSource).
bool isTypst(const QString &path) { return path.endsWith(QStringLiteral(".typ")); }

QString apply(const std::vector<DiffLine> &lines, bool after) {
    QString out;
    for (const DiffLine &line : lines)
        if (line.kind == Kind::Same ||
            (after ? line.kind == Kind::Added : line.kind == Kind::Removed))
            out += line.text + QLatin1Char('\n');
    return out;
}

} // namespace

TEST(AiCalls, FindsQuestionsAndConversations) {
    const QString text = QStringLiteral("A #ai[ask [this] here] b #ai([q], [the *answer*]) "
                                        "c\n#ai-conversation([Why?], [Because.])\n"
                                        "\\#ai[not one] #ai-question[no longer one] #ai[unclosed");
    const std::vector<AiCall> calls = aiCalls(text);
    ASSERT_EQ(calls.size(), 3U);
    EXPECT_EQ(calls[0].kind, AiCall::Kind::Question);
    EXPECT_EQ(calls[0].parts, QStringList{QStringLiteral("ask [this] here")});
    EXPECT_EQ(text.mid(calls[0].start, calls[0].end - calls[0].start),
              QStringLiteral("#ai[ask [this] here]"));
    EXPECT_EQ(calls[1].parts, (QStringList{QStringLiteral("q"), QStringLiteral("the *answer*")}));
    EXPECT_EQ(calls[2].kind, AiCall::Kind::Conversation);
    EXPECT_EQ(calls[2].parts.size(), 2);
}

TEST(AiCalls, WritesCallsBack) {
    EXPECT_EQ(aiCallText(AiCall::Kind::Question, {QStringLiteral("x")}), QStringLiteral("#ai[x]"));
    EXPECT_EQ(aiCallText(AiCall::Kind::Question, {QStringLiteral("x"), QStringLiteral("y")}),
              QStringLiteral("#ai([x], [y])"));
    const QString conversation =
        aiCallText(AiCall::Kind::Conversation, {QStringLiteral("q"), QStringLiteral("a")});
    EXPECT_EQ(conversation, QStringLiteral("#ai-conversation([q], [a])"));
    EXPECT_EQ(aiCalls(conversation).front().kind, AiCall::Kind::Conversation);
}

TEST(AiCalls, TypedTextIsMadeSafeBetweenTheBrackets) {
    EXPECT_EQ(aiPartText(QStringLiteral("a *b* [c] #link(\"x\")[y]")),
              QStringLiteral("a *b* [c] #link(\"x\")[y]")); // balanced: as it is
    EXPECT_EQ(aiPartText(QStringLiteral("a] [b")), QStringLiteral("a\\] \\[b"));
    EXPECT_EQ(aiPartText(QStringLiteral("end\\")), QStringLiteral("end\\\\"));
    EXPECT_EQ(aiPartText(QStringLiteral("kept \\] escaped")), QStringLiteral("kept \\] escaped"));
    const QString call =
        aiCallText(AiCall::Kind::Question, {aiPartText(QStringLiteral("x]y[z\\"))});
    ASSERT_EQ(aiCalls(call + QStringLiteral(" after")).size(), 1U);
    EXPECT_EQ(aiCalls(call).front().end, call.size());
}

TEST(EditMap, PositionsAfterTypingMapToTheTextBefore) {
    const QString before = QStringLiteral("End.\n\nNext");
    const QString after = QStringLiteral("End. more\n\nNext");
    EXPECT_EQ(positionBefore(before, after, 2), 2);   // before the edit: as it was
    EXPECT_EQ(positionBefore(before, after, 9), 4);   // right after what was typed: its start
    EXPECT_EQ(positionBefore(before, after, 11), 6);  // after the edit: moved back
    EXPECT_EQ(positionBefore(before, after, 7), 4);   // inside what was typed: the old end
}

TEST(EditMap, PositionsOnOldPagesMapToTheTextNow) {
    const QString before = QStringLiteral("End.\n\nNext");
    const QString after = QStringLiteral("End. more\n\nNext");
    EXPECT_EQ(positionAfter(before, after, 2), 2);  // before the edit
    EXPECT_EQ(positionAfter(before, after, 4), 4);  // at the edit: before what was typed
    EXPECT_EQ(positionAfter(before, after, 6), 11); // after it: moved on by what was typed
    EXPECT_EQ(positionAfter(QStringLiteral("abcdef"), QStringLiteral("abXef"), 3), 3); // inside: the new end
    EXPECT_EQ(changedStretch(before, after), (Stretch{4, 4, 9}));
    EXPECT_EQ(changedStretch(before, before), (Stretch{10, 10, 10}));
}

TEST(EditMap, InsertionsMapBothWaysAndCanBeTakenOut) {
    // "a<b c" with "[" inserted before 1 and "]" before 3: "a[<b] c".
    const std::vector<Inserted> inserted{{1, 1}, {3, 1}};
    const QString copy = QStringLiteral("a[<b] c");
    EXPECT_EQ(withoutInsertions(copy, inserted), QStringLiteral("a<b c"));
    EXPECT_EQ(inCopy(inserted, 0), 0);
    EXPECT_EQ(inCopy(inserted, 1), 2); // "<", after "["
    EXPECT_EQ(inCopy(inserted, 4), 6); // "c"
    EXPECT_EQ(inReal(inserted, 2), 1);
    EXPECT_EQ(inReal(inserted, 1), 1); // in "[": where it was inserted
    EXPECT_EQ(inReal(inserted, 6), 4);
    EXPECT_EQ(inReal({}, 5), 5);
}

TEST(EditMap, DeletionsSameTextAndOutOfRange) {
    const QString before = QStringLiteral("abcdef");
    const QString after = QStringLiteral("abef");
    EXPECT_EQ(positionBefore(before, after, 2), 2);
    EXPECT_EQ(positionBefore(before, after, 3), 5);
    EXPECT_EQ(positionBefore(before, before, 4), 4);
    EXPECT_EQ(positionBefore(before, after, 99), 6); // clamped to the end
    EXPECT_EQ(positionBefore(QStringLiteral("aa"), QStringLiteral("aaa"), 3), 2);
}

TEST(LineDiff, RebuildsBothSidesWithLineNumbers) {
    const QString a = QStringLiteral("one\ntwo\nthree\nfour\n");
    const QString b = QStringLiteral("zero\none\nTWO\nthree\n");
    const auto lines = diffLines(a, b);
    EXPECT_EQ(apply(lines, false), a);
    EXPECT_EQ(apply(lines, true), b);
    const DiffCounts counts = countChanges(a, b);
    EXPECT_EQ(counts.added, 2);
    EXPECT_EQ(counts.removed, 2);
    for (const DiffLine &line : lines) {
        if (line.kind != Kind::Added) {
            EXPECT_EQ(splitLines(a)[line.oldLine - 1], line.text);
        }
        if (line.kind != Kind::Removed) {
            EXPECT_EQ(splitLines(b)[line.newLine - 1], line.text);
        }
    }
}

TEST(LineDiff, HandlesEmptySidesAndContext) {
    EXPECT_EQ(diffLines({}, QStringLiteral("a\nb\n")).size(), 2U);
    EXPECT_EQ(diffLines(QStringLiteral("a\n"), {}).front().kind, Kind::Removed);
    EXPECT_TRUE(diffLines(QStringLiteral("x\n"), QStringLiteral("x\n")).front().kind == Kind::Same);
    QString many;
    for (int i = 0; i < 20; ++i)
        many += QString::number(i) + QLatin1Char('\n');
    QString changed = many;
    changed.replace(QStringLiteral("\n10\n"), QStringLiteral("\nten\n"));
    EXPECT_EQ(withContext(diffLines(many, changed), 2).size(), 6U);
}

TEST(Conflicts, FindsBlocksAndResolves) {
    const QString text =
        QStringLiteral("a\n<<<<<<< This session (Ana)\nours\n=======\ntheirs\n>>>>>>> origin/main "
                       "(Bruno, 11:40)\nb\n");
    const auto conflicts = findConflicts(text);
    ASSERT_EQ(conflicts.size(), 1U);
    const Conflict &c = conflicts.front();
    EXPECT_EQ(c.oursLabel, QStringLiteral("This session (Ana)"));
    EXPECT_EQ(c.theirsLabel, QStringLiteral("origin/main (Bruno, 11:40)"));
    EXPECT_EQ(c.line, 2);
    EXPECT_EQ(text.left(c.start) + resolved(c, Resolution::Both) + text.mid(c.end),
              QStringLiteral("a\nours\ntheirs\nb\n"));
    EXPECT_EQ(resolved(c, Resolution::Theirs), QStringLiteral("theirs\n"));
    EXPECT_TRUE(findConflicts(QStringLiteral("<<<<<<< unfinished\nx\n")).empty());
}

TEST(Outline, HeadingsFiguresLabelsAndSections) {
    const QString text =
        QStringLiteral("= Intro <intro>\nText\n```\n= not a heading\n```\n// = nor this\n== A "
                       "tensor network\n#figure(image(\"w.png\"), caption: [Wires]) <fig:wires>\n");
    const auto entries = outlineOf(QStringLiteral("main.typ"), text);
    ASSERT_EQ(entries.size(), 5U);
    EXPECT_EQ(entries[0].text, QStringLiteral("Intro"));
    EXPECT_EQ(entries[1].kind, OutlineEntry::Kind::Label);
    EXPECT_EQ(entries[2].level, 2);
    EXPECT_EQ(entries[2].line, 7);
    EXPECT_EQ(entries[3].kind, OutlineEntry::Kind::Figure);
    EXPECT_EQ(entries[3].text, QStringLiteral("Wires"));
    EXPECT_EQ(entries[4].text, QStringLiteral("fig:wires"));
    EXPECT_EQ(
        sectionAt(entries, QStringLiteral("main.typ"), text.indexOf(QStringLiteral("#figure"))), 2);
    EXPECT_EQ(sectionAt(entries, QStringLiteral("other.typ"), 0), -1);
}

TEST(Outline, ArrowsInMathAreNotLabels) {
    const auto entries = outlineOf(QStringLiteral("main.typ"),
                                   QStringLiteral("For $a <-> b$ and $x <=> y$ see <real>.\n"));
    ASSERT_EQ(entries.size(), 1U);
    EXPECT_EQ(entries[0].text, QStringLiteral("real"));
}

TEST(Outline, LabelsPassedToFunctionsAreNotEntries) {
    const QString text = QStringLiteral(
        "See #link(<lemma>)[A.1] and #ref(<lemma>), query(heading, <x>), (key: <y>).\n"
        "#strong[Lemma A.1] <lemma>\n$ x $ <eq>\n");
    const auto entries = outlineOf(QStringLiteral("main.typ"), text);
    ASSERT_EQ(entries.size(), 2U);
    EXPECT_EQ(entries[0].text, QStringLiteral("lemma"));
    EXPECT_EQ(entries[0].line, 2);
    EXPECT_EQ(entries[1].text, QStringLiteral("eq"));
}

TEST(Outline, HeadingsWrittenAsCalls) {
    const QString text =
        QStringLiteral("#heading(level: 2, numbering: none)[1.1#h(0.8em)Results] <res>\n"
                       "#heading[Plain]\n#headings(x)[not one]\n// #heading[nor this]\n");
    const auto entries = outlineOf(QStringLiteral("main.typ"), text);
    ASSERT_EQ(entries.size(), 3U);
    EXPECT_EQ(entries[0].kind, OutlineEntry::Kind::Heading);
    EXPECT_EQ(entries[0].level, 2);
    EXPECT_EQ(entries[0].text, QStringLiteral("1.1 Results"));
    EXPECT_EQ(entries[1].text, QStringLiteral("res"));
    EXPECT_EQ(entries[2].level, 1);
    EXPECT_EQ(entries[2].text, QStringLiteral("Plain"));
}

// Slides made by calls (as slide packages do) are the outline's sections.
TEST(Outline, SlidesMadeByCalls) {
    const QString text =
        QStringLiteral("#front-slide(\n  title: [The Christology \\ of #ACZ],\n  subtitle: [],\n)\n"
                       "#title-slide()[Part 1 \\ \"Before\"]\n"
                       "#slide(title:[What is a #ACZ bound?],)[\n- point\n]\n"
                       "#slide[\nNo title here.\n]\n#sliders(x)\n// #slide(title: [not this])\n"
                       "#slide(title: [Again _here_])[a]\n#slide(title: [Again "
                       "_here_])[b]\n#slide(title: [Again here])[c]\n");
    const auto entries = outlineOf(QStringLiteral("main.typ"), text);
    ASSERT_EQ(entries.size(), 7U);
    EXPECT_EQ(entries[0].kind, OutlineEntry::Kind::Heading);
    EXPECT_EQ(entries[0].level, 1);
    EXPECT_EQ(entries[0].text, QStringLiteral("The Christology of ACZ"));
    // The steps of an animation written out as slides of one title: numbered, with their words.
    EXPECT_EQ(entries[4].text, QStringLiteral("Again here (1/3)"));
    EXPECT_EQ(entries[5].text, QStringLiteral("Again here (2/3)"));
    EXPECT_EQ(entries[6].text, QStringLiteral("Again here (3/3)"));
    EXPECT_EQ(entries[5].detail, QStringLiteral("b"));
    EXPECT_TRUE(entries[5].slide);
    EXPECT_EQ(entries[1].level, 1);
    EXPECT_EQ(entries[1].text, QStringLiteral("Part 1 Before"));
    EXPECT_EQ(entries[2].level, 2);
    EXPECT_EQ(entries[2].text, QStringLiteral("What is a ACZ bound?"));
    EXPECT_EQ(entries[2].line, 6);
    EXPECT_EQ(entries[3].text, QStringLiteral("Untitled slide"));
    EXPECT_TRUE(entries[2].detail.isEmpty()) << "a title of its own needs no words";
}

// A slide whose title is empty (as a new slide's is) is named, not an empty row.
TEST(Outline, EmptySlideTitleIsUntitled) {
    const auto entries = outlineOf(QStringLiteral("main.typ"),
                                   QStringLiteral("#slide(title: [])[\n- point\n]\n"
                                                  "#slide(title: [ _ ])[b]\n#slide(title: [Named])[c]\n"));
    ASSERT_EQ(entries.size(), 3U);
    EXPECT_EQ(entries[0].text, QStringLiteral("Untitled slide (1/2)"));
    EXPECT_EQ(entries[1].text, QStringLiteral("Untitled slide (2/2)"));
    EXPECT_EQ(entries[1].detail, QStringLiteral("b"));
    EXPECT_EQ(entries[2].text, QStringLiteral("Named"));
}

// Repeated titles keep the first words of each body, code and markup taken away; a heading
// between them starts another run.
TEST(Outline, RepeatedSlidesShowTheirFirstWords) {
    const QString text = QStringLiteral(
        "#slide(title: [Steps])[\n- *One* point #pause\n- two $x$ three four five six\n]\n"
        "#slide(title: [Steps])[\n#uncover(\"2-\")[Later] words\n]\n"
        "= Steps\n#slide(title: [Steps])[c]\n");
    const auto entries = outlineOf(QStringLiteral("main.typ"), text);
    ASSERT_EQ(entries.size(), 4U);
    EXPECT_EQ(entries[0].text, QStringLiteral("Steps (1/2)"));
    EXPECT_EQ(entries[0].detail, QStringLiteral("One point two x three…"));
    EXPECT_EQ(entries[1].detail, QStringLiteral("Later words"));
    EXPECT_FALSE(entries[2].slide);
    EXPECT_EQ(entries[3].text, QStringLiteral("Steps")) << "after a heading, a slide of its own";
    EXPECT_TRUE(entries[3].detail.isEmpty());
}

// A file applying a template to itself is a document of its own: left out of the main
// document's outline; a file nothing includes but that is not one is listed after it.
TEST(Outline, SeparateDocumentsAreLeftOut) {
    const std::map<QString, QString> texts{
        {QStringLiteral("main.typ"), QStringLiteral("#show: tpl.with(a: 1)\n= Main\n")},
        {QStringLiteral("example.typ"),
         QStringLiteral("#import \"x\": *\n#show: other.with()\n= Example\n")},
        {QStringLiteral("notes.typ"), QStringLiteral("#show heading: set text(red)\n= Notes\n")}};
    const auto entries = outlineOf(texts, QStringLiteral("main.typ"), isTypst);
    ASSERT_EQ(entries.size(), 2U);
    EXPECT_EQ(entries[0].text, QStringLiteral("Main"));
    EXPECT_EQ(entries[1].text, QStringLiteral("Notes"));
}

TEST(Outline, SearchFindsLinesCaseInsensitively) {
    const auto hits =
        search({{QStringLiteral("a.typ"),
                 QStringLiteral("Tensor one tensor\nno\n  a tensor two\n") +
                     QStringLiteral("a long line before the word we look for: tensor")}},
               QStringLiteral("TENSOR"));
    ASSERT_EQ(hits.size(), 3U); // one per line
    EXPECT_EQ(hits[0].line, 1);
    EXPECT_EQ(hits[1].line, 3);
    EXPECT_EQ(hits[1].preview, QStringLiteral("a tensor two"));
    EXPECT_EQ(hits[1].matchStart, 2);
    EXPECT_TRUE(hits[2].preview.startsWith(QStringLiteral("…")));
    EXPECT_EQ(hits[2].preview.mid(hits[2].matchStart, 6), QStringLiteral("tensor"));
    EXPECT_TRUE(search({}, QStringLiteral("  ")).empty());
}

TEST(Outline, SearchListsTheCurrentFileFirst) {
    const std::map<QString, QString> texts{{QStringLiteral("a.typ"), QStringLiteral("x\nx")},
                                           {QStringLiteral("b.typ"), QStringLiteral("x")},
                                           {QStringLiteral("c.typ"), QStringLiteral("x")}};
    const auto hits = search(texts, QStringLiteral("x"), 200, QStringLiteral("c.typ"));
    ASSERT_EQ(hits.size(), 4U);
    EXPECT_EQ(hits[0].path, QStringLiteral("c.typ"));
    EXPECT_EQ(hits[1].path, QStringLiteral("a.typ"));
    EXPECT_EQ(hits[3].path, QStringLiteral("b.typ"));
    // The limit keeps the current file's matches.
    const auto two = search(texts, QStringLiteral("x"), 1, QStringLiteral("b.typ"));
    ASSERT_EQ(two.size(), 1U);
    EXPECT_EQ(two[0].path, QStringLiteral("b.typ"));
    // Without a current file (or one that is not there): by path.
    EXPECT_EQ(search(texts, QStringLiteral("x"), 200, QStringLiteral("none.typ"))[0].path,
              QStringLiteral("a.typ"));
}

TEST(UnknownNames, SaysWhichOtherFileDefinesTheName) {
    const std::map<QString, QString> texts{
        {QStringLiteral("main.typ"),
         QStringLiteral("#let theorem(title: none, body) = block(body)\n#include \"ch.typ\"\n")},
        {QStringLiteral("ch.typ"), QStringLiteral("#theorem[Hi]\n")}};
    const QString hint = unknownNameHint(texts, QStringLiteral("ch.typ"),
                                         QStringLiteral("unknown variable: theorem"));
    EXPECT_TRUE(hint.contains(QStringLiteral("`theorem` is defined in main.typ"))) << hint.toStdString();
    EXPECT_TRUE(hint.contains(QStringLiteral("#import"))) << hint.toStdString();
}

TEST(UnknownNames, NothingWhenNoOtherFileDefinesIt) {
    const std::map<QString, QString> texts{
        {QStringLiteral("main.typ"), QStringLiteral("#let theorems = 1\n#let x = theorem\n")},
        {QStringLiteral("ch.typ"), QStringLiteral("#let theorem = 2\n")}};
    // A longer name is not it, and the file's own definition is not "elsewhere".
    EXPECT_EQ(unknownNameHint(texts, QStringLiteral("ch.typ"), QStringLiteral("unknown variable: theorem")),
              QString());
    EXPECT_EQ(unknownNameHint(texts, QStringLiteral("main.typ"), QStringLiteral("unknown variable: nope")),
              QString());
    EXPECT_EQ(unknownNameHint(texts, QStringLiteral("main.typ"), QStringLiteral("expected expression")),
              QString());
}

TEST(Outline, IncludedFilesWhereTheirIncludeIs) {
    const std::map<QString, QString> texts{
        {QStringLiteral("main.typ"),
         QStringLiteral("= Intro\n#include \"ch/a.typ\"\n= Middle\n#include \"b.typ\"\n= End\n")},
        {QStringLiteral("b.typ"), QStringLiteral("= Bee\n")},
        {QStringLiteral("ch/a.typ"), QStringLiteral("= Ay\n#include \"/b.typ\"\n")},
        {QStringLiteral("loose.typ"), QStringLiteral("= Loose\n#include \"loose.typ\"\n")}};
    QStringList titles;
    for (const OutlineEntry &e : outlineOf(texts, QStringLiteral("main.typ"), isTypst))
        titles << e.text;
    // b.typ once (where it is first included), loose.typ (included by nothing) at the end, its
    // include of itself not followed.
    EXPECT_EQ(titles, QStringList({QStringLiteral("Intro"), QStringLiteral("Ay"), QStringLiteral("Bee"),
                                   QStringLiteral("Middle"), QStringLiteral("End"), QStringLiteral("Loose")}))
        << titles.join(QLatin1Char('|')).toStdString();
}

TEST(Outline, FigureCaptionOnALaterLine) {
    const auto entries = outlineOf(QStringLiteral("m.typ"),
                                   QStringLiteral("#figure(\n  table(columns: 1, [a]),\n  caption: [Small\n  table],\n)\n"
                                                  "#figure(image(\"x.png\"))\n"));
    ASSERT_EQ(entries.size(), 2U);
    EXPECT_EQ(entries[0].text, QStringLiteral("Small table"));
    EXPECT_EQ(entries[1].text, QStringLiteral("Figure")) << "not the caption of another figure";
}

// A caption's markup is not shown: its math as source, its emphasis and calls as their text.
TEST(Outline, FigureCaptionsArePlainText) {
    const auto entries = outlineOf(
        QStringLiteral("m.typ"),
        QStringLiteral("#figure(x, caption: [The cycle $C_8$; *all* of #emph[it] #h(1em)\\$5])\n"));
    ASSERT_EQ(entries.size(), 1U);
    EXPECT_EQ(entries[0].text, QStringLiteral("The cycle C_8; all of it $5"));
}

// A theorem made as a figure (Insert's when the project has no function for it) is named by
// its supplement, else its kind; a supplement inside the figure's body is not its own.
TEST(Outline, TheoremFiguresAreNamedByTheirKind) {
    const auto entries = outlineOf(
        QStringLiteral("m.typ"),
        QStringLiteral("#figure(kind: \"lemma\", supplement: [Lemma], block[*Lemma 1.* x]) <lem:1>\n"
                       "#figure(kind: \"claim\", block[y])\n"
                       "#figure(\n  block[#figure(kind: \"x\", supplement: [Inner], [z])],\n)\n"));
    std::vector<QString> figures;
    for (const auto &e : entries)
        if (e.kind == OutlineEntry::Kind::Figure)
            figures.push_back(e.text);
    ASSERT_EQ(figures.size(), 4U);
    EXPECT_EQ(figures[0], QStringLiteral("Lemma"));
    EXPECT_EQ(figures[1], QStringLiteral("Claim"));
    EXPECT_EQ(figures[2], QStringLiteral("Figure")) << "its own line says nothing of a kind";
}

TEST(StrayDollar, FindsTheOddParagraphBeforeTheReportedDollar) {
    // The `$` before "y" pairs with the one before "z": Typst reports the last `$`.
    const QString text = QStringLiteral("First $x$ and $y here.\n\nSecond $z$ paragraph.\n");
    const qsizetype reported = text.lastIndexOf(QLatin1Char('$'));
    EXPECT_EQ(strayDollar(text, reported), text.indexOf(QStringLiteral("$y")));
}

TEST(StrayDollar, LeavesEscapesRawAndCommentsOut) {
    const QString text = QStringLiteral("Costs \\$5, `$` // a $ here\n\nOne $x$ and $y\n");
    EXPECT_EQ(strayDollar(text, text.lastIndexOf(QLatin1Char('$'))), std::nullopt);
}

TEST(StrayDollar, NothingWhenTheReportedParagraphHoldsIt) {
    const QString text = QStringLiteral("Even $a$ here.\n\nThen $b here.\n");
    EXPECT_EQ(strayDollar(text, text.lastIndexOf(QLatin1Char('$'))), std::nullopt);
    EXPECT_EQ(strayDollar(QString(), 0), std::nullopt);
}
