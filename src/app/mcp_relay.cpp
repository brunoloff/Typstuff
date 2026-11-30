#include "app/mcp_relay.hpp"

#include <QCoreApplication>
#include <QLocalSocket>

#include <cstdio>
#include <iostream>
#include <string>
#include <thread>

namespace peertype::app {

int runMcpRelay(int argc, char **argv, const QString &socket) {
    QCoreApplication app(argc, argv);
    QLocalSocket peertype;
    peertype.connectToServer(socket);
    if (!peertype.waitForConnected(5000)) {
        std::fprintf(stderr, "PeerType is not open on this project (%s): %s\n",
                     qPrintable(socket), qPrintable(peertype.errorString()));
        return 1;
    }
    QObject::connect(&peertype, &QLocalSocket::readyRead, [&peertype] {
        const QByteArray bytes = peertype.readAll();
        std::fwrite(bytes.constData(), 1, static_cast<size_t>(bytes.size()), stdout);
        std::fflush(stdout);
    });
    QObject::connect(&peertype, &QLocalSocket::disconnected, &app, &QCoreApplication::quit);
    // The tool's lines, read on a thread of their own, written on the socket's.
    std::thread reader([&peertype, &app] {
        std::string line;
        while (std::getline(std::cin, line)) {
            const QByteArray bytes = QByteArray::fromStdString(line) + '\n';
            QMetaObject::invokeMethod(&peertype, [&peertype, bytes] { peertype.write(bytes); });
        }
        QMetaObject::invokeMethod(&app, &QCoreApplication::quit);
    });
    reader.detach(); // it ends with the process (stdin stays open until the tool closes it)
    return app.exec();
}

} // namespace peertype::app
