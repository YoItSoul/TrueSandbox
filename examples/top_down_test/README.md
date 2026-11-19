# Top-Down Test

A test bench for camera rigs, not a game mode to play. Copy the folder into your mods folder, then pick **Top-Down Test** in the game mode list (it plays on Training Yard, and needs Basic Weapons).

| File | What it does |
| --- | --- |
| `client/camera.luau` | One perspective camera rig looking nearly straight down. W walks up the screen, the character faces the mouse pointer (or the right stick), and the wheel zooms. |
| `client/health_bars.luau` | A billboard health bar and a name over every target, on the target's entity, drawn only when the server says its health changed. |
| `server/targets.luau` | Four targets east of spawn that stand up again after they fall, the basic pistol for every player, and 30 m of sight around each player while positions are secret. |

Shooting works as in first person: the player's game sends its aim, the server checks it like any look and decides every hit.
