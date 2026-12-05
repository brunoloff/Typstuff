#pragma once

// A project's LaTeX document built by PhiTeX (the engine's pt_latex_world_*): only in a build
// with LaTeX's engine (TYPSTUFF_LATEX). Carets, selections and places on the pages come from
// PhiTeX's glyph origins.

#include "document/document_world.hpp"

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
    // From the syntax tree of the text as built (latex::inspectAt): math in every delimiter and
    // the math environments; \href, \url and \hyperref.
    [[nodiscard]] std::optional<document::Equation> equationAt(const QString &path,
                                                               qsizetype position) const override;
    [[nodiscard]] std::optional<document::Link> linkAt(const QString &path,
                                                       qsizetype position) const override;
    // Where the element a label marks starts: its environment, else the heading before it.
    [[nodiscard]] std::optional<document::SourcePosition>
    labelPlace(const QString &name) const override;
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
    // the packages downloaded when allowDownloads; threads build in parallel. defaultProgram:
    // the engine of a document that names none ("pdflatex" or "xelatex").
    World(const QString &cacheDir, int threads, bool allowDownloads,
          const QString &defaultProgram = QStringLiteral("pdflatex"));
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

  private:
    void check(int status) const;
    [[nodiscard]] const Result *own(const document::CompiledDocument *result) const;
    PtLatexWorld *world_;
};

} // namespace typstuff::latex
