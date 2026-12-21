# Sessionizer side panel: preview, conversation state, marks, groups, colours

Status: ready-for-agent

Decisions: ADR 0016 (conversation state is stamped by hooks), ADR 0017 (renames and
colours are read from the transcript), and within the constraints of ADR 0004 (tmux
tuned for Claude Code) and ADR 0008 (sessionizer changes go in the fork). Vocabulary:
`CONTEXT.md`, under *Sessionizer*, *Conversation*, and *Status bar* terms.

## Problem Statement

The Ctrl-f picker is a flat list of `[TMUX] <name>` lines and walked directories. It says
nothing about what is inside a session: which windows it has, whether a Claude
conversation in it is working, blocked on a permission prompt, or waiting for me. To find
out, I have to jump in and look, so the session that needs me is found last.

The list also moves. Sessions are listed by name, so every new session lands in the
middle and pushes the others around, and muscle memory for "the third one down" never
forms. Related sessions (the same project's main session, its review sibling, its
`-ask` sidecar) are scattered by the alphabet rather than kept together.

Names and colours drift apart. A window's handle is pushed into Claude when I rename it
in tmux, but a `/rename` typed inside Claude never reaches the window. Claude's `/color`
paints the prompt bar, and nothing in tmux knows about it. The window pills show orange
for any Claude window and purple for everything else, whatever the conversation is.

## Solution

The picker grows a **preview** beside the list, as Telescope has in Neovim. For a live
session it shows that session's windows by index and handle, the panes of any split
window beneath it, and the **conversation state** of each. For a walked directory it
shows the repo's branch and status (for a folder inside a repo, its status within that folder), or the folder's contents.

Every session row carries the **most urgent state** among its panes as a glyph, so the
session that needs me is visible without moving the cursor. The list and preview refresh
about once a second while the picker is open.

**Marks** give sessions permanent numbers, as Harpoon does. Marked sessions are listed
first under a "Marks" header, which is hidden when there are none, and a digit pressed
on an empty search box jumps straight to that mark. **Groups** are named sets of related
sessions I put together by hand. They are listed under their own headers, and a group
name typed into the search box brings up the whole group. Everything else is listed in
the order it was created, so nothing moves when something new appears.

Renames are followed everywhere. A session rename carries its marks and group
membership with it. A window rename reaches Claude, and a `/rename` in Claude reaches
the window, under the same collision rule.

Colours become one value with two ends. A group may carry a **group colour**, worn on
the prompt bar of every conversation in it and on its windows' pills. A `/color` typed by
hand comes back into tmux. A window's pill wears its **conversation colour**, and orange
when there is none.

Because the read side depends on Claude's internal transcript format, a live probe
re-checks it the first time each new Claude Code version starts, and reports any drift
the same day.

## User Stories

### Preview

1. As a tmux user, I want a preview beside the picker list, so that I can see inside a session before I jump to it.
2. As a tmux user, I want the preview to list a live session's windows by index and handle, so that I can see what prefix+1, prefix+2 and prefix+3 will take me to.
3. As a tmux user, I want a split window's panes listed beneath it in the preview, so that a window running two things does not hide one of them.
4. As a tmux user, I want unsplit windows shown without a pane list, so that the common case stays one line per window.
5. As a tmux user, I want the preview of a walked directory in a repo, its top or any folder inside it, to show the repo's branch and a short status (scoped to that folder), so that I know what state a project is in before I open a session on it.
6. As a tmux user, I want the preview of a walked directory in no repo to list its contents, so that the panel is never empty.
7. As a tmux user, I want the popup larger (90% by 80%), with the preview on the right at 45%, so that the preview has room without crowding the list.
8. As a tmux user, I want the preview to move below the list when the terminal is narrow, so that neither half becomes unreadable.

### Conversation state

