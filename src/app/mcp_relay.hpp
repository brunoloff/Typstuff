#pragma once

#include <QString>

namespace typstuff::app {

// `typstuff --mcp <socket>`: what an agent tool starts as typstuff's MCP server (docs/ai.md).
// It relays the tool's stdio, a JSON-RPC message a line, to the running typstuff's local
// socket and back, with no window; it ends when either side does. Returns the exit code.
int runMcpRelay(int argc, char **argv, const QString &socket);

} // namespace typstuff::app
