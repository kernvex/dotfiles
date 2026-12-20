# Glossary

Ubiquitous language for this dotfiles repo. Glossary only — no implementation
details, no decisions (those live in `docs/adr/`).

## Identity terms

- **Effective identity** — the commit identity git actually resolves in the
  current directory: `git config user.name` evaluated in that cwd, after all
  `[include]` and `[includeIf]` routing has been applied. This is "who you are
  about to commit as, right now."

- **Default identity** — the personal identity set at the top of the public
  `~/.gitconfig` (`kernvex`). Applies wherever no `includeIf` rule takes over.

- **Routed identity** — an identity supplied by an `[includeIf "gitdir:…"]` rule
  (e.g. a company account for repos under that company's folder). The routing rules
  themselves live in machine-local, untracked config (`~/.config/git/local.inc`),
  never in this public repo.

- **Expected identity** — the identity a directory *should* commit as, derived
  from the `includeIf gitdir` rules: the routed identity if the cwd falls under a
  routing rule, otherwise the default identity. Computed independently of what git
  actually resolved, so it can be compared against the effective identity.

- **Identity mismatch** — effective identity ≠ expected identity. Means the
  routing that should have applied did not (or a local `.git/config` override
  fired). The "am I about to commit as the wrong person?" alarm.

- **Routed folder** — a directory an `includeIf gitdir:` rule covers. Since the
  routing rules exist precisely to separate employers from personal work, "is
  this folder routed?" is how tooling asks "is this company work?" without any
  identity, employer or path being named in the code.

- **Seat** — the Claude Code account answering in a session, selected by the
  `CLAUDE_CONFIG_DIR` environment variable. One macOS account can carry several,
  one per human-and-employer pair.

- **Default seat** — the machine owner's, used when `CLAUDE_CONFIG_DIR` is unset
  or points at `~/.claude`.

- **Named seat** — any other: a directory `~/.claude-<first>-<last>-<company>`,
  named so that two people sharing a first name cannot collide. The directory
  name is the seat's unique identifier.

- **Seat account** — the address a seat last logged in as, recorded as
  `oauthAccount.emailAddress` in that seat's config file. Distinct from Keychain
  state, which is what `claude auth status` reports.

- **Seat mismatch** — the seat account disagrees with the seat the folder is
  meant to use: a company folder answered by the wrong account, or a personal
  folder answered by someone else's seat. The "whose subscription is paying for
  this, and whose transcripts is it landing in?" alarm, and the Claude-side
  counterpart of an identity mismatch.

- **Routing map** — the machine-readable statement of what the identity tool
  generated: each identity's work folder, and the store each routed tool is
  pointed at. Read, never written, and never required — absent, the seat falls
  back to comparing accounts against git. It reports what was *generated* rather
  than what is declared, so it can never be confidently ahead of the behaviour
  it describes.

- **Override marker** — an environment variable the identity tool sets on a
  process it launches, naming the seat that process was deliberately put on. It
  carries intent and nothing else: which seat is live is observed, never taken
  from here.

- **Overridden seat** — the default seat answering inside a work folder that
  routes its own, where the marker says so and the observation agrees. The same
  verdict as a verified seat, because in both the seat answering is the intended
  one; the word on the segment is what says which. Without the marker the very
  same observation is a seat mismatch, and nothing on the machine can tell them
  apart, because the difference is intent.

## Location terms

- **Display path** — the human-facing location string shown for a directory:
  - not in a git repo → the leaf directory name;
  - at a repo root → `<parent-dir>/<repo-name>` (e.g. `kernvex/dotfiles`), so the
    surrounding "world" (personal `kernvex` vs a client folder) stays visible;
  - nested inside a repo → `<repo-name>/<path-within-repo>`;
  - inside a linked worktree → anchored on the **owning repo** rather than on the
    worktree, which is a repo root in its own right and would otherwise show only
    its scaffolding (`.worktrees/feature`). The world and the owning repo lead at
    every depth, so the repo the work belongs to can never scroll out of the
    string. A worktree parked outside its repo keeps both ends and elides the
    journey between them with a single `…`.

- **Owning repo** — for a linked worktree, the repo it was created from: the one
  whose history a commit there lands in. Distinct from the directory the worktree
  sits in, which is scaffolding and may be anywhere on disk.

## Sessionizer terms

- **Search path** — a root directory the sessionizer walks to gather candidates,
  descending a fixed number of levels rather than to the bottom of the tree. The
  standing set (`~/`, `~/Documents/Projects`) is the "where my work lives" answer.

- **Extra search path** — a search path that carries its own depth (`~/.config:2`,
  `~/Documents/Learning:1`) instead of inheriting the default. For a root whose
  useful directories sit at one level and whose scaffolding sits below them, the
  explicit depth is what keeps the scaffolding out of the picker.

- **Session candidate** — anything the picker offers: a walked directory, or a live
  tmux session shown as `[TMUX] <name>`. The current session is never a candidate —
  you cannot jump to where you already are. The one exception is a current session
  that holds a mark: it stays on show in its numbered place, so that no other number
  moves, but it cannot be chosen.

- **Mark** — a numbered place in the picker held by one tmux session, named by both
  the session's name and the directory it works in, since sibling sessions share a
  directory and a directory alone cannot say which of them is meant. Harpoon's word, and
  its guarantee: a number keeps meaning the same session after that session is killed
  and after the server restarts, and jumping to a mark whose session is gone brings it
  back under the same name in the same directory. Not *pinning*, which binds a Hyper
  slot to a macOS window (below), and not tmux's own *marked pane*.

- **Group** — a named set of related tmux sessions, put together by hand. A session
  belongs to at most one. Relatedness is stated, never inferred: sibling sessions are
  not a group merely because they share a directory. Membership outlives the session,
  as a mark does: a member whose session is gone stays in its group and can be brought
  back from there. A session that holds a mark is listed under its mark and not again
  under its group.

- **Group colour** — the colour a group may carry, worn on the prompt bar of every
  conversation in its sessions, so that related work looks related wherever a
  conversation is seen: in its pane, in Claude's agent view, and in the browser. Never
  red or yellow, which mean "needs you"; never purple, which is what a window with no
  conversation in it is drawn in; and never orange, which is a conversation with no
  colour at all. More specific than a colour rule, so it wins on the prompt bar, while
  the colour rule keeps the picker line.

- **Conversation state** — what the conversation in a pane is doing at this moment:
  *working* (a prompt or a tool is in flight), *needs permission* (a permission prompt
  is open), *question* (Claude has asked you something), or *your turn* (it finished
  and is waiting for the next prompt). A pane with no live conversation has no state.
  It also carries how many of its subagents are running, shown beside *working* and *your
  turn*: subagents run in the background, so a conversation is often at *your turn* while
  they work.

- **Most urgent state** — the one state a window or a session is shown with: the most
  urgent among its panes', ranked *needs permission*, *question*, *your turn*,
  *working*. What lets the picker say which session needs you without opening it.

- **Preview** — the side panel beside the picker, describing the candidate under the
  cursor: for a live session, its windows by index and handle, with the panes of any
  split window beneath it and a state on each; for a walked directory, the repo's
  branch and status, or the folder's contents when it is not a repo.

- **Candidate path** — the absolute directory a session candidate stands for: the
  walked directory itself, or, for a live session, the directory that session works
  in. What the picker means by a candidate regardless of how the line reads, so that
  jumping to one and copying one are the same question answered twice.

- **Colour rule** — a statement that live sessions of one kind are drawn on one colour
  in the picker: a *name rule* speaks for sessions by how their name starts, a *path
  rule* by the directory they work in. It dresses the line and changes nothing else:
  a coloured session candidate is chosen and copied exactly as a plain one. A walked
  directory is never coloured. The *static rules* are the ones written in the
  configuration; a command may supply more.

- **Study folder** — the one directory that holds everything being studied, a folder
  per topic: `~/Documents/Learning`. It is known by its location alone. That sets it
  apart from a teaching workspace (below), which is made by its mission file: most of
  those sit in the study folder, but a topic belongs there without being one.

## Conversation terms

- **Conversation** — one Claude Code session: the transcript a pane is attached
  to, brought back by `claude --resume`. Called a *conversation* here and never a
  session, because a session in this repo is already a tmux session (above), and
  the two differ in the way that matters most — a tmux session dies with its
  server, a conversation does not.

- **Conversation id** — Claude's own identifier for a conversation, read from the
  SessionStart hook's `session_id` and stamped onto its pane as
  `@claude_session`. A resume reuses it, which makes it the only name for a
  conversation that survives a restart, and therefore the only safe answer to
  "is this record mine?".

- **Pane id** — tmux's `%N`. Unique only within one tmux server: a restored
  layout comes up under a new server that re-issues ids from `%0`, so a pane id
  written in a previous life belongs to nobody. Identifies a slot for as long as
  the server lives, never a conversation.

- **Handle** — the one name worn by both a tmux window and the conversation
  inside it: what `prefix+,` sets, what the window pill shows, and what is pushed
  into Claude as `/rename`. One name in two places, kept equal from either end: a
  `/rename` inside Claude renames the window too. Never the session's name, which
  only a session rename changes; a session holds many handles.

- **Conversation colour** — the colour a conversation's prompt bar wears: its group's
  colour, or one set by hand inside it, and orange when it has neither. Like the handle,
  one value settable from either end: a colour set by hand in a grouped conversation
  becomes the group's, unless it is one no group may take, in which case the
  conversation is put back to the group's. Its window pill wears it too, except for a
  colour no group may take: an ungrouped conversation keeps such a colour on its prompt
  bar, and its pill stays orange.

- **Conversation map** — the append-only record joining a conversation id to the
  pane, directory and handle it was last seen under, kept on disk as
  `sessions.log`. Rewritten on every start and resume, so it heals itself rather
  than having to be right in advance.

- **Taken handle** — a handle already spoken for in a directory: a live window's
  name, or one held in the conversation map by a conversation other than this
  one. A dead pane does not release a handle, because that conversation is still
  resumable under the name it was given. Only a window's *own* past is forgiven,
  matched by conversation id; everything else collides and walks to `-2`.

## Window navigation terms

- **Slot** — a digit 0–9 that permanently names one destination, reached by holding
  Hyper and pressing it. A slot's meaning is fixed: it points at the same place after a
  restart, after the thing it names has been closed, and after that thing has been
  renamed. The same idea as a harpoon mark, a tmux window index or a WezTerm tab number,
  raised to the level of macOS windows.

- **Slot table** — the mapping from each slot to what it names. Machine-local and never
  committed: it carries real account labels, and the profile directories it refers to
  denote different people on different machines, so a shared copy would be both a leak
  and wrong on arrival.

- **Target** — what a slot names. Either an *application*, where any window of that app
  will do, or a *browser identity*, where one profile's window is the only acceptable
  answer.

- **Browser identity** — a single Chrome profile, treated as its own destination even
  though every profile on the machine runs inside one Chrome process. The reason
  application-level switching is not enough: "go to Chrome" is ambiguous across four
  windows signed into four accounts, and those accounts cannot be merged.

- **Profile directory** — Chrome's durable identifier for a profile (`Default`,
  `Profile 70`). Never changes, and means nothing to a human. What the slot table stores.

