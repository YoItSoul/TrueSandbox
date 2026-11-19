# Iso Camera Test

A test bench for camera rigs, not a game mode to play. Copy the folder into your mods folder, then pick **Iso Camera Test** in the game mode list (it plays on Training Yard).

What it shows, file by file:

| File | What it does |
| --- | --- |
| `client/camera.luau` | One orthographic camera rig, turned 45 degrees and looking down at the isometric angle. Q and E turn it in 90 degree steps (the bumpers on a controller), the wheel zooms. The rig moves walking to the camera, aims at the mouse pointer, hears at the character, fades walls in the way, and hides the roof you stand under. |
| `client/clicking.luau` | Click the ground to walk there (`Cameras.pick`, then the server's `player:walkTo`). Click Pip from close by to talk (`Interactions`). A movement key stops a walk. |
| `client/labels.luau` | Pip's name (`UI.worldLabel`) and health bar (a billboard `UI.screen`), always facing the camera at the same size on screen, and drawn over walls (`onTop`) so they're readable when Pip stands behind the house. |
| `server/house.luau` | A room of building blocks with a roof tagged `iso_roof`, Pip at the door, and the Talk interaction. |
| `server/walking.luau` | Checks each click before walking the player, and says each player sees 30 m around their character (`player.sight`), since positions are kept secret. |

Read the comments in each file: they say why each part is done the way it is. See the Cameras page on the modding site for every option a rig has.