9. As a Claude Code user, I want each pane's conversation state shown in the preview, so that I can see which conversation is working, blocked or waiting.
10. As a Claude Code user, I want a *working* state while a prompt or a tool is in flight, so that I know not to interrupt.
11. As a Claude Code user, I want a *needs permission* state while a permission prompt is open, so that a blocked conversation is not mistaken for a busy one.
12. As a Claude Code user, I want a *question* state while Claude is asking me something, so that a question waiting on me is visible from outside the session.
13. As a Claude Code user, I want a *your turn* state once a turn has finished, so that I can see which conversations are waiting for my next prompt.
14. As a Claude Code user, I want *your turn* to stay one state rather than aging into "idle", so that the display stays simple.
15. As a Claude Code user, I want the number of running subagents shown beside *working* and *your turn*, so that I can tell a single turn from a fan-out, and see subagents still at work after Claude has handed the turn back.
16. As a Claude Code user, I want panes with no live conversation to show no state, so that shells and editors are not decorated with noise.
17. As a Claude Code user, I want a state to count only while Claude is the pane's foreground program, so that a crashed or exited conversation never shows as *working* forever.
18. As a tmux user, I want every session row to carry one glyph for its most urgent pane, so that I can find the session that needs me without moving the cursor.
19. As a tmux user, I want urgency ranked *needs permission*, *question*, *your turn*, *working*, so that the most blocking state always wins the roll-up.
20. As a tmux user, I want windows in the preview rolled up the same way, so that a split window shows its most urgent pane.
21. As a tmux user, I want each state to have both a distinct shape and a distinct colour, so that states stay readable on a coloured line and to a colour-blind eye.
22. As a tmux user, I want the state glyph drawn in the foreground, so that it never fights the background a colour rule paints on the line.
23. As a tmux user, I want the list and preview to refresh about once a second while the picker is open, so that I can watch *working* turn into *your turn*.

### Stable order

24. As a tmux user, I want sessions listed in the order they were created, oldest first, so that a new session appears at the bottom and nothing above it moves.
25. As a tmux user, I want group members listed in the order they joined, so that a group's layout is as stable as the list's.
26. As a tmux user, I want groups listed in the order they were created, so that sections do not reshuffle.
27. As a tmux user, I want typing a search to rank by match as it does today, so that finding by name is unchanged.

### Marks

28. As a tmux user, I want to give a session a permanent number, so that I can always reach it with the same key.
29. As a tmux user, I want marked sessions listed first under a "Marks" header, so that my most-used sessions are always on top.
30. As a tmux user, I want the "Marks" header hidden when I have no marks, so that an unused feature costs no space.
31. As a tmux user, I want a digit pressed on an empty search box to jump to that mark, so that Ctrl-f then 2 takes me to mark 2.
32. As a tmux user, I want a digit to type normally once the search box has text, so that searching for names with digits still works.
33. As a tmux user, I want `prefix M` to mark the current session at the lowest free number, or unmark it if it is already marked, so that marking where I am is one key.
34. As a tmux user, I want to open my marks in Neovim from the picker, one per line with the line number as the mark number and an empty line as an empty number, so that I can put a session on a specific number or reorder marks the way Harpoon's menu does.
35. As a tmux user, I want unmarking to leave a gap rather than shift later marks, so that no number changes behind my back.
36. As a tmux user, I want marks numbered 1 to 9, so that each is one digit.
37. As a tmux user, I want a marked current session to stay on show in its numbered place, dimmed and not choosable, so that the numbers around it do not shift while I am in it.
38. As a tmux user, I want a mark to name both the session and its directory, so that sibling sessions sharing a directory can each hold their own mark.
39. As a tmux user, I want marks to survive the session being killed and the tmux server restarting, so that a number keeps its meaning.
40. As a tmux user, I want jumping to a mark whose session is gone to recreate it under the same name in the same directory, so that a mark always leads somewhere.
41. As a tmux user, I want a jump refused, with a message naming both directories, when a mark's name is now used by a session in another directory, so that a mark never lands on the wrong session.
42. As a tmux user, I want a mark whose directory no longer exists kept and flagged as missing, with Enter refusing it, so that I decide when it goes.
43. As a tmux user, I want a marked session listed only under Marks and not again under its group, so that the cursor and the search never see it twice.