- **Profile name** — the label a profile shows in Chrome's interface, editable at any
  moment. What a human recognises, and therefore unusable as an identifier.

- **Profile signature** — the tail a Chrome window title carries to say which profile
  owns the window. Built from the profile name and the signed-in account, so it moves
  when either does, and it cannot be read backwards: two profiles can produce
  identically shaped signatures that decompose differently. A signature is something to
  predict and compare against, never to parse.

- **Reachable window** — a window on the currently active Desktop. Only reachable
  windows can be found or focused; a window one Desktop away is not slow to reach but
  absent altogether, whether it is full-screen or perfectly ordinary. This is why every
  window a slot can reach shares a single Desktop.

- **Pinning** — binding a slot to whatever the window in front of you represents: its
  browser identity if it is a browser window, otherwise its application. Instead of
  writing the slot table by hand. How the table comes into existence on a new machine,
  and the reason nobody has to look up profile directory numbers. A browser window that
  cannot be attributed to one identity is refused rather than pinned as its
  application — "the browser" is the ambiguity slots exist to remove.

- **Adoption** — a slot claiming a window it did not itself open, by recognising the
  window's signature. What keeps a slot honest when you open a window from Chrome's own
  profile menu rather than by pressing the key.

## Picker terms

- **Mention** — a file path that appears in a pane's *output*, as opposed to one that exists
  on disk. What the pickers hunt: the thing you are reacting to is the thing that just
  printed. A mention is not a file until it survives the existence filter.

