#pragma once

#include <QString>

namespace peertype::app {

// `peertype --mcp <socket>`: what an agent tool starts as PeerType's MCP server (docs/ai.md).
// It relays the tool's stdio, a JSON-RPC message a line, to the running PeerType's local
// socket and back, with no window; it ends when either side does. Returns the exit code.
int runMcpRelay(int argc, char **argv, const QString &socket);

} // namespace peertype::app
