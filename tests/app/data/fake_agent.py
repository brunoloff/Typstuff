#!/usr/bin/env python3
"""A stand-in for an agent tool, for PeerType's AI tests: given PeerType's MCP setup (the
file a tool is told of), it starts the server's relay, lists the requests and answers each
one: a fill-in with "FILLED: <request>", a question with "ANSWER: <question>"."""
import json
import subprocess
import sys

config = json.load(open(sys.argv[1]))["mcpServers"]["peertype"]
relay = subprocess.Popen([config["command"], *config["args"]], stdin=subprocess.PIPE,
                         stdout=subprocess.PIPE, text=True)
counter = 0


def call(method, params=None):
    global counter
    counter += 1
    relay.stdin.write(json.dumps({"jsonrpc": "2.0", "id": counter, "method": method,
                                  "params": params or {}}) + "\n")
    relay.stdin.flush()
    return json.loads(relay.stdout.readline())


def tool(name, arguments=None):
    reply = call("tools/call", {"name": name, "arguments": arguments or {}})
    return reply["result"]["content"][0]["text"]


call("initialize", {"protocolVersion": "2025-06-18", "capabilities": {},
                    "clientInfo": {"name": "fake", "version": "1"}})
assert any(t["name"] == "propose" for t in call("tools/list")["result"]["tools"])
for request in json.loads(tool("list_requests")):
    if request["kind"] == "fill":
        text = "FILLED: " + request["thread"][0]
        if len(request["thread"]) > 2:
            text += " (" + request["thread"][-1] + ")"
        tool("propose", {"id": request["id"], "text": text})
    else:
        tool("reply", {"id": request["id"], "text": "ANSWER: " + request["thread"][-1]})
relay.stdin.close()
relay.wait(timeout=10)
print(json.dumps({"session_id": "fake-session", "is_error": False}))