- **Reading window** — how far back a picker reads a pane, in lines, independent of how much
  scrollback the pane holds. A claim about attention rather than about storage.

- **Existence filter** — resolving every candidate and dropping it unless it is a regular file
  that is really there. What turns a mention into a candidate.

- **Fallback set** — the candidates a picker offers when the pane has none, or when you ask
  for them by key: the near set (the repo plus the temp directory) and the wide set (the
  declared document roots). Never offered beside mentions, only instead of them.

## Copy mode terms

- **Gutter** — the column of line numbers tmux can draw down the left of a pane while
  copy mode renders. Here it is *raised* for one reading and *put away* at the end of it,
  never left on. See ADR 0013.

## Status bar terms

- **Pill** — one labelled, coloured capsule in the status bar naming a state that is true
  right now: PREFIX, COPY, VISUAL, SEARCH, LINE. Each owns a colour nothing else can be
  wearing at the same moment, so two lit pills are never ambiguous.

- **Window pill** — a window's number-and-handle capsule in the status bar, coloured by
  what runs in it rather than by a state: the conversation colour for a window whose
  active pane holds a conversation, purple for any other window. Not a pill in the
  sense above, so a window pill may share a colour with a lit pill without breaking that
  rule's promise.

## Teaching terms

- **Teaching workspace** — a directory that *is* a course: a `MISSION.md` saying why
  the topic matters, beside the `lessons/` and `reference/` pages built from it. The
  unit the `teach` skill reads and writes. Most sit under `~/Documents/Learning`, but
  it is the mission file that makes one, not the location — a course copied into
  `Documents/Projects` is still a teaching workspace.