### Groups

44. As a tmux user, I want to put related sessions into a named group by hand, so that they are listed and found together.
45. As a tmux user, I want `prefix G` to offer my existing groups plus a box for a new name, so that I can put the current session in a group with one key.
46. As a tmux user, I want a "(no group)" choice in the same picker, so that taking a session out of its group is as easy as putting it in.
47. As a tmux user, I want to Tab-select several rows in the Ctrl-f picker and group them with one key, so that I can build a group of three sessions in one go.
48. As a tmux user, I want a session to belong to at most one group, so that group headers never list it twice.
49. As a tmux user, I want each group listed under its own header while the search box is empty, so that the list reads as sections.
50. As a tmux user, I want the headers to disappear while I type, so that half-matching headers do not clutter a search.
51. As a tmux user, I want every grouped row to carry its group's name as a searchable tag, so that typing a group name brings up all its members.
52. As a tmux user, I want group membership to survive the session being killed, with dead members shown dimmed in their group, so that the group remembers its members.
53. As a tmux user, I want Enter on a dead group member to bring it back under its name in its directory, so that reviving one is a single key.
54. As a tmux user, I want a group with no members left to disappear, so that empty headers do not pile up.
55. As a tmux user, I want to rename a group from the `prefix G` picker without touching its members or their order, so that a group's name is mine to change.
56. As a tmux user, I want sibling sessions not grouped just because they share a directory, so that a group always reflects a choice I made.

### Renames

57. As a tmux user, I want marks and group membership to follow a session rename automatically, so that renaming a session never orphans its mark or its group.
58. As a Claude Code user, I want a `/rename` inside Claude to rename its tmux window, so that the handle is equal at both ends whichever end I typed it in.
59. As a Claude Code user, I want a `/rename` that collides with a taken handle to walk to `-2` and have the resolved name pushed back into Claude, so that both ends still match.
60. As a Claude Code user, I want a `/rename` never to rename the tmux session, so that each rename changes exactly one name.
61. As a tmux user, I want any rename to show everywhere within a couple of seconds, even with the picker closed and Claude idle, so that I never see a stale name.
62. As a tmux user, I want moving a project folder on disk treated as a missing directory rather than as a rename, so that the system never guesses where a folder went.

### Colours

63. As a tmux user, I want to give a group a colour, so that its related conversations look related wherever I see them.
64. As a Claude Code user, I want a group's colour applied to the prompt bar of every conversation in its sessions, so that I can see which group I am typing into.
65. As a Claude Code user, I want the group colour shown in Claude's agent view and on claude.ai/code, so that related work is recognisable away from the terminal too.
66. As a tmux user, I want the group's header in the picker tinted with its colour, so that the picker and the prompt bars agree.
67. As a tmux user, I want red, yellow, purple and orange refused as group colours, so that "needs you", "no conversation" and "no colour" are never ambiguous.
68. As a tmux user, I want a group colour to win over a colour rule on the prompt bar, while the colour rule keeps painting the picker line, so that each surface answers one question.
69. As a Claude Code user, I want a colour typed into my prompt only when the prompt is known to be empty, at a conversation's start or its next *your turn*, so that a push never corrupts input I am typing.
70. As a Claude Code user, I want a `/color` I type by hand in a grouped conversation to become the group's colour, so that the colour can be set from either end.
71. As a Claude Code user, I want the other conversations in that group to follow at their next *your turn*, so that the group stays one colour.
72. As a Claude Code user, I want `/color default` in a grouped conversation to clear the group's colour, so that resetting works from either end too.
73. As a Claude Code user, I want a refused colour typed by hand in a grouped conversation to leave the group's colour alone and put that conversation back at its next *your turn*, with a brief message saying why, so that the rule holds without a silent fight.
74. As a Claude Code user, I want a hand colour in an ungrouped conversation to stay that conversation's own, so that colouring a lone conversation needs no group.
75. As a tmux user, I want a Claude window's pill to wear its conversation colour, and orange when there is none, so that the pill and the prompt bar match.
76. As a tmux user, I want an active coloured pill drawn in two shades of its colour, as yellow and peach are today, so that the focused window still stands out.
77. As a tmux user, I want the pill to follow the colour of the window's active pane, so that the pill agrees with how tmux already decides a window is "Claude".
78. As a tmux user, I want the pill of an ungrouped conversation with a refused colour to stay orange while its prompt bar keeps that colour, so that a pill never looks like a shell window or an alarm.
79. As a tmux user, I want windows without a conversation to stay purple as today, so that the shell/Claude split is unchanged.
80. As a tmux user, I want every pill shade and state glyph colour chosen from a rendered sample on this theme, so that no colour turns out unreadable, as bright blue did in ADR 0014.

