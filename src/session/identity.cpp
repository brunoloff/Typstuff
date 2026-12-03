#include "session/identity.hpp"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QSaveFile>
#include <QStandardPaths>

#include <sodium.h>

#include <stdexcept>

namespace typstuff::session {
namespace {

QByteArray randomBytes(qsizetype size) {
    QByteArray bytes(size, '\0');
    randombytes_buf(bytes.data(), static_cast<std::size_t>(size));
    return bytes;
}

QByteArray publicKeyFor(const QByteArray &seed) {
    QByteArray publicKey(crypto_sign_PUBLICKEYBYTES, '\0');
    QByteArray secret(crypto_sign_SECRETKEYBYTES, '\0');
    crypto_sign_seed_keypair(reinterpret_cast<unsigned char *>(publicKey.data()),
                             reinterpret_cast<unsigned char *>(secret.data()),
                             reinterpret_cast<const unsigned char *>(seed.constData()));
    sodium_memzero(secret.data(), static_cast<std::size_t>(secret.size()));
    return publicKey;
}

QString gitGlobal(const QString &key) {
    QProcess git;
    git.start(QStringLiteral("git"), {QStringLiteral("config"), QStringLiteral("--global"), key});
    if (!git.waitForFinished(5000) || git.exitCode() != 0)
        return {};
    return QString::fromUtf8(git.readAllStandardOutput().trimmed());
}

void saveKeys(const QString &path, const DeviceKeys &keys) {
    const QJsonObject object{
        {QStringLiteral("signingSeed"), QString::fromLatin1(keys.signingSeed.toHex())},
        {QStringLiteral("recipientSecret"), QString::fromLatin1(keys.recipientSecret.toHex())}};
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly) ||
        file.write(QJsonDocument(object).toJson(QJsonDocument::Compact)) < 0 ||
        !file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner) || !file.commit())
        throw std::runtime_error("Could not save the device keys in " + path.toStdString());
}

// Copies a folder's files and folders into `to`, made for them; what cannot be copied is
// logged. False if `to` cannot be made.
bool copyFolder(const QString &from, const QString &to) {
    if (!QDir().mkpath(to))
        return false;
    for (const QFileInfo &entry :
         QDir(from).entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden)) {
        const QString target = QDir(to).filePath(entry.fileName());
        const bool copied = entry.isDir() ? copyFolder(entry.filePath(), target)
                                          : QFile::copy(entry.filePath(), target);
        if (!copied)
            qWarning("typstuff could not copy %s from its old data folder",
                     qPrintable(entry.filePath()));
    }
    return true;
}

} // namespace

bool adoptFolder(const QString &from, const QString &to) {
    if (QFileInfo::exists(to) || !QFileInfo(from).isDir() || !QDir().mkpath(QFileInfo(to).path()))
        return false;
    if (!QDir().rename(from, to))
        return copyFolder(from, to);      // another file system: the old folder is kept
    QDir().rmdir(QFileInfo(from).path()); // the old organisation's folder, once empty
    return true;
}

bool adoptOldDataFolder(const QString &folder) {
    // The organisation's folder and the app's in it are both named after the app.
    const QString base = QFileInfo(QFileInfo(folder).path()).path();
    for (const QString &old : {QStringLiteral("PeerType"), QStringLiteral("PeerTex")})
        if (adoptFolder(base + QLatin1Char('/') + old + QLatin1Char('/') + old, folder))
            return true;
    return false;
}

QString dataFolder() {
    const QString configured = qEnvironmentVariable("TYPSTUFF_DATA_DIR");
    if (!configured.isEmpty())
        return configured;
    const QString folder = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    adoptOldDataFolder(folder);
    return folder;
}

DeviceKeys loadDeviceKeys(const QString &folder) {
    if (sodium_init() < 0)
        throw std::runtime_error("libsodium could not start");
    if (!QDir().mkpath(folder))
        throw std::runtime_error("Could not make the data folder " + folder.toStdString());
    const QString path = QDir(folder).filePath(QStringLiteral("device.json"));
    QFile file(path);
    if (!file.exists()) {
        const QByteArray seed = randomBytes(32);
        DeviceKeys keys{seed, randomBytes(32), publicKeyFor(seed)};
        saveKeys(path, keys);
        return keys;
    }
    if (!file.open(QIODevice::ReadOnly))
        throw std::runtime_error("Could not read " + path.toStdString());
    const QJsonObject object = QJsonDocument::fromJson(file.readAll()).object();
    const QByteArray seed =
        QByteArray::fromHex(object.value(QStringLiteral("signingSeed")).toString().toLatin1());
    const QByteArray secret =
        QByteArray::fromHex(object.value(QStringLiteral("recipientSecret")).toString().toLatin1());
    if (seed.size() != 32 || secret.size() != 32)
        throw std::runtime_error(path.toStdString() + " is damaged");
    return {seed, secret, publicKeyFor(seed)};
}

doc::ClientInfo localPerson(const DeviceKeys &keys) {
    QString name = qEnvironmentVariable("TYPSTUFF_NAME");
    if (name.isEmpty())
        name = gitGlobal(QStringLiteral("user.name"));
    if (name.isEmpty())
        name = qEnvironmentVariable("USER", QStringLiteral("Someone"));
    QString email = qEnvironmentVariable("TYPSTUFF_EMAIL");
    if (email.isEmpty())
        email = gitGlobal(QStringLiteral("user.email"));
    return {keys.signingPublic, name, email, QDateTime::currentMSecsSinceEpoch()};
}

} // namespace typstuff::session
