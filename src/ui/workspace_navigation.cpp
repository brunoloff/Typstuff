// Workspace: going to where things are defined, finding the references to a label, and the
// call that draws what a click on the pages hit.
#include "language/language.hpp"
#include "latex/latex_editing.hpp"
#include "latex/latex_ide.hpp"
#include "text/drawings.hpp"
#include "ui/workspace.hpp"

#include <algorithm>

namespace typstuff::ui {

void Workspace::findDefinition(const QString &path, int position) {
    if (!project_->capabilities().definitions) {
        emit definitionFound(path, position, {});
        return;
    }
    if (latexDocument()) { // the syntax tree's, over the texts as they are now
        emit definitionFound(
            path, position,
            definitionMap(latex::definition(project_->doc().texts(), path, position)));
        return;
    }
    project_->compiler().withWorld(
        [path, position](document::DocumentWorld &world, const document::CompiledDocument *latest) {
            return world.definition(latest, path, position);
        },
        [this, path, position](const std::optional<document::Definition> &found) {
            emit definitionFound(path, position, definitionMap(found));
        });
}

QVariantMap Workspace::definitionMap(const std::optional<document::Definition> &found) const {
    if (!found)
        return {};
    return {{QStringLiteral("kind"), found->kind},
            {QStringLiteral("path"), found->path},
            {QStringLiteral("start"), static_cast<int>(found->start)},
            {QStringLiteral("end"), static_cast<int>(found->end)},
            {QStringLiteral("name"), found->name},
            {QStringLiteral("line"), lineOf(found->path, static_cast<int>(found->start))}};
}

namespace {

// The text of a file nearest a point on a page, looking straight up (step < 0) or down from
// it: its position as compiled, or none when that file shows nothing that way.
std::optional<qsizetype> nearestOf(const document::CompiledDocument &result, const QString &path,
                                   std::size_t page, double x, double y, double step) {
    const double height = result.pages()[page].height;
    for (double at = y + step; at >= 0 && at <= height; at += step) {
        const auto found = result.positionAt(page, x, at);
        if (found && found->path == path && !found->aside)
            return found->position;
    }
    return std::nullopt;
}

// The line (from 1) a position is on, and that line's text, trimmed.
std::pair<int, QString> lineAround(const QString &text, qsizetype position) {
    const qsizetype start = text.lastIndexOf(QLatin1Char('\n'), position - 1) + 1;
    qsizetype end = text.indexOf(QLatin1Char('\n'), position);
    if (end < 0)
        end = text.size();
    const int line = static_cast<int>(text.left(position).count(QLatin1Char('\n'))) + 1;
    return {line, text.mid(start, end - start).trimmed()};
}

} // namespace

QVariantMap Workspace::drawingAt(int page, double x, double y, const QString &editorPath) const {
    const std::shared_ptr<document::CompiledDocument> result = latest_;
    if (!result || page < 0 || static_cast<std::size_t>(page) >= result->pages().size())
        return {};
    const auto at = static_cast<std::size_t>(page);
    if (latexDocument())
        return latexDrawingAt(at, x, y, editorPath);
    const auto clicked = result->positionAt(at, x, y);
    if (!clicked || !clicked->exact || clicked->path == editorPath)
        return {};
    const std::optional<QString> drawnIn = result->sourceText(clicked->path);
    const auto definition = drawnIn ? text::functionAround(*drawnIn, clicked->position) : std::nullopt;
    const std::optional<QString> here = project_->doc().text(editorPath);
    if (!definition || !here)
        return {};
    const auto above = nearestOf(*result, editorPath, at, x, y, -4);
    const auto below = nearestOf(*result, editorPath, at, x, y, 4);
    if (!above && !below) // the file does not show there: a plain jump to the other file
        return {};
    const auto now = [this](const QString &path, qsizetype position) {
        return carets_->currentPosition(path, static_cast<int>(position));
    };
    const int from = above ? now(editorPath, *above) : 0;
    const int to = below ? now(editorPath, *below) : static_cast<int>(here->size());
    const auto call = text::callIn(*here, definition->name, from, std::max(from, to), !above);
    // In the call, just after its `#` (the dock then shows its card); no call between (a
    // wrapper drew it): the text next to the drawing.
    const int position = call ? static_cast<int>(*call) + 1 : above ? from : to;
    return {{QStringLiteral("position"), position},
            {QStringLiteral("name"), definition->name},
            {QStringLiteral("definitionPath"), clicked->path},
            {QStringLiteral("definitionPosition"), now(clicked->path, definition->start)}};
}

QVariantMap Workspace::latexDrawingAt(std::size_t page, double x, double y,
                                      const QString &editorPath) const {
    const auto clicked = latest_->positionAt(page, x, y);
    if (!clicked || clicked->exact || clicked->path != editorPath)
        return {}; // on text, or in another file: the usual click
    const int position = carets_->currentPosition(editorPath, static_cast<int>(clicked->position));
    const QVariantMap caret = carets_->caretAt(editorPath, position);
    if (caret.value(QStringLiteral("page")).toInt() != static_cast<int>(page) ||
        y >= caret.value(QStringLiteral("top")).toDouble())
        return {}; // an image is above the text nearest it (a figure's, over its caption)
    const QString text = project_->doc().text(editorPath).value_or(QString());
    for (const QVariant &call :
         latex::inspectAt(text, position).value(QStringLiteral("calls")).toList()) {
        const QVariantMap c = call.toMap();
        if (!c.value(QStringLiteral("environment")).toBool() ||
            !c.value(QStringLiteral("name")).toString().startsWith(QStringLiteral("figure")))
            continue;
        const QVariantMap range = c.value(QStringLiteral("range")).toMap();
        const int start = range.value(QStringLiteral("start")).toInt();
        const QString figure = text.mid(start, range.value(QStringLiteral("end")).toInt() - start);
        for (const QString &drawing :
             {QStringLiteral("\\includegraphics"), QStringLiteral("\\begin{tikzpicture}")}) {
            const qsizetype found = figure.indexOf(drawing);
            if (found >= 0)
                return {{QStringLiteral("position"), start + static_cast<int>(found) + 1},
                        {QStringLiteral("name"), drawing.mid(1)}};
        }
    }
    return {};
}

int Workspace::lineOf(const QString &path, int position) const {
    const std::optional<QString> text = project_->doc().text(path);
    if (!text || position < 0)
        return 0;
    return static_cast<int>(text->left(position).count(QLatin1Char('\n'))) + 1;
}

QVariantList Workspace::labelReferences(const QString &name) const {
    QVariantList definitions;
    QVariantList references;
    for (const auto &[path, text] : project_->doc().texts()) {
        const language::Language &language = language::languageFor(path);
        if (!language.features().labels)
            continue;
        for (const language::LabelUse &use : language.labelUses(text, name)) {
            const auto [line, context] = lineAround(text, use.start + 1);
            (use.definition ? definitions : references)
                .append(QVariantMap{{QStringLiteral("path"), path},
                                    {QStringLiteral("position"), static_cast<int>(use.start)},
                                    {QStringLiteral("line"), line},
                                    {QStringLiteral("context"), context},
                                    {QStringLiteral("definition"), use.definition}});
        }
    }
    // The label's own file first, in order, then the others by name.
    const QString home = definitions.isEmpty() ? QString()
                                               : definitions.front().toMap().value(QStringLiteral("path")).toString();
    std::stable_sort(references.begin(), references.end(), [&home](const QVariant &a, const QVariant &b) {
        const QString pa = a.toMap().value(QStringLiteral("path")).toString();
        const QString pb = b.toMap().value(QStringLiteral("path")).toString();
        return (pa != home) < (pb != home);
    });
    return definitions + references;
}

} // namespace typstuff::ui
