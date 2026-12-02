#include "ui/file_undo.hpp"

#include <QTextCursor>
#include <QTextDocument>

#include <gtest/gtest.h>

using peertype::ui::FileUndo;
using peertype::ui::plainText;

namespace {

// Types `text` at `position` as its own undo step.
void typeAt(QTextDocument &document, int position, const QString &text) {
    document.setModified(false);
    QTextCursor cursor(&document);
    cursor.setPosition(position);
    cursor.insertText(text);
}

} // namespace

// Leaving a file and coming back to it as it was: its undo steps come back, one by one.
TEST(FileUndo, StepsComeBackWithTheFile) {
    QTextDocument document;
    document.setPlainText(QStringLiteral("one\ntwo"));
    document.clearUndoRedoStacks();
    typeAt(document, 3, QStringLiteral(" 1"));
    typeAt(document, 9, QStringLiteral(" 2"));
    const QString edited = plainText(&document);
    ASSERT_EQ(edited, QStringLiteral("one 1\ntwo 2"));

    FileUndo undo;
    undo.keep(QStringLiteral("a.typ"), &document);
    ASSERT_TRUE(undo.load(QStringLiteral("b.typ"), &document, QStringLiteral("other")) == false);
    EXPECT_FALSE(document.isUndoAvailable()) << "another file: no steps";

    EXPECT_TRUE(undo.load(QStringLiteral("a.typ"), &document, edited));
    EXPECT_EQ(plainText(&document), edited);
    document.undo();
    EXPECT_EQ(plainText(&document), QStringLiteral("one 1\ntwo"));
    document.undo();
    EXPECT_EQ(plainText(&document), QStringLiteral("one\ntwo"));
    EXPECT_FALSE(document.isUndoAvailable());
    document.redo();
    EXPECT_EQ(plainText(&document), QStringLiteral("one 1\ntwo"));
}

// The file changed while away (a peer's edit): it loads as it is now, with no steps.
TEST(FileUndo, AChangedFileLoadsWithoutSteps) {
    QTextDocument document;
    document.setPlainText(QStringLiteral("text"));
    document.clearUndoRedoStacks();
    typeAt(document, 4, QStringLiteral("!"));
    FileUndo undo;
    undo.keep(QStringLiteral("a.typ"), &document);
    EXPECT_FALSE(undo.load(QStringLiteral("a.typ"), &document, QStringLiteral("text! and more")));
    EXPECT_EQ(plainText(&document), QStringLiteral("text! and more"));
    EXPECT_FALSE(document.isUndoAvailable());
}

// A replace made in a file not shown is a step to undo once it is shown, after its own steps.
TEST(FileUndo, ARecordedEditIsOneMoreStep) {
    QTextDocument document;
    document.setPlainText(QStringLiteral("phi"));
    document.clearUndoRedoStacks();
    typeAt(document, 3, QStringLiteral(" and phi"));
    FileUndo undo;
    undo.keep(QStringLiteral("a.typ"), &document);
    undo.record(QStringLiteral("a.typ"), QStringLiteral("phi and phi"),
                QStringLiteral("psi and psi"));
    undo.record(QStringLiteral("b.typ"), QStringLiteral("phi"), QStringLiteral("psi"));

    ASSERT_TRUE(undo.load(QStringLiteral("a.typ"), &document, QStringLiteral("psi and psi")));
    document.undo();
    EXPECT_EQ(plainText(&document), QStringLiteral("phi and phi")) << "the replace first";
    document.undo();
    EXPECT_EQ(plainText(&document), QStringLiteral("phi"));
    // A file with no steps before: the replace alone.
    ASSERT_TRUE(undo.load(QStringLiteral("b.typ"), &document, QStringLiteral("psi")));
    document.undo();
    EXPECT_EQ(plainText(&document), QStringLiteral("phi"));
    EXPECT_FALSE(document.isUndoAvailable());
}

// Steps that do not lead to the text replaced in (the file changed between) are dropped.
TEST(FileUndo, ARecordedEditOnAChangedFileStartsAfresh) {
    QTextDocument document;
    document.setPlainText(QStringLiteral("a"));
    document.clearUndoRedoStacks();
    typeAt(document, 1, QStringLiteral("b"));
    FileUndo undo;
    undo.keep(QStringLiteral("a.typ"), &document);
    undo.record(QStringLiteral("a.typ"), QStringLiteral("ab and more"),
                QStringLiteral("xb and more"));
    ASSERT_TRUE(undo.load(QStringLiteral("a.typ"), &document, QStringLiteral("xb and more")));
    document.undo();
    EXPECT_EQ(plainText(&document), QStringLiteral("ab and more"));
    EXPECT_FALSE(document.isUndoAvailable()) << "the steps before it went";
}

// No more than maxSteps are kept: the oldest go into the text undone to.
TEST(FileUndo, RecordedStepsAreCapped) {
    FileUndo undo;
    QString text;
    for (std::size_t i = 0; i < FileUndo::maxSteps + 5; ++i) {
        undo.record(QStringLiteral("a.typ"), text, text + QLatin1Char('x'));
        text += QLatin1Char('x');
    }
    undo.record(QStringLiteral("a.typ"), text, text); // no change: no step
    QTextDocument document;
    ASSERT_TRUE(undo.load(QStringLiteral("a.typ"), &document, text));
    std::size_t steps = 0;
    while (document.isUndoAvailable()) {
        document.undo();
        ++steps;
    }
    EXPECT_EQ(steps, FileUndo::maxSteps);
    EXPECT_EQ(plainText(&document), QString(5, QLatin1Char('x')));
}