### Drift detection

81. As the maintainer, I want parser tests over real captured transcript lines, so that a change to my reader that misreads them fails at once.
82. As the maintainer, I want a live probe against the real Claude to run in the background the first time a new Claude Code version starts, so that a format change is caught the day the update arrives.
83. As the maintainer, I want the probe to make no model calls, so that it costs no tokens.
84. As the maintainer, I want the probe isolated from my live tmux server and config, so that it can never touch my sessions or resurrect saves.
85. As the maintainer, I want the probe to clean up its conversation and directory, so that it leaves nothing in `/resume`.
86. As the maintainer, I want a passing probe to record the version as verified, so that it runs once per version, not per launch.
87. As the maintainer, I want a failing probe to name what drifted in a tmux message and a log file, so that I know which sync broke without investigating.
88. As the maintainer, I want to be able to run the probe by hand, so that I can re-check after a fix.

### Seats and visibility

89. As the maintainer, I want the new hooks in both the personal seat's settings and the work-seat template, so that every seat reports state.
90. As the maintainer, I want existing work seats called out as needing the hooks added by hand, so that a seat showing no state is understood rather than debugged.
91. As the maintainer, I want marks and groups stored as plain, editable text in machine-local state, never in this public repo, so that session names carrying employer names never leak.
92. As the maintainer, I want each shipped behaviour to leave a visible sign in the UI, so that a submodule bump that drops a feature is noticed before a keypress finds out.

## Implementation Decisions

### Where things live

- **The sessionizer fork** owns everything drawn in the picker: the preview, state glyphs, marks and group sections, headers, the digit jump, the stable order, and the in-picker mark-edit and group actions. Per ADR 0008, changes land on the fork's default branch and are followed by a submodule pointer bump in this repo.
- **This repo's `bin` package** gains the state hook target, the transcript watcher, the marks/groups store and its commands (used by both tmux keys and the picker), the colour push, and the live probe.
- **The tmux config** gains the `prefix M` and `prefix G` bindings, a session-renamed hook, the larger popup, and the pill colour formats.
- **Claude settings** for the personal seat and the work-seat template gain the state hooks. The probe trigger rides on the existing SessionStart hook.

### Conversation state (ADR 0016)

