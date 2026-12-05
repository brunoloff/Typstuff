// Workspace: a compile's outcome taken in: its pages for the preview, its diagnostics (and the
// warnings that come later) for the problems list, the status.
#include "ui/workspace.hpp"

namespace typstuff::ui {
namespace {

// Line and column (both from 1) of a UTF-16 position.
std::pair<int, int> lineColumn(const QString &text, qsizetype position) {
    const QStringView before = QStringView(text).left(std::min(position, text.size()));
    const auto line = static_cast<int>(before.count(QLatin1Char('\n'))) + 1;
    const auto column = static_cast<int>(before.size() - before.lastIndexOf(QLatin1Char('\n')));
    return {line, column};
}

} // namespace

QVariantMap Workspace::describe(const document::Diagnostic &diagnostic) const {
    const QString text = project_->doc().text(diagnostic.path).value_or(QString());
    const auto [line, column] = lineColumn(text, diagnostic.start);
    return {{QStringLiteral("error"), diagnostic.error},
            {QStringLiteral("message"), diagnostic.message},
            {QStringLiteral("hints"), diagnostic.hints},
            {QStringLiteral("path"), diagnostic.path},
            {QStringLiteral("start"), static_cast<int>(diagnostic.start)},
            {QStringLiteral("end"), static_cast<int>(diagnostic.end)},
            {QStringLiteral("line"), line},
            {QStringLiteral("column"), column}};
}

void Workspace::showDiagnostics(const std::vector<document::Diagnostic> &diagnostics) {
    shownFrom_ = diagnostics;
    diagnostics_.clear();
    boxWarningCount_ = 0;
    const bool boxes = settings_->values().boxWarnings;
    for (const document::Diagnostic &diagnostic :
         project_->documentLanguage().explained(diagnostics, project_->doc().texts())) {
        const bool box = document::isBoxWarning(diagnostic);
        boxWarningCount_ += box ? 1 : 0;
        if (boxes || !box)
            diagnostics_.append(describe(diagnostic));
    }
    emit diagnosticsChanged();
}

void Workspace::takeResult(const std::shared_ptr<document::CompiledDocument> &result,
                           qint64 milliseconds) {
    // A compile of the file that was main before a change (it was already under way).
    if (result->mainFile() != project_->mainFile())
        return;
    lastCompiled_ = result;
    showDiagnostics(result->diagnostics());
    // A failed compile keeps the last pages in the preview, so it does not flash empty.
    if (!result->pages().empty()) {
        latest_ = result;
        pageSource_->add(result);
        if (previewing_.isEmpty()) { // a past commit's pages stay until the preview ends
            pages_.setPages(result->pages());
            carets_->setResult(result);
        }
    }
    compileStatus_ = result->failed() ? QStringLiteral("Errors")
                                      : QStringLiteral("Compiled in %1 ms").arg(milliseconds);
    lastCompileMs_ = milliseconds;
    compileNote_.clear();
    emit compileStatusChanged();
    emit compiled();
    outlineTimer_.start(); // errors per section
}

// Only the latest compile's: an older one's are about text typed over since.
void Workspace::takeLateDiagnostics(const std::shared_ptr<document::CompiledDocument> &result,
                                    const std::vector<document::Diagnostic> &diagnostics) {
    if (result != lastCompiled_)
        return;
    showDiagnostics(diagnostics);
    if (std::any_of(diagnostics.begin(), diagnostics.end(), [](const auto &d) { return d.error; }))
        compileStatus_ = QStringLiteral("Errors");
    emit compileStatusChanged();
}

} // namespace typstuff::ui
