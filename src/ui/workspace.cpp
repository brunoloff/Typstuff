#include "ui/workspace.hpp"

#include "latex/latex_ide.hpp"
#include "project/folder_files.hpp"
#include "report/build_info.hpp"
#include "ui/language_map.hpp"

#include <QClipboard>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QSaveFile>

#include <map>

namespace typstuff::ui {
namespace {

Workspace *instance = nullptr;

QString localPath(const QString &folderOrUrl) {
    const QUrl url(folderOrUrl);
    return url.isLocalFile() ? url.toLocalFile() : folderOrUrl;
}


} // namespace

typst::WorldOptions worldOptions(const QString &dataFolder, const project::Settings &settings) {
    return {settings.systemFonts, QDir(dataFolder).filePath(QStringLiteral("packages")),
            settings.allowDownloads};
}

namespace {

// LaTeX's worlds from Settings: formats kept in the data folder, the engine of a document naming
// none, Shelf's downloads. A TeX Live folder chosen goes first on the PATH, where kpathsea and
// the programs PhiTeX runs look.
project::LatexOptions latexOptions(const QString &dataFolder, const project::Settings &settings) {
    const QString path = QString::fromLocal8Bit(qgetenv("PATH"));
    const QString wanted = project::searchPathWith(path, settings.texLivePath);
    if (wanted != path)
        qputenv("PATH", wanted.toLocal8Bit());
    return {QDir(dataFolder).filePath(QStringLiteral("latex")), settings.latexProgram,
            settings.shelfDownloads};
}

} // namespace

Workspace::Workspace(const QString &dataFolder, const session::DeviceKeys &keys, QObject *parent)
    : QObject(parent), settings_(std::make_unique<AppSettings>(
                           dataFolder, QString::fromLatin1(keys.signingPublic.toHex()))),
      dataFolder_(dataFolder) {
    project_ = std::make_unique<project::Project>(worldOptions(dataFolder, settings_->values()));
    project_->setLatexOptions(latexOptions(dataFolder, settings_->values()));
    session_ = std::make_unique<session::LiveSession>(*project_, keys);
    scribe_ = std::make_unique<session::Scribe>(*project_, *session_);
    history_ = std::make_unique<HistoryModel>(*project_);
    carets_ = std::make_unique<PageCarets>(*session_);
    carets_->setTextSource([this](const QString &path) { return project_->doc().text(path); });
    updater_ = std::make_unique<update::Updater>(QStringLiteral(TYPSTUFF_VERSION));
    ai_ = std::make_unique<AiAssistant>(*project_, *settings_);
    spelling_ = std::make_unique<SpellCheck>(
        QDir(dataFolder).filePath(QStringLiteral("words.txt")),
        [this] { return project_->doc().text(mainFile()).value_or(QString()); });
    ai_->setDiagnostics([this] {
        QJsonArray errors;
        for (const QVariant &d : diagnostics_)
            errors.append(QJsonObject::fromVariantMap(d.toMap()));
        return errors;
    });
    scribe_->setExtraFiles([this] {
        doc::Texts extra;
        if (const auto shared = ai_->sharedHistory())
            extra[shared->first] = shared->second;
        return extra;
    });
    bugs_ = std::make_unique<BugRecorder>(dataFolder, *project_, *settings_);
    reload_ = std::make_unique<DevReload>(QCoreApplication::applicationFilePath(), dataFolder,
                                          !report::buildInfo().release);
    if (qEnvironmentVariable("TYPSTUFF_NETWORK") != QStringLiteral("off"))
        QTimer::singleShot(0, updater_.get(), &update::Updater::check); // once the window is up
    localMe_ = session::localPerson(keys);
    applySettings();
    connect(settings_.get(), &AppSettings::changed, this, &Workspace::applySettings);
    connect(scribe_.get(), &session::Scribe::pushed, history_.get(), &HistoryModel::refresh);
    outlineTimer_.setSingleShot(true);
    outlineTimer_.setInterval(400);
    connect(&outlineTimer_, &QTimer::timeout, this, &Workspace::refreshOutline);
    connect(project_.get(), &project::Project::authorshipChanged, &outlineTimer_,
            qOverload<>(&QTimer::start));
    connect(session_.get(), &session::LiveSession::cursorsChanged, &outlineTimer_,
            qOverload<>(&QTimer::start));
    connect(&project_->compiler(), &document::Compiler::compiled, this, &Workspace::takeResult);
    connect(&project_->compiler(), &document::Compiler::lateDiagnostics, this,
            &Workspace::takeLateDiagnostics);
    connect(&project_->compiler(), &document::Compiler::slowCompile, this,
            [this](const QString &note) {
                compileNote_ = note;
                emit compileStatusChanged();
            });
    connect(&project_->compiler(), &document::Compiler::engineFailed, this,
            [this](const QString &message) {
                compileNote_.clear();
                emit compileStatusChanged();
                showMessage(message);
            });
    connect(project_.get(), &project::Project::filesChanged, this, &Workspace::filesChanged);
    connect(project_.get(), &project::Project::unsavedChanged, this, &Workspace::unsavedChanged);
}

Workspace::~Workspace() {
    if (instance == this)
        instance = nullptr;
}

Workspace *Workspace::create(QQmlEngine *, QJSEngine *) {
    Q_ASSERT(instance != nullptr);
    // main() owns it; QML must not delete it.
    QJSEngine::setObjectOwnership(instance, QJSEngine::CppOwnership);
    return instance;
}

void Workspace::setInstance(Workspace *workspace) { instance = workspace; }

QString Workspace::title() const {
    return isOpen() ? QFileInfo(project_->folder()).fileName() : QStringLiteral("typstuff");
}

// Remembered for the folder, so that reopening it compiles the same file.
void Workspace::setMainFile(const QString &path) {
    const QString before = project_->mainFile();
    project_->setMainFile(path);
    if (project_->mainFile() != before) { // another file's pages are no use any more
        latest_.reset();
        pages_.setPages({});
        carets_->setResult(nullptr);
    }
    if (project_->mainFile() == path) {
        try {
            project::saveMainFile(dataFolder_, project_->folder(), path);
        } catch (const std::exception &error) {
            showMessage(QString::fromUtf8(error.what()));
        }
    }
    emit filesChanged();
}

QVariantMap Workspace::language() const {
    return languageMap(project_->documentLanguage(), project_->capabilities());
}

QVariantMap Workspace::languageOf(const QString &path) const {
    return languageMap(language::languageFor(path));
}

bool Workspace::openFolder(const QString &folderOrUrl) {
    bugs_->stop(QStringLiteral("another project was opened"));
    if (isOpen())
        emit aboutToOpen(); // the open project's last state is kept first
    session_->leave();
    exitPreview();
    try {
        // The main file chosen last time, if it is still there, from the first compile on.
        const QString folder = QFileInfo(localPath(folderOrUrl)).canonicalFilePath();
        project_->open(localPath(folderOrUrl), me_, project::loadMainFile(dataFolder_, folder));
    } catch (const std::exception &error) {
        showMessage(QString::fromUtf8(error.what()));
        return false;
    }
    latest_.reset();
    pages_.setPages({});
    carets_->setResult(nullptr);
    diagnostics_.clear();
    newFolders_.clear(); // the last project's
    compileStatus_ = QStringLiteral("Compiling…");
    project::rememberRecent(dataFolder_, project_->folder(), QDateTime::currentSecsSinceEpoch());
    refreshOutline();
    if (const QStringList missing = project_->missingSubmodules(); !missing.isEmpty())
        showMessage(QStringLiteral("%1 is a git submodule that is not checked out here, so its "
                                   "files are missing: run “git submodule update --init” in "
                                   "the project, then open it again.")
                        .arg(missing.join(QStringLiteral(", "))));
    emit recentsChanged();
    emit opened();
    emit compiled();
    return true;
}

void Workspace::showingPages(int first, int last) {
    if (first < 0 || last < 0)
        return;
    pageSource_->setVisible(static_cast<std::size_t>(first), static_cast<std::size_t>(last));
}

bool Workspace::newFile(const QString &path) {
    const QString trimmed = path.trimmed();
    const QString name =
        trimmed.contains(QLatin1Char('.'))
            ? trimmed
            : trimmed + QLatin1Char('.') + project_->documentLanguage().extension();
    if (project_->addFile(name, {}))
        return true;
    const QString why = !project::isProjectPath(name)
                            ? QStringLiteral("it is not inside the project")
                        : project_->doc().text(name) ? QStringLiteral("it exists already")
                        : !project::isTextPath(name) ? QStringLiteral("it is not a text file")
                                                     : QStringLiteral("the project refused it");
    showMessage(QStringLiteral("“%1” cannot be made: %2.").arg(name, why));
    return false;
}

void Workspace::saveAndPush() {
    if (save())
        scribe_->saveAndPush();
}

void Workspace::saveAndPushWith(const QVariantMap &messages) {
    if (save())
        scribe_->saveAndPush(messages);
}

QStringList Workspace::otherFiles() const {
    QStringList others;
    for (const auto &[path, bytes] : project_->binaries())
        others << path;
    return others;
}

void Workspace::finish(std::chrono::milliseconds timeout) {
    if (!isOpen())
        return;
    save();
    if (!settings_->values().pushOnQuit)
        return;
    const auto covered = [this] {
        return !scribe_->busy() && doc::attributedStages(project_->doc(), scribe_->since()).empty();
    };
    if (covered() || !scribe_->scribeDevice())
        return;
    QEventLoop wait;
    QTimer limit;
    limit.setSingleShot(true);
    connect(&limit, &QTimer::timeout, &wait, &QEventLoop::quit);
    connect(scribe_.get(), &session::Scribe::pushed, &wait, &QEventLoop::quit);
    limit.start(timeout);
    scribe_->saveAndPush();
    wait.exec();
}

void Workspace::closeProject() {
    if (!isOpen())
        return;
    emit aboutToOpen(); // the place is kept for next time
    finish(std::chrono::seconds(15));
    session_->leave();
    exitPreview();
    project_->close();
    latest_.reset();
    pages_.setPages({});
    carets_->setResult(nullptr);
    diagnostics_.clear();
    newFolders_.clear();
    compileStatus_.clear();
    emit opened();
    emit compiled();
    // The welcome's cards read again: the project's last commit is a later one than when it
    // opened (its saves were commits).
    emit recentsChanged();
}

bool Workspace::removeFile(const QString &path) { return project_->removeFile(path); }

bool Workspace::save() {
    try {
        project_->save();
        return true;
    } catch (const std::exception &error) {
        showMessage(QString::fromUtf8(error.what()));
        return false;
    }
}

void Workspace::exportPdf(const QUrl &file) {
    const QString path = file.isLocalFile() ? file.toLocalFile() : file.toString();
    project_->compiler().withWorld(
        [](document::DocumentWorld &world, const document::CompiledDocument *latest) {
            using Pdf = std::optional<std::pair<QByteArray, int>>;
            const auto pdf = latest == nullptr ? std::nullopt : world.pdf(*latest);
            return pdf ? Pdf({*pdf, static_cast<int>(latest->pages().size())}) : Pdf();
        },
        [this, path](const std::optional<std::pair<QByteArray, int>> &pdf) {
            QSaveFile out(path);
            if (!pdf)
                showMessage(QStringLiteral("The document has errors; fix them to export a PDF."));
            else if (!out.open(QIODevice::WriteOnly) || out.write(pdf->first) < 0 || !out.commit())
                showMessage(QStringLiteral("Could not write %1: %2").arg(path, out.errorString()));
            else
                emit pdfExported(path, pdf->second);
        });
}

// On text, its place; elsewhere (a figure, a shape) Typst's jump to what made it, or failing
// that the nearest text.
void Workspace::jumpFromClick(int page, double x, double y) {
    const std::shared_ptr<document::CompiledDocument> result = latest_;
    if (!result || page < 0)
        return;
    const auto nearest = result->positionAt(static_cast<std::size_t>(page), x, y);
    // Places on the pages are in the text they were compiled from (with the errors shown as
    // code, maybe): the carets know where those are now.
    const auto now = [this](const QString &path, qsizetype position) {
        return carets_->currentPosition(path, static_cast<int>(position));
    };
    if (nearest && nearest->exact) {
        emit clickedTo(nearest->path, now(nearest->path, nearest->position), true);
        return;
    }
    if (!project_->capabilities().jumpFromClick) {
        if (nearest)
            emit clickedTo(nearest->path, now(nearest->path, nearest->position), false);
        return;
    }
    project_->compiler().withWorld(
        [result, page, x, y](document::DocumentWorld &world, const document::CompiledDocument *) {
            return world.jumpFromClick(*result, static_cast<std::size_t>(page), x, y);
        },
        [this, nearest, now](std::optional<document::SourcePosition> target) {
            if (target)
                emit clickedTo(target->path, now(target->path, target->position), false);
            else if (nearest)
                emit clickedTo(nearest->path, now(nearest->path, nearest->position), false);
        });
}

void Workspace::complete(const QString &path, int position, bool explicitRequest) {
    if (!project_->capabilities().completion) {
        emit completionsReady(path, position, position, {});
        return;
    }
    if (latexDocument()) { // the syntax tree's, over the texts as they are now
        const doc::Texts texts = project_->doc().texts();
        const document::Completions found = latex::complete(texts, path, position);
        const auto readings = offersLabels(found)
                                  ? latex::labelReadings(texts, project_->mainFile())
                                  : std::vector<document::LabelReading>();
        emit completionsReady(path, position, static_cast<int>(found.from),
                              completionItems(found, readings));
        return;
    }
    using Found = std::pair<document::Completions, std::vector<document::LabelReading>>;
    project_->compiler().withWorld(
        [path, position, explicitRequest](document::DocumentWorld &world,
                                          const document::CompiledDocument *latest) {
            document::Completions completions =
                world.complete(latest, path, position, explicitRequest);
            // Labels among them: what a reference to each would read, from the same compile.
            auto readings = offersLabels(completions) ? world.labels(latest)
                                                      : std::vector<document::LabelReading>();
            return Found{std::move(completions), std::move(readings)};
        },
        [this, path, position](const Found &found) {
            emit completionsReady(path, position, static_cast<int>(found.first.from),
                                  completionItems(found.first, found.second));
        });
}

void Workspace::dismissMessage() { showMessage({}); }

void Workspace::copyToClipboard(const QString &text) {
    QGuiApplication::clipboard()->setText(text);
}

void Workspace::showMessage(const QString &text) {
    message_ = text;
    emit messageChanged();
}

} // namespace typstuff::ui
