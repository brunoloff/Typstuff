#pragma once

#include "report/input_events.hpp"
#include "report/project_state.hpp"

#include <QSize>
#include <QString>

#include <vector>

namespace typstuff::report {

// Where the editor was when the recording started (or ended).
struct ReproPlace {
    QString file;
    int cursor{-1}; // -1: not known
    int anchor{-1};
    QString side; // "source" or "page"
    QSize window;
};

struct ReproInput {
    QString name;    // the report's
    QString message; // what went wrong, in the person's words
    ProjectState project;
    ReproPlace start;
    ReproPlace end;
    std::vector<InputEvent> events;
};

// A Qt Quick Test file in the style of tests/app (AppCase): it opens the starting project,
// puts the cursor where it was and replays the recorded keys and clicks on the main window.
// A skeleton to adapt: coordinates are the window's as recorded, and what should have
// happened is for the person fixing the bug to write.
[[nodiscard]] QString reproTest(const ReproInput &input);

} // namespace typstuff::report
