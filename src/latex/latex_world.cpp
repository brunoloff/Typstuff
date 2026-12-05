#include "latex/latex_world.hpp"

#include "latex/latex_editing.hpp"

#include <typstuff_latex.h>

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>

namespace typstuff::latex {
namespace {

std::vector<document::PageInfo> readPages(const PtLatexResult *result) {
    std::vector<document::PageInfo> pages;
    const std::size_t count = pt_latex_result_page_count(result);
    for (std::size_t i = 0; i < count; ++i) {
        document::PageInfo page;
        std::uint64_t hash = 0;
        if (pt_latex_result_page(result, i, &page.width, &page.height, &hash) == PT_OK) {
            page.hash = hash;
            pages.push_back(page);
        }
    }
    return pages;
}

std::vector<document::Diagnostic> readDiagnostics(const PtLatexResult *result) {
    std::vector<document::Diagnostic> diagnostics;
    const std::size_t count = pt_latex_result_diagnostic_count(result);
    for (std::size_t i = 0; i < count; ++i) {
        int error = 0;
        std::size_t start = 0;
        std::size_t end = 0;
        const char *strings[3] = {nullptr, nullptr, nullptr};
        if (pt_latex_result_diagnostic(result, i, &error, &start, &end, strings) != PT_OK)
            continue;
        diagnostics.push_back({error != 0, QString::fromUtf8(strings[0]),
                               QString::fromUtf8(strings[1]), QString::fromUtf8(strings[2]),
                               static_cast<qsizetype>(start), static_cast<qsizetype>(end)});
    }
    return diagnostics;
}

document::Diagnostic diagnosticOf(const QJsonObject &d) {
    return {
        d.value(QStringLiteral("error")).toBool(),    d.value(QStringLiteral("message")).toString(),
        d.value(QStringLiteral("hints")).toString(),  d.value(QStringLiteral("path")).toString(),
        d.value(QStringLiteral("start")).toInteger(), d.value(QStringLiteral("end")).toInteger()};
}

} // namespace

Result::Result(PtLatexResult *result, const PtLatexWorld *origin)
    : result_(result), origin_(origin), pages_(readPages(result)),
      diagnostics_(readDiagnostics(result)) {}

Result::~Result() { pt_latex_result_free(result_); }

bool Result::uses(const QString &path) const {
    return pt_latex_result_uses(result_, path.toUtf8().constData()) == 1;
}

std::optional<QString> Result::sourceText(const QString &path) const {
    const char *text = nullptr;
    std::size_t length = 0;
    if (pt_latex_result_source_text(result_, path.toUtf8().constData(), &text, &length) != PT_OK)
        return std::nullopt;
    return QString::fromUtf8(text, static_cast<qsizetype>(length));
}

std::vector<document::Caret> Result::carets(const QString &path, qsizetype position) const {
    if (position < 0)
        return {};
    const QByteArray file = path.toUtf8();
    const auto at = static_cast<std::size_t>(position);
    std::vector<PtCaret> found(pt_latex_result_carets(result_, file.constData(), at, nullptr, 0));
    found.resize(std::min(found.size(), pt_latex_result_carets(result_, file.constData(), at,
                                                               found.data(), found.size())));
    std::vector<document::Caret> carets;
    for (const PtCaret &c : found)
        carets.push_back({c.page, c.x, c.top, c.height, c.exact != 0});
    return carets;
}

std::vector<document::Area> Result::selection(const QString &path, qsizetype from,
                                              qsizetype to) const {
    if (from < 0 || to <= from)
        return {};
    const QByteArray file = path.toUtf8();
    const auto [start, end] =
        std::pair(static_cast<std::size_t>(from), static_cast<std::size_t>(to));
    std::vector<PtArea> found(
        pt_latex_result_selection(result_, file.constData(), start, end, nullptr, 0));
    found.resize(
        std::min(found.size(), pt_latex_result_selection(result_, file.constData(), start, end,
                                                         found.data(), found.size())));
    std::vector<document::Area> areas;
    for (const PtArea &a : found)
        areas.push_back({a.page, a.x, a.y, a.width, a.height});
    return areas;
}

std::optional<document::PagePosition> Result::positionAt(std::size_t page, double x,
                                                         double y) const {
    const char *path = nullptr;
    std::size_t position = 0;
    int exact = 0;
    int aside = 0;
    if (pt_latex_result_position_at(result_, page, x, y, &path, &position, &exact, &aside) != PT_OK)
        return std::nullopt;
    return document::PagePosition{QString::fromUtf8(path), static_cast<qsizetype>(position),
                                  exact != 0, aside != 0};
}

std::optional<int> Result::pageAt(const QString &path, qsizetype position) const {
    const std::vector<document::Caret> found = carets(path, position);
    return found.empty() ? std::nullopt : std::optional<int>(static_cast<int>(found.front().page));
}

namespace {

// What surrounds a position of a file as this build had it.
QVariantMap around(const Result &result, const QString &path, qsizetype position,
                   const QString &what) {
    const std::optional<QString> text = result.sourceText(path);
    if (!text || position < 0)
        return {};
    return inspectAt(*text, position).value(what).toMap();
}

} // namespace

std::optional<document::Equation> Result::equationAt(const QString &path,
                                                     qsizetype position) const {
    const QVariantMap math = around(*this, path, position, QStringLiteral("math"));
    if (math.isEmpty())
        return std::nullopt;
    const auto at = [&math](const char *key) {
        return math.value(QLatin1StringView(key)).toLongLong();
    };
    return document::Equation{at("start"), at("end"), math.value(QStringLiteral("block")).toBool(),
                              at("innerStart"), at("innerEnd")};
}

std::optional<document::Link> Result::linkAt(const QString &path, qsizetype position) const {
    const QVariantMap link = around(*this, path, position, QStringLiteral("link"));
    if (link.isEmpty())
        return std::nullopt;
    const auto at = [&link](const char *key) {
        return link.value(QLatin1StringView(key)).toLongLong();
    };
    document::Link found{at("start"), at("end"), at("targetStart"), at("targetEnd"), {}};
    if (link.value(QStringLiteral("hasBody")).toBool())
        found.body = std::pair(at("bodyStart"), at("bodyEnd"));
    return found;
}

std::optional<document::SourcePosition> Result::labelPlace(const QString &name) const {
    const char *path = nullptr;
    std::size_t position = 0;
    if (pt_latex_result_label_place(result_, name.toUtf8().constData(), &path, &position) != PT_OK)
        return std::nullopt;
    return document::SourcePosition{QString::fromUtf8(path), static_cast<qsizetype>(position)};
}

QImage Result::render(std::size_t page, float pixelsPerPoint) const {
    const std::lock_guard lock(mutex_);
    PtImage *image = pt_latex_result_render_page(result_, page, pixelsPerPoint);
    if (image == nullptr)
        return {};
    const auto width = static_cast<int>(pt_image_width(image));
    const auto height = static_cast<int>(pt_image_height(image));
    // Opaque (drawn on white), so its pixels are premultiplied as they are.
    QImage copy = QImage(pt_image_data(image), width, height, width * 4,
                         QImage::Format_RGBA8888_Premultiplied)
                      .copy();
    pt_image_free(image);
    return copy;
}

World::World(const QString &cacheDir, int threads, bool allowDownloads,
             const QString &defaultProgram)
    : world_(pt_latex_world_new(cacheDir.toUtf8().constData(),
                                static_cast<std::size_t>(std::max(threads, 1)),
                                allowDownloads ? 1 : 0, defaultProgram.toUtf8().constData())) {
    if (world_ == nullptr)
        throw document::EngineError("LaTeX's engine could not start");
}

World::~World() { pt_latex_world_free(world_); }

void World::check(int status) const {
    if (status != PT_OK)
        throw document::EngineError(pt_latex_world_last_error(world_));
}

void World::setMain(const QString &path) {
    check(pt_latex_world_set_main(world_, path.toUtf8().constData()));
}

void World::setText(const QString &path, const QString &text) {
    const QByteArray utf8 = text.toUtf8();
    check(pt_latex_world_set_text(world_, path.toUtf8().constData(), utf8.constData(),
                                  static_cast<std::size_t>(utf8.size())));
}

void World::edit(const QString &path, qsizetype start, qsizetype end, const QString &text) {
    const QByteArray utf8 = text.toUtf8();
    check(pt_latex_world_edit(world_, path.toUtf8().constData(), static_cast<std::size_t>(start),
                              static_cast<std::size_t>(end), utf8.constData(),
                              static_cast<std::size_t>(utf8.size())));
}

void World::setBytes(const QString &path, const QByteArray &data) {
    check(pt_latex_world_set_bytes(world_, path.toUtf8().constData(),
                                   reinterpret_cast<const std::uint8_t *>(data.constData()),
                                   static_cast<std::size_t>(data.size())));
}

void World::remove(const QString &path) {
    check(pt_latex_world_remove(world_, path.toUtf8().constData()));
}

std::shared_ptr<document::CompiledDocument> World::compile() {
    PtLatexResult *result = pt_latex_world_compile(world_);
    if (result == nullptr)
        throw document::EngineError(pt_latex_world_last_error(world_));
    return std::make_shared<Result>(result, world_);
}

const Result *World::own(const document::CompiledDocument *result) const {
    const auto *latex = dynamic_cast<const Result *>(result);
    return latex != nullptr && latex->origin() == world_ ? latex : nullptr;
}

std::optional<QByteArray> World::pdf(const document::CompiledDocument &compiled) {
    const Result *result = own(&compiled);
    const std::uint8_t *data = nullptr;
    std::size_t length = 0;
    if (result == nullptr || result->failed() ||
        pt_latex_result_pdf(result->native(), &data, &length) != PT_OK)
        return std::nullopt;
    return QByteArray(reinterpret_cast<const char *>(data), static_cast<qsizetype>(length));
}

QString World::compileNote() const {
    if (pt_latex_world_slow_build_ahead(world_) == 0)
        return {};
    return QStringLiteral("Building the whole document (its first build, or the preamble "
                          "changed): this takes a few seconds");
}

std::optional<std::vector<document::Diagnostic>>
World::lateDiagnostics(const document::CompiledDocument &compiled) {
    const Result *result = own(&compiled);
    char *json = result == nullptr ? nullptr : pt_latex_world_warnings(world_, result->native());
    if (json == nullptr)
        return std::nullopt;
    const QJsonArray found = QJsonDocument::fromJson(QByteArray(json)).array();
    pt_string_free(json);
    std::vector<document::Diagnostic> diagnostics;
    for (const QJsonValue &d : found)
        diagnostics.push_back(diagnosticOf(d.toObject()));
    return diagnostics;
}

} // namespace typstuff::latex
