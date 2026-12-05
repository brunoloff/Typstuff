#include "typst/typst_world.hpp"

#include <typstuff_typst.h>

#include <QJsonDocument>
#include <QJsonArray>
#include <QJsonObject>

#include <algorithm>

namespace typstuff::typst {

using namespace typstuff::document;

namespace {

QString fromC(const char *text) { return text == nullptr ? QString() : QString::fromUtf8(text); }

std::vector<Diagnostic> readDiagnostics(const PtResult *result) {
    std::vector<Diagnostic> diagnostics;
    const std::size_t count = pt_result_diagnostic_count(result);
    for (std::size_t i = 0; i < count; ++i)
        diagnostics.push_back({pt_result_diagnostic_severity(result, i) == PT_ERROR,
                               fromC(pt_result_diagnostic_message(result, i)),
                               fromC(pt_result_diagnostic_hints(result, i)),
                               fromC(pt_result_diagnostic_path(result, i)),
                               static_cast<qsizetype>(pt_result_diagnostic_start(result, i)),
                               static_cast<qsizetype>(pt_result_diagnostic_end(result, i))});
    return diagnostics;
}

std::vector<PageInfo> readPages(const PtResult *result) {
    std::vector<PageInfo> pages;
    const std::size_t count = pt_result_page_count(result);
    for (std::size_t i = 0; i < count; ++i)
        pages.push_back({pt_result_page_width(result, i), pt_result_page_height(result, i),
                         pt_result_page_hash(result, i)});
    return pages;
}

} // namespace

namespace {

std::map<QString, Result::Insertions> readMarked(PtResult *result) {
    std::map<QString, Result::Insertions> marked;
    char *json = pt_result_marked(result);
    if (json == nullptr)
        return marked;
    const QJsonObject files = QJsonDocument::fromJson(QByteArray(json)).object();
    pt_string_free(json);
    for (auto file = files.begin(); file != files.end(); ++file)
        for (const QJsonValue &pair : file.value().toArray())
            marked[file.key()].emplace_back(pair.toArray().at(0).toInteger(),
                                            pair.toArray().at(1).toInteger());
    return marked;
}

} // namespace

Result::Result(PtResult *result, const PtWorld *origin)
    : result_(result), origin_(origin), pages_(readPages(result)),
      diagnostics_(readDiagnostics(result)), marked_(readMarked(result)) {}

Result::~Result() { pt_result_free(result_); }

bool Result::uses(const QString &path) const {
    return pt_result_uses(result_, path.toUtf8().constData()) == 1;
}

std::optional<QString> Result::sourceText(const QString &path) const {
    const char *text = nullptr;
    std::size_t length = 0;
    if (pt_result_source_text(result_, path.toUtf8().constData(), &text, &length) != PT_OK)
        return std::nullopt;
    return QString::fromUtf8(text, static_cast<qsizetype>(length));
}

QImage Result::render(std::size_t page, float pixelsPerPoint) const {
    const std::lock_guard lock(mutex_);
    PtImage *image = pt_result_render_page(result_, page, pixelsPerPoint);
    if (image == nullptr)
        return {};
    const auto width = static_cast<int>(pt_image_width(image));
    const auto height = static_cast<int>(pt_image_height(image));
    // QImage does not own the engine's buffer, so copy it before freeing the image.
    QImage copy = QImage(pt_image_data(image), width, height, width * 4,
                         QImage::Format_RGBA8888_Premultiplied)
                      .copy();
    pt_image_free(image);
    return copy;
}

std::vector<Caret> Result::carets(const QString &path, qsizetype position) const {
    if (position < 0)
        return {};
    const QByteArray file = path.toUtf8();
    const auto at = static_cast<std::size_t>(position);
    std::vector<PtCaret> found(pt_result_carets(result_, file.constData(), at, nullptr, 0));
    found.resize(std::min(
        found.size(), pt_result_carets(result_, file.constData(), at, found.data(), found.size())));
    std::vector<Caret> carets;
    for (const PtCaret &c : found)
        carets.push_back({c.page, c.x, c.top, c.height, c.exact != 0});
    return carets;
}

std::vector<Area> Result::selection(const QString &path, qsizetype from, qsizetype to) const {
    if (from < 0 || to <= from)
        return {};
    const QByteArray file = path.toUtf8();
    const auto [start, end] =
        std::pair(static_cast<std::size_t>(from), static_cast<std::size_t>(to));
    // Room for a short range's areas (at most three a page), so that the usual call reads the
    // pages once; a longer one is asked again with room for all.
    std::vector<PtArea> found(8);
    std::size_t total =
        pt_result_selection(result_, file.constData(), start, end, found.data(), found.size());
    if (total > found.size()) {
        found.resize(total);
        total =
            pt_result_selection(result_, file.constData(), start, end, found.data(), found.size());
    }
    found.resize(std::min(found.size(), total));
    std::vector<Area> areas;
    for (const PtArea &a : found)
        areas.push_back({a.page, a.x, a.y, a.width, a.height});
    return areas;
}

std::optional<Equation> Result::equationAt(const QString &path, qsizetype position) const {
    if (position < 0)
        return std::nullopt;
    std::size_t start = 0;
    std::size_t end = 0;
    int block = 0;
    if (pt_result_equation_at(result_, path.toUtf8().constData(),
                              static_cast<std::size_t>(position), &start, &end, &block) != PT_OK)
        return std::nullopt;
    return Equation{static_cast<qsizetype>(start), static_cast<qsizetype>(end), block != 0};
}

std::optional<int> Result::pageAt(const QString &path, qsizetype position) const {
    std::size_t page = 0;
    if (position < 0 || pt_result_page_at(result_, path.toUtf8().constData(),
                                          static_cast<std::size_t>(position), &page) != PT_OK)
        return std::nullopt;
    return static_cast<int>(page);
}

std::optional<Link> Result::linkAt(const QString &path, qsizetype position) const {
    PtLink found{};
    if (position < 0 || pt_result_link_at(result_, path.toUtf8().constData(),
                                          static_cast<std::size_t>(position), &found) != PT_OK)
        return std::nullopt;
    const auto at = [](std::size_t p) { return static_cast<qsizetype>(p); };
    Link link{at(found.start), at(found.end), at(found.target_start), at(found.target_end), {}};
    if (found.has_body != 0)
        link.body = std::pair(at(found.body_start), at(found.body_end));
    return link;
}

std::optional<SourcePosition> Result::labelPlace(const QString &name) const {
    const char *path = nullptr;
    std::size_t position = 0;
    if (pt_result_label_place(result_, name.toUtf8().constData(), &path, &position) != PT_OK)
        return std::nullopt;
    return SourcePosition{fromC(path), static_cast<qsizetype>(position)};
}

std::optional<PagePosition> Result::positionAt(std::size_t page, double x, double y) const {
    const char *path = nullptr;
    std::size_t position = 0;
    int exact = 0;
    int aside = 0;
    if (pt_result_position_at(result_, page, x, y, &path, &position, &exact, &aside) != PT_OK)
        return std::nullopt;
    return PagePosition{fromC(path), static_cast<qsizetype>(position), exact != 0,
                        aside != 0};
}

World::World(const WorldOptions &options) {
    const QByteArray cache = options.packageCache.toUtf8();
    const PtWorldOptions native{options.systemFonts ? 1 : 0,
                                cache.isEmpty() ? nullptr : cache.constData(),
                                options.allowDownloads ? 1 : 0};
    world_ = pt_world_new(&native);
    if (world_ == nullptr)
        throw EngineError("The Typst engine could not start");
}

World::~World() { pt_world_free(world_); }

void World::check(int status) const {
    if (status != PT_OK)
        throw EngineError(pt_world_last_error(world_));
}

void World::setMain(const QString &path) {
    check(pt_world_set_main(world_, path.toUtf8().constData()));
}

void World::setText(const QString &path, const QString &text) {
    const QByteArray utf8 = text.toUtf8();
    check(pt_world_set_text(world_, path.toUtf8().constData(), utf8.constData(),
                            static_cast<std::size_t>(utf8.size())));
}

void World::edit(const QString &path, qsizetype start, qsizetype end, const QString &text) {
    const QByteArray utf8 = text.toUtf8();
    check(pt_world_edit(world_, path.toUtf8().constData(), static_cast<std::size_t>(start),
                        static_cast<std::size_t>(end), utf8.constData(),
                        static_cast<std::size_t>(utf8.size())));
}

void World::setBytes(const QString &path, const QByteArray &data) {
    check(pt_world_set_bytes(world_, path.toUtf8().constData(),
                             reinterpret_cast<const std::uint8_t *>(data.constData()),
                             static_cast<std::size_t>(data.size())));
}

void World::remove(const QString &path) {
    check(pt_world_remove(world_, path.toUtf8().constData()));
}

std::shared_ptr<CompiledDocument> World::compile() {
    PtResult *result = pt_world_compile(world_);
    if (result == nullptr)
        throw EngineError(pt_world_last_error(world_));
    return std::make_shared<Result>(result, world_);
}

const Result *World::own(const CompiledDocument *result) const {
    const auto *typst = dynamic_cast<const Result *>(result);
    return typst != nullptr && typst->origin() == world_ ? typst : nullptr;
}

std::optional<QByteArray> World::pdf(const CompiledDocument &compiled) {
    const Result *result = own(&compiled);
    if (result == nullptr)
        return std::nullopt;
    const std::uint8_t *data = nullptr;
    std::size_t length = 0;
    const auto lock = result->lock();
    if (pt_result_pdf(result->native(), world_, &data, &length) != PT_OK)
        return std::nullopt;
    return QByteArray(reinterpret_cast<const char *>(data), static_cast<qsizetype>(length));
}

std::optional<SourcePosition> World::jumpFromClick(const CompiledDocument &compiled,
                                                   std::size_t page, double x, double y) {
    const Result *result = own(&compiled);
    if (result == nullptr)
        return std::nullopt;
    const char *path = nullptr;
    std::size_t position = 0;
    const auto lock = result->lock();
    if (pt_result_jump_from_click(result->native(), world_, page, x, y, &path, &position) != PT_OK)
        return std::nullopt;
    return SourcePosition{fromC(path), static_cast<qsizetype>(position)};
}

Completions World::complete(const CompiledDocument *compiled, const QString &path,
                            qsizetype position, bool explicitRequest) {
    const Result *result = own(compiled);
    std::unique_lock<std::mutex> lock;
    if (result != nullptr)
        lock = result->lock();
    PtCompletions *found = pt_world_complete(
        world_, result == nullptr ? nullptr : result->native(), path.toUtf8().constData(),
        static_cast<std::size_t>(position), explicitRequest ? 1 : 0);
    if (found == nullptr)
        return {};
    Completions completions{static_cast<qsizetype>(pt_completions_from(found)), {}};
    const std::size_t count = pt_completions_count(found);
    for (std::size_t i = 0; i < count; ++i) {
        const int kind = pt_completions_kind(found, i);
        completions.items.push_back(
            {fromC(pt_completions_label(found, i)), fromC(pt_completions_apply(found, i)),
             fromC(pt_completions_detail(found, i)), kind, kind == PT_COMPLETION_LABEL});
    }
    pt_completions_free(found);
    return completions;
}

std::optional<Definition> World::definition(const CompiledDocument *compiled, const QString &path,
                                            qsizetype position) {
    const Result *result = own(compiled);
    std::unique_lock<std::mutex> lock;
    if (result != nullptr)
        lock = result->lock();
    char *json = pt_world_definition(world_, result == nullptr ? nullptr : result->native(),
                                     path.toUtf8().constData(), static_cast<std::size_t>(position));
    if (json == nullptr)
        return std::nullopt;
    const QJsonObject found = QJsonDocument::fromJson(QByteArray(json)).object();
    pt_string_free(json);
    return Definition{found.value(QStringLiteral("kind")).toString(),
                      found.value(QStringLiteral("path")).toString(),
                      found.value(QStringLiteral("start")).toInteger(),
                      found.value(QStringLiteral("end")).toInteger(),
                      found.value(QStringLiteral("name")).toString()};
}

std::vector<LabelReading> World::labels(const CompiledDocument *compiled) {
    const Result *result = own(compiled);
    if (result == nullptr)
        return {};
    const std::unique_lock<std::mutex> lock = result->lock();
    char *json = pt_world_labels(world_, result->native());
    if (json == nullptr)
        return {};
    const QJsonArray found = QJsonDocument::fromJson(QByteArray(json)).array();
    pt_string_free(json);
    std::vector<LabelReading> labels;
    labels.reserve(static_cast<std::size_t>(found.size()));
    for (const QJsonValue &value : found) {
        const QJsonObject label = value.toObject();
        labels.push_back({label.value(QStringLiteral("name")).toString(),
                          label.value(QStringLiteral("reading")).toString(),
                          label.value(QStringLiteral("text")).toString()});
    }
    return labels;
}

std::vector<Highlight> World::highlight(const QString &text) {
    const QByteArray utf8 = text.toUtf8();
    PtHighlights *found = pt_highlight(utf8.constData(), static_cast<std::size_t>(utf8.size()));
    if (found == nullptr)
        return {};
    std::vector<Highlight> highlights;
    const std::size_t count = pt_highlights_count(found);
    highlights.reserve(count);
    for (std::size_t i = 0; i < count; ++i)
        highlights.push_back({static_cast<qsizetype>(pt_highlights_start(found, i)),
                              static_cast<qsizetype>(pt_highlights_end(found, i)),
                              pt_highlights_tag(found, i)});
    pt_highlights_free(found);
    return highlights;
}

} // namespace typstuff::typst
