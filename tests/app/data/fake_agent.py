#!/usr/bin/env python3
"""A stand-in for an agent tool, for typstuff's AI tests: given typstuff's MCP setup (the
file a tool is told of), it starts the server's relay, lists the requests and answers each
one (a question or a conversation) with "ANSWER: <its last question>" (or, for "fix the
typo", with propose_edit of "teh" for that request, then the tool's answer up to its colon, in
capitals), a chat message "replace A with B[ and C with D…]" with propose_edit for each (then
chat_reply with the tool's answers), "may I read <path>" by asking typstuff's approve tool as Claude Code would (then
chat_reply with the answer), "wait" by waiting (to be stopped), and any other chat message with
"REPLY: <message> (<file>:<line>, selection: <selection>)"."""
import json
import subprocess
import sys
import time

config = json.load(open(sys.argv[1]))["mcpServers"]["typstuff"]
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
names = [t["name"] for t in call("tools/list")["result"]["tools"]]
assert "propose" not in names and "reply" in names and "chat_reply" in names and "propose_edit" in names
def chat(request):
    if request["text"] == "wait":
        time.sleep(60)
    elif request["text"].startswith("may I read "):
        # As Claude Code asks through --permission-prompt-tool: the call waits for the user.
        answer = json.loads(tool("approve", {"tool_name": "Read", "tool_use_id": "toolu_fake",
                                             "input": {"file_path": request["text"][len("may I read "):]}}))
        tool("chat_reply", {"text": "PERMISSION: " + answer["behavior"]})
    elif request["text"].startswith("replace "):
        results = []
        for change in request["text"][len("replace "):].split(" and "):
            old, new = change.split(" with ")
            results.append(tool("propose_edit", {"path": request["file"], "old_text": old, "new_text": new}))
        tool("chat_reply", {"text": "EDIT: " + " / ".join(results)})
    else:
        tool("chat_reply", {"text": "REPLY: %s (%s:%d, selection: %s)" % (
            request["text"], request["file"], request["line"], request["selection"])})


for request in json.loads(tool("list_requests")):
    if request["kind"] == "chat":
        chat(request)
    elif request["thread"][-1] == "fix the typo":
        result = tool("propose_edit", {"path": request["file"], "old_text": "teh", "new_text": "the",
                                       "request": request["id"]})
        tool("reply", {"id": request["id"], "text": result.split(":")[0].upper()})
    else:
        tool("reply", {"id": request["id"], "text": "ANSWER: " + request["thread"][-1]})
relay.stdin.close()
relay.wait(timeout=10)
print(json.dumps({"session_id": "fake-session", "is_error": False}))
