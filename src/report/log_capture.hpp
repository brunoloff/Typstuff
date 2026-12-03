#pragma once

#include <QStringList>

namespace peertype::report {

// Copies what the application logs (qDebug, qWarning..., from any thread) while it runs,
// passing every message on to the handler that was there before. One at a time.
class LogCapture {
  public:
    // Starts copying, keeping at most maxLines (later ones are counted, not kept).
    static void start(int maxLines);
    // Stops and returns the lines, "+<ms> <level> [<category>] <message>", with a last line
    // saying how many were left out if any were.
    static QStringList stop();
    [[nodiscard]] static bool running();
};

} // namespace peertype::report
