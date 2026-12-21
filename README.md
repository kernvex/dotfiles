# dotfiles

Personal macOS dotfiles (fish + WezTerm + tmux + Neovim). Managed with [GNU stow](https://www.gnu.org/software/stow/),
self-installing, and portable — clone anywhere and run `./install`.

## Install

```bash
git clone git@github.com:kernvex/dotfiles.git ~/kernvex/dotfiles
cd ~/kernvex/dotfiles
./install
```

`./install` inits the submodules (Neovim config, tmux-sessionizer) and stows each package into
`$HOME` with `stow --no-folding` (target directories stay real — nothing folds back into this repo).
Any real file already at a target is moved aside to `*.bak.<timestamp>` first.

Requires `stow` (`brew install stow`). The wider machine bootstrap — Homebrew, runtimes, fonts
(including `font-dejavu` for the WezTerm Persian fallback), secrets — lives in a separate
`esetup` installer, which calls this repo's `./install`.

## Layout

**Stow packages** (symlinked into `$HOME`):

| package | target |
|---|---|
| `fish` | `~/.config/fish` |
| `starship` | `~/.config/starship.toml` |
| `wezterm` | `~/.config/wezterm` |
| `tmux` | `~/.tmux.conf`, `~/.tmux-cht-*` |
| `tmux-sessionizer-config` | `~/.config/tmux-sessionizer` (search paths, and the rules for which sessions the picker draws on a colour). A machine may supply more rules of its own in `~/.config/tmux-sessionizer/colour-rules`, an executable file that prints them one per line; it is machine-local and **never committed**. `tmux-sessionizer.conf` documents the format. |
| `bin` | `~/.local/bin` (scripts + the tmux-sessionizer symlink) |
| `atuin` | `~/.config/atuin` |
| `git` | `~/.gitconfig` |
| `htop` | `~/.config/htop` |
| `lazygit` | `~/.config/lazygit/config.yml` (line-by-line staging default, undoing the v0.54 hunk-mode switch) |
| `nvim` | `~/.config/nvim` (submodule → `kernvex/kickstart.nvim`) |
| `swiftbar` | `~/.config/swiftbar/plugins` (CPU/RAM menu-bar plugin, via SwiftBar) |
| `claude` | `~/.claude/statusline-pace.py`, `CLAUDE.md`, `templates/` (symlinks); `settings.json` is **copied** by `install`, not stowed — see `claude/README.md` |
| `obsidian` | **copied** by `install` into each vault's `.obsidian/` (one subdir per vault: `habits/`, `lingo/` — config + pinned plugins), not stowed — see `obsidian/README.md`. Pairs with the `obsidian-habit-tracker` / `obsidian-lingo` esetup submodules. |
| `ssh` | `~/.ssh/config` (personal github.com default; **no** private keys — company keys route per-folder via git `includeIf`) |
| `hammerspoon` | `~/.hammerspoon` (the window-slot engine `Hyper+<digit>` calls into — see ADR 0009). The slot table itself is `~/.hammerspoon/slot-table.lua`, machine-local and **never committed**: it names real accounts. `slot-table.example.lua` documents the format; you write the real one by pinning, not by hand. Also **meeting mode** (see below). |

**Submodules**

- `nvim/.config/nvim` → `kernvex/kickstart.nvim`
- `tmux-sessionizer` → `kernvex/tmux-sessionizer` (the tool; `bin/` links to it)

A clone made before the `6eniu5` → `kernvex` rename still fetches the old URLs
until you run `git submodule sync --recursive` — see
[`docs/notes/submodule-url-sync.md`](docs/notes/submodule-url-sync.md).

**Artifact areas** (not stowed — applied by esetup, or by hand):

- `keyboard/` — Advantage360 SmartSet config (`reg.xml`, `layout2.txt`, `led2.txt`)
- `raycast/` — Raycast export instructions
- `macos/` — system `defaults` (key repeat), applied imperatively by `install` via
  `macos/defaults.sh`. Not stowed: cfprefsd rewrites these plists in place and detaches
  symlinks, same as `claude/settings.json`. See
  [`docs/adr/0002-key-repeat-threshold-over-slider-minimum.md`](docs/adr/0002-key-repeat-threshold-over-slider-minimum.md).
- `test-fixtures/` — data the `bin/.local/bin/test-*` suites read, such as hook input
  and transcript lines captured from a real Claude Code. Kept out of `bin/` because
  every file there is linked into `~/.local/bin`; see `test-fixtures/README.md`.

## tmux + Claude Code

`tmux/.tmux.conf` carries a few settings that exist specifically because Claude Code (and
any other full-screen TUI) lives in these panes. Reload with `prefix R` after changing it;
already-running Claude processes need a restart to pick up the environment.

| Setting / binding | Why |
|---|---|
| `set-environment -g CLAUDE_CODE_TMUX_TRUECOLOR 1` | Claude clamps itself to 256 colours whenever `$TMUX` is set, which renders its orange (`#d97757`) as pink (colour 174). This opts out. |
| `set-environment -g CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN 1` | Claude's fullscreen renderer keeps the conversation out of tmux's scrollback, and with the mouse off nothing can scroll it. This pins the inline renderer, whatever the `tui` setting or the fullscreen offer says. |
| `set -g focus-events on` | Claude tracks focus to pause its spinner when you are in another pane. |
| `set -g mouse off` | Off on purpose — see [Which tmux binary runs here](#which-tmux-binary-runs-here). Every mouse gesture in a plain pane is a copy-mode entry, and copy-mode entry is where tmux 3.7 aborted the whole server on macOS 26. Scrollback is `prefix [`; selection is WezTerm-native. Claude nags about the wheel; ignore it. |
| `set -g history-limit 200000` | One AI turn can exceed the 2000-line default scrollback. |
| `bind -n C-f` (root table) | A fish binding only fires at a fish prompt. Root-table means tmux intercepts Ctrl-f ahead of the TUI, so the sessionizer jump works from inside Claude. vim/`less`/`man`/`fzf` still get it passed through. |
| `bind F` → `tmux-session-here` | Second/third session for the *same* directory (`dotfiles-review`, `dotfiles-2`), for running more than one Claude conversation on one repo. Siblings show up in the Ctrl-f picker as `[TMUX] …`. |
| `bind A` → `<project>-ask` | The common case of the above: a `claude --permission-mode plan` sidecar. Read-only, so you can ask it something while another agent is mid-edit without racing it or breaking its flow. One per project — press again to return to it. |
| `prefix r` → revive / `prefix R` → reload | After a restore, `r` types `claude --resume <exact-uuid>` for the conversation this pane held (manifest → cwd-match → picker hint). Reload moved to `R`. |
| `setw -g copy-mode-line-numbers off` | The line-number gutter is drawn *into* the pane's width rather than beside it: tmux clips the last 4–7 columns off every full-width line instead of rewrapping. Against wrapped transcript prose that is characters missing at every wrap point, mid-word. Off by default; `C-n` raises it when you want it. |
| `C-n` in copy mode → gutter on, then off | The only way to change the gutter, since tmux reads the option when the mode's screen is built and will not redraw for a mid-mode change. So it rebuilds the mode and puts the cursor back on the line you were reading. Gone again when you leave copy mode, whichever key you leave by, so the next `prefix [` is clean. |
| `:` in copy mode → back N lines | A counted `cursor-up`, not `goto-line`: the gutter counts from the cursor, so a relative motion is the only jump that can agree with it. Lands on the line's first character. Past the top it scrolls, past the oldest line it clamps, and a typo leaves you where you were. |

Rationale in [`docs/adr/0004-tmux-tuned-for-claude-code.md`](docs/adr/0004-tmux-tuned-for-claude-code.md).
The copy-mode gutter has two of its own:
[`0011`](docs/adr/0011-copy-mode-numbers-relative-to-the-cursor.md) for the numbering and the
`:` motion, superseded in part by
[`0013`](docs/adr/0013-the-copy-mode-gutter-costs-characters-not-columns.md) for why it is off
unless asked for.

### Which tmux binary runs here

**Not Homebrew's.** tmux is a local build at `~/.local/bin/tmux`: upstream's
`release_3.7c` branch, configured with `--enable-utf8proc --enable-jemalloc`.

Homebrew's 3.7b bottle links macOS's system allocator, which corrupts the heap
during copy-mode entry on macOS 26 and SIGABRTs the server — every session dies
at once, four times in one day here (stack:
`window_copy_clone_screen → grid_free_line → SIGABRT`; upstream
[tmux#5302](https://github.com/tmux/tmux/issues/5302) /
[tmux#5385](https://github.com/tmux/tmux/issues/5385)). Upstream's response was
to make jemalloc the default allocator on macOS; 3.7c is exactly 3.7b plus that
change. `bin/.local/bin/tmux-swap-37c` is the one-shot cutover that performed
the switch (kept as the record of the procedure).

Consequences to remember:

- `brew upgrade` neither updates nor breaks this tmux — the formula is
  **unlinked**, not uninstalled. Rollback is `brew link tmux`.
- When Homebrew ships a jemalloc-linked tmux (3.7c or later — check
  `otool -L $(brew --prefix)/bin/tmux | grep jemalloc`), return to it:
  `brew upgrade tmux && brew link tmux && rm ~/.local/bin/tmux`.
- A fresh machine following `./install` gets no tmux from this repo; build it
  as above or verify the Homebrew bottle links jemalloc before trusting it.

## Meeting mode

One key into a recorded meeting, and the same key out (`hammerspoon/.hammerspoon/meeting/`).
Entering asks which **space** the meeting belongs to (each one the space list command prints,
then Interviews, which also asks for the company) and the meeting's name, suggested from the
Teams meeting window. It then:

1. makes the **meeting folder** under the recordings root and writes its `session.json`;
2. puts the Teams meeting window alone on the **recorded display**, filling it, moves every
   other window to the extended display, and sends back any window that lands there later;
3. turns on the **Recording Focus**, which silences every notification but the
   transcription app's.

Pressing it again turns the Focus off, puts the windows back, and writes `stopped_at` into
`session.json`. Starting the recorders is not built yet; `meeting/recorders.lua` is where they
plug in.

| Piece | Where |
|---|---|
| The key | `hammerspoon://meeting` (what a Karabiner Hyper key fires), or the `hotkey` the private config names |
| Every decision | `meeting/plan.lua`, tested by `lua test-meeting.lua` (run on Lua 5.4). With `TRANSCRIPT_DIR` and `TRANSCRIPT_PYTHON` set, the test also hands what it writes to the meeting folder contract's own validator; without them that part is skipped, and says so |
| The private config | `~/.config/meeting-mode/config.lua`, never committed: the recordings share, the space list command, the recorded display's name, the Focus shortcuts. `meeting-mode.example.lua` documents it with placeholders |
| The space list command | Any command that prints one space name per line and exits 0; the config names it. A small script around whatever already knows the machine's spaces is enough |
| The meeting folder | `<space>/<YYYY-MM-DD>_<HHMM>_<meeting-name>`, or `interviews/<company>/...`, under the recordings root, with its `session.json` |
| The Recording Focus | A macOS Focus made by hand, turned on and off by two Shortcuts the config names (checklist, "Once, before the first run"). The recorded display is the capture card's, which macOS names after the card, not the monitor |
| Whether it is on | `~/.local/state/meeting-mode/active.json` exists exactly while meeting mode is on. `hs -c "print(meeting.status())"` says so too |
| What is checked by hand | [`docs/notes/meeting-mode-checklist.md`](docs/notes/meeting-mode-checklist.md): the windows, the Focus and the displays |

A listed space whose name is not lower case, digits and single hyphens is not offered, and
meeting mode says why: it is never renamed into a folder name. Rationale in
[`docs/adr/0018-meeting-mode-writes-the-meeting-folder.md`](docs/adr/0018-meeting-mode-writes-the-meeting-folder.md).

## Teaching workspaces (`teach`)

Lessons and reference docs under `~/Documents/Learning/*` toggle fullscreen on `f`.
The `teach` skill is a fork tracking upstream, so none of this lives in the skill:
the behaviour is a component the skill already knows how to pick up.

| Piece | Role |
|---|---|
| `claude/.claude/templates/teach/fullscreen.js` | The component, and the single source of truth. Self-contained — one `<script>` tag is the whole integration. |
| `claude/.claude/CLAUDE.md` | Global rule that seeds the component into any workspace missing it, so new workspaces get `f` unassisted. |
| `bin/.local/bin/teach-fullscreen` | Installs the component and links it from every `lessons/*.html` and `reference/*.html`. |

Edit the template, never the copies, then re-run `teach-fullscreen --apply` to
propagate. The script is idempotent and doubles as drift repair; it prints a plan and
changes nothing without `--apply`, because these workspaces are not under git.

Rationale in [`docs/adr/0005-teach-lessons-go-fullscreen-without-forking-the-skill.md`](docs/adr/0005-teach-lessons-go-fullscreen-without-forking-the-skill.md).

## Links open in the folder's browser

The default browser is Safari, where nothing is signed in. A link opened on purpose
goes to the browser identity of the folder it came from, through
`identity browser open`. Without the private `identity` repo, every path here falls
back to the system default.

| You | What routes it |
|---|---|
| type `o <url>` in fish | the abbreviation in `config.fish` |
| press `prefix+u` in tmux | `tmux-open-url`, picking from the pane |
| press `gx` in Neovim | `links.lua`, by the file's folder |
| click a link in WezTerm | the `open-uri` handler in `wezterm.lua`, through `tmux-open-url --click`. In a tmux split the active pane's folder decides |
| run a tool that opens a page itself: `gh`, `gcloud`, `az`, `aws`, Claude Code | `$BROWSER`, set to `browse-here`, by the folder the tool runs in |

`$BROWSER` comes from `config.fish` in terminals, and from a login item
(`macos/browser-env.sh`) in apps started from the Dock.

When `identity` refuses a folder, the link is shown or copied and nothing opens. Two
limits: redirecting a Python tool's stderr (`gcloud auth login 2>log`) lets a refusal
reach Safari, and Vite's `--open` reads `$BROWSER` as an app name, so run it under
`env -u BROWSER`.

Claude Code starts `$BROWSER` from `/`, so there `browse-here` goes by the folder of the
program that called it. See
[`docs/notes/claude-code-starts-browser-from-root.md`](docs/notes/claude-code-starts-browser-from-root.md).

## Claude global rules

`claude/.claude/CLAUDE.md` → `~/.claude/CLAUDE.md` is read at the start of every
Claude Code session, in every project. It currently carries four rules.

Its first line imports `~/.claude/CLAUDE.private.md`, for rules that stay off this
repo. Where that file is absent, the import does nothing.

| Section | Rule |
|---|---|
| Teaching workspaces | Lessons and reference pages load `assets/fullscreen.js` (see above) |
| Opening things in my browser | URLs and HTML pages Claude opens go through `identity browser open`, landing in the browser identity of the folder that owns them; Safari stays the default for stray links |
| Arabic-script text in HTML | Any page containing U+0600–U+06FF uses `"Vazirmatn", "Geeza Pro", system-ui, sans-serif`, with the font self-hosted beside the page. Never a CDN, never Roboto |
| Text I will send as myself | Drafts meant to be sent onward (email, messages, posts) avoid em-dashes and the other tells that mark text as machine-written |

Keep this file short. It is a standing cost on every session, including the many
where none of it applies, and a long one dilutes everything in it.

### Turning a rule off

Each rule is one `##` section, and nothing outside the file depends on any of them —
no script reads it, no build step enforces it. **Delete the section** and the rule
stops applying to future work. Changes take effect in the next session, not the
running one.

Two of the four leave artifacts behind, which the deletion does not touch:

- **Fullscreen** — pages keep their `<script>` tag and keep working. To unwind
  properly, remove the tag and `assets/fullscreen.js` from each workspace, then
  delete `claude/.claude/templates/teach/` and `bin/.local/bin/teach-fullscreen` and
  re-run `./install`.
- **Arabic-script font** — pages keep their `@font-face` blocks and bundled
  `assets/fonts/*.woff2`. To unwind, delete both and leave the `font-family` stack
  alone: Vazirmatn is installed system-wide, so pages still render correctly *here*
  while quietly losing portability. See the reversal note in
  [`docs/adr/0006-persian-html-ships-its-own-font.md`](docs/adr/0006-persian-html-ships-its-own-font.md).
- **Browser routing** — nothing to clean up. It only ever chose where a link
  opened.
- **AI tells** — nothing to clean up. It only ever shaped text that was not yet
  written.

To suspend a rule for one session without editing anything, say so at the top of the
conversation; a direct instruction outranks `CLAUDE.md`.
