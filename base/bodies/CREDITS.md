# Credits

Both bodies in this mod were made by other people and shared under Creative Commons Attribution licenses, which let anyone use, change, and share them, in any game, as long as the makers are credited. Thank you to them. We changed both (see "What we changed" below); the changes are ours and shared the same way.

## robot

- Asset: the player robot from Godot's Third Person Shooter demo
- Authors: Juan Linietsky and Fernando Miguel Calabró. "Existing as derivative work, many original Substance Painter materials used to create this scene were kindly provided by GameTextures.com" (from the demo's licence)
- License: CC-BY 3.0, https://creativecommons.org/licenses/by/3.0/legalcode
- Link: https://github.com/godotengine/tps-demo (files `player/model/player.glb` and `player/textures/player_robot_*.png`, branch `master`, fetched 2026-11-19). The original Blender file is `player/model/player.blend` there.
- Licence text: `source/tps_robot/LICENSE.md`

## open_mannequin

- Asset: Open 3D Mannequin ("Mannequiny") 0.3.0
- Authors: GDQuest and contributors (https://www.gdquest.com/); the character was made by Luciano Muñoz
- License: CC-BY 4.0, https://creativecommons.org/licenses/by/4.0/
- Link: https://github.com/gdquest-demos/godot-3d-mannequin (file `godot/assets/3d/mannequiny/mannequiny-0.3.0.glb`, branch `master`, fetched 2026-11-19). The Blender files are on its releases page.
- Licence text: `source/open_mannequin/LICENSE`

## What we changed

`source/make_bodies.gd` makes `assets/models/robot.glb` and `open_mannequin.glb` from the files in `source/`:

- Their bones are renamed and turned to match the game's standard body, and bones the game's animations need are added, so they play the game's walking, running, crouching, and holding animations.
- Each is stood in the standard body's pose (arms down at its sides) and scaled: the robot to 1.9 m tall, and the mannequin so its hips are as high as the standard body's, which makes it about 1.8 m tall.
- Their own animations and helper bones are left out. The robot's paint is the demo's own pictures; the mannequin keeps its colors.

Neither has words or letters on it.
