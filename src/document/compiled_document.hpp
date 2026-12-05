#pragma once

#include "document/document_types.hpp"

#include <QImage>
#include <QString>

#include <map>
#include <optional>
#include <vector>

namespace typstuff::document {

// One compile's outcome, from any engine. Its pages may be rendered from any thread, and the
// queries below need no lock: they only read.
class CompiledDocument {
  public:
    CompiledDocument() = default;
    virtual ~CompiledDocument() = default;
    CompiledDocument(const CompiledDocument &) = delete;
    CompiledDocument &operator=(const CompiledDocument &) = delete;

    [[nodiscard]] virtual const std::vector<PageInfo> &pages() const = 0;
    [[nodiscard]] virtual const std::vector<Diagnostic> &diagnostics() const = 0;
    [[nodiscard]] bool failed() const;
    // Whether the compile read the project file at path (included, imported, read as data).
    [[nodiscard]] virtual bool uses(const QString &path) const = 0;
    // The text of a file as this compile had it; none when it had no such text file.
    [[nodiscard]] virtual std::optional<QString> sourceText(const QString &path) const = 0;
    // The page at the given pixels per point, or a null image.
    [[nodiscard]] virtual QImage render(std::size_t page, float pixelsPerPoint) const = 0;
    // Where a position of a file, as it was compiled, shows on the pages; every place for text
    // shown more than once.
    [[nodiscard]] virtual std::vector<Caret> carets(const QString &path,
                                                    qsizetype position) const = 0;
    // How the range [from, to) of a file is drawn selected on the pages (from the start to the
    // text's right edge, its full width down to the last line, that line to the end).
    [[nodiscard]] virtual std::vector<Area> selection(const QString &path, qsizetype from,
                                                      qsizetype to) const = 0;
    // The source position nearest a point on a page; none when the page shows no project text.
    [[nodiscard]] virtual std::optional<PagePosition> positionAt(std::size_t page, double x,
                                                                 double y) const = 0;
    // The first page showing anything of the construct around a position.
    [[nodiscard]] virtual std::optional<int> pageAt(const QString &path,
                                                    qsizetype position) const = 0;

    // What only some engines answer; none (or nothing) by default.
    // When these pages are of a copy with the project's errors shown as code: for each file,
    // what was inserted to make its copy ((position in the real text, length), in order).
    using Insertions = std::vector<std::pair<qsizetype, qsizetype>>;
    [[nodiscard]] virtual const std::map<QString, Insertions> &marked() const;
    // The equation a position of a file is strictly inside.
    [[nodiscard]] virtual std::optional<Equation> equationAt(const QString &path,
                                                             qsizetype position) const;
    // The link a position is strictly inside.
    [[nodiscard]] virtual std::optional<Link> linkAt(const QString &path, qsizetype position) const;
    // Where the element labelled name starts showing.
    [[nodiscard]] virtual std::optional<SourcePosition> labelPlace(const QString &name) const;

    // The file compiled as the document's entry point.
    [[nodiscard]] const QString &mainFile() const { return mainFile_; }
    void setMainFile(const QString &path) { mainFile_ = path; }

  private:
    QString mainFile_;
};

} // namespace typstuff::document
