# Breakable Glass

Window panes that shatter when shot. Each pane is 1.2 m tall and 1.2 cm thick, in widths from 1 to 8 m (`pane_100` to `pane_800`, in centimeters), with the `glass` surface for bullet impacts.

- `server/glass.luau` shatters anything tagged `glass` that a shot hits: a burst of shards (`glass_shatter`), the sound of it breaking (`glass_break`, CC0, see `CREDITS.md`), and the pane is gone.
- `tools/blender/make_glass_panes.py` makes the panes.

The Foundry and Route 9 Motel maps place a pane in every window (their `window` markers name the pane to use).
