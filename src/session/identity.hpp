#pragma once

#include "doc/project_doc.hpp"

#include <QByteArray>
#include <QString>

namespace typstuff::session {

// This device's keys for p2pdc, kept in the data folder: an Ed25519 signing seed (its public
// key names the device to peers) and an X25519 secret. Readable by the user only.
struct DeviceKeys {
    QByteArray signingSeed;     // 32 bytes
    QByteArray recipientSecret; // 32 bytes
    QByteArray signingPublic;   // 32 bytes, derived from the seed
};

// The data folder: TYPSTUFF_DATA_DIR if set, else the platform's app data folder (taken over,
// the first time, from the one the app used while it was called PeerType, or PeerTex).
[[nodiscard]] QString dataFolder();

// Moves the folder from to to when to does not exist yet and from does (copies it when it
// cannot be moved, as to another file system): keys, settings and session secrets move to a
// renamed app. Removes from's parent folder if that leaves it empty. True when it adopted it.
bool adoptFolder(const QString &from, const QString &to);

// Adopts, for the data folder `folder` (.../typstuff/typstuff: the organisation's folder and
// the app's), the one the app had under an old name (.../PeerType/PeerType, else
// .../PeerTex/PeerTex). True when it adopted one; false when there is none or `folder`
// exists already (the old one is then left alone).
bool adoptOldDataFolder(const QString &folder);

// The device's keys from folder/device.json, made and saved on first use. Throws
// std::runtime_error if they cannot be read or saved.
[[nodiscard]] DeviceKeys loadDeviceKeys(const QString &folder);

// Who this device writes as: git's global user.name and user.email, else the login name.
// TYPSTUFF_NAME and TYPSTUFF_EMAIL take precedence (for trying two instances on one computer).
[[nodiscard]] doc::ClientInfo localPerson(const DeviceKeys &keys);

} // namespace typstuff::session
