# Pose Viewer

Look inside any rigged model (bodies, arms, guns with moving parts): see its bones, play and scrub its clips, turn bones, and copy the pose as code. Type `pose_viewer` in the console to open it.

## For modders

How to use it:

1. Open the console (the key under **Escape**), type `pose_viewer`, and press **Enter**. A rigged model stands in front of you, see-through, with its skeleton drawn as lines. One window opens on the left and one on the right, so the model stays in view.
2. **Model**: **<** and **>** flip through rigged models.
3. **Clip**: **<** and **>** flip through its clips (the first is the rest pose). **Play** plays the clip; **-0.1 s** and **+0.1 s** pause and step through it. The time shows under the buttons.
4. **Draw the model** (on the right) switches between see-through, solid, and bones only.
5. Pick a bone in the list on the right (dots show how deep it sits under its parents). It turns into the highlighted pill and its line turns the highlight color. Turn it with **X- X+ Y- Y+ Z- Z+**; **Each press** sets how far each press turns.
6. **Reset bone** and **Reset all** undo turns.
7. **Copy as code** copies your turns, ready for `Arms.pose` or `preview:setPose`. **Copy bone names** copies every bone name.
8. `pose_viewer` again, or **B** on a controller, closes it. It's also an action with no key to start with (**Mod tools** in Settings, Keys), if you'd like one.

The arrow keys and a controller's d-pad move between the buttons, starting on **Play**.

It's built only from the public API, in commented files:

- `Models.names({ kind = "rig" })` and `Models.get` list rigged models, their bones, and their clips ([Models](https://truedocs.studioblack.dev/api/models/)).
- `Models.preview` stands a model in the world; `play`, `stop`, `pose`, and `seeThrough` change it.
- `preview:bonePositions()` and `Lines.draw` draw the skeleton ([Lines](https://truedocs.studioblack.dev/api/lines/)).
- `UI.copy` copies ([UI](https://truedocs.studioblack.dev/api/ui/)).
- The windows use the game's soft look: raised cards (`box = "card"`), a sunken list (`box = "inset"`), and quiet buttons that turn into the highlighted pill when `selected`.

Making your own:

- Don't edit this folder (it's replaced when the game updates), and don't copy it. It listens for no messages, and everything it does any mod can do with `Models` and `Lines`, so a pose tool of your own needs nothing from it.
- Press **Make a new mod** in the game's **Mods** window (Escape, then **Mods**), and take what you need from these files. A script you save reloads right away.
- This is a content mod, so it loads in every game and yours runs next to it. Give yours its own command and action name, like `my_pose_viewer`: a command name another mod has is an error, and two mods that use one action name share it, so one key would open both.
- To have only yours, make a game mode with `content = "included"` that lists yours in `includes` and leaves `pose_viewer` out.

## Files

- `client/pose_viewer.luau`: does the work.
- `client/modules/pose_window.luau`: makes the windows.
- `client/modules/bone_list.luau`: makes the bone list and writes poses as code.
