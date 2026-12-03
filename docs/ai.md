# The AI assistant

typstuff lets an AI agent (Claude Code, Codex, Gemini CLI, or any other agent tool) help with
the document: fill in a passage, answer a question about the text, and later rewrite a
selection or review a chapter. The agent never writes the files. Everything it does comes back
as a **proposal** in the document, which you accept or reject; accepting is an ordinary edit,
which you can undo, shared with the session like any other.

This document records the design as discussed, and what the first version implements.

## Ways of asking

| Kind | How | What comes back |
|---|---|---|
| **Fill in** | `#ai[fill this in please]` in the text | `#ai([fill this in please], [the proposal])`: the proposal shown on the pages, with Accept, Reject and Refine |
| **Question** | `#ai-question[my question]` | `#ai-question([my question], [the answer], [a follow-up], …)`: a thread at that place; the text is not changed |
| **On a selection** | Select, then the right button's AI assistant ▸ Improve the writing / Shorten / Fix spelling and grammar / Translate… / Ask about the selection… (Ctrl+Shift+A) | Proposed edits as tracked changes: marked in the source, the old text struck and the new shown in the panel and at the cursor, accepted or rejected one by one or all at once |
| **From an error** | "Ask AI to fix" on an error's card in the source, or the sparkles of an error in the Problems list | A chat request with the error's message and its text as the selection |
| **A review** | "Review chapter 3 for typos and consistency" in the AI panel | Many proposed edits, each in the thread and marked in the source, "Accept all" or "Reject all" |
| **In the conversation** | The AI panel's box: "Ask, or ask for an edit…" | An answer in the panel's thread, and edits anywhere in the project, each accepted or rejected there |

The requests are written in the document, so collaborators see them, they survive restarts, and
`git` records them while they are there. typstuff defines `ai` and `ai-question` in Typst's
library inside the app, so files need no import (the plain `typst` command outside typstuff
does not know them; requests are meant to be resolved, and accepting one leaves plain Typst).

