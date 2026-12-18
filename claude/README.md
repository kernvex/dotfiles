# claude

Claude Code config worth version-controlling, handled differently per file
because Claude Code writes one of them and not the others.

| file | how it reaches `~/.claude` | why |
|---|---|---|
| `.claude/statusline-pace.py` | **symlink** (stowed) | Your script; Claude never writes it, so a live symlink is safe and bidirectional |
| `.claude/seat-colour-swatch.sh` | **symlink** (stowed) | Prints the seat states for a human to compare — the half of the palette check no test can do (ADR 0014) |
| `.claude/settings.json` | **copy** (by `./install`) | Claude *atomically rewrites* it — see below |

`statusline-pace.py` renders the status line: context window + plan burn-rate,
plus a `cpu N% ram N%` segment from the shared `~/.local/bin/sysusage` script
(the same reading the Starship prompt and the SwiftBar menu bar show).

## Why settings.json is copied, not symlinked

Claude Code writes `~/.claude/settings.json` with a temp-file + rename (atomic
replace) on `/model`, `/config`, enabling a plugin, etc. A rename-over-path
**replaces a stow symlink with a fresh regular file**, silently detaching it from
this repo. Symlinked settings also trip permission-recognition failures and slow
startups (anthropics/claude-code#3575, #40857 — Claude even ships a *"Broken
symlink … for settings.json"* error). So `settings.json` is **copied** in by
`./install`, not stowed. The `.stow-local-ignore` here keeps stow from linking it.

`./install` treats the repo as the source of truth: on install it backs up any
*differing* live `settings.json` to `settings.json.bak.<ts>`, then copies the
repo's version in, keeping the machine-only parts described below.

## Syncing changes back

Because the copy flows repo → machine, changing a setting at runtime (a `/model`
switch, a newly-enabled plugin) leaves the repo stale. Pull it back with:

```bash
claude-settings-sync    # ~/.claude/settings.json → this repo, shows the diff
```

then review and `git commit`. (`claude-settings-sync` lives in the `bin` package.)

### What never crosses

This repo is public, and the live file holds two things that are not. The sync
drops both, and `./install` keeps whatever the machine already has:

| part | why it stays on the machine |
|---|---|
| `autoMode` | Names private repos and what they guard. It has to live in the user settings: Claude Code does not read it from a project's `.claude/settings.local.json` |
| `identity-gate` hooks | Written by `identity apply`, with absolute paths and account names in their arguments |

Only those two are dropped. If anything else in the file names this machine's home
directory, the sync publishes it and prints a warning with the lines.

On a new machine `identity apply` writes its hooks again. `autoMode` has no other
copy, so carry it over by hand.

## Work seats (`work-seat/`)

`~/.claude` is the **personal** seat. Every client identity gets its own at
`~/.claude-<slug>`, because the config dir is part of the address of the login —
the Keychain item is namespaced by that path, so a seat is not a setting but a
separate installation.

A seat created by `claude auth login` starts almost empty: no status line, no
plugins, no `CLAUDE.md`. `work-seat/` is the template that fixes that, and
`identity apply` seeds it into every seat directory it creates.

| entry | kind | why |
|---|---|---|
| `settings.json` | file | The work profile: status line, model, the `disable*` flags that keep a client seat off connectors, remote control and workflows, and the conversation-state hooks (below) |
| `CLAUDE.md` | relative symlink | Global instructions apply to client work too — one file, not a copy that drifts |
| `plugins` | relative symlink | Plugin installs are large and identical per seat; sharing them avoids re-downloading a marketplace per client |
| `skills` | relative symlink | The `~/.claude/skills` farm — personal skills plus the job-skills shadows. A client seat *especially* needs the shadows: they are what keeps `/to-spec` in a work clone writing to the Sidecar instead of the employer's tree |

The two symlinks are **relative** (`../.claude/x`) deliberately. Inside
`~/.claude-<slug>/` that resolves to `~/.claude/x` on any machine and under any
username, where an absolute link breaks the moment `$HOME` differs. The same
relative path also resolves inside this repo, since `claude/` contains
`.claude/` — so they are not dangling links in git either.

Seeding **never overwrites**. An entry already present in a seat is left alone,
for the same reason `settings.json` is copied rather than symlinked here: Claude
rewrites it at runtime, and an `apply` that clobbered it would silently revert
every `/model` switch made in that seat.

## Not tracked on purpose

`~/.claude/settings.local.json` — machine-local `permissions.allow` entries
(local paths, per-machine sudo rules). Deliberately never committed.

The `statusLine` command and the hooks use `$HOME`, so the tracked file carries no
username.

## Conversation-state hooks

Both `settings.json` files run `claude-tmux-track` at `SessionStart` and
`claude-tmux-state` on every event that moves a conversation between *working*,
*needs permission*, *question* and *your turn*, so that the sessionizer can show
each pane's state (ADR 0016). Neither does anything outside tmux.

**Existing work seats need them added by hand.** Seeding never overwrites, so a
seat created before these hooks were in the template keeps the `settings.json` it
was seeded with: copy the template's `hooks` block into `~/.claude-<slug>/settings.json`.
A seat without them shows its conversations with no state, which looks exactly like
Claude not running there; that is the first thing to check when a work session looks
wrongly quiet. The work-seat template denies `AskUserQuestion`, so *question* never
appears in a work seat.
