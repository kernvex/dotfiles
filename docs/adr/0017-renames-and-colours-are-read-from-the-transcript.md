# Renames and colours are read back from Claude's transcript, and probed on every version

A handle and a conversation colour are each one value with two ends: tmux (`prefix ,`,
the group's colour) and Claude (`/rename`, `/color`). The tmux end was already pushed into
Claude by typing the command into its pane. Reading the Claude end back was the open
question, because Claude Code offers no documented way to observe either change.

**What was measured** on Claude Code 2.1.352, in a throwaway conversation on an isolated
tmux server (`-L`, `-f /dev/null`, so no config and no resurrect saves were involved):

- **No hook fires** for `/rename` or `/color`. A logger registered on SessionStart,
  UserPromptSubmit, UserPromptExpansion, Notification, Stop, SessionEnd, ConfigChange,
  MessageDisplay, Pre/PostToolUse and Interrupt saw only the SessionStart of the resume.
- **The transcript records both.** `/color cyan` appends
  `{"type":"agent-color","agentColor":"cyan",…}`; `/color default` appends
  `agentColor: "default"`; `/rename x` appends `custom-title` and `agent-name` entries.
  Claude re-appends these entries later in the file, so the newest one is the value.
- **Typing the command into the pane works** as a push, and the colour **survives
  `claude --resume`**, so a colour is pushed once, not after every resume.
- **The pane title follows a rename** at once (`✳ <name>`), but it also carries Claude's
  own generated summaries and a spinner, so it cannot tell a deliberate rename from an
  automatic title, and it says nothing about colour.

**Decision:** watch each conversation's transcript and take the newest `custom-title`
and `agent-color` entries as Claude's end of the handle and the colour. Use the pane
title only to confirm that a push landed, as the naming harness already does.

## Considered options

- **One-way sync, tmux into Claude only.** Depends on nothing undocumented. Rejected
  because a rename or colour typed inside Claude, the most natural place to type one,
  would silently drift from tmux. That drift is what "one name in two places" exists to
  prevent.
- **Reading the prompt border colour off the screen.** `capture-pane -e` does show it
  (`38;2;…`). Rejected: it depends on a rendering, the theme, and the border being in
  the captured region.

## Consequences

- **This rests on a format the docs call internal and liable to change between
  versions**, so drift must be caught before it is noticed by hand. Two layers do that:
  - parser tests over saved transcript samples, run with every change to this code;
  - a live probe that repeats the measurements above (push, transcript, pane title,
    resume) and cleans up after itself. It runs in the background the first time a new
    Claude Code version starts. A pass records the version; a failure names what
    drifted in a tmux message and in a log file. `/color`, `/rename` and `/exit` are
    local commands, so the probe makes no model calls.
- **A push is only typed into an empty prompt**, at a conversation's start or its next
  *your turn*. Typing over input in progress would corrupt it, and a queued command
  sent mid-turn was never tested.

## Amendment, 2026-12-20 — what "only into an empty prompt" means for each push

The `prefix ,` push (and the one at session start) types `/rename` without waiting for
*your turn*: it runs once, from a hook, with no poll to retry from, and the *your turn*
test needs a stamp a seat without the state hooks never has. Until now it did not check
the input line either, and typed after a draft, so the draft went to Claude as a message
with the command glued to its end.

Every push now types only into an input line read off the screen as empty, never into a
pane in copy mode, and presses Enter only on a line reading exactly `/rename <name>`;
typing that never reads back is deleted again. A push that is held sends nothing, says
why in a tmux message, and leaves the window with its new name, so the two ends differ
until `prefix ,` is pressed again with the draft cleared. That is the price of never
sending a message nobody wrote.

Mid-turn is no longer untested: a `/rename` typed while Claude was working, with
subagents running, ran at once as a local command (2.1.353). The watcher's push-back
still waits for *your turn*, because it can.

Every push, sent or not, is one line in `push.log` in claude-tmux's state folder, so a
message Claude was not meant to get can be traced to what typed it.
