#include "app_fixture.hpp"

#include <QClipboard>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QKeySequence>
#include <QProcess>
#include <QQuickWindow>

namespace typstuff::testing {
namespace {

bool writeText(const QString &full, const QByteArray &bytes) {
    QDir().mkpath(QFileInfo(full).path());
    QFile file(full);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        qWarning("AppFixture cannot write %s", qPrintable(full));
        return false;
    }
    return file.write(bytes) == bytes.size();
}

// git in folder; false (with a warning) when it fails.
bool runGit(const QString &folder, const QStringList &arguments, QString *out = nullptr) {
    QProcess process;
    process.setWorkingDirectory(folder);
    process.start(QStringLiteral("git"), arguments);
    if (!process.waitForFinished(30000) || process.exitCode() != 0) {
        qWarning("git %s failed in %s: %s", qPrintable(arguments.join(QLatin1Char(' '))),
                 qPrintable(folder), process.readAllStandardError().constData());
        return false;
    }
    if (out != nullptr)
        *out = QString::fromUtf8(process.readAllStandardOutput());
    return true;
}

// A repository in root with its files committed and pushed to a bare remote beside it.
bool makeRepository(const QString &root, const QString &remote) {
    const QString parent = QFileInfo(remote).path();
    const QList<QStringList> steps = {
        {QStringLiteral("init"), QStringLiteral("-q"), QStringLiteral("-b"),
         QStringLiteral("main")},
        {QStringLiteral("config"), QStringLiteral("user.name"), QStringLiteral("Tester")},
        {QStringLiteral("config"), QStringLiteral("user.email"),
         QStringLiteral("tester@example.org")},
        {QStringLiteral("remote"), QStringLiteral("add"), QStringLiteral("origin"), remote},
        {QStringLiteral("add"), QStringLiteral("-A")},
        {QStringLiteral("commit"), QStringLiteral("-q"), QStringLiteral("-m"),
         QStringLiteral("First")},
        {QStringLiteral("push"), QStringLiteral("-q"), QStringLiteral("origin"),
         QStringLiteral("main")}};
    if (!runGit(parent, {QStringLiteral("init"), QStringLiteral("-q"), QStringLiteral("--bare"),
                         QStringLiteral("-b"), QStringLiteral("main"), remote}))
        return false;
    for (const auto &step : steps)
        if (!runGit(root, step))
            return false;
    return true;
}

} // namespace

QString AppFixture::makeProject(const QVariantMap &files, bool git) {
    auto folder = std::make_unique<QTemporaryDir>();
    if (!folder->isValid())
        return {};
    const QString root = folder->filePath(QStringLiteral("project"));
    QDir().mkpath(root);
    for (auto it = files.cbegin(); it != files.cend(); ++it)
        if (!writeText(QDir(root).filePath(it.key()), it.value().toString().toUtf8()))
            return {};
    if (git && !makeRepository(root, folder->filePath(QStringLiteral("remote.git"))))
        return {};
    folders_.push_back(std::move(folder));
    return root;
}

QString AppFixture::copyFolder(const QString &source) {
    const QString root = makeProject({});
    if (root.isEmpty())
        return {};
    QDirIterator files(source, QDir::Files | QDir::NoDotAndDotDot, QDirIterator::Subdirectories);
    while (files.hasNext()) {
        const QString full = files.next();
        const QString target = QDir(root).filePath(QDir(source).relativeFilePath(full));
        QDir().mkpath(QFileInfo(target).path());
        if (!QFile::copy(full, target)) {
            qWarning("AppFixture could not copy %s", qPrintable(full));
            return {};
        }
    }
    return root;
}

QString AppFixture::env(const QString &name) const {
    return qEnvironmentVariable(qPrintable(name));
}

QString AppFixture::readFile(const QString &folder, const QString &path) const {
    QFile file(QDir(folder).filePath(path));
    if (!file.open(QIODevice::ReadOnly))
        return {};
    return QString::fromUtf8(file.readAll());
}

bool AppFixture::writeFile(const QString &folder, const QString &path, const QString &text) {
    return writeText(QDir(folder).filePath(path), text.toUtf8());
}

bool AppFixture::exists(const QString &folder, const QString &path) const {
    return QFileInfo::exists(QDir(folder).filePath(path));
}

QStringList AppFixture::entries(const QString &folder) const {
    return QDir(folder).entryList(QDir::AllEntries | QDir::NoDotAndDotDot, QDir::Name);
}

bool AppFixture::copyData(const QString &name, const QString &folder, const QString &path) {
    QFile source(QStringLiteral(TYPSTUFF_APP_TEST_DATA "/") + name);
    if (!source.open(QIODevice::ReadOnly)) {
        qWarning("AppFixture has no test data %s", qPrintable(name));
        return false;
    }
    return writeText(QDir(folder).filePath(path), source.readAll());
}

bool AppFixture::grabWindow(QObject *window, const QString &file) const {
    auto *quick = qobject_cast<QQuickWindow *>(window);
    if (!quick) {
        qWarning("AppFixture::grabWindow: not a window");
        return false;
    }
    return quick->grabWindow().save(file);
}

namespace {

// A Shortcut's sequence property: text ("Ctrl+G") or a standard key (its bindings here).
QList<QKeySequence> sequencesOf(const QVariant &value) {
    if (value.typeId() == QMetaType::QString)
        return {QKeySequence(value.toString(), QKeySequence::PortableText)};
    if (value.canConvert<int>() && value.typeId() != QMetaType::QKeySequence)
        return QKeySequence::keyBindings(static_cast<QKeySequence::StandardKey>(value.toInt()));
    return {value.value<QKeySequence>()};
}

} // namespace

QStringList AppFixture::shortcutKeys(QObject *root) const {
    QStringList out;
    if (root == nullptr)
        return out;
    for (QObject *child : root->findChildren<QObject *>()) {
        if (!child->inherits("QQuickShortcut")) // a QML type made of Shortcut too
            continue;
        QVariantList values = child->property("sequences").toList();
        values.append(child->property("sequence"));
        for (const QVariant &value : values)
            for (const QKeySequence &keys : sequencesOf(value))
                if (!keys.isEmpty())
                    out.append(keys.toString(QKeySequence::PortableText));
    }
    out.removeDuplicates();
    return out;
}

QString AppFixture::keySequence(const QString &text) const {
    return QKeySequence(text, QKeySequence::PortableText).toString(QKeySequence::PortableText);
}

QString AppFixture::dataFolder() const { return qEnvironmentVariable("TYPSTUFF_DATA_DIR"); }

bool AppFixture::hasLatexEngine() const {
#ifdef TYPSTUFF_LATEX
    return true;
#else
    return false;
#endif
}

QString AppFixture::clipboardText() const { return QGuiApplication::clipboard()->text(); }

void AppFixture::setClipboardText(const QString &text) {
    QGuiApplication::clipboard()->setText(text);
}

QString AppFixture::git(const QString &folder, const QStringList &arguments) const {
    QString out;
    return runGit(folder, arguments, &out) ? out : QString();
}

} // namespace typstuff::testing
