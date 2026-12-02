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
