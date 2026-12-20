# Sessionizer side panel: what to watch for

Landed 2026-12-19, on Claude Code 2.1.352. The spec is
`docs/superpowers/specs/2026-12-18-tmux-sessionizer-side-panel-spec.md`; the
decisions are ADRs 0016 and 0017.

These are the parts nobody could measure before landing, and the known limits.
Each entry says what you would see, why, and what to do.

## Check first

### `!` flashing on every tool call

**You would see:** a session's glyph turning `!` (*needs permission*) for a moment on
every tool call, in a seat running in auto permission mode.

**Why:** the hook treats `PermissionRequest` as *needs permission*. Whether Claude
fires that event when auto mode approves a tool without asking was never measured;
every measurement ran in manual mode.

**Do:** if it happens, the state hook (`bin/.local/bin/claude-tmux-state`) has to tell
an auto-approved request from one that waits on you, or ignore `PermissionRequest`
when the seat is in auto mode.

### A group colour that never reaches a conversation

**You would see:** a coloured group whose conversations keep their old prompt bar
colour after a real turn, and after three turns one tmux message saying the push was
not confirmed.

**Why:** nothing is typed into Claude unless its input line reads as empty. After a
real model turn Claude may show a prompt suggestion in the input box. If that text is
not drawn dim, it reads as a draft, and the push waits. This could only be seen with a
model call, so it was not measured.

**Do:** capture the pane (`tmux capture-pane -e -p -t <pane>`) while a suggestion
shows, and teach the recogniser in `claude-tmux-watch --input` what it looks like.

## Known limits

- **`prefix ,` with a draft in Claude's prompt does not rename Claude.** The push types
  only into an empty input line and presses Enter only on a line reading exactly
  `/rename <name>`, so a draft is never sent. The window is still renamed, and a tmux
  message says Claude was not. Clear the draft and press `prefix ,` again. (Before
  2026-12-20 the push typed after the draft and sent both as one message.)
- **A watcher restart can replay.** If `claude-tmux-watch` crashes and restarts, it
  treats renames and colours since the conversation started as new. If it dies between
  typing a colour push and reading it back, its successor takes that colour for one you
  typed by hand.
- **Keys typed during a refresh.** The picker reloads only after 0.7 s without a
  keypress, but a key pressed in the roughly 0.1 s before a reload can still be lost.
- **Clearing the search box** puts the cursor back on a header, so Enter right after
  does nothing until the cursor moves.
- **`/rename` in a split window** renames the window only from the lowest-numbered
  Claude pane, as `prefix ,` does.
- **Group membership changes** reach the prompt bars at each conversation's next
  *your turn*, never mid-turn.

## Seats

- **A conversation shows no state at all:** first check that the seat's `settings.json`
  has the `claude-tmux-state` hooks. New work seats get them from `claude/work-seat/`;
  a seat created before that has to have the block copied in by hand (see
  `claude/README.md`).
- **Work seats never show `?`:** the work-seat template denies `AskUserQuestion`.

## The drift probe

`claude-tmux-probe` runs once, in the background, the first time a new Claude Code
version starts. A pass is recorded in `~/.local/state/claude-tmux/probe-verified`.

- **A tmux message saying something drifted** names the check that failed; the detail
  is in `~/.local/state/claude-tmux/probe.log`, and the screens of the last run are in
  `probe-last-run`. Renames and colours may stop syncing until the reader is fixed.
- **Re-check by hand** after a fix: `claude-tmux-probe`. It types only local slash
  commands, so it costs no tokens.
- It leaves its typed commands in Claude's prompt history and one entry for its own
  folder in `~/.claude.json`. Both are harmless.

## A window name that reached Claude as a plain message

**You would see:** Claude answering a message that is just a window name, such as
`Tmux`, with no `/rename` in front.

**Cause:** Claude Code itself, not the push. Typing `/remote-control <name>` on 2.1.35x
starts remote control and sends `<name>` on as a message of its own: the prompt history
records only the name, and Claude's transcript shows remote control starting a second
later. Two of three cases carry that trace; the third is in a project that had used
`/remote-control Transcript` before. On 2026-12-14 the same command was still recorded
whole. A real Claude given exactly what the `prefix ,` push types (idle, mid-turn, after
a model turn, pushed twice, in a `claude attach` view) always ran it as `/rename`.

**Do:** start remote control with a bare `/remote-control`, and name the conversation with
`/rename` or `prefix ,`. If a bare message turns up anyway, look in
`~/.local/state/claude-tmux/push.log`. Every push since 2026-12-20 is one line
there: time, how it started (`hook` for `prefix ,`, `track` at session start,
`claude` for a push-back), pane, window, name and outcome. A bare message at a time with
no push line did not come from the push.

## Not the sessionizer: scrollback cut off in one Claude pane

**You would see:** scrolling up in tmux copy mode in a Claude pane stops partway through a
reply, and higher up comes an older fragment of the same reply, with its start missing.
The Claude app shows the whole reply.

**Why:** the pane is running `claude attach <id>`, not `claude`. Picking a conversation
that runs in the background from `claude --resume` turns the pane into an attached view
("Opening the background session …"), which takes over the whole pane the way vim does.
It keeps the conversation to itself and shows tmux only the rows on screen, so nothing it
scrolls ever reaches tmux's history. Above those rows, copy mode shows whatever the pane
held before the attach. Seen on Claude Code 2.1.353 on 2026-12-19. The tmux history,
copy-mode and mouse settings had not changed.

**Check:** `tmux display -p -t <pane> '#{alternate_on}'` prints `1`, and
`ps -o command= -p <claude pid>` shows `claude attach`.

**Do:** read the reply with Claude's own transcript view (Ctrl+O), not tmux copy mode.
For normal scrollback, start the pane's conversations with plain `claude` or
`claude --continue`, not by attaching to a background session.

## Tests that run fish

Some sessionizer tests run fish with a scratch `HOME`. On 2026-12-18 one of them left a
temporary folder in fish's universal `fish_user_paths`, which showed up as a change to
`fish/.config/fish/fish_variables`. Which test did it is not yet pinned down.

**If `git status` shows `fish_variables` changed after a test run,** look for a
`/T/tmp.` path in it and remove it through fish, so running shells see the change:

```fish
set -U fish_user_paths (string match -v -- '*/T/tmp.*' $fish_user_paths)
```
