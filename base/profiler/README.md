# Profiler

Type `profiler` in the console (the key under **Escape**) to see what your game spends its time on: frames per second, the engine's time by section, and each mod's script time. The window sits in the top left corner and never frees the mouse, so you can keep playing while you watch it; type `profiler` again to hide it. **Record** finds which lines of your game's scripts take the time.

## For modders

- The **Profiler** action has no key to start with; put it on one in Settings, Keys (**Menus**) to show and hide it with a key.
- The top line shows frames per second and how long a frame takes, and under it how many entities, effects, projectiles, and sounds there are.
- **Engine** lists the slowest parts of the engine. **Mods** lists the mods with the most script time, each on the server and on your own game (the client).
- Each row shows the average time and the worst, in milliseconds, slowest first. Engine rows count per tick, and mod rows per frame. The numbers cover the last half second and refresh twice a second.
- **Record** (press it while the console is open, or type `profiler_record`) records where your game's scripts spend their time with `Profiler.startRecording()`, and two tables show what it finds, refreshed twice a second: the busiest functions, counting what they call, and the busiest lines, each as a share of the samples, with its file and line (and the function's name when it has one). Press **Stop** to stop; what it found stays until the next recording. It records your own game's scripts; a server's scripts are recorded on the server with `Profiler.startRecording()` and `Profiler.samples()`. Luau checks in at each call and each turn of a loop, so a busy loop shows on its first line.
- Another mod can show the window with `Messages.post("profiler:show", nil)`, and record with `Messages.post("profiler:record", { on = true })` (`on = false` stops).
- It's built only from the public API: `Profiler.report()` reads the timings and `Profiler.reset()` starts counting again. Each table is one canvas (`UI.canvas`, see [UI](https://truedocs.studioblack.dev/api/ui/)) that paints its rows in the theme's small text, so the numbers line up on their right edge.
- Any mod can read the same timings with `Profiler.report()`, so a window of your own needs nothing from this one: show only your mod's rows, say, or draw a graph.
- Don't edit this folder (it's replaced when the game updates), and don't copy it. To make your own, press **Make a new mod** in the game's **Mods** window (Escape, then **Mods**), and take what you need from these files. A script you save reloads right away.
- This is a content mod, so it loads in every game and yours runs next to it. The key is the named action `profiler`, so players can move it in the game's settings; give yours its own command and action name, like `my_profiler`, since a command name another mod has is an error, and two mods that use one action name share it.
- To have only yours, make a game mode with `content = "included"` that lists yours in `includes` and leaves `profiler` out.

## Files

- `client/profiler.luau`: the window, Record, and the `profiler` and `profiler_record` commands.
- `client/modules/timing_table.luau`: one table of timings, painted on a canvas.
- `client/modules/samples_table.luau`: one table of what a recording found, as shares of the samples.
