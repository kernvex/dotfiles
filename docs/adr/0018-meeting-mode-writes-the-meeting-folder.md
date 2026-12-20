# Meeting mode writes the meeting folder; this repo holds none of its values

A recorded meeting needs eight things done by hand before it starts: decide which space it
belongs to, make its folder, move the meeting onto the display the capture card records,
move everything private off that display, silence notifications, and start the recorders.
Done by hand, one of them is forgotten, and the one most often forgotten (which space) is
the one that cannot be recovered from the recording afterwards. **Meeting mode** is one key that
does all of it, and the same key undoes it.

**Decision.** Meeting mode is a Hammerspoon module beside the slots, built the same way: a
pure `meeting.plan` that decides everything from plain data (`test-meeting.lua`), and
adapters for the displays, the windows and the files that carry its decisions out.

- **Its output is the meeting folder, and the folder is a contract owned elsewhere.** The
  folder's place (`<space>/<YYYY-MM-DD>_<HHMM>_<name>`, or
  `interviews/<company>/...`), the one rule that makes a typed name into a folder name, and
  the shape of `session.json` are fixed by the meeting folder contract, which other parts
  written in Python and Go read. Meeting mode follows it byte for byte, and its test hands
  what it writes to that contract's own validator whenever the validator is on the machine.
  `session.json`'s text is written by `meeting.plan`, not `hs.json`: the contract needs an
  empty `recorders` to be an object, and `hs.json` cannot be told that.
- **A space is never rewritten.** The spaces offered are the ones the space list command
  prints when the key is pressed, one name per line, plus Interviews. That one plain format
  is the whole interface: whatever already knows the machine's spaces is wrapped to print it.
  A name that is not already lower case, digits and single hyphens is refused, with the
  reason, rather than turned into a folder name: a rewritten name would file the meeting
  under a space nothing else knows.
- **This public repo holds no value that identifies anything.** The recordings share, the
  space list command, the recorded display's name, the Focus shortcuts, and later the
  recorders' addresses, passwords and device ids, are all read at run time from
  `~/.config/meeting-mode/config.lua`, which is never committed.
  `meeting-mode.example.lua` documents it with placeholders.
- **The recorded display is guarded, not just cleared.** Every window that appears, is shown
  or is moved while meeting mode is on is checked again, so a window dragged onto the
  recorded display goes straight back. Only the Teams meeting window may stay, filling it.
- **Being on is a file.** `~/.local/state/meeting-mode/active.json` exists exactly while
  meeting mode is on. It holds where each moved window was, so the second press can put them
  back after a Hammerspoon reload, and it is the signal anything that must not run during a
  meeting waits on.
- **Notifications are silenced by a Focus, through Shortcuts.** macOS has no interface for
  turning a Focus on from code. A Recording Focus that lets through only the transcription
  app, and two Shortcuts that set it, are made by hand once; meeting mode runs them by name.
  A failure is said aloud, because the Focus is what keeps other notifications out of the
  recording.
- **The recorders are a hook, empty for now.** `meeting.recorders` is a list each recorder
  joins with a `start` and a `stop` that return its entry for `session.json`. One that raises,
  or answers anything the contract would refuse, is recorded as failed, with the reason, and
  said at once; that rule is in `meeting.plan` and tested, as every decision is.

**Consequences.** Window, Focus and display behaviour cannot be tested off the machine it
runs on, so it is checked by hand: `docs/notes/meeting-mode-checklist.md`. Like the slots,
meeting mode sees only the active Desktop of each display (ADR 0009): a window parked on
another Desktop of the recorded display is caught by the guard only when it is shown.
Notifications are drawn on the recorded display whatever meeting mode does with windows,
which is why the Focus is not optional. A space renamed in the space list while its meetings
are being recorded starts a new space; nothing moves the old folders.
