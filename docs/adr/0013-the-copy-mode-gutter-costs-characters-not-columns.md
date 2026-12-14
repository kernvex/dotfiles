# The copy-mode gutter costs characters, not columns

Supersedes the numbering half of ADR 0011. The gutter is off by default, raised by `C-n` for
the one reading that asks for it. `:` stays.

ADR 0011 recorded the gutter's price as "costs a few columns and clips the right edge of
full-width lines, paid only while copy mode renders". Every word of that is true, and it
describes the wrong thing. Columns are furniture. What is actually paid is *characters out of
the text being read*, and a screenshot of a transcript in copy mode is what made the difference
between those two sentences obvious.

**tmux writes the numbers into the pane's existing width.** It does not widen the pane, and it
does not rewrap. Content is written starting at column `width`, the pane is still as wide as it
was, and the last `width` columns go off the right edge. From `window-copy.c`:

```c
lines  = screen_hsize(backing) + screen_size_y(backing) + 1;
digits = digits(lines); if (digits < 3) digits = 3;
return (digits + 1);
```

**The width is sized off history, not off the numbers shown.** That is the part worth keeping.
`relative` numbering — the whole point of ADR 0011 — displays one or two digits, and pays for
six, because the formula reads `screen_hsize`. Against the 200k `history-limit` this config sets
for exactly the transcripts in question, a pane with a full history spends **seven columns** to
draw `0`, `1`, `2`.

**And the text here is soft-wrapped prose,** which is what turns a right-edge clip from a
cosmetic complaint into a reading one. A wrapped paragraph is a run of pane-width lines, so the
loss is not seven characters at the end of a paragraph — it is seven characters at *every wrap
point*, mid-word, all the way down.

## Why it is off rather than narrower, or conditional

There is no knob. The option and its two style options are the entire surface of the feature;
the width formula is the same in all four numbering modes and floors at four columns, so no
setting other than `off` renders a full-width line intact. `off` is where the price stops.

A toggle in the ordinary sense does not work. Setting the option while copy mode is already up
does not redraw — measured, and a following motion does not force it either; the stale gutter
stays painted over the new layout. The gutter is only consulted when the mode's screen is built,
so the only way to change it is to build the screen again.

**`C-n` rebuilds the mode.** It saves the position, cancels, flips the option, enters copy mode
again and puts the cursor back, line and column. The save is the `q` binding's and the restore
follows the `'` binding's, with the row and column restored unconditionally. It
is a key you press *during* copy mode rather than a second way to enter it, because you do not
know you want a count until you are already reading back and the thing you want is off screen.

Costs, both accepted: the screen is rebuilt, so it flashes, and an active selection is gone.
Reading is what this is for.

**The scope is the window, and nothing can be done about that.** tmux reads the option off
`wp->window->options`, so a sibling pane also in copy mode gets the gutter too. `set -p` looks
like the answer and is a trap: it is accepted without complaint and lands at window scope anyway.
A sibling leaving copy mode therefore resets the option under a gutter that is still painted, so
`C-n` goes by a per-pane `@gutter` that records what the mode was built with.

**A hook is what makes it an opt-in rather than a mode you forget you left on.**
`pane-mode-changed`, gated on an empty `#{pane_mode}` so it fires on leaving rather than
entering, sets the option back to `off`. Any exit route works — `q`, `Escape`, `y`, `Enter`, a
cancel from anywhere — so the next plain `prefix [` is clean.

That hook races the binding, and the order is not obvious: `C-n`'s own `cancel` fires it, so the
hook's `off` and the binding's `relative` are both in flight. The binding must land last, and it
does, because `send-keys -X cancel` does not return until the server has drained the queue the
hook was placed on. Nothing in tmux promises that, so it is asserted rather than trusted.

**The one real bug in building this** is worth keeping, because it is a guard that looked
obviously right. The scroll restore is conditional on `n > 0`; the cursor row restore was inside
that same guard. Parked at the end of the buffer — where copy mode starts, so the common case
and not an edge — `scroll_position` is 0, so `n` is 0, so the row restore was skipped too and the
cursor landed at the bottom of the screen every time. A guard sized for one of two restores.

## What survives

**`:` is still bound, and still a counted `cursor-up`.** The prompt reads "(back N lines)" and
that is exactly what it does; the LINE pill still tracks it. Without the gutter you estimate N
instead of reading it, which is what `C-n` is for; the motion still
counts the same way and now finishes on the line's first character, and every edge
ADR 0011 recorded still holds: past the top it scrolls, past the oldest line it clamps, a bare
Enter is a no-op, a typo says "Repeat count invalid" and leaves you in copy mode.

The numbering argument in ADR 0011 is not withdrawn, only shelved. If the gutter returns it
should return as `relative`, for the reasons given there, and `absolute` and `default` should
still not be retried.

**The two style options stay set**, even though the gutter starts off. They only resolve while
it draws, but `C-n` makes that a state you reach rather than a hypothetical, and tmux's own
defaults are a yellow current line and dim white numbers — neither of them this theme's. The
gutter takes `@thm_overlay_1` and the current line takes `@thm_rosewater` bold, which is
deliberately a colour nothing else here spends: sky, mauve, green, red, peach, yellow and maroon
can all be lit at that same moment.

## The lesson, which is not about tmux

ADR 0011 measured this feature exhaustively — three numbering modes, the guard, the keystroke,
every edge of the motion — and its own consequences section names the clipping in plain words.
The measurement was never wrong. It was described in units nobody reads a transcript in. "Clips
the right edge of full-width lines" and "eats the last seven characters of every wrapped line"
are the same fact, and only one of them gets read as a defect.

The test that now guards this is the shape of the correction: it asserts a line exactly one pane
wide, with sentinels at both ends, rendered through an attached client, and it fails by naming
which end went missing. The old test file had gutter assertions against a fixture that was short
and indented — content a four-column gutter displaces without cutting — so it passed all the way
through, and would have kept passing forever.
