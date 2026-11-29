# Breakable Glass

Window panes that shatter when shot. Each pane is 1.2 m tall and 1.2 cm thick, in widths from 1 to 8 m.

## For modders

- Models are `pane_100` to `pane_800` (the width in centimeters), with the `glass` surface for bullet impacts.
- Anything tagged `glass` that a shot hits shatters: a burst of shards (`glass_shatter`), the sound of it breaking (`glass_break`), and the pane is gone.
- The Foundry and Route 9 Motel maps place a pane in every window (their `window` markers name the pane to use).
- `tools/blender/make_glass_panes.py` makes the panes.

## Files

- `server/glass.luau`: shatters anything tagged `glass` that a shot hits.

## Credits

The breaking sound `glass_break` is CC0. See [CREDITS.md](CREDITS.md).
