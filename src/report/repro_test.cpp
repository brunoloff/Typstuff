#include "report/repro_test.hpp"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStringList>

namespace peertype::report {
namespace {

using Kind = InputEvent::Kind;

constexpr qint64 longestWait = 1000;

QString jsString(const QString &text) {
    const QByteArray json = QJsonDocument(QJsonArray{text}).toJson(QJsonDocument::Compact);
    return QString::fromUtf8(json.mid(1, json.size() - 2));
}

QString jsModifiers(int modifiers) {
    if (modifiers == 0)
        return QStringLiteral("Qt.NoModifier");
    QStringList names = modifierNames(modifiers).split(QLatin1Char('|'));
    for (QString &name : names)
        name.prepend(QStringLiteral("Qt."));
    return names.join(QStringLiteral(" | "));
}

// A typed character as itself (as AppCase.type does), other keys by name.
QString jsKey(const InputEvent &e) {
    const bool typed =
        e.text.size() == 1 && e.text.at(0).isPrint() && (e.modifiers & ~Qt::ShiftModifier) == 0;
    if (typed)
        return jsString(e.text);
    const QString name = keyName(e.key);
    if (name.startsWith(QStringLiteral("Key_")))
        return QStringLiteral("Qt.") + name;
    return e.text.isEmpty() ? QString::number(e.key) : jsString(e.text);
}

QString jsButton(int button) {
    switch (button) {
    case Qt::LeftButton:
        return QStringLiteral("Qt.LeftButton");
    case Qt::RightButton:
        return QStringLiteral("Qt.RightButton");
    case Qt::MiddleButton:
        return QStringLiteral("Qt.MiddleButton");
    default:
        return QString::number(button);
    }
}

QString at(const InputEvent &e) {
    return QStringLiteral("win, %1, %2").arg(qRound(e.position.x())).arg(qRound(e.position.y()));
}

// The last levels of an item's path, enough to recognise it.
QString shortPath(const QString &path) {
    const QStringList levels = path.split(QLatin1Char('/'));
    return levels.mid(std::max<qsizetype>(0, levels.size() - 3)).join(QLatin1Char('/'));
}

QString call(const QString &code, const InputEvent &e) {
    const QString where = shortPath(e.target);
    return where.isEmpty() ? code : code + QStringLiteral(" // ") + where;
}

// Turns the recorded events into Qt Quick Test calls, a press and release of the same key or
// button in one place becoming a click. Focus and view changes become comments, in time
// order, without coming between a press and its release.
class Replay {
  public:
    explicit Replay(const std::vector<InputEvent> &events) {
        for (const InputEvent &e : events)
            (e.kind == Kind::Focus || e.kind == Kind::View ? notes_ : inputs_).push_back(e);
    }
    QStringList lines() {
        for (i_ = 0; i_ < inputs_.size(); ++i_)
            take(inputs_[i_]);
        QStringList lines;
        auto note = notes_.cbegin();
        for (const auto &[ms, line] : out_) {
            for (; note != notes_.cend() && note->ms < ms; ++note)
                lines.append(comment(*note));
            lines.append(line);
        }
        for (; note != notes_.cend(); ++note)
            lines.append(comment(*note));
        return lines;
    }

  private:
    [[nodiscard]] static QString comment(const InputEvent &e) {
        return QStringLiteral("// +%1 ms %2: %3").arg(e.ms).arg(kindName(e.kind), e.detail);
    }
    [[nodiscard]] const InputEvent *next() const {
        return i_ + 1 < inputs_.size() ? &inputs_[i_ + 1] : nullptr;
    }
    void append(const InputEvent &e, const QString &line) { out_.emplace_back(e.ms, line); }
    // Takes the next event into the call just made (a release into a click).
    void consume() {
        ++i_;
        lastInput_ = inputs_[i_].ms;
    }
    void pause(const InputEvent &e) {
        if (lastInput_ >= 0 && e.ms - lastInput_ > 150)
            append(e, QStringLiteral("wait(%1)").arg(std::min(e.ms - lastInput_, longestWait)));
        lastInput_ = e.ms;
    }
    void take(const InputEvent &e) {
        pause(e);
        switch (e.kind) {
        case Kind::KeyPress:
            key(e);
            break;
        case Kind::KeyRelease:
            append(e, keyCall(QStringLiteral("keyRelease"), e));
            break;
        case Kind::MousePress:
            press(e);
            break;
        case Kind::DoubleClick:
            doubleClick(e);
            break;
        case Kind::MouseMove:
            append(e, call(QStringLiteral("mouseMove(%1, -1, %2)").arg(at(e)).arg(e.buttons), e));
            break;
        case Kind::MouseRelease:
            append(e, mouseCall(QStringLiteral("mouseRelease"), e));
            break;
        case Kind::Wheel:
            wheel(e);
            break;
        case Kind::Focus:
        case Kind::View:
            break; // notes_
        }
    }
    [[nodiscard]] static QString keyCall(const QString &function, const InputEvent &e) {
        if (e.key == 0 && e.text.isEmpty())
            return QStringLiteral("// a key in a password field (not recorded)");
        return call(QStringLiteral("%1(%2, %3)").arg(function, jsKey(e), jsModifiers(e.modifiers)),
                    e);
    }
    [[nodiscard]] static QString mouseCall(const QString &function, const InputEvent &e) {
        return call(QStringLiteral("%1(%2, %3, %4)")
                        .arg(function, at(e), jsButton(e.button), jsModifiers(e.modifiers)),
                    e);
    }
    void key(const InputEvent &e) {
        const InputEvent *release = next();
        const bool click = release != nullptr && release->kind == Kind::KeyRelease &&
                           release->key == e.key && release->text == e.text;
        append(e, keyCall(click ? QStringLiteral("keyClick") : QStringLiteral("keyPress"), e));
        if (click)
            consume();
    }
    void press(const InputEvent &e) {
        const InputEvent *release = next();
        const bool click = release != nullptr && release->kind == Kind::MouseRelease &&
                           release->button == e.button && release->position == e.position;
        if (click) {
            lastClick_ = static_cast<qsizetype>(out_.size());
            lastClickAt_ = e.position;
        }
        lastPress_ = click || e.position != lastClickAt_ ? -1 : static_cast<qsizetype>(out_.size());
        append(e,
               mouseCall(click ? QStringLiteral("mouseClick") : QStringLiteral("mousePress"), e));
        if (click)
            consume();
    }
    // Qt sends a double click as press, release, press, double click, release: the click and
    // the press before it become the sequence.
    void doubleClick(const InputEvent &e) {
        const QString sequence = mouseCall(QStringLiteral("mouseDoubleClickSequence"), e);
        const auto size = static_cast<qsizetype>(out_.size());
        if (lastPress_ == size - 1 && lastClick_ == size - 2 && lastClickAt_ == e.position) {
            out_.pop_back();
            out_.back().second = sequence;
        } else {
            append(e, sequence);
        }
        lastClick_ = -1;
        const InputEvent *release = next();
        if (release != nullptr && release->kind == Kind::MouseRelease)
            consume();
    }
    void wheel(const InputEvent &e) {
        append(e, call(QStringLiteral("mouseWheel(%1, %2, %3, %4, %5)")
                           .arg(at(e))
                           .arg(e.angleDelta.x())
                           .arg(e.angleDelta.y())
                           .arg(e.buttons)
                           .arg(jsModifiers(e.modifiers)),
                       e));
    }