- Claude Code hooks stamp a pane option with the conversation state, alongside the existing `@claude_session` stamp. The transitions below are the ones measured on Claude Code 2.1.352 by logging every event while each state was triggered by hand (the captures are under `test-fixtures/claude-code-2.1.352/hooks/`):
  - UserPromptSubmit, PreToolUse, PostToolUse, PostToolUseFailure, PostToolBatch and Pre/PostCompact mean *working*. Any of them leaves *needs permission*; PostToolBatch is the only event when a prompt is refused with feedback.
  - PermissionRequest means *needs permission*. Approving a prompt fires no event at all, so *needs permission* lasts until the approved tool finishes and its PostToolUse arrives: milliseconds for most tools, the whole run of a long command.
  - *Question* is a PreToolUse for AskUserQuestion. Claude follows it with a PermissionRequest for the same tool, which therefore means *question*, not *needs permission*. Answering fires its PostToolUse; dismissing fires Interrupt.
  - Stop, StopFailure and Interrupt mean *your turn*. Refusing a prompt or dismissing a question fires one Interrupt and nothing else.
  - **A question asked in the reply's text** (a grilling round, a closing "Want me to…?") fires no event of its own, so it is read off the Stop's `last_assistant_message`. It is a question when a line opens with `❓`, or when the reply's last line ends in a question mark, discounting trailing space and closing markup such as `**`. This is a heuristic on the text, not a measured event. While such a question is unanswered, Stop, StopFailure and Interrupt mean *question*, not *your turn*. Only the user's own UserPromptSubmit answers it. One whose prompt is a `<task-notification>` is Claude taking up a background task's report, and the turn it starts ends at *question* again, whatever its reply says. SessionStart from `startup`, `resume` or `clear`, and SessionEnd, forget it.
  - SessionStart from `startup` or `resume` means *your turn* (the prompt is waiting) and forgets any subagents: a conversation killed with `kill -9` sends no SessionEnd. From `/clear` it means *your turn*. Any other source, such as `compact`, changes nothing, since a compaction may come in the middle of a turn.
  - SessionEnd clears the state.
  - **Subagents.** An event carrying an `agent_id` is a subagent's, and never sets the conversation's state: subagents run in the background, so their tool calls arrive after the parent's Stop, while it sits at *your turn*. SubagentStart adds the id to a set of running subagents and SubagentStop removes it if present. It is a set, never a counter, because Claude also sends SubagentStop for side agents of its own that never had a SubagentStart. A subagent's PermissionRequest opens a prompt in the parent's pane, and the pane shows *needs permission* while any subagent's prompt is open; that subagent's next PreToolUse, PostToolUse(Failure) or PostToolBatch (a refusal) or its SubagentStop closes it.
  - Notification and MessageDisplay are not used: the first arrives 6 s or 60 s late, the second says nothing about state.
  - Not measured, because they never fired: PostToolUseFailure, StopFailure and Pre/PostCompact, which are read like their measured neighbours above, and SessionStart from `clear` or `compact`. Nor was auto permission mode: whether a PermissionRequest fires when auto mode decides without asking.
- **A conversation sent to the background** (`/bg`) is carried on by Claude Code's daemon in a worker of its own, and the pane it left runs a viewer that fires no hooks. The worker's hooks run with no `TMUX` or `TMUX_PANE`, but with `CLAUDE_JOB_DIR` naming the job by its session id's first eight characters. The conversation the pane was tracking (`@claude_transcript`) ends its transcript with a `continued-in` record naming the job's session. A hook with no pane therefore stamps every pane, on any of the user's tmux servers, that is stamped with its job (`@claude_job`) or whose tracked transcript was continued in it. Such a pane is then stamped with the job. `claude-tmux-track`, run in the worker, stamps the same panes through `claude-tmux-state --job-panes`, pointing `@claude_transcript` at the job's own conversation. A Claude started in the pane itself clears `@claude_job`. When no pane qualifies it stamps nothing. Servers that answer no connect are skipped before tmux is run on them, since dead scratch servers leave their sockets behind. Measured on Claude Code 2.1.353 against files it calls internal.
- **Foreground guard.** Any reader treats a pane whose foreground command is not Claude as having no state, whatever is stamped. Claude is detected by its version-number process name, the same detector automatic-rename and the pills already use.
- Hooks follow the existing hook contract: print nothing on success, always exit 0, no-op outside tmux, errors to the hook error log.

### Roll-up and glyphs

