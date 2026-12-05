#pragma once

#include <QByteArray>
#include <QImage>
#include <QString>

#include <memory>
#include <mutex>
#include <optional>
#include <stdexcept>
#include <map>
#include <vector>

struct PtWorld;
struct PtResult;

namespace typstuff::typst {

// A failure the Typst engine reported, with its message.
class EngineError : public std::runtime_error {
  public:
    using std::runtime_error::runtime_error;
};

struct Diagnostic {
    bool error{true};
    QString message;
    QString hints;
    QString path; // empty when it points nowhere
    qsizetype start{0};
    qsizetype end{0};
    bool operator==(const Diagnostic &) const = default;
};

struct PageInfo {
    double width{0}; // points
    double height{0};
    quint64 hash{0};
};

struct Completion {
    QString label;
    QString apply; // Typst snippet syntax
    QString detail;
    int kind{0};
};

struct Completions {
    qsizetype from{0};
    std::vector<Completion> items;
};

struct Highlight {
    qsizetype start{0};
    qsizetype end{0};
    int tag{0};
};

struct SourcePosition {
    QString path;
    qsizetype position{0};
};

// Where a place in a file shows on a page, in points from the page's top left. Not exact when
// the place itself shows nothing (code) and the caret stands at the nearest text.
struct Caret {
    std::size_t page{0};
    double x{0};
    double top{0};
    double height{0};
    bool exact{true};
};

// A rectangle on a page, in points from its top left.
struct Area {
    std::size_t page{0};
    double x{0};
    double y{0};
    double width{0};
    double height{0};
};

// Where something is defined: in a project file ("place", path and UTF-16 range), a whole
// project file ("file", path), or Typst's standard library ("std", name).
struct Definition {
    QString kind;
    QString path;
    qsizetype start{0};
    qsizetype end{0};
    QString name;
};

// A label of a compiled document: what a reference to it reads ("Table 1"; empty when the
// element has no number) and the element's own text (a figure's caption, a heading's title).
struct LabelReading {
    QString name;
    QString reading;
    QString text;
};

// The source position nearest a point on a page; exact when the point is on the text itself.
struct PagePosition {
    QString path;
    qsizetype position{0};
    bool exact{false};
    bool aside{false}; // not the main text: a header, footer or outline entry, or a template's
};

// An equation in a file: UTF-16 positions from its opening `$` to after its closing one.
struct Equation {
    qsizetype start{0};
    qsizetype end{0};
    bool block{false}; // display math
};

// A link in a file (UTF-16 positions): all of it, where it goes as written, and its text.
struct Link {
    qsizetype start{0};
    qsizetype end{0};
    qsizetype targetStart{0};
    qsizetype targetEnd{0};
    std::optional<std::pair<qsizetype, qsizetype>> body;
};

class World;

// One compile's outcome. Its pages may be rendered from any thread: rendering locks.
class Result {
  public:
    explicit Result(PtResult *result);
    ~Result();
    Result(const Result &) = delete;
    Result &operator=(const Result &) = delete;