    std::vector<InputEvent> inputs_;
    std::vector<InputEvent> notes_;
    std::vector<std::pair<qint64, QString>> out_; // the calls, by the time of their first event
    std::size_t i_{0};
    qint64 lastInput_{-1};
    qsizetype lastClick_{-1}; // where in out_ the last click and press are
    qsizetype lastPress_{-1};
    QPointF lastClickAt_;
};

QString header(const ReproInput &input) {
    QString text =
        QStringLiteral(
            "import QtQuick\nimport QtTest\nimport PeerType\n\n"
            "// A reproduction of the bug report %1, generated by PeerType. It is a skeleton to\n"
            "// adapt: it opens the project as the recording found it and replays the recorded "
            "keys\n"
            "// and clicks on the main window, in its pixels (it was %2 x %3); a different layout\n"
            "// may need other coordinates. Write what should have happened at the end, see it "
            "fail,\n"
            "// then fix the bug. Run it from tests/app with peertype_app_tests -input.\n//\n"
            "// What went wrong, as reported:\n")
            .arg(input.name)
            .arg(input.start.window.width())
            .arg(input.start.window.height());
    for (const QString &line : input.message.split(QLatin1Char('\n')))
        text += QStringLiteral("//   ") + line + QLatin1Char('\n');
    if (!input.project.binaries.empty() || !input.project.skipped.empty())
        text += QStringLiteral("// The project's other files (images, fonts) are in start/ in the "
                               "report: copy them\n// into tests/app/data and pass them to "
                               "openProject as its fourth argument.\n");
    return text;
}

QString texts(const Texts &files) {
    QJsonObject object;
    for (const auto &[path, text] : files)
        object.insert(path, text);
    return QString::fromUtf8(QJsonDocument(object).toJson(QJsonDocument::Compact));
}

QStringList startLines(const ReproPlace &start, const ProjectState &project) {
    // Bug reports' own button stays hidden, so that the replayed clicks cannot start one.
    QStringList lines{
        QStringLiteral("Workspace.settings.bugReports = false"),
        QStringLiteral("openProject(%1, %2)").arg(texts(project.texts), jsString(start.file))};
    if (start.window.isValid())
        lines << QStringLiteral("win.width = %1").arg(start.window.width())
              << QStringLiteral("win.height = %1").arg(start.window.height())
              << QStringLiteral("settle()");
    // The side with the cursor, which has the keyboard, then the cursor.
    lines << (start.side == QStringLiteral("page") ? QStringLiteral("toPage()")
                                                   : QStringLiteral("toSource()"));
    if (start.cursor >= 0)
        lines << QStringLiteral("editor.select(%1, %2)")
                     .arg(start.anchor >= 0 ? start.anchor : start.cursor)
                     .arg(start.cursor);
    return lines;
}

} // namespace

QString reproTest(const ReproInput &input) {
    QStringList body = startLines(input.start, input.project);
    body << QStringLiteral("settle()") << QStringLiteral("// The recording:");
    body += Replay(input.events).lines();
    body << QStringLiteral("settle()")
         << QStringLiteral("// At the end the editor showed %1, the cursor at %2 (from %3), on "
                           "the %4 side.")
                .arg(input.end.file)
                .arg(input.end.cursor)
                .arg(input.end.anchor)
                .arg(input.end.side)
         << QStringLiteral("// What should have happened, for example:")
         << QStringLiteral("// compare(text(), \"...\") or cursorIs(..., \"the cursor\")");
    QString test = header(input) + QStringLiteral("AppCase {\n    name: \"Repro\"\n\n"
                                                  "    function test_repro() {\n");
    for (const QString &line : body)
        test += QStringLiteral("        ") + line + QLatin1Char('\n');
    return test + QStringLiteral("    }\n}\n");
}

} // namespace peertype::report