- Urgency order: *needs permission* > *question* > *your turn* > *working* > none. A window takes its most urgent pane's state, and a session its most urgent window's.
- A window or session tied between panes in its most urgent state shows the subagents of all of those panes; a state shown without a count (*needs permission*, *question*) shows none, whichever pane has subagents.
- Glyphs: `!` needs permission (red), `?` question (yellow), `●` your turn (green), `◐` working (blue), with the running subagent count beside *working* and *your turn* (`◐2`, `●1`). The colours are drawn as foreground so they never fight a colour rule's line background. The exact shades are chosen from a rendered sample on both a plain line and an orange colour-rule line, against the ADR 0014 lesson.

### Picker layout and behaviour

- Popup grows to 90% × 80%. The preview sits on the right at 45% and switches to below the list under a width threshold, using fzf's alternative-layout form.
- **Order, while the query is empty:**
  1. the Marks section (header only if any mark exists), by number, with gaps shown as empty numbers;
  2. then each group, in group-creation order, members in join order;
  3. then ungrouped live sessions, by session creation time;
  4. then walked directories as today.
- Section headers are inert rows. They hold nothing searchable, so any query matches none of them and they vanish as soon as something is typed, with no reload; they are back when the query is emptied. Every grouped row carries its group name as a searchable tag field. A marked session appears only under Marks.
- The cursor starts on the first choosable row (one Enter acts on), never on a header, an empty number or the dimmed current mark, so Ctrl-f then Enter goes somewhere as it did before there were sections. It is moved there once, as the rows arrive; a live refresh keeps it where it is.
- ctrl-y copies the row's directory: a session's, a walked directory, or the directory a dead mark or member names. On an inert row it does nothing and the picker stays open, as Enter does.
- The current session is excluded from the list as today, except when it holds a mark: then it stays in its numbered place, dimmed, and Enter on it does nothing.
- **Digit jump:** on a digit keypress, if the query is empty, jump to that mark, otherwise insert the digit. Done with fzf's transform action, so there is no mode. Option+digit is deliberately not used, because Karabiner maps Option+0–9 to window slots and the key never reaches the terminal.
- **Live refresh:** a background loop reloads the list (keeping the cursor on the same item) and refreshes the preview about once a second while the picker is open, and stops when it closes.
- **Two picker keys** are still to be assigned: one opens the marks file in Neovim, and one assigns the Tab-selected rows to a group through the same flow as `prefix G`. They must be checked against fzf's defaults, the existing ctrl-y yank, and the Karabiner and WezTerm maps before they are chosen.
- The existing yank footer stays. New keys extend that footer, which doubles as the ADR 0008 sign that the feature survived a bump.

### Marks and groups store

- Plain, hand-editable text under `~/.local/state/tmux-sessionizer/`: a marks file where line N is mark N and an empty line is an empty number, and a groups file recording group name, optional colour, creation order, and members in join order.
- An entry, whether mark or member, is the pair *(session name, directory)*.
- **Resolving an entry:**
  - a live session with that name and directory → that session;
  - no live session with that name, and the directory exists → recreate the session at that directory under that name, then switch;
  - a live session with that name in a different directory → refuse, naming both directories;
  - the directory is missing → flagged in the list, and Enter refuses.
  - When the name is taken elsewhere and the directory is also missing, the clash is the reason given: it names both directories, and it would still stand if the directory came back.
- `prefix M` toggles the current session at the lowest free number 1–9. Unmarking leaves the gap.
- `prefix G` opens a small fzf of existing groups plus free text, with a "(no group)" entry and a rename action. Joining a group removes the session from any other. A group left with no members is deleted.
- **Renames:** a tmux session-renamed hook rewrites every mark and member holding the old name for that directory.

### Handle sync, both ways (ADR 0017)

