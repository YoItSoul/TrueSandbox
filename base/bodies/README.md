# Bodies

Two bodies anyone can wear or spawn, free to share:

| Body | Model | What it is |
| --- | --- | --- |
| Robot | `bodies:robot` | The player robot from Godot's Third Person Shooter demo, about 1.9 m tall. |
| Open mannequin | `bodies:open_mannequin` | GDQuest's open 3D mannequin, in blue, black, and white, about 1.8 m tall. |

`CREDITS.md` says who made them and under which licences. Neither has words or letters on it.

## Using them

- **Wear one**: in the spawn menu, open Ragdolls, right-click the body, and pick **Wear as your body**. You keep it when you die and come back. Base does the dressing, so a game mode can turn picking off (see Base's README).
- **Spawn one**: click it in Ragdolls. It falls over as a ragdoll you can pick up by any part, pose, freeze, and weld. Its spine and neck stay loose, and its arms and legs bend the way a person's do.
- **In scripts**: `player.body = "bodies:robot"`, `Characters.spawn(position, { model = "bodies:open_mannequin" })`, or `Entities.spawn("bodies:robot", position, { ragdoll = true })`. Teams can put them in a team's `bodies`.

## How they move

They play the same animations as the game's other bodies: walking, running, and crouching in every direction, jumping, holding and aiming every gun, and the kneels and other clips characters can play. That works because `source/make_bodies.gd` builds each one on the game's standard skeleton: the same bone names, each bone turned the same way, and the model stood in the same pose. `models.toml` then borrows the animations from the role-player body (`animations_from`). The robot's hips are lower than the role-player's, so the game moves its hips that much less, and its feet stay on the floor.

The animations come with the licensed weapons pack. Without it, the bodies still spawn and fall as ragdolls, but they can't walk, so the spawn menu doesn't offer to wear them.

What doesn't match perfectly:

- The robot's hands are about twice the size of a person's, and every gun sits where a person's hand would hold it, so the grip is nearer the robot's wrist than the middle of its palm.
- The robot's own animations from the demo (its cannon arm, its eye blinks) aren't used, and its shoulder pistons and pads stay fixed to its chest.
- The robot has three fingers and a thumb, so what a hand's little finger does is lost, and its knee bends where the thigh meets its short knee piece, which moves with the shin.
- The open mannequin has two spine bones where the standard body has three, so its upper chest bends with the one below it.

## Making them again

The source files are in `source/`, as they were downloaded. The game leaves that folder out of what it ships, so get it from the public modding repository. With Godot 4.8 (any copy, the game's project isn't needed):

```
Godot --headless --script modding/base/bodies/source/make_bodies.gd -- <role_player_body.glb>
```

Without the path, it reads the role-player body from the licensed build (`licensed/mods/kinemation_weapons/assets/models/`). It writes `assets/models/robot.glb` and `open_mannequin.glb`. Only the role-player body's skeleton is read (its bone names, how each is turned, and where its joints are), never its mesh or animations.

Don't edit this mod in place: the game replaces it when it updates. To bring a body of your own, make a mod with its own id, build your model on the standard skeleton the same way (the bone names the script maps are at its top), give it `animations_from = "kinemation_weapons:role_player_body"` in your `models.toml`, and add it to Ragdolls from your own scripts: the spawn menu's **Wear as your body** works for any body there.
