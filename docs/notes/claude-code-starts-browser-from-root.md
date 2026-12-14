# Claude Code starts `$BROWSER` from `/`

Found and fixed 2026-12-14, on Claude Code 2.1.346.

## Symptom

Signing in to an MCP server (`/mcp`, then Authenticate) from a work folder opened
the page in the personal Chrome profile. Clicked tmux links and the AWS login, from
the same folder, opened in the right one.

## Cause

`browse-here` let its working directory pick the browser, on the belief that every
tool starts `$BROWSER` in the folder the tool runs in. Claude Code starts it in `/`,
with `PWD=/`. No work folder owns `/`, so `identity` answered with the personal
profile, which is its correct answer for a folder nobody owns.

A `$BROWSER` that logged its own directory and its ancestors' showed it:

| Process | Folder |
|---|---|
| `$BROWSER` | `/` |
| `claude`, its direct parent | the project folder |

The page opening in Chrome was the early clue. The default browser is Safari, so a
tool that ignored `$BROWSER` would have landed there.

## Fix

Started from `/`, `browse-here` reads its parent process's folder with `lsof` and
passes it on as `identity browser open --from <folder>`. Nothing names a particular
identity: a work folder gets its own profile, any other folder the personal one.
Started from anywhere else, it behaves as before.

Only the direct parent is asked. Further up is the tmux server, whose folder is
wherever it was first started, and that can be another job's.

## Checked

- `test-browse-here` covers a caller in a project folder and a caller in `/`.
- The real `/mcp` sign-in, run from a work folder with the open replaced by
  `--dry-run`, resolved to that folder's profile.
- Every work folder resolved to its own profile, and five folders outside them to
  the personal one, with a shell standing in for Claude Code.

Only the MCP sign-in was run through Claude Code. `/login` and its other pages
should take the same path.

## Limit

If the parent's folder is `/` or cannot be read, the link still goes to the personal
profile. To send one to the right place by hand:

```bash
identity browser open --from <folder> '<url>'
```

A sign-in approved in the wrong profile belongs to the wrong account. Clear it from
the server's entry in `/mcp` before signing in again.
