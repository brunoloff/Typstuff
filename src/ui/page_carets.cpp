#include "ui/page_carets.hpp"

#include "text/edit_map.hpp"

#include <algorithm>
#include <cstdlib>

namespace typstuff::ui {

PageCarets::PageCarets(session::LiveSession &session, QObject *parent)
    : QObject(parent), session_(session) {
    // A keystroke moves the cursor and both ends of the selection one after the other, and a
    // compile may land in the same turn: placing them all once is enough.
    refreshTimer_.setSingleShot(true);
    refreshTimer_.setInterval(0);
    connect(&refreshTimer_, &QTimer::timeout, this, &PageCarets::refresh);
    connect(&session_, &session::LiveSession::cursorsChanged, this, &PageCarets::refreshSoon);
}

void PageCarets::refreshSoon() { refreshTimer_.start(); }

void PageCarets::setCursor(const QString &path, int position, int anchor) {
    session_.setCursor(path, position, anchor);
    if (path == mine_.path && position == mine_.position && anchor == mine_.anchor)
        return;
    mine_ = {path, position, anchor};
    refreshSoon();
}

QVariantMap PageCarets::positionAt(int page, double x, double y) const {
    if (!result_ || page < 0)
        return {};
    const auto found = result_->positionAt(static_cast<std::size_t>(page), x, y);
    if (!found)
        return {};
    // Found on the pages, so in the text they were compiled from: where that is now.
    return {{QStringLiteral("path"), found->path},
            {QStringLiteral("position"), currentPosition(found->path, static_cast<int>(found->position))},
            {QStringLiteral("exact"), found->exact},
            {QStringLiteral("aside"), found->aside}};
}

const document::Caret &chosenCaret(const std::vector<document::Caret> &found, int nearPage) {
    const auto rank = [nearPage](const document::Caret &c) {
        return std::pair(!c.exact, nearPage < 0 ? 0 : std::abs(static_cast<int>(c.page) - nearPage));
    };
    return *std::min_element(found.begin(), found.end(),
                             [&rank](const auto &a, const auto &b) { return rank(a) < rank(b); });
}

std::vector<document::Caret> drawnCarets(std::vector<document::Caret> found) {
    if (std::any_of(found.begin(), found.end(), [](const auto &c) { return c.exact; }))
        std::erase_if(found, [](const auto &c) { return !c.exact; });
    return found;
}

QVariantMap PageCarets::caretAt(const QString &path, int position) const {
    return caretNear(path, position, -1);
}

QVariantMap PageCarets::caretNear(const QString &path, int position, int nearPage) const {
    if (!result_ || position < 0)
        return {};
    // As drawn: placed by the text the pages show, which may be from before the latest typing.
    const std::vector<document::Caret> found =
        result_->carets(path, compiledPosition(path, position));
    if (found.empty())
        return {};
    const document::Caret &caret = chosenCaret(found, nearPage);
    return {{QStringLiteral("page"), static_cast<int>(caret.page)},
            {QStringLiteral("x"), caret.x},
            {QStringLiteral("top"), caret.top},
            {QStringLiteral("height"), caret.height},
            {QStringLiteral("exact"), caret.exact}};
}

double PageCarets::pageHeight(int page) const {
    if (!result_ || page < 0 || static_cast<std::size_t>(page) >= result_->pages().size())
        return 0;
    return result_->pages()[static_cast<std::size_t>(page)].height;
}

QVariantMap PageCarets::equationAt(const QString &path, int position) const {
    if (!result_)
        return {};
    const auto found = result_->equationAt(path, compiledPosition(path, position));
    if (!found)
        return {};
    // Its ends as the text is now, its delimiters as long as they were: an inside mapped on its
    // own would leave out what was typed right before the closer since the last compile.
    const int start = currentPosition(path, static_cast<int>(found->start));
    const int end = currentPosition(path, static_cast<int>(found->end));
    return {
        {QStringLiteral("start"), start},
        {QStringLiteral("end"), end},
        {QStringLiteral("innerStart"), start + static_cast<int>(found->innerStart - found->start)},
        {QStringLiteral("innerEnd"), end - static_cast<int>(found->end - found->innerEnd)},
        {QStringLiteral("block"), found->block}};
}

int PageCarets::pageAt(const QString &path, int position) const {
    if (!result_)
        return -1;
    return result_->pageAt(path, compiledPosition(path, position)).value_or(-1);
}

QVariantMap PageCarets::linkAt(const QString &path, int position) const {
    if (!result_)
        return {};
    const auto found = result_->linkAt(path, compiledPosition(path, position));
    if (!found)
        return {};
    const auto now = [this, &path](qsizetype at) { return currentPosition(path, static_cast<int>(at)); };
    QVariantMap link{{QStringLiteral("start"), now(found->start)},
                     {QStringLiteral("end"), now(found->end)},
                     {QStringLiteral("targetStart"), now(found->targetStart)},
                     {QStringLiteral("targetEnd"), now(found->targetEnd)}};
    if (found->body) {
        link.insert(QStringLiteral("bodyStart"), now(found->body->first));
        link.insert(QStringLiteral("bodyEnd"), now(found->body->second));
    }
    return link;
}

QVariantMap PageCarets::labelPlace(const QString &name) const {
    if (!result_)
        return {};
    const auto found = result_->labelPlace(name);
    if (!found)
        return {};
    return {{QStringLiteral("path"), found->path},
            {QStringLiteral("position"), currentPosition(found->path, static_cast<int>(found->position))}};
}

QVariantList PageCarets::areasOf(const QString &path, int from, int to) const {
    QVariantList areas;
    if (!result_)
        return areas;
    for (const document::Area &area :
         result_->selection(path, compiledPosition(path, from), compiledPosition(path, to)))
        areas.append(QVariantMap{{QStringLiteral("page"), static_cast<int>(area.page)},
                                 {QStringLiteral("x"), area.x},
                                 {QStringLiteral("y"), area.y},
                                 {QStringLiteral("width"), area.width},
                                 {QStringLiteral("height"), area.height}});
    return areas;
}

void PageCarets::setResult(std::shared_ptr<document::CompiledDocument> result) {
    result_ = std::move(result);
    compiledTexts_.clear();
    refreshSoon();
}

void PageCarets::setTextSource(std::function<std::optional<QString>(const QString &)> textOf) {
    textOf_ = std::move(textOf);
}

const PageCarets::CompiledText *PageCarets::compiledText(const QString &path) const {
    if (!result_)
        return nullptr;
    auto found = compiledTexts_.find(path);
    if (found == compiledTexts_.end()) {
        std::optional<CompiledText> made;
        if (const std::optional<QString> copy = result_->sourceText(path)) {
            std::vector<text::Inserted> inserted;
            const auto marked = result_->marked().find(path);
            if (marked != result_->marked().end())
                for (const auto &[at, length] : marked->second)
                    inserted.push_back({at, length});
            made = CompiledText{text::withoutInsertions(*copy, inserted), std::move(inserted)};
        }
        found = compiledTexts_.emplace(path, std::move(made)).first;
    }
    return found->second ? &*found->second : nullptr;
}

std::optional<std::pair<QString, QString>> PageCarets::textsOf(const QString &path) const {
    const CompiledText *compiled = compiledText(path);
    const std::optional<QString> now = textOf_ ? textOf_(path) : std::nullopt;
    if (compiled == nullptr || !now)
        return std::nullopt;
    return std::make_pair(compiled->real, *now);
}

// Now -> the real text compiled (through the typing since) -> its copy on the pages.
int PageCarets::compiledPosition(const QString &path, int position) const {
    const CompiledText *compiled = compiledText(path);
    if (compiled == nullptr)
        return position;
    qsizetype real = position;
    if (const std::optional<QString> now = textOf_ ? textOf_(path) : std::nullopt)
        real = text::positionBefore(compiled->real, *now, position);
    return static_cast<int>(text::inCopy(compiled->inserted, real));
}

// The other way: a place on the pages -> the real text compiled -> now.
int PageCarets::currentPosition(const QString &path, int position) const {
    const CompiledText *compiled = compiledText(path);
    if (compiled == nullptr)
        return position;
    const qsizetype real = text::inReal(compiled->inserted, position);
    if (const std::optional<QString> now = textOf_ ? textOf_(path) : std::nullopt)
        return static_cast<int>(text::positionAfter(compiled->real, *now, real));
    return static_cast<int>(real);
}

void PageCarets::setMyName(const QString &name) {
    if (myName_ == name)
        return;
    myName_ = name;
    refreshSoon();
}

void PageCarets::refresh() {
    QVariantList carets;
    QVariantList selections;
    if (result_) {
        place(mine_,
              {{QStringLiteral("mine"), true},
               {QStringLiteral("name"), myName_},
               {QStringLiteral("color"), session_.myColor()}},
              carets, selections);
        for (const QVariant &entry : session_.cursors()) {
            const QVariantMap cursor = entry.toMap();
            place({cursor.value(QStringLiteral("path")).toString(),
                   cursor.value(QStringLiteral("position")).toInt(),
                   cursor.value(QStringLiteral("anchor")).toInt()},
                  {{QStringLiteral("mine"), false},
                   {QStringLiteral("name"), cursor.value(QStringLiteral("name"))},
                   {QStringLiteral("color"), cursor.value(QStringLiteral("color"))}},
                  carets, selections);
        }
    }
    const QVariantMap ahead = result_ ? findTypedAhead() : QVariantMap();
    if (carets == carets_ && selections == selections_ && ahead == typedAhead_)
        return;
    carets_ = carets;
    selections_ = selections;
    typedAhead_ = ahead;
    emit caretsChanged();
}

QVariantMap PageCarets::findTypedAhead() const {
    const auto texts = textsOf(mine_.path);
    if (!texts)
        return {};
    const text::Stretch stretch = text::changedStretch(texts->first, texts->second);
    if (stretch.afterEnd <= stretch.start)
        return {}; // nothing new (the same text, or only something taken out)
    const std::vector<document::Caret> found = result_->carets(
        mine_.path, text::inCopy(compiledText(mine_.path)->inserted, stretch.start));
    if (found.empty())
        return {};
    const document::Caret &at = found.front();
    return {{QStringLiteral("path"), mine_.path},
            {QStringLiteral("text"), texts->second.mid(stretch.start, stretch.afterEnd - stretch.start)},
            {QStringLiteral("start"), static_cast<int>(stretch.start)},
            {QStringLiteral("end"), static_cast<int>(stretch.afterEnd)},
            {QStringLiteral("page"), static_cast<int>(at.page)},
            {QStringLiteral("x"), at.x},
            {QStringLiteral("top"), at.top},
            {QStringLiteral("height"), at.height}};
}

void PageCarets::place(const Cursor &cursor, const QVariantMap &who, QVariantList &carets,
                       QVariantList &selections) const {
    if (cursor.path.isEmpty() || cursor.position < 0)
        return;
    // Typing outruns the compile: the pages show the text before the latest keys. Placed by
    // that text, the cursor stays at the end of what they show (rather than, say, past the end
    // of a paragraph, which is the next line's start).
    const int position = compiledPosition(cursor.path, cursor.position);
    const int anchor = cursor.anchor == cursor.position || cursor.anchor < 0
                           ? (cursor.anchor < 0 ? cursor.anchor : position)
                           : compiledPosition(cursor.path, cursor.anchor);
    for (const document::Caret &caret : drawnCarets(result_->carets(cursor.path, position))) {
        QVariantMap entry = who;
        entry.insert(QStringLiteral("page"), static_cast<int>(caret.page));
        entry.insert(QStringLiteral("x"), caret.x);
        entry.insert(QStringLiteral("top"), caret.top);
        entry.insert(QStringLiteral("height"), caret.height);
        entry.insert(QStringLiteral("exact"), caret.exact);
        carets.append(entry);
    }
    const int from = std::min(position, anchor);
    const int to = std::max(position, anchor);
    for (const document::Area &area : result_->selection(cursor.path, from, to)) {
        QVariantMap entry{{QStringLiteral("mine"), who.value(QStringLiteral("mine"))},
                          {QStringLiteral("color"), who.value(QStringLiteral("color"))}};
        entry.insert(QStringLiteral("page"), static_cast<int>(area.page));
        entry.insert(QStringLiteral("x"), area.x);
        entry.insert(QStringLiteral("y"), area.y);
        entry.insert(QStringLiteral("width"), area.width);
        entry.insert(QStringLiteral("height"), area.height);
        selections.append(entry);
    }
}

} // namespace typstuff::ui
