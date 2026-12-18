# Conversation state is stamped onto panes by hooks, not read off the screen

The sessionizer's preview and its session rows show what each Claude conversation is
doing (*working*, *needs permission*, *question*, *your turn*) so that the picker can
say which session needs you without opening it. That state has to come from
somewhere, and the obvious source is the screen: `capture-pane` is already how the
`-ask` sidecar reads another agent, and Claude's spinner and permission dialog are
plainly visible there.

**Decision:** Claude Code's own hooks stamp the state onto the pane they run in, as
`claude-tmux-track` already does with the conversation id, and the picker reads pane
options rather than pane contents. A hook marks each transition (prompt submitted or
tool starting, permission requested, turn finished, subagent started or stopped), so
the state is as fresh as the last event and costs nothing to read.

**And a stamp only counts while Claude is the pane's foreground program.** The hooks
reference does not promise that the exit hook fires on Ctrl-C or a crash, so a
stamp can outlive its conversation. Anything that reads the state treats a pane
whose foreground is not Claude as having no state, whatever was last written.

## Considered options

- **Scraping the screen.** Needs no setup in either seat and works on conversations
  started before the hooks existed. Rejected because it parses a rendering Claude
  is free to change in any release, because a permission dialog scrolled out of the
  captured region reads as no dialog at all, and because reading every pane once a
  second while the picker is open costs a capture per pane per tick.
- **Notification events alone.** One hook, and it does carry `permission_prompt` and
  `idle_prompt`. Rejected because both arrive late by design, about 6 s and 60 s
  after the fact, and nothing in it marks *working* at all.

## Consequences

- **The hooks must reach every seat.** The personal seat's `settings.json` is copied
  in by `./install`, and the work-seat template seeds new seats but never overwrites
  an existing one, so seats created before this change need the hooks added by hand.
  A seat without them shows conversations with no state, which is indistinguishable
  from Claude not running there. That is the gap to check first when a session looks
  wrongly quiet.
- **Two states rest on inference, not documentation.** No hook is documented for an
  AskUserQuestion prompt, or for a permission prompt being answered. Both were to be
  settled by logging every event while each state is triggered by hand, before
  anything is built on them. *Question* is dropped if it cannot be detected reliably.
  **Measured on Claude Code 2.1.352, both are kept, each with a rule the first
  draft did not have.** *Question* is a PreToolUse for AskUserQuestion, followed by
  a PermissionRequest for the same tool, which must therefore read as *question*,
  not *needs permission*. Approving a permission prompt fires no event at all, so
  *needs permission* lasts until the approved tool finishes. And a subagent's events
  carry its `agent_id` and arrive while the parent sits at *your turn*, so they
  never set the conversation's state, except that a subagent's open permission
  prompt shows the pane as *needs permission*. The spec's "Conversation state"
  holds the measured transitions.
- **Marks are reached by a bare digit, because Option+digit is spoken for.** The
  Karabiner profile maps Option+0–9 to window slots, so an Alt+digit binding inside
  the picker would never receive the key. A digit pressed while the search box is
  empty jumps to that mark, and it types normally once the query is non-empty.