- tmux → Claude is unchanged: `prefix ,` and the naming harness push `/rename` and verify via the pane title. These pushes are not gated on an empty prompt as the watcher's are: they run once, from a hook, with no later poll to retry from, and a seat without the state hooks would lose `prefix ,` altogether. A window renamed while a draft sits in Claude's input box has the `/rename` typed after the draft.
- Claude → tmux is new. The watcher reads the newest `custom-title` entry in the conversation's transcript. When it differs from the window name, it renames the window through the same collision resolver (`-2`, `-3`, …). If the resolved name differs from what was typed, the resolved name is pushed back into Claude so both ends match.
- A window has one handle: its lowest-index Claude pane's, the pane `prefix ,` pushes into. A `/rename` typed in another Claude pane split beside it is ignored by design: that conversation keeps its own name, and the window's is left alone.
- What the transcript holds when its conversation starts (new, resumed or cleared; its size is stamped at SessionStart) is a baseline: read and stamped, never acted on. Only entries written after it are renames. At start the tmux end wins: a resumed conversation's old `custom-title` does not rename a window named since, and a deliberately named window is pushed into Claude by the naming harness instead.
- The transcript path comes from the hook input and is stamped on the pane at SessionStart.
- Changes appear within about two seconds whether or not the picker is open.
- A `/rename` never touches the session name.

### Colours (ADR 0017)

- Claude's colour names map to theme colours as follows: blue→blue, green→green, pink→pink, cyan→sky. The refused colours map too (red→red, yellow→yellow, purple→mauve, orange→peach), because a pill may still need to show the default orange.
- A group may carry one of blue, green, pink or cyan. Red, yellow, purple and orange are refused at assignment.
- **Push:** `/color <name>` is typed into a conversation's pane only when its state is *your turn* or it has just started, and is verified by reading the transcript's newest `agent-color` entry. Pushes happen when a conversation starts in a coloured group's session, and when a group's colour or membership changes. A conversation not at *your turn* is pushed at its next *your turn*.
  - Taking a group's colour off (`prefix G`), or a session leaving a coloured group, types `/color default` into those conversations at their next *your turn*, through the same empty-prompt gate, so that prompt bar, pill and header agree. A session rename is not a leave.
  - A push is typed at most twice in one *your turn*. After three turns in which it was typed and never confirmed, it is given up for that pane and colour, with one tmux message; a new colour, or a new conversation in the pane, starts afresh.
- **Read-back:** the watcher reads the newest `agent-color` entry.
  - In a grouped conversation, an allowed colour becomes the group's colour, and the other members follow at their next *your turn*.
  - `default` clears the group colour.
  - A refused colour leaves the group's colour alone, schedules that conversation to be put back, and shows a brief tmux message.
  - In an ungrouped conversation, nothing is stored.
- **Window pills:**
  - The number and label colour formats read the active pane's conversation-colour option.
  - Uncoloured, or a refused colour, gives today's peach, and yellow|peach when active.
  - An allowed colour gives that colour inactive, and a two-shade pair when active: sapphire|blue, teal|green, flamingo|pink, sapphire|sky. The pairings are final only after a rendered-sample check.
  - Windows with no conversation keep subtext/mauve|lavender.

### Watcher

- One watcher process per tmux server, started on demand from the hooks (for example at SessionStart) and idempotent. It polls the transcripts of panes that hold a conversation, about once a second, using file size and modification time so it reads only what changed. It stamps the handle and colour it found onto pane options, and acts on differences as above.
- It exits when no Claude panes remain.

### Live probe

- Triggered from SessionStart when the running Claude Code version differs from the last verified version recorded in state. It runs detached, so the hook stays within its contract.
- **Steps:**
  1. create a temporary directory and an isolated tmux server (own socket, no config);
  2. start Claude there;
  3. push `/color cyan`, then `/color default`, then `/rename <probe-name>`, then `/color cyan` again;
  4. assert the transcript's `agent-color` and `custom-title` entries and the pane title;
  5. `/exit`, resume, and assert the name and the colour (cyan, a real colour: a reset would look the same as a colour lost) survived;
  6. kill the server and remove the temporary directory and the probe's transcript project directory.
- A pass records the version. A failure writes the drifted assertion to a log and shows a tmux message on the live server naming it.
- It is runnable by hand. No model calls are made: `/color`, `/rename` and `/exit` are local commands.

