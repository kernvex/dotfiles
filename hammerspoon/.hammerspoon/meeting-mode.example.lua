--[[ Example meeting mode config — documentation, not configuration.

The real one is `~/.config/meeting-mode/config.lua`, outside this repo and never
committed: it names this machine's displays, its network share and the
command that lists its spaces, and later the recorders' addresses, passwords and
device ids, none of which belong in a public repo. Copy this file there and replace every
placeholder. Every value below is invented.

It is a Lua file returning one table, like the slot table. Meeting mode reads it
each time the key is pressed, so an edit needs no reload (except `hotkey`).

  recordings_root   where meeting folders are made: the mounted recordings share.
                    Meeting mode refuses to start when it is not mounted, rather
                    than make the folder on this Mac.
  spaces_command    the space list command: a command, as a list (absolute
                    path first, since Hammerspoon does not see your shell's
                    PATH), that prints one space name per line and exits 0. A
                    name in lower case, digits and single hyphens is offered as
                    a space; any other is refused, with the reason, and never
                    renamed. Interviews is always offered. A small script
                    around whatever already knows your spaces is enough.
  recorded_display  the display the capture card feeds, as macOS names it (the
                    card's name, not the monitor's) or by its UUID. Both are in
                    `hs.screen.allScreens()`: `hs -c "for _, s in
                    ipairs(hs.screen.allScreens()) do print(s:name(), s:getUUID()) end"`.
  extended_display  optional: where every other window goes. Default: the
                    display with the menu bar, else any other.
  focus             the two Shortcuts that turn the Recording Focus on and off
                    (each one "Set Focus" action). Made by hand; see
                    docs/notes/meeting-mode-checklist.md.
  hotkey            optional: a key Hammerspoon binds itself. Without it,
                    meeting mode is reached as `hammerspoon://meeting`, which is
                    what a Karabiner Hyper key fires.
  recorders         reserved for the recorders, which are not built yet:
                    their host, port, password and the meeting outputs' device
                    ids live here, never in this repo.
]]

return {
  recordings_root = "/Volumes/<recordings share>",
  spaces_command = { "/Users/<you>/bin/<your space list command>" },
  recorded_display = "<the capture card's display name, or its UUID>",
  -- extended_display = "<display name or UUID>",
  focus = {
    on = "Recording Focus On",
    off = "Recording Focus Off",
  },
  hotkey = { mods = { "ctrl", "alt", "cmd" }, key = "m" },
  -- recorders = {
  --   obs = { host = "<the recording PC's address>", port = 4455, password = "<password>" },
  --   meeting_outputs = { capture_card_output = "<device uid>", headphones = "<device address>" },
  -- },
}
