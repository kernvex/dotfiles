# Sessionizer behaviour changes go in the fork, not in a wrapper

The session picker is not a script in this repo. It is a fork of the upstream
sessionizer, vendored as a git submodule and symlinked into the stowed `bin`
package — so `bin/.local/bin/tmux-sessionizer` is a pointer, and there is nothing
there to edit. Every change to how the picker behaves has to be put somewhere,
and the choice recurs each time.

**Decision:** put it in the fork, on its default branch, and follow it with a
submodule pointer bump here. Two commits in two repos, which is the price the
existing local commits (the TCC-denial fix, the search-path dedupe) already pay.

The fork has no `upstream` remote configured — only `origin`, pointing at an
account-owned copy. It was adopted rather than tracked, so the usual argument for
keeping a vendored dependency pristine does not apply: there is no upstream
rebase to protect, and there has not been one.

**Considered: a wrapper script in `bin`** that sets fzf options and execs the
real script. It keeps the submodule untouched, which is why it is the obvious
suggestion, and it is what the rest of `bin` looks like. It was rejected because
picker behaviour is not only flags. The yank added in this ADR's originating work
has to turn a `[TMUX] <name>` line into a **candidate path**, which is logic that
belongs beside the code that produced the line; a wrapper would either duplicate
that or shell back into the script anyway. One feature would then live in two
repos with the seam in the wrong place.

**Considered: injecting fzf bindings through the global `FZF_DEFAULT_OPTS`** set
in the fish config. The tmux server does export that variable to the popup, so it
genuinely reaches the picker — which makes this the trap rather than the
non-starter. It was rejected because it would bind the key in *every* fzf on the
machine, including the file widgets where the placeholder is a filename rather
than a directory, and where the same keystroke would then mean something subtly
different.

**Consequence — the fork diverges further from upstream.** Each such change makes
a future rebase onto the original project more work. That is accepted, not
overlooked: the fork's own history is a run of unhelpful automated commit
messages, and no rebase was realistically going to happen.

**Consequence — a submodule bump can silently undo a feature.** Anything shipped
this way needs a tell that survives into the UI. The yank's footer row in the
picker is one: if it stops being drawn, the feature left with it, and that is
visible before a keypress finds out the hard way.

## Addendum, 2026-12-14: the tell for colour rules

Colour rules shipped this way too, and their tell is the colour itself: if the sessions a
rule speaks for are drawn plain, either the feature left with a bump or the rule gave
nothing. A rule command that fails says nothing in the picker, and with `TS_LOG=file` the
log file records which command it was and what went wrong. Nothing more is added to the
picker, neither a footer row nor a message.

## Addendum, 2026-12-18: the tells for the side panel

The side panel (the 2026-12-18 spec) shipped this way, feature by feature. Each has a tell
already in the picker, so nothing more is drawn for it:

- **Preview**: the panel beside the list (below it when the terminal is narrow). A picker
  with no panel has lost it.
- **Conversation state**: a glyph (`!`, `?`, `●`, `◐`) before a session holding a
  conversation. A session where Claude is plainly running but no glyph is drawn has lost
  it, or its seat lacks the hooks (the spec's Further Notes).
- **Marks**: the `Marks` header and the footer's `1-9  jump to mark` and `ctrl-o  edit
  marks`.
- **Groups**: the group headers, centred, with no group name repeated before the members
  under them (only a marked member wears its group's dim name), a coloured group's tinted
  header, and the footer's `ctrl-t  group`.
- **Oldest-first order**: the order itself. A session made after the others is listed last
  among the sessions, not in its alphabetical place; one landing by name has lost it.
- **Live refresh**: the list moving while the picker is open. A session made, killed or
  renamed while it is open shows within about a second, and a glyph turns from `◐` to `●`
  as a turn ends. A list that only changes when the picker is reopened has lost it.
- **The first choosable row**: Ctrl-f then Enter goes to mark 1 (or the first row Enter
  acts on), not nowhere. A picker that opens with the cursor on the `Marks` header has
  lost it.