## Testing Decisions

- **What a good test is:** it asserts behaviour visible from outside, such as rendered picker lines, the rendered status bar, pane and window names, files in the store, and exit statuses. It never asserts internal option names or helper functions. Exit status is asserted, not just output, following the lesson recorded in the existing test headers. Shade codes are not asserted (they will be retuned by eye). Tests assert *which* colour a thing wears relative to others, as the colour-rules test already does.
- **Seam 1, a scratch tmux world with a mock Claude** (the main seam).
  - Scratch servers on private sockets, never the live server. An outer server holds a real client attached to the inner one, so a jump can be observed. The real fzf is used, and the sessionizer under test is passed by path, since it is a submodule.
  - The existing compiled mock Claude is extended: besides answering `/rename` with a title escape, it appends `custom-title`, `agent-name` and `agent-color` lines to a transcript file, using shapes copied from real captures.
  - **Driven through production entry points:**
    - hook JSON on stdin for every state transition, and the foreground guard;
    - the `prefix M` / `prefix G` bindings;
    - session and window renames through the tmux hooks;
    - `/rename` and `/color` typed into the mock;
    - the sessionizer's list and preview output;
    - the digit jump;
    - mark revival, the name-clash refusal, and the missing directory;
    - the rendered status bar via `#{T:…}` for the window pills.
  - **Rename round-trips required by ADR 0017 / Q36:**
    - session rename → marks and groups;
    - `prefix ,` → Claude;
    - `/rename` → window;
    - a collision in each direction;
    - `/color` hand-set → group colour and other members;
    - group colour change → push at *your turn* only;
    - a refused colour put back.
  - **Prior art:** the claude-tmux tests (scratch server, mock Claude at the process boundary), the sessionizer colour-rules tests (real fzf, two servers, colours compared relatively), and the mode-indicator tests (rendered status bar assertions).
- **Seam 2, the transcript reader:**
  - Text in, (handle, colour) out.
  - Its samples are real lines captured from Claude Code 2.1.352, with these cases: newest entry wins over re-appended earlier ones; `default` means reset; `custom-title` and `agent-name` together; no entries; a truncated last line.
  - It runs with every change to this code.
- **Seam 3, the live probe:**
  - Tested for its trigger and reporting only. A fake version and a fake probe outcome check that it runs once per new version, records a pass, and reports a failure in both the log and a tmux message.
  - The real probe against the real Claude is run by hand at sign-off and by the version trigger, not on every test run.

## Out of Scope

- **Motion between grouped sessions** (`[` / `]` or `prefix (` / `)`) is parked. Typing the name in the picker stays the way to move.
- **Automatic grouping** of related sessions (siblings, shared worktrees) is not done here. Groups are only ever made by hand.
- **A global mark key** outside the picker, for example a Hyper sublayer, is not added. It would live in Karabiner, outside this repo.
- **Other agent CLIs** such as Codex are not detected. "Agents" means Claude's subagents.
- **Aging *your turn*** into an idle state is not done.
- **Following directory moves** on disk is not done. They show as missing.
- **Showing state in the status bar** outside the picker is not added.
- **Reading colour off the screen** is not done. The transcript is the only read path.

## Further Notes

- Existing work seats predate the template change and must have the hooks added by hand, because seeding never overwrites. A seat without them shows its conversations with no state. Check this first when a session looks wrongly quiet.
- The colour measurements behind ADR 0017 were taken on Claude Code 2.1.352. The probe's first verified version should be that one.
- The fork has no upstream remote (ADR 0008), so divergence from upstream is accepted.
- This repo is public: no session, group, employer or client name appears in any fixture, test, or committed example. Fixtures use invented names.
- Tickets: `.scratch/tmux-sessionizer-side-panel/issues/` (untracked, per `docs/agents/issue-tracker.md`), 01–17 with their blocking edges.