On the pages, a request shows as a small badge: a sparkle for `#ai`, a question mark for
`#ai-question`, light while it waits and filled once the assistant has answered; a fill-in's
proposal follows its badge, its text marked in green. The request's own text is laid over the
badge, invisible and squeezed to its width, so that a click on the badge puts the cursor in the
request. With the cursor in one (on the pages), its card in the dock under the pages shows it:
a request not sent yet in a box to write (Enter or **Send** sends it), the assistant's answers
under it (a proposal, a question's thread), **Accept** (the proposal replaces the whole call),
**Reject** (the proposal goes, the request stays), **Remove**, and a box to **refine** ("warmer,
please") or ask a follow-up. Brackets typed without their pair are escaped, so the call still
closes where it should.

The formatting toolbar ends with the assistant's two buttons, on their own: **Ask the AI to write
here** adds `#ai[]` at the cursor and **Ask the AI a question here** `#ai-question[]` (the
selection, if any, becomes their text). On the pages, the dock then shows the new request with
its box ready to write in.

## The connection: MCP

The agent talks to typstuff through the **Model Context Protocol**, which the main agent tools
speak (Claude Code, OpenAI's Codex CLI, Gemini CLI, OpenCode, Goose; Cursor, VS Code's Copilot
agent mode, Windsurf, Zed).

- The running app listens on a local socket for the open project.
- `typstuff --mcp <socket>` is a small relay the agent starts over stdio (the one transport every
  client supports): it passes the messages between the agent and the app, which implements the
  MCP methods (`initialize`, `tools/list`, `tools/call`).
- The tools:
  - `list_requests`: the open requests, each with its id, kind, file and line, the prompt or the
    thread, and the text around it.
  - `read_file(path)`: a project file's text as it is now (the session's, not only the disk's).
  - `project_info`: the files, the main file, the outline and the compile errors.
  - `propose(id, text)`: a proposal for a fill-in request (Typst markup).
  - `reply(id, text)`: an answer in a question's thread.
  - `chat_reply(text)`: a message in the AI panel's conversation.
  - `propose_edit(path, old_text, new_text)`: a change anywhere in the project, waiting in the
    conversation for Accept or Reject. `old_text` must occur exactly once in the file, or the
    tool refuses, saying how often it occurs.

## The conversation

The rail's AI tab shows the project's conversation with the agent: its history, oldest first,
as a thread. The open `#ai` and `#ai-question` requests are listed above it with their state,
each going to its place when clicked, and so are the history's lines about a request while it is
still in the text.

The box at the bottom ("Ask, or ask for an edit…") sends a **chat request**: the message with
where you were, the file, the cursor's line and the selected text, if any. It runs the tool as
`#ai` requests do (on demand, the same prompt, which explains the chat's tools), and
`list_requests` gives the agent the message with that context and the text around the cursor.
The agent answers with `chat_reply`, and changes the text with `propose_edit`: nothing changes
until you accept. Each proposed edit shows in the thread as its file and line, the old text
struck out and the new; **Accept** applies it as your edit (undone with Ctrl+Z, seen by the
editors and the session like any other), **Reject** drops it. Both are in the history. A file
that changed since the proposal must still hold the old text once, or the edit is not applied
and the panel says why.

Proposed edits are tracked changes in the source too: the text an edit would replace is tinted
in the assistant's purple and underlined, and with the cursor in it a card shows the old text
and the new, with Accept and Reject. With several waiting (a review), the panel offers **Accept
all** and **Reject all**. An edit waits until it is decided, across restarts: the waiting ones
are read back from the history when the project opens (with a shared history, collaborators
see them too).

While the tool runs, the panel says so under the thread, with **Stop**: the run is ended, what
was sent waits no more, and the thread notes it.

The right button's **AI assistant** menu sends the selection with an instruction (Improve the
writing, Shorten, Fix spelling and grammar), or opens the box with a draft to finish
(Translate…, Ask about the selection…; Ctrl+Shift+A). An error's card in the source, and each
error in the Problems list, has **Ask AI to fix**: a chat request with Typst's message and
hint, the error's place, and its text as the selection.

## Waking the agent

The agent should sit idle, at no cost, until there is a request. From Claude Code's
documentation (checked):

1. **On demand (the default, and the first version's):** typstuff runs the tool's one-shot mode
   for each request, in the project folder, with typstuff's MCP setup:
   `claude -p "<request>" --mcp-config <file> --allowedTools "mcp__typstuff__*" --output-format json`
   (`--resume <session>` to go on with the project's conversation). Nothing runs between
   requests. Other tools have the same shape (`codex exec …`, `gemini -p …`); each needs its
   MCP setup given its own way.
2. **An attached session (later):** you run the agent in the folder yourself; it runs a small
   `typstuff wait` in the background, which ends when there is a request, and the agent is woken
   when it does (Claude Code does this; most other tools would check every few minutes instead).
3. *Not used:* a tool call that blocks until a request (cut off after 5–30 minutes of silence),
   and Claude Code's "channels" (meant for this, but a research preview with sign-in limits).

## Tools: one design, a preset each

The design is the same for every tool. What differs is a small **preset**: the command that runs
a request, where the tool takes its MCP setup, and whether it can stay attached. typstuff knows
some tools (the first version: Claude Code), and a **custom command** covers any other:
`{prompt}` and `{mcp_config}` in it are filled in.

Claude Code's preset runs the model chosen in the AI popover (**Model**: Sonnet, the default;
Opus; Haiku; or Default, Claude Code's own), as `--model <model>`. The setting is `aiModel` in
`settings.json`, where a full model name can be written too. A custom command names its own.

typstuff keeps the conversations itself: each request carries its thread (the request, the
previous proposal, your refinement), so the agent needs no memory of its own and any tool can
pick a request up. Where a tool can resume its own session, typstuff also keeps that session's
id for the project.

## History: per repository, local or shared

Each project keeps its AI history under `.typstuff/ai/` in its folder: every request, proposal,
answer and outcome (accepted, rejected, removed), with who asked, when, and which tool answered.
(A project's old `.peertype/` folder, from before the app was renamed, becomes `.typstuff/`
when the project is opened, unless it has a `.typstuff/` already.)

- **Local only** (the default): `.typstuff/ai/` gets a `.gitignore`, so the history stays on
  this computer and never goes into the project's commits.
- **Shared:** no `.gitignore`: the history is committed with the project, for collaborators and
  your other computers.

The choice is in the AI button's popover, per project; the popover also opens the
conversation.

## Safety

- The agent only proposes; the files change when you accept, as your edit.
- Each tool runs in the project folder with only typstuff's MCP tools allowed (for Claude Code,
  `--allowedTools "mcp__typstuff__*"`); it can still read the folder, as any tool you start there.
- A collaborator's request is answered by the agent on the device that sends it.

## The first version

- `#ai[…]` and `#ai-question[…]` in the text, rendered on the pages; their card with Send,
  Accept, Reject, Remove and a refine or follow-up field.
- The MCP relay and server with the tools above.
- On-demand runs with the Claude Code preset, or a custom command; the project's Claude Code
  session resumed.
- The AI button: the tool and its state, the open requests (Send all), the history (local or
  shared), the last error.
- The AI panel: the conversation, the requests, the box with its context, the proposed edits
  with Accept and Reject (all at once for a review), Stop.
- Proposed edits marked in the source, with their card at the cursor; kept across restarts.
- The selection's AI menu, and Ask AI to fix on errors.
- Later: attached sessions; presets for other tools (a custom command covers them now).
