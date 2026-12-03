#include "report/log_capture.hpp"

#include <QElapsedTimer>
#include <QtLogging>

#include <mutex>
#include <stdexcept>

namespace typstuff::report {
namespace {

struct Capture {
    std::mutex mutex;
    bool running{false};
    QtMessageHandler previous{nullptr};
    QElapsedTimer clock;
    QStringList lines;
    int maxLines{0};
    int dropped{0};
};

Capture &capture() {
    static Capture instance;
    return instance;
}

QString levelName(QtMsgType type) {
    switch (type) {
    case QtDebugMsg:
        return QStringLiteral("debug");
    case QtInfoMsg:
        return QStringLiteral("info");
    case QtWarningMsg:
        return QStringLiteral("warning");
    case QtCriticalMsg:
        return QStringLiteral("critical");
    case QtFatalMsg:
        return QStringLiteral("fatal");
    }
    return {};
}

void handle(QtMsgType type, const QMessageLogContext &context, const QString &message) {
    Capture &c = capture();
    QtMessageHandler previous = nullptr;
    {
        const std::scoped_lock lock(c.mutex);
        previous = c.previous;
        if (c.lines.size() < c.maxLines)
            c.lines.append(
                QStringLiteral("+%1 %2 [%3] %4")
                    .arg(c.clock.elapsed())
                    .arg(levelName(type),
                         QString::fromLatin1(context.category ? context.category : "default"),
                         message));
        else
            ++c.dropped;
    }
    if (previous != nullptr)
        previous(type, context, message);
}

} // namespace

void LogCapture::start(int maxLines) {
    Capture &c = capture();
    {
        const std::scoped_lock lock(c.mutex);
        if (c.running)
            throw std::logic_error("LogCapture is already running");
        c.running = true;
        c.lines.clear();
        c.maxLines = maxLines;
        c.dropped = 0;
        c.clock.start();
    }
    QtMessageHandler previous = qInstallMessageHandler(handle);
    const std::scoped_lock lock(c.mutex);
    c.previous = previous;
}

QStringList LogCapture::stop() {
    Capture &c = capture();
    QtMessageHandler previous = nullptr;
    {
        const std::scoped_lock lock(c.mutex);
        if (!c.running)
            return {};
        previous = c.previous;
    }
    qInstallMessageHandler(previous);
    const std::scoped_lock lock(c.mutex);
    c.running = false;
    QStringList lines = std::move(c.lines);
    c.lines.clear();
    if (c.dropped > 0)
        lines.append(QStringLiteral("(%1 more lines were left out)").arg(c.dropped));
    return lines;
}

bool LogCapture::running() {
    Capture &c = capture();
    const std::scoped_lock lock(c.mutex);
    return c.running;
}

} // namespace typstuff::report
