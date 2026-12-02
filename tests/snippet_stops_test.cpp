#include "ui/snippet_stops.hpp"

#include <QTextCursor>
#include <QTextDocument>

#include <gtest/gtest.h>

using peertype::ui::SnippetStops;

namespace {

QVariantMap stop(int start, int end) {
    return {{QStringLiteral("start"), start}, {QStringLiteral("end"), end}};
}

void typeAt(QTextDocument &document, int position, const QString &text) {
    QTextCursor cursor(&document);
    cursor.setPosition(position);
    cursor.insertText(text);
}

} // namespace

// The stops follow the text typed before them (the title), one Tab at a time, then none.
TEST(SnippetStops, StopsFollowTheTextTypedBeforeThem) {
    QTextDocument document;
    document.setPlainText(QStringLiteral("x #slide(title: [])[\n- First\n- Second\n] y"));
    SnippetStops stops;
    stops.setTextDocument(&document);
    // The title at 17 is where the cursor goes first; then "First" (23–28), "Second" (31–37).
    stops.set({stop(23, 28), stop(31, 37)}, 2, 39);
    ASSERT_EQ(stops.count(), 2);
    typeAt(document, 17, QStringLiteral("Hello"));
    const QVariantMap first = stops.next(22);
    EXPECT_EQ(first.value(QStringLiteral("start")).toInt(), 28);
    EXPECT_EQ(first.value(QStringLiteral("end")).toInt(), 33);
    typeAt(document, 28, QStringLiteral("One")); // over nothing: "OneFirst" before Second
    const QVariantMap second = stops.next(31);
    EXPECT_EQ(document.toPlainText().mid(second.value(QStringLiteral("start")).toInt(), 6),
              QStringLiteral("Second"));
    EXPECT_EQ(stops.count(), 0);
    EXPECT_TRUE(stops.next(40).isEmpty()) << "after the last, Tab is Tab again";
}

// The cursor gone out of the snippet: the stops go, and Tab is Tab.
TEST(SnippetStops, LeavingTheSnippetDropsThem) {
    QTextDocument document;
    document.setPlainText(QStringLiteral("abc [x] [y] def"));
    SnippetStops stops;
    stops.setTextDocument(&document);
    stops.set({stop(9, 10)}, 4, 11);
    EXPECT_TRUE(stops.next(13).isEmpty());
    EXPECT_EQ(stops.count(), 0);
    stops.set({stop(9, 10)}, 4, 11);
    EXPECT_EQ(stops.next(4).value(QStringLiteral("start")).toInt(), 9) << "at its start: inside";
}

// A stop outside its snippet is a caller's mistake: none are kept.
TEST(SnippetStops, AStopOutsideTheSnippetIsRefused) {
    QTextDocument document;
    document.setPlainText(QStringLiteral("abcdef"));
    SnippetStops stops;
    stops.setTextDocument(&document);
    stops.set({stop(1, 2), stop(5, 6)}, 0, 3);
    EXPECT_EQ(stops.count(), 0);
}
