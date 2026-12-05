#include "project/project.hpp"

#include "project/app_folder.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>

namespace typstuff::project {

Project::Project(const typst::WorldOptions &options, QObject *parent)
    : QObject(parent), options_(options), compiler_(project::worldFactory(backend_, options, {})),
      doc_(std::make_unique<doc::ProjectDoc>()) {
    qRegisterMetaType<typstuff::doc::FileChange>();
    settle_.setSingleShot(true);
    settle_.setInterval(200);
    connect(&settle_, &QTimer::timeout, this, &Project::readChangedFiles);
    connect(&watcher_, &QFileSystemWatcher::fileChanged, this, [this](const QString &file) {
        changedOnDisk_ << file;
        settle_.start();
    });
}

Project::~Project() = default;

void Project::open(const QString &folder, const doc::ClientInfo &me, const QString &mainFile) {
    const QFileInfo info(folder);
    if (!info.isDir() || !info.isReadable())
        throw ProjectError("Not a folder that can be read: " + folder.toStdString());
    folder_ = info.canonicalFilePath();
    adoptOldAppFolder(folder_); // .peertype, from when the app was called PeerType
    me_ = me;
    authorship_ = Authorship();
    mePerson_ = authorship_.person({me.name, me.email});
    repository_ = git::Repository::find(folder_);
    prefix_ = repository_ ? QDir(repository_->root()).relativeFilePath(folder_) : QString();
    if (prefix_ == QStringLiteral("."))
        prefix_.clear();
    origin_ = readOrigin();
    mainFile_ = mainFile; // kept by load if the folder has it, so the first compile is of it
    load(readFolder(folder_));
}

void Project::close() {
    settle_.stop();
    changedOnDisk_.clear();
    folder_.clear();
    repository_.reset();
    prefix_.clear();
    origin_ = {};
    mainFile_.clear();
    load({});
}

Origin Project::readOrigin() const {
    if (!repository_)
        return {};
    const std::optional<QByteArray> head = repository_->resolve(QStringLiteral("HEAD"));
    if (!head)
        return {};
    const git::TreeFiles files = repository_->files(*head, prefix_);
    std::vector<QByteArray> ids;
    for (const auto &[path, file] : files)
        if (isTextPath(path) && !isHiddenPath(path) && file.mode != QStringLiteral("160000"))
            ids.push_back(file.blob);
    const auto contents = repository_->blobs(ids);
    Binaries blobs;
    for (const auto &[path, file] : files)
        if (const auto found = contents.find(file.blob);
            !isHiddenPath(path) && found != contents.end())
            blobs[path] = found->second;
    Origin origin{*head, classify(blobs).texts, submodulesIn(files), {}, {}};
    for (const auto &[path, file] : files)
        origin.committed.insert(path);
    // A submodule's files are part of the project's text (to compile, edit and share), as of
    // the commit the project points it at: unchanged, they are nobody's edits.
    origin.texts.merge(submoduleTexts(folder_, origin.submodules));
    origin.submoduleKey = submoduleKey(folder_, origin.submodules);
    return origin;
}

QStringList Project::missingSubmodules() const {
    QStringList missing;
    for (const Submodule &submodule : origin_.submodules)
        if (!openSubmodule(folder_, submodule.path))
            missing.append(submodule.path);
    return missing;
}

QByteArray Project::sessionKey() const { return doc_->base() + origin_.submoduleKey; }

void Project::load(const Binaries &disk) {
    const FolderFiles files = classify(disk);
    binaries_ = files.binaries;
    onDisk_ = files.texts;
    doc_ = std::make_unique<doc::ProjectDoc>();
    // The commit's text is the shared start; outside a repository, the folder is.
    const QByteArray start = origin_.commit.isEmpty() ? QByteArray("folder:") + folder_.toUtf8()
                                                      : origin_.commit + origin_.submoduleKey;
    const doc::Texts &seed = origin_.commit.isEmpty() ? files.texts : origin_.texts;
    if (!doc_->apply(doc::ProjectDoc::seedUpdate(start, seed)))
        throw ProjectError("The starting state could not be built");
    startSnapshot_ = doc_->snapshot();
    doc_->registerClient(me_);
    doc_->setBase(origin_.commit);
    // What the working tree changed since the commit is this device's own work.
    for (const doc::FileChange &change : doc::differences(seed, files.texts)) {
        if (change.kind == doc::FileChange::Kind::Added)
            doc_->addFile(change.path, change.inserted);
        else if (change.kind == doc::FileChange::Kind::Removed)
            doc_->removeFile(change.path);
        else
            doc_->edit(change.path, change.position, change.removed, change.inserted);
    }
    // A LaTeX world starts again with the folder: no file nor session of the last one stays.
    if (backend_ == Backend::LaTeX)
        compiler_.setEngine(worldFactory());
    feedFiles();
    chooseMainFile(); // its engine and main file before the first compile asks for them
    compiler_.requestCompile();
    watchFiles();
    refreshAuthorship(origin_.commit, mePerson_); // the working tree's changes are this device's
    emit opened();
    emit filesChanged();
    emit unsavedChanged();
}

void Project::feedFiles() {
    for (const auto &[path, bytes] : binaries_)
        compiler_.setBytes(path, bytes);
    for (const auto &[path, text] : doc_->texts())
        feed({doc::FileChange::Kind::Added, path, 0, 0, text});
}

const language::Language &Project::documentLanguage() const { return languageOf(backend_); }

bool Project::inDocumentLanguage(const QString &path) const {
    return &language::languageFor(path) == &documentLanguage();
}

document::WorldFactory Project::worldFactory() const {
    return project::worldFactory(backend_, options_, latexOptions_);
}

// A main file of another language gets a world of its engine, given every file again.
void Project::useBackendOf(const QString &mainFile) {
    const Backend backend = backendOf(mainFile);
    if (backend == Backend::None || backend == backend_)
        return;
    backend_ = backend;
    compiler_.setEngine(worldFactory());
    feedFiles();
}

// Hands a change to the compiler: Typst sources edit by edit, other files whole.
void Project::feed(const doc::FileChange &change) {
    if (change.kind == doc::FileChange::Kind::Removed) {
        compiler_.remove(change.path);
    } else if (change.kind == doc::FileChange::Kind::Added) {
        if (isIncrementalSource(change.path))
            compiler_.setText(change.path, change.inserted);
        else
            compiler_.setBytes(change.path, change.inserted.toUtf8());
    } else if (isIncrementalSource(change.path)) {
        compiler_.edit(change.path, change.position, change.position + change.removed,
                       change.inserted);
    } else if (const auto text = doc_->text(change.path)) {
        compiler_.setBytes(change.path, text->toUtf8());
    }
}

// Keeps the main file if it still exists; otherwise a Typst file, or else a LaTeX one.
void Project::chooseMainFile() {
    if (!paths().contains(mainFile_)) {
        mainFile_ = firstMainCandidate(Backend::Typst);
        if (mainFile_.isEmpty())
            mainFile_ = firstMainCandidate(Backend::LaTeX);
    }
    // The compiler is told even when the choice stands: it may be new to it (a reopened folder).
    if (!mainFile_.isEmpty()) {
        useBackendOf(mainFile_);
        compiler_.setMain(mainFile_);
    }
}

// The backend's usual main file, or else the first file of its language that can be one.
QString Project::firstMainCandidate(Backend backend) const {
    QStringList all = paths();
    all.prepend(languageOf(backend).usualMainFile()); // first, if the project has it
    for (const QString &path : all)
        if (backendOf(path) == backend && canBeMainFile(path))
            return path;
    return {};
}

QStringList Project::paths() const {
    QStringList all;
    for (const auto &[path, text] : doc_->texts())
        all << path;
    return all;
}

bool Project::canBeMainFile(const QString &path) const {
    const std::optional<QString> text = doc_->text(path);
    return text && isMainCandidate(path, *text);
}

void Project::setMainFile(const QString &path) {
    if (!canBeMainFile(path))
        return;
    mainFile_ = path;
    useBackendOf(path);
    compiler_.setMain(path);
    compiler_.requestCompile();
}

// local: this device made them (so peers must hear of them); fromEditor: the editor already
// shows them.
void Project::changed(const std::vector<doc::FileChange> &changes, bool local, bool fromEditor,
                      int person) {
    bool listChanged = false;
    for (const doc::FileChange &change : changes) {
        feed(change);
        authorship_.apply(change, person);
        listChanged |= change.kind != doc::FileChange::Kind::Edited;
        if (!local || !fromEditor)
            emit fileChanged(change.path, change);
    }
    if (changes.empty())
        return;
    if (listChanged) {
        chooseMainFile();
        emit filesChanged();
    }
    compiler_.requestCompile();
    emit authorshipChanged();
    if (local)
        emit editedLocally();
    emit unsavedChanged();
}

bool Project::edit(const QString &path, qsizetype position, qsizetype removed,
                   const QString &inserted) {
    if (!doc_->edit(path, position, removed, inserted))
        return false;
    changed({{doc::FileChange::Kind::Edited, path, position, removed, inserted}}, true, true,
            mePerson_);
    return true;
}

bool Project::replaceText(const QString &path, const QString &text) {
    const std::optional<QString> current = doc_->text(path);
    if (!current)
        return false;
    if (*current == text)
        return true;
    const doc::FileChange change = doc::textDifference(path, *current, text);
    if (!doc_->edit(path, change.position, change.removed, change.inserted))
        return false;
    changed({change}, true, false, mePerson_);
    return true;
}

bool Project::addFile(const QString &path, const QString &text) {
    if (!isProjectPath(path) || !isTextPath(path) || !doc_->addFile(path, text))
        return false;
    changed({{doc::FileChange::Kind::Added, path, 0, 0, text}}, true, true, mePerson_);
    return true;
}

bool Project::addBinary(const QString &path, const QByteArray &bytes) {
    if (!isProjectPath(path) || isTextPath(path))
        return false;
    const QString file = QDir(folder_).filePath(path);
    if (!QFileInfo::exists(file)) {
        QDir().mkpath(QFileInfo(file).path());
        QFile out(file);
        if (!out.open(QIODevice::WriteOnly) || out.write(bytes) != bytes.size())
            return false;
    }
    binaries_[path] = bytes;
    compiler_.setBytes(path, bytes);
    compiler_.requestCompile();
    return true;
}

bool Project::removeFile(const QString &path) {
    const std::optional<QString> text = doc_->text(path);
    if (!text || !doc_->removeFile(path))
        return false;
    changed({{doc::FileChange::Kind::Removed, path, 0, text->size(), {}}}, true, true, mePerson_);
    return true;
}

bool Project::applyRemote(QByteArrayView update, const std::optional<Person> &author) {
    const auto changes = doc_->apply(update);
    if (!changes)
        return false;
    changed(*changes, false, false, author ? authorship_.person(*author) : -1);
    return true;
}

void Project::save() {
    const doc::Texts texts = doc_->texts();
    const QDir root(folder_);
    for (const auto &[path, text] : texts) {
        if (onDisk_.contains(path) && onDisk_.at(path) == text)
            continue;
        const QString full = root.filePath(path);
        QDir().mkpath(QFileInfo(full).path());
        QSaveFile file(full);
        if (!file.open(QIODevice::WriteOnly) || file.write(text.toUtf8()) < 0 || !file.commit())
            throw ProjectError("Could not write " + full.toStdString() + ": " +
                               file.errorString().toStdString());
        onDisk_[path] = text;
    }
    watchFiles(); // saving replaces files, which drops them from the watcher
    for (auto it = onDisk_.begin(); it != onDisk_.end();) {
        if (!texts.contains(it->first) && QFile::remove(root.filePath(it->first)))
            it = onDisk_.erase(it);
        else
            ++it;
    }
    emit saved();
    emit unsavedChanged();
}

bool Project::unsaved() const { return doc_->texts() != onDisk_; }

} // namespace typstuff::project
