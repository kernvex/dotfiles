# The markdown picker reads the pane, not the disk

`prefix+m` was built to answer "which markdown do I want?" by walking the filesystem: the repo
root of the pane's directory plus `$TMPDIR`, every `*.md` under them, sorted newest-mtime-first.
That is a real question with a good answer, and it is not the question being asked.

**The list is now the markdown named in the last 300 lines of the pane you press the key in.**
Resolved against that pane's directory, kept only if the file is really there, ordered
last-printed-first.

## Why the walk was wrong

Mtime answers "what changed on disk". Standing in a repo while any agent is writing handoffs,
what changed on disk is a run of temp files under `$TMPDIR` — 160 candidates in the observed
case, the top twenty of them scratch documents from a vault the person at the keyboard had
never opened. The document they wanted was the one whose name had just scrolled past in the
pane, and mtime had no opinion about that at all.

The failure is not that the walk was inaccurate. It was exactly accurate about a different
thing. Sorting a correct list by the wrong key is indistinguishable, from the outside, from a
broken picker.

## What replaced it

The sibling `tmux-open-path` already reads a pane and resolves what it finds, and this is that
pipeline narrowed to one suffix: `capture-pane -p -J -S -300`, tokens ending in `.md`, `~` and
relative paths resolved against `pane_current_path`, and **existence as the only filter** —
`-f`, so a directory named `notes.md` is not offered and a file named in output but since
deleted is not either.

Narrowing to markdown lets the recogniser be strict where its sibling cannot be. `tmux-open-path`
has to accept anything path-shaped and lean entirely on the existence check, because `3/4` and
`src/main.ts` are the same shape. A `.md` suffix is a real signal, anchored so `thing.mdx` does
not match.

**300 lines, against a 200,000-line scrollback.** This is a reading window, not a search. A name
from four thousand lines ago is not one you are reacting to, and the choice is what keeps the
key instant.

## The extractor is written differently, and that is the point

The sibling recognises paths by forking two `sed`s per token. Measured on 300 lines of ordinary
output: **3.9 seconds**. The replacement does the tokenising, punctuation stripping and
`:line` splitting in a single `awk` pass and filters with the shell's `-f` builtin, which forks
nothing: **0.01 seconds**, about 430x.

That is not an optimisation, it is the feature. This runs inside a popup that shows nothing at
all until it returns, so four seconds does not read as slow — it reads as a key that does
nothing, and you press Escape before it draws. The picker log bears this out: a `prefix+g` run
that found ten candidates in fifteen seconds, and ended in exit 130. A timing assertion is
therefore a correctness test here, and one is pinned in the suite.

`tmux-open-path` kept its slow extractor, and was **removed** the following day rather than
repaired — see the addendum below.

## What the walk became

It is still reachable, one key further in: `ctrl-a` for the repo plus the temp directory,
`ctrl-w` for the declared document roots. Its code and its eleven tests are untouched, because
a fallback nobody tests is a fallback that has quietly stopped working.

**A pane that named nothing falls back to the near roots** rather than dead-ending. The
fallback keys live *inside* fzf, so an empty list would put them out of reach at exactly the
moment they are wanted — and the disk is the right answer precisely then, which is the one
moment showing it is not the noise this key was rewritten to remove. The header says what
happened.

Opening fzf on the empty list was tried first and is wrong: **fzf with nothing in it blocks
forever when there is no terminal to pick with.** It hung the binding suite for ten minutes.
A picker that can hang is worse than one that prints — that suite exists because silent popup
deaths are this feature's recurring bug — so reaching fzf stays conditional on having something
to show. When the pane and the disk are both empty, the message prints and holds, which is the
sibling's rule unchanged.

## Consequences

The key now depends on what the pane has printed, which makes it useless in a pane you have
just opened and excellent in one you have been working in. That asymmetry is correct: it is a
picker for reacting to what you are reading.

A line reference in the text is carried through, so `README.md:12` opens at line 12 — free,
because the extractor has to parse the suffix off the name anyway.

Both sources feed one picker. `--extract` emits `<display>\t<path>\t<line>` and `--list` emits
the first two columns; `cut -f3` on a two-column line is empty, so the fallbacks need no
special handling in the picker at all.

## Addendum, 2026-08-20: `prefix+g` removed

The path picker is gone: binding, script, tests and all. It was never broken in the way it
appeared to be — the log showed it finding ten real candidates — it was just fifteen seconds
slow, from the fork-per-token extractor this ADR describes. Pointing the `awk` extractor above
at it would have been roughly a twenty-line change, and that was offered and declined. A key
nobody trusts is worth less than the space it occupies on the keymap.

What that touched, recorded because none of it is obvious from "remove a binding": three
*shared* suites carried cases for it (`test-tmux-picker-bindings`, `test-tmux-pickers-e2e`,
`test-tmux-picker-doctor`), and `tmux-picker-doctor` swept it for syntax errors. The `ctrl-y`
coverage in the end-to-end suite was **repointed at `prefix+m`** rather than deleted, since that
key had just grown the same verb.

`tmux-picker-lib.sh` now has one caller. It stays a library: `tmux-open-url` is the obvious next
one, and the plumbing in it is the accumulated answer to four separate outages — not knowledge
to inline and lose.
