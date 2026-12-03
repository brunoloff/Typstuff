#include "ui/snippet_stops.hpp"

#include <QTextDocument>

#include <algorithm>

namespace typstuff::ui {
namespace {

// A cursor selecting [start, end) of text, the positions kept within it.
QTextCursor selecting(QTextDocument *text, int start, int end) {
    QTextCursor cursor(text);
    const int last = text->characterCount() - 1;
    cursor.setPosition(std::clamp(start, 0, last));
    cursor.setPosition(std::clamp(end, 0, last), QTextCursor::KeepAnchor);
    return cursor;
}

} // namespace

SnippetStops::SnippetStops(QObject *parent) : QObject(parent) {}

void SnippetStops::setDocument(QQuickTextDocument *document) {
    if (document_ == document)
        return;
    document_ = document;
    setTextDocument(document != nullptr ? document->textDocument() : nullptr);
    emit documentChanged();
}

void SnippetStops::setTextDocument(QTextDocument *text) {
    clear();
    text_ = text;
}

void SnippetStops::set(const QVariantList &stops, int from, int to) {
    clear();
    if (text_ == nullptr || from > to)
        return;
    for (const QVariant &stop : stops) {
        const QVariantMap s = stop.toMap();
        const int start = s.value(QStringLiteral("start")).toInt();
        const int end = s.value(QStringLiteral("end"), start).toInt();
        if (start < from || end > to || end < start) {
            qWarning("typstuff: a snippet's stop [%d, %d) is outside it [%d, %d)", start, end, from, to);
            stops_.clear();
            return;
        }
        stops_.push_back(selecting(text_, start, end));
    }
    span_ = selecting(text_, from, to);
    emit countChanged();
}

QVariantMap SnippetStops::next(int position) {
    if (stops_.empty())
        return {};
    if (position < span_.selectionStart() || position > span_.selectionEnd()) {
        clear();
        return {};
    }
    const QTextCursor stop = stops_.front();
    stops_.erase(stops_.begin());
    emit countChanged();
    return {{QStringLiteral("start"), stop.selectionStart()},
            {QStringLiteral("end"), stop.selectionEnd()}};
}

void SnippetStops::clear() {
    if (stops_.empty())
        return;
    stops_.clear();
    emit countChanged();
}

} // namespace typstuff::ui
