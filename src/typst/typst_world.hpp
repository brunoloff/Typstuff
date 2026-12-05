#pragma once

#include "document/document_world.hpp"

#include <QByteArray>
#include <QImage>
#include <QString>

#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <vector>

struct PtWorld;
struct PtResult;

namespace typstuff::typst {

struct Highlight {
    qsizetype start{0};
    qsizetype end{0};
    int tag{0};
};

// One Typst compile's outcome. Rendering locks; the queries need no lock: they only read.
class Result final : public document::CompiledDocument {
  public:
    // origin: the world that made it, the only one that may read it again.
    Result(PtResult *result, const PtWorld *origin);
    ~Result() override;

    [[nodiscard]] const std::vector<document::PageInfo> &pages() const override { return pages_; }
    [[nodiscard]] const std::vector<document::Diagnostic> &diagnostics() const override {
        return diagnostics_;
    }
    // Empty when the project compiled.
    [[nodiscard]] const std::map<QString, Insertions> &marked() const override { return marked_; }
    [[nodiscard]] bool uses(const QString &path) const override;
    [[nodiscard]] std::optional<QString> sourceText(const QString &path) const override;
    [[nodiscard]] QImage render(std::size_t page, float pixelsPerPoint) const override;
    [[nodiscard]] std::vector<document::Caret> carets(const QString &path,
                                                      qsizetype position) const override;
    [[nodiscard]] std::vector<document::Area> selection(const QString &path, qsizetype from,
                                                        qsizetype to) const override;
    [[nodiscard]] std::optional<document::Equation> equationAt(const QString &path,
                                                               qsizetype position) const override;
    // The first page showing anything of the call around a position (an image's slide too).
    [[nodiscard]] std::optional<int> pageAt(const QString &path, qsizetype position) const override;
    [[nodiscard]] std::optional<document::Link> linkAt(const QString &path,
                                                       qsizetype position) const override;
    [[nodiscard]] std::optional<document::SourcePosition>
    labelPlace(const QString &name) const override;
    [[nodiscard]] std::optional<document::PagePosition> positionAt(std::size_t page, double x,
                                                                   double y) const override;
    [[nodiscard]] PtResult *native() const { return result_; }
    [[nodiscard]] const PtWorld *origin() const { return origin_; }
    // Held while the engine reads the result, which it allows one thread at a time.
    [[nodiscard]] std::unique_lock<std::mutex> lock() const { return std::unique_lock(mutex_); }

  private:
    PtResult *result_;
    const PtWorld *origin_;
    std::vector<document::PageInfo> pages_;
    std::vector<document::Diagnostic> diagnostics_;
    std::map<QString, Insertions> marked_;
    mutable std::mutex mutex_;
};

struct WorldOptions {
    bool systemFonts{true};
    QString packageCache; // empty: no packages
    bool allowDownloads{false};
};

// A project's files in the Typst engine; use from one thread at a time. Positions are UTF-16.
class World final : public document::DocumentWorld {
  public:
    explicit World(const WorldOptions &options);
    ~World() override;

    void setMain(const QString &path) override;
    void setText(const QString &path, const QString &text) override;
    void edit(const QString &path, qsizetype start, qsizetype end, const QString &text) override;
    void setBytes(const QString &path, const QByteArray &data) override;
    void remove(const QString &path) override;

    [[nodiscard]] std::shared_ptr<document::CompiledDocument> compile() override;
    [[nodiscard]] std::optional<QByteArray> pdf(const document::CompiledDocument &result) override;
    [[nodiscard]] std::optional<document::SourcePosition>
    jumpFromClick(const document::CompiledDocument &result, std::size_t page, double x,
                  double y) override;
    [[nodiscard]] document::Completions complete(const document::CompiledDocument *result,
                                                 const QString &path, qsizetype position,
                                                 bool explicitRequest) override;
    [[nodiscard]] std::optional<document::Definition>
    definition(const document::CompiledDocument *result, const QString &path,
               qsizetype position) override;
    [[nodiscard]] std::vector<document::LabelReading>
    labels(const document::CompiledDocument *result) override;

    [[nodiscard]] static std::vector<Highlight> highlight(const QString &text);

  private:
    void check(int status) const;
    // The result as this world's own; null for another world's or another engine's.
    [[nodiscard]] const Result *own(const document::CompiledDocument *result) const;
    PtWorld *world_;
};

} // namespace typstuff::typst
