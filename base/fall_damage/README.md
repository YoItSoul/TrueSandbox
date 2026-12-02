# Fall Damage

Landing hard hurts. A drop of about 5 meters starts to, and one of about 16 kills. Jumps, stairs, and falls into water never do.

## For modders

- Game modes include it as an addon, with `includes = ["fall_damage"]`. Sandbox doesn't.
- The damage grows evenly with how fast you land, from nothing at `safeSpeed` to all of your `maxHealth` at `fatalSpeed`, and has the kind `fall`, so a [damage rule](https://truedocs.studioblack.dev/api/damage/add-rule/) can change or cancel it, or `Damage.setResistance` can soften it for someone.
- To change the numbers, post `fall_damage:setup` from your game mode's server: `Messages.post("fall_damage:setup", { safeSpeed = 12, fatalSpeed = 25 })`. Both are meters a second. `safeSpeed` is 1 to 50, usually 10 (a fall of about 5 m), and `fatalSpeed` is 2 to 100, usually 18 (about 16 m). A number out of range is ignored, and a line in the log names it.
- It's built on [`Events.PlayerLanded`](https://truedocs.studioblack.dev/api/events/player-landed/). For a landing sound or dust, listen to that yourself.

## Files

- `server/fall_damage.luau`: the whole thing, in one short file.
