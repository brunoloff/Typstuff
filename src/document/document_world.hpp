#pragma once

#include "document/compiled_document.hpp"

#include <QByteArray>
#include <QString>

#include <functional>
#include <memory>
#include <optional>
#include <vector>

namespace typstuff::document {

// A project's files in one document engine; use from one thread at a time. A compile
// passed back in (for a PDF, a click) is one this world made: another engine's, or another
// world's, gets no answer.
class DocumentWorld {
  public:
    DocumentWorld() = default;
    virtual ~DocumentWorld() = default;
    DocumentWorld(const DocumentWorld &) = delete;
    DocumentWorld &operator=(const DocumentWorld &) = delete;

    // These throw EngineError for a bad path or position.
    virtual void setMain(const QString &path) = 0;
    virtual void setText(const QString &path, const QString &text) = 0;
    virtual void edit(const QString &path, qsizetype start, qsizetype end, const QString &text) = 0;
    virtual void setBytes(const QString &path, const QByteArray &data) = 0;
    virtual void remove(const QString &path) = 0;

    // Throws EngineError when the engine could not compile at all (a missing main file).
    [[nodiscard]] virtual std::shared_ptr<CompiledDocument> compile() = 0;
    // The document as a PDF; none when it has errors.
    [[nodiscard]] virtual std::optional<QByteArray> pdf(const CompiledDocument &result) = 0;

    // What only some engines answer; nothing by default.
    // Said while a compile that will be slow runs ("Rebuilding everything after the preamble
    // changed…"); empty for one that will not.
    [[nodiscard]] virtual QString compileNote() const;
    // A compile's diagnostics with those that come after it (an engine that leaves its warnings
    // for when the typing pauses); none when it had them all.
    [[nodiscard]] virtual std::optional<std::vector<Diagnostic>>
    lateDiagnostics(const CompiledDocument &result);
    // What made the thing at a point on a page (a figure, a shape).
    [[nodiscard]] virtual std::optional<SourcePosition>
    jumpFromClick(const CompiledDocument &result, std::size_t page, double x, double y);
    [[nodiscard]] virtual Completions complete(const CompiledDocument *result, const QString &path,
                                               qsizetype position, bool explicitRequest);
    // Where the item at a position is defined (go to definition); none when it is not a name,
    // a reference or a path, or is defined outside the project.
    [[nodiscard]] virtual std::optional<Definition>
    definition(const CompiledDocument *result, const QString &path, qsizetype position);
    // The labels of a compile's document, once each in its order; none without a document.
    [[nodiscard]] virtual std::vector<LabelReading> labels(const CompiledDocument *result);
};

// Makes a world; called on the compiler's thread, where the world then lives.
using WorldFactory = std::function<std::unique_ptr<DocumentWorld>()>;

} // namespace typstuff::document
