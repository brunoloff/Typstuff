// A new project's starter: written into an empty folder, refused where files are.
#include "project/starter.hpp"

#include <QFile>
#include <QTemporaryDir>

#include <gtest/gtest.h>

using namespace typstuff;

TEST(Starter, AnArticleIsWrittenIntoANewFolder) {
    QTemporaryDir folder;
    const QString inside = folder.filePath(QStringLiteral("paper"));
    EXPECT_EQ(project::writeStarter(inside, QStringLiteral("latex-article")), QString());
    QFile main(inside + QStringLiteral("/main.tex"));
    ASSERT_TRUE(main.open(QIODevice::ReadOnly));
    const QString text = QString::fromUtf8(main.readAll());
    EXPECT_TRUE(text.startsWith(QStringLiteral("\\documentclass[11pt]{article}")));
    EXPECT_TRUE(text.contains(QStringLiteral("\\end{document}")));
    EXPECT_EQ(project::starterFor(QStringLiteral("typst")).file, QStringLiteral("main.typ"));
}

TEST(Starter, AFolderWithFilesOrAnUnknownKindIsRefused) {
    QTemporaryDir folder;
    EXPECT_EQ(project::writeStarter(folder.path(), QStringLiteral("typst")), QString());
    EXPECT_FALSE(project::writeStarter(folder.path(), QStringLiteral("typst")).isEmpty());
    QTemporaryDir empty;
    EXPECT_FALSE(project::writeStarter(empty.path(), QStringLiteral("novel")).isEmpty());
    EXPECT_TRUE(project::starterFor(QStringLiteral("novel")).file.isEmpty());
}
