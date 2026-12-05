#pragma once

// A project's LaTeX document built by PhiTeX (the engine's pt_latex_world_*): only in a build
// with LaTeX's engine (TYPSTUFF_LATEX). Carets, selections and places on the pages come from
// PhiTeX's glyph origins.

#include "document/document_world.hpp"
#include "latex/latex_ide.hpp"

#include <mutex>

struct PtLatexWorld;
struct PtLatexResult;

namespace typstuff::latex {

// One LaTeX build. Rendering locks; the queries only read.
class Result final : public document::CompiledDocument {
  public:
    // origin: the world that built it.
    Result(PtLatexResult *result, const PtLatexWorld *origin);
    ~Result() override;

    [[nodiscard]] const std::vector<document::PageInfo> &pages() const override { return pages_; }
    [[nodiscard]] const std::vector<document::Diagnostic> &diagnostics() const override {
        return diagnostics_;
    }
    [[nodiscard]] bool uses(const QString &path) const override;
    [[nodiscard]] std::optional<QString> sourceText(const QString &path) const override;
    [[nodiscard]] QImage render(std::size_t page, float pixelsPerPoint) const override;
    // From PhiTeX's glyph origins: the place's glyph on each page that shows it (in code,
    // faded, at the text that comes next).
    [[nodiscard]] std::vector<document::Caret> carets(const QString &path,
                                                      qsizetype position) const override;
    [[nodiscard]] std::vector<document::Area> selection(const QString &path, qsizetype from,
                                                        qsizetype to) const override;
    [[nodiscard]] std::optional<document::PagePosition> positionAt(std::size_t page, double x,
                                                                   double y) const override;
    [[nodiscard]] std::optional<int> pageAt(const QString &path, qsizetype position) const override;
    [[nodiscard]] const PtLatexResult *native() const { return result_; }
    [[nodiscard]] const PtLatexWorld *origin() const { return origin_; }

  private:
    PtLatexResult *result_;
    const PtLatexWorld *origin_;
    std::vector<document::PageInfo> pages_;
    std::vector<document::Diagnostic> diagnostics_;
    mutable std::mutex mutex_;
};

// A project's files and its main file's PhiTeX session; use from one thread at a time.
class World final : public document::DocumentWorld {
  public:
    // cacheDir keeps the formats PhiTeX makes (a start is then quick) and, without TeX Live,
    // the packages downloaded when allowDownloads; threads build in parallel.
    World(const QString &cacheDir, int threads, bool allowDownloads);
    ~World() override;

    void setMain(const QString &path) override;
    void setText(const QString &path, const QString &text) override;
    void edit(const QString &path, qsizetype start, qsizetype end, const QString &text) override;
    void setBytes(const QString &path, const QByteArray &data) override;
    void remove(const QString &path) override;
    [[nodiscard]] std::shared_ptr<document::CompiledDocument> compile() override;
    [[nodiscard]] std::optional<QByteArray> pdf(const document::CompiledDocument &result) override;
    [[nodiscard]] QString compileNote() const override;
    [[nodiscard]] std::optional<std::vector<document::Diagnostic>>
    lateDiagnostics(const document::CompiledDocument &result) override;
    // From the syntax tree over the project's texts (latex_ide.hpp), whatever the last build.
    [[nodiscard]] document::Completions complete(const document::CompiledDocument *result,
                                                 const QString &path, qsizetype position,
                                                 bool explicitRequest) override;
    [[nodiscard]] std::optional<document::Definition>
    definition(const document::CompiledDocument *result, const QString &path,
               qsizetype position) override;
    [[nodiscard]] std::vector<document::LabelReading>
    labels(const document::CompiledDocument *result) override;

  private:
    void check(int status) const;
    [[nodiscard]] const Result *own(const document::CompiledDocument *result) const;
    PtLatexWorld *world_;
    // The project's texts as given, for the editor's readings.
    Texts texts_;
    QString main_;
};

} // namespace typstuff::latex
