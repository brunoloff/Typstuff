#include "document/compiler.hpp"

#include <QElapsedTimer>

namespace typstuff::document {

Compiler::Worker::Worker(WorldFactory factory) : factory_(std::move(factory)) {}

DocumentWorld &Compiler::Worker::world() {
    // Made on first use, on the worker's thread: loading fonts takes a moment.
    if (!world_)
        world_ = factory_();
    return *world_;
}

// Queued behind the calls already waiting, so the compile sees them all; one compile at a time.
void Compiler::Worker::schedule() {
    if (scheduled_)
        return;
    scheduled_ = true;
    QMetaObject::invokeMethod(this, &Worker::compileNow, Qt::QueuedConnection);
}

// The last result was the old engine's: the new world is never handed it.
void Compiler::Worker::setEngine(WorldFactory factory) {
    factory_ = std::move(factory);
    world_.reset();
    latest_.reset();
}

void Compiler::Worker::setMain(const QString &path) {
    world().setMain(path);
    main_ = path;
}

void Compiler::Worker::compileNow() {
    scheduled_ = false;
    QElapsedTimer elapsed;
    elapsed.start();
    try {
        if (const QString note = world().compileNote(); !note.isEmpty())
            emit slowCompile(note);
        latest_ = world().compile();
        latest_->setMainFile(main_);
        emit compiled(latest_, elapsed.elapsed());
        // After the calls queued meanwhile: typing that goes on puts the warnings off.
        QMetaObject::invokeMethod(this, &Worker::askLateDiagnostics, Qt::QueuedConnection);
    } catch (const EngineError &error) {
        emit engineFailed(QString::fromUtf8(error.what()));
    }
}

void Compiler::Worker::askLateDiagnostics() {
    if (scheduled_ || !latest_)
        return;
    if (auto late = world().lateDiagnostics(*latest_))
        emit lateDiagnostics(latest_, std::move(*late));
}

Compiler::Compiler(WorldFactory factory, QObject *parent)
    : QObject(parent), worker_(new Worker(std::move(factory))) {
    qRegisterMetaType<std::shared_ptr<typstuff::document::CompiledDocument>>();
    qRegisterMetaType<std::vector<typstuff::document::Diagnostic>>();
    worker_->moveToThread(&thread_);
    connect(&thread_, &QThread::finished, worker_, &QObject::deleteLater);
    connect(worker_, &Worker::compiled, this, &Compiler::compiled);
    connect(worker_, &Worker::engineFailed, this, &Compiler::engineFailed);
    connect(worker_, &Worker::slowCompile, this, &Compiler::slowCompile);
    connect(worker_, &Worker::lateDiagnostics, this, &Compiler::lateDiagnostics);
    thread_.setObjectName(QStringLiteral("Compiler"));
    thread_.start();
    // Loads the fonts now, while the window opens, rather than at the first compile.
    post([](Worker &worker) { worker.world(); });
}

Compiler::~Compiler() {
    thread_.quit();
    thread_.wait();
}

void Compiler::post(std::function<void(Worker &)> task) {
    Worker *worker = worker_;
    QMetaObject::invokeMethod(
        worker,
        [worker, task = std::move(task)] {
            try {
                task(*worker);
            } catch (const EngineError &error) {
                emit worker->engineFailed(QString::fromUtf8(error.what()));
            }
        },
        Qt::QueuedConnection);
}

void Compiler::setEngine(WorldFactory factory) {
    post([factory = std::move(factory)](Worker &worker) mutable {
        worker.setEngine(std::move(factory));
    });
}

void Compiler::setMain(const QString &path) {
    post([path](Worker &worker) { worker.setMain(path); });
}

void Compiler::setText(const QString &path, const QString &text) {
    post([path, text](Worker &worker) { worker.world().setText(path, text); });
}

void Compiler::edit(const QString &path, qsizetype start, qsizetype end, const QString &text) {
    post([path, start, end, text](Worker &worker) { worker.world().edit(path, start, end, text); });
}

void Compiler::setBytes(const QString &path, const QByteArray &data) {
    post([path, data](Worker &worker) { worker.world().setBytes(path, data); });
}

void Compiler::remove(const QString &path) {
    post([path](Worker &worker) { worker.world().remove(path); });
}

void Compiler::requestCompile() {
    post([](Worker &worker) { worker.schedule(); });
}

} // namespace typstuff::document
