#pragma once

#include "document/document_world.hpp"

#include <QObject>
#include <QThread>

#include <functional>
#include <memory>

namespace typstuff::document {

// Runs a project's document world on a thread of its own, so typing never waits for a compile.
// Calls are queued in order. A compile request compiles as soon as the calls queued before it
// are applied; requests made while one waits or runs make a single compile after it, so a fast
// typist never queues up compiles. Results arrive through compiled() on this object's thread.
class Compiler : public QObject {
    Q_OBJECT

  public:
    explicit Compiler(WorldFactory factory, QObject *parent = nullptr);
    ~Compiler() override;

    // From now on, a world of another engine: the calls queued after this one go to it, and it
    // starts with no files and no main file (the caller gives them again).
    void setEngine(WorldFactory factory);
    void setMain(const QString &path);
    void setText(const QString &path, const QString &text);
    void edit(const QString &path, qsizetype start, qsizetype end, const QString &text);
    void setBytes(const QString &path, const QByteArray &data);
    void remove(const QString &path);
    // Compiles once the calls made before it are applied.
    void requestCompile();

    // Runs work on the compiler's thread with the world and the latest result (which may be
    // null), then calls done with what it returned, back on this object's thread.
    template <typename Work, typename Done> void withWorld(Work work, Done done);

  signals:
    void compiled(std::shared_ptr<typstuff::document::CompiledDocument> result,
                  qint64 milliseconds);
    // The engine refused a call or could not compile at all.
    void engineFailed(const QString &message);
    // A compile that will be slow has started: what it does (DocumentWorld::compileNote).
    void slowCompile(const QString &note);
    // A compile's diagnostics with those that came once the typing paused.
    void lateDiagnostics(std::shared_ptr<typstuff::document::CompiledDocument> result,
                         std::vector<typstuff::document::Diagnostic> diagnostics);

  private:
    class Worker;
    void post(std::function<void(Worker &)> task);
    QThread thread_;
    Worker *worker_;
};

// The worker's side, which withWorld needs; it lives on the compiler's thread.
class Compiler::Worker : public QObject {
    Q_OBJECT

  public:
    explicit Worker(WorldFactory factory);
    DocumentWorld &world();
    [[nodiscard]] std::shared_ptr<CompiledDocument> latest() const { return latest_; }
    void schedule();
    void setEngine(WorldFactory factory);
    void setMain(const QString &path);

  signals:
    void compiled(std::shared_ptr<typstuff::document::CompiledDocument> result,
                  qint64 milliseconds);
    void engineFailed(const QString &message);
    void slowCompile(const QString &note);
    void lateDiagnostics(std::shared_ptr<typstuff::document::CompiledDocument> result,
                         std::vector<typstuff::document::Diagnostic> diagnostics);

  private:
    void compileNow();
    // The latest compile's late diagnostics, unless another compile is coming.
    void askLateDiagnostics();
    WorldFactory factory_;
    std::unique_ptr<DocumentWorld> world_;
    std::shared_ptr<CompiledDocument> latest_;
    bool scheduled_{false};
    QString main_; // until setMain
};

// The compiler outlives its thread (its destructor waits for the thread), so the worker may
// queue calls to it; Qt drops those still queued when it is destroyed.
template <typename Work, typename Done> void Compiler::withWorld(Work work, Done done) {
    post([this, work = std::move(work), done = std::move(done)](Worker &worker) mutable {
        auto value = work(worker.world(), worker.latest().get());
        QMetaObject::invokeMethod(
            this,
            [done = std::move(done), value = std::move(value)]() mutable {
                done(std::move(value));
            },
            Qt::QueuedConnection);
    });
}

} // namespace typstuff::document
