# Meeting mode: the checks done by hand

`test-meeting.lua` covers every decision meeting mode makes: which spaces it offers, what
the meeting is called, where its folder goes, what `session.json` says, and which window
goes to which display. What it cannot cover is macOS carrying those decisions out: windows
actually moving, the Focus actually silencing, a dragged window actually coming back. Those
are checked here, by hand, on the machine with the capture card. See
[ADR 0018](../adr/0018-meeting-mode-writes-the-meeting-folder.md).

## Once, before the first run

1. **The private config.** Copy `hammerspoon/.hammerspoon/meeting-mode.example.lua` to
   `~/.config/meeting-mode/config.lua` and fill it in. The recorded display's name is in
   `hs -c "for _, s in ipairs(hs.screen.allScreens()) do print(s:name(), s:getUUID()) end"`:
   it is the capture card's name, not the monitor's.
2. **The Recording Focus.** System Settings → Focus → **+** → Custom, named `Recording`.
   Allowed notifications: **People** none; **Apps** only MacWhisper. Turn off "Allow
   time-sensitive notifications" and "Allow calls from" everyone. Leave "Share across
   devices" off, so the phone is not silenced too.
3. **The two shortcuts.** Shortcuts → new shortcut → action **Set Focus** → `Recording`,
   **Turn On**, named exactly as `focus.on` in the config. A second one, **Turn Off**, named
   as `focus.off`. Run each once by hand from Shortcuts, and allow it if macOS asks.
4. **The key.** Either the config's `hotkey`, or a Karabiner Hyper key that opens
   `hammerspoon://meeting`. Reload Hammerspoon.

## Steps

Put a private-looking window (a terminal, a mail window) on the recorded display before you
start, and have Teams open with its main window on the extended display.

1. Join a Teams test call (Settings → Devices → "Make a test call") or any meeting, so a
   meeting window is open. Press the key.
2. Check the picker: every space the space list command prints is there, then
   **Interviews**. A listed name that is not lower case, digits and hyphens is not in the
   picker, and an alert names it and says why. Pick a listed space.
3. Check the name prompt: it suggests the meeting window's title without "| Microsoft
   Teams". Type `???` and press OK. Expected: it asks again, saying a name needs a letter
   or digit. Accept a real name.
4. Check the folder: `<recordings root>/<space>/<YYYY-MM-DD>_<HHMM>_<name>/session.json`
   exists, with today's date, the time you pressed the key, `"recorders": {}` and no
   `stopped_at`. `~/.local/state/meeting-mode/active.json` exists.
5. Check the displays: the meeting window alone is on the recorded display, filling it.
   The private window you put there is now on the extended display. Teams' main window has
   not moved onto the recorded display.
6. Drag any window (the terminal, Teams' main window) onto the recorded display. Expected:
   it goes straight back to the extended display. Open a new window (⌘N in a browser) while
   the recorded display has focus. Expected: it lands on, or is sent to, the extended
   display.
7. Check the Focus: the Recording Focus shows in Control Centre. Send yourself a Slack or
   Mail message, or run `osascript -e 'display notification "test"'`. Expected: no banner
   appears on any display. A MacWhisper notification still appears.
8. Check meeting mode's own alerts appear on the extended display, never the recorded one.
9. Reload Hammerspoon mid-meeting (menu bar → Reload Config). Expected: nothing moves, an alert on the extended display says meeting mode is still on, and
   `hs -c "print(meeting.status())"` still says meeting mode is on. Step 6 still holds.
10. Press the key again. Expected: the Focus is off; the windows moved in step 5 are back
    where they were; `session.json` now has `stopped_at`; `active.json` is gone. A banner
    sent now appears.
11. Repeat 1–4 choosing **Interviews**: it asks for the company first, and the folder is
    `interviews/<company>/<YYYY-MM-DD>_<HHMM>_<name>/`, with `"company"` in `session.json`.
12. Enter meeting mode with **no** meeting open, then pop a Teams chat out into its own
    window, and open Teams' settings. Expected: neither lands on the recorded display.
    Meeting mode takes any Teams window that is not one of the main window's views for
    the meeting, so a window taken wrongly here means `TEAMS_VIEWS` in `meeting/plan.lua`
    needs its title. Then join the meeting: its window goes to the recorded display.
    Leave meeting mode.
13. Unmount the recordings share and press the key. Expected: an alert says the recordings
    root is not mounted, and nothing else happens: no picker, no folder, no moved window.
14. Disconnect the capture card (or name a display that does not exist in the config) and
    enter meeting mode. Expected: an alert says the recorded display is not connected and
    is **not** cleared. Leave meeting mode again.

## Unchanged by meeting mode

Meeting mode does not yet touch sound. Check it leaves it alone: after steps 1–10, Teams'
speaker and microphone and the Mac's own output are what they were before, and the volume
keys behave as before.

## Done when

Each step above is answered: pass, or what happened instead. A failure at step 6 or 8 is a
privacy failure and blocks recording with meeting mode until fixed.
