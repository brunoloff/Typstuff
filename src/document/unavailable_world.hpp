#pragma once

#include "document/document_world.hpp"

#include <utility>

namespace typstuff::document {

// The world of a document no engine in this build compiles (LaTeX without the LaTeX engine):
// it keeps nothing and every compile fails with why.
class UnavailableWorld final : public DocumentWorld {
  public:
    explicit UnavailableWorld(QString why) : why_(std::move(why)) {}

    void setMain(const QString &) override {}
    void setText(const QString &, const QString &) override {}
    void edit(const QString &, qsizetype, qsizetype, const QString &) override {}
    void setBytes(const QString &, const QByteArray &) override {}
    void remove(const QString &) override {}
    // Throws EngineError with why.
    [[nodiscard]] std::shared_ptr<CompiledDocument> compile() override;
    [[nodiscard]] std::optional<QByteArray> pdf(const CompiledDocument &) override {
        return std::nullopt;
    }

  private:
    QString why_;
};

} // namespace typstuff::document
