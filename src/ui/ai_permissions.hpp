#pragma once

#include <QJsonObject>
#include <QString>

namespace typstuff::ui {

// What the agent asks to do, in a few words for the person who allows or denies it (docs/ai.md,
// "Permissions"): from Claude Code's tool name and its input ("Read ../paper/01.intro.tex",
// "Run: latexmk paper.tex"). Paths inside the project folder are relative to it, others start
// at ~ when they are in the home folder.
[[nodiscard]] QString aiPermissionText(const QString &tool, const QJsonObject &input,
                                       const QString &folder);

} // namespace typstuff::ui