    [[nodiscard]] const std::vector<PageInfo> &pages() const { return pages_; }
    [[nodiscard]] const std::vector<Diagnostic> &diagnostics() const { return diagnostics_; }
    [[nodiscard]] bool failed() const;
    // When the project did not compile and these pages are of a copy with its errors shown as
    // code: for each file, what was inserted to make its copy ((position in the real text,
    // length), UTF-16, in order). Empty when the project compiled.
    using Insertions = std::vector<std::pair<qsizetype, qsizetype>>;
    [[nodiscard]] const std::map<QString, Insertions> &marked() const { return marked_; }
    // Whether the compile read the project file at path (included, imported, read as data).
    [[nodiscard]] bool uses(const QString &path) const;
    // The text of a file as this compile had it; none when it had no such text file.
    [[nodiscard]] std::optional<QString> sourceText(const QString &path) const;
    // The page at the given pixels per point, or a null image.
    [[nodiscard]] QImage render(std::size_t page, float pixelsPerPoint) const;
    // Where a UTF-16 position of a file, as it was compiled, shows on the pages; every place
    // for text shown more than once. Needs no lock: it only reads.
    [[nodiscard]] std::vector<Caret> carets(const QString &path, qsizetype position) const;
    // How the UTF-16 range [from, to) of a file is drawn selected on the pages (from the start
    // to the text's right edge, its full width down to the last line, that line to the end).
    // Needs no lock.
    [[nodiscard]] std::vector<Area> selection(const QString &path, qsizetype from,
                                              qsizetype to) const;
    // The source position nearest a point on a page, in points; none when the page shows no
    // project text. Needs no lock.
    // The equation a UTF-16 position of a file is strictly inside, as compiled. Needs no lock.
    [[nodiscard]] std::optional<Equation> equationAt(const QString &path, qsizetype position) const;
    // The first page showing anything of the call around a position (an image's slide too).
    [[nodiscard]] std::optional<int> pageAt(const QString &path, qsizetype position) const;
    // The link a position is strictly inside, as compiled.
    [[nodiscard]] std::optional<Link> linkAt(const QString &path, qsizetype position) const;
    // Where the element labelled name starts showing, as compiled.
    [[nodiscard]] std::optional<SourcePosition> labelPlace(const QString &name) const;
    [[nodiscard]] std::optional<PagePosition> positionAt(std::size_t page, double x,
                                                         double y) const;
    [[nodiscard]] PtResult *native() const { return result_; }
    // The file compiled as the document's entry point.
    [[nodiscard]] const QString &mainFile() const { return mainFile_; }
    void setMainFile(const QString &path) { mainFile_ = path; }
    // Held while the engine reads the result, which it allows one thread at a time.
    [[nodiscard]] std::unique_lock<std::mutex> lock() const { return std::unique_lock(mutex_); }

  private:
    PtResult *result_;
    std::vector<PageInfo> pages_;
    std::vector<Diagnostic> diagnostics_;
    std::map<QString, Insertions> marked_;
    QString mainFile_;
    mutable std::mutex mutex_;
};

struct WorldOptions {
    bool systemFonts{true};
    QString packageCache; // empty: no packages
    bool allowDownloads{false};
};

// A project's files in the Typst engine; use from one thread at a time. Positions are UTF-16.
class World {
  public:
    explicit World(const WorldOptions &options);
    ~World();
    World(const World &) = delete;
    World &operator=(const World &) = delete;

    // These throw EngineError for a bad path or position.
    void setMain(const QString &path);
    void setText(const QString &path, const QString &text);
    void edit(const QString &path, qsizetype start, qsizetype end, const QString &text);
    void setBytes(const QString &path, const QByteArray &data);
    void remove(const QString &path);

    // Throws EngineError when the engine could not compile at all (a missing main file).
    [[nodiscard]] std::shared_ptr<Result> compile();
    [[nodiscard]] std::optional<QByteArray> pdf(const Result &result);
    [[nodiscard]] std::optional<SourcePosition> jumpFromClick(const Result &result,
                                                              std::size_t page, double x, double y);
    [[nodiscard]] Completions complete(const Result *result, const QString &path,
                                       qsizetype position, bool explicitRequest);
    // Where the item at a position is defined (go to definition); none when it is not a name,
    // a reference or a path, or is defined outside the project.
    [[nodiscard]] std::optional<Definition> definition(const Result *result, const QString &path,
                                                       qsizetype position);
    // The labels of a compile's document, once each in its order; none without a document.
    [[nodiscard]] std::vector<LabelReading> labels(const Result *result);

    [[nodiscard]] static std::vector<Highlight> highlight(const QString &text);

  private:
    void check(int status) const;
    PtWorld *world_;
};

} // namespace typstuff::typst
