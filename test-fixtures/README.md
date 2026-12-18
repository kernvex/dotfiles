# Test fixtures

Data read by the suites in `bin/.local/bin/test-*`. It lives here, at the top of the
repo and outside every stow package, because `bin/` has no stow ignore file: anything
placed under `bin/.local/bin` would be linked into `~/.local/bin`. A test reaches it the
way the existing tests reach `tmux/.tmux.conf`:

```bash
HERE="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FIXTURES="$HERE/../../../test-fixtures"
```

The repo is public, so every name, path and id in here is invented.

## `claude-code-2.1.352/`

Captured from a real Claude Code 2.1.352 in a throwaway conversation on an isolated
tmux server, with a logging hook registered on every event. The capture is untouched
except for this scrub, applied by string substitution so that the byte shapes stay
exactly as Claude wrote them:

| Real value | Becomes |
|---|---|
| home directory | `/home/sample` |
| user name (in `ls -l` output) | `sample` |
| working directory | `/home/sample/src/teapot` (project dir `-home-sample-src-teapot`) |
| the two session ids | `11111111-1111-4111-8111-111111111111`, `22222222-2222-4222-8222-222222222222` |
| every other UUID | `00000000-0000-4000-8000-0000000000NN`, consistently |
| `toolu_…` tool-use ids, subagent ids | `toolu_01Sample…`, `a000000000000000N`, consistently |
| `/private/tmp/claude-<uid>/…` | `/private/tmp/claude-1000/…` |

Conversation names (`teapot-alpha`, `teapot-beta`) and prompts were invented at
capture time.

- **`hooks/events/*.json`**: one hook input each, exactly what Claude writes to the
  hook's stdin (plus a trailing newline). Every input carries its own
  `hook_event_name`, so a file can be piped straight into a hook.
- **`hooks/sequences/NN-*.jsonl`**: every event of one scenario in arrival order, one
  stdin per line. Lines of the form `{"_mark": "…"}` are not events: they record the
  keystroke the driver sent at that point (`approve-enter`, `deny-esc`, …), so a test
  can tell what fired before the user acted from what fired after. Skip them when
  replaying.
- **`transcript/title-and-colour-lines.jsonl`**: every `custom-title`, `agent-name`
  and `agent-color` line of one conversation, in file order and verbatim. The other
  line types were left out because they can embed private instruction text. The
  conversation was renamed `teapot-alpha` and coloured cyan, ran several turns (after
  some of which Claude re-appended the three lines), then was renamed `teapot-beta` and reset with
  `/color default`, then ran more turns (which re-appended `default`).
- **`transcript/ai-title-line.jsonl`**: the line Claude writes when it titles an
  unnamed conversation itself. It is `ai-title`, not `custom-title`.
- **`transcript/custom-title.json`**: the side file Claude keeps beside the transcript
  at `<project dir>/<session id>/custom-title.json`, holding the latest `/rename`.