## Drafting terms

- **Shareable draft** — text written for you to send onward as your own: an email, a
  message, a post. Distinguished from repo prose (docs, ADRs, commit messages), which
  is openly agent-written, and from replies in a conversation, which never leave it.
  The line is *apparent authorship*: a shareable draft will be read as your writing,
  by someone who was not here when it was written.

- **AI tell** — a feature of text that marks it as machine-written regardless of
  whether it is any good: the characteristic punctuation, antithesis for emphasis,
  three-item cadence, bulleted structure where a paragraph belongs. A property of
  form, not of correctness — a paragraph can be accurate, well-argued, and still
  riddled with them.

## Meeting terms

- **Meeting mode** — the declared state of being in one recorded meeting: one space,
  one meeting folder, the meeting alone on the recorded display, notifications
  silenced. Entered and left by the same key. *Avoid:* "recording mode", which says
  nothing about where the recording goes.

- **Space** — what a meeting belongs to, and the top folder its meeting folder sits in:
  one of the spaces the space list names, or **Interviews**. Fixed when meeting mode
  starts and never inferred from the recording afterwards. A space's name is already a
  folder name, and is never rewritten into one.

- **Interviews** — the one space that is always offered, whatever the space list says:
  meetings with a company that is not one of the listed spaces. It asks for the company
  as well. *Avoid:* "Interview" for the space, which is one meeting in it.

- **Space list** — the spaces this machine records into besides Interviews, asked for
  each time meeting mode starts, so a new space appears without editing anything here.

- **Meeting folder** — the folder one meeting's recordings land in, and everything made
  from them, under the recordings root. Its place and its session file are a contract
  other tools read, owned outside this repo.

- **Recordings root** — the shared folder meeting folders are made in.

- **Recorded display** — the display the capture card feeds, and so the one in the
  video. *Avoid:* main display, primary display: macOS's "main" is the display with the
  menu bar.

- **Extended display** — every other display. Where everything that is not the
  meeting goes while meeting mode is on.

- **Meeting window** — the window showing the meeting itself, as opposed to the
  meeting app's main window. The one window allowed on the recorded display.

- **Recording Focus** — the Focus meeting mode turns on: every notification silenced
  except the transcription app's.
