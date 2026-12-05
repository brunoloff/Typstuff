#include "ui/language_map.hpp"

#include <gtest/gtest.h>

using namespace typstuff;

TEST(LanguageMap, SaysWhatQmlReadsOfALanguage) {
    const QVariantMap typst = ui::languageMap(language::typstLanguage());
    EXPECT_EQ(typst.value(QStringLiteral("id")).toString(), QStringLiteral("typst"));
    EXPECT_EQ(typst.value(QStringLiteral("extension")).toString(), QStringLiteral("typ"));
    EXPECT_EQ(typst.value(QStringLiteral("commentMarker")).toString(), QStringLiteral("//"));
    EXPECT_EQ(typst.value(QStringLiteral("completionTriggers")).toString(), QStringLiteral("#@"));
    EXPECT_TRUE(typst.value(QStringLiteral("formatBar")).toBool());
    EXPECT_TRUE(typst.value(QStringLiteral("sectionMoves")).toBool());
    EXPECT_FALSE(typst.contains(QStringLiteral("completion"))); // no engine given
    const QVariantMap plain = ui::languageMap(language::plainLanguage());
    EXPECT_FALSE(plain.value(QStringLiteral("formatBar")).toBool());
    EXPECT_FALSE(plain.value(QStringLiteral("slides")).toBool());
}

TEST(LanguageMap, AddsTheEnginesCapabilities) {
    const QVariantMap none =
        ui::languageMap(language::plainLanguage(), project::capabilitiesOf(project::Backend::None));
    EXPECT_FALSE(none.value(QStringLiteral("completion")).toBool());
    EXPECT_FALSE(none.value(QStringLiteral("jumpFromClick")).toBool());
    const QVariantMap typst = ui::languageMap(language::typstLanguage(),
                                              project::capabilitiesOf(project::Backend::Typst));
    EXPECT_TRUE(typst.value(QStringLiteral("definitions")).toBool());
    EXPECT_TRUE(typst.value(QStringLiteral("labelReadings")).toBool());
}

TEST(LanguageMap, LaTeXHasItsMarksAndTheEditorsAnswers) {
    const QVariantMap latex = ui::languageMap(language::latexLanguage(),
                                              project::capabilitiesOf(project::Backend::LaTeX));
    EXPECT_EQ(latex.value(QStringLiteral("commentMarker")).toString(), QStringLiteral("%"));
    EXPECT_EQ(latex.value(QStringLiteral("extension")).toString(), QStringLiteral("tex"));
    EXPECT_FALSE(latex.value(QStringLiteral("formatBar")).toBool());
    EXPECT_TRUE(latex.value(QStringLiteral("completion")).toBool());
    EXPECT_TRUE(latex.value(QStringLiteral("sectionMoves")).toBool());
    EXPECT_FALSE(latex.value(QStringLiteral("jumpFromClick")).toBool());
}
