# Hand

The hand is the tool every Sandbox player starts with: a physics gun and a gravity gun in one that picks things up, freezes them, turns them, pulls them in, and shoves them away. What it does depends on what you're already doing, so there's nothing to switch, and it also puts **Freeze** and **Unfreeze** in the interaction menu (hold G on something), with or without the hand out.

## For modders

- How to use it:

| Input | Nothing held | Picked up with left click | Pulled in with right click |
| --- | --- | --- | --- |
| Hold left click | Shoots a beam that picks up the first loose object it touches, up to 40 m away, even if it was frozen. A ragdoll is held by the bone you aim at, and only that bone comes free. Sweep it across things to catch them | Keeps holding. Let go to drop it | Shoves it away hard |
| Right click | Pulls a loose object in. Light things come from far away and fast, heavy things only from close and slowly | Freezes it where it is. A ragdoll freezes only the bone you hold, so you can pin its limbs one at a time | Drops it in front of you |
| Hold E | | Turns it with the mouse; your view stays put. Hold Shift too to turn in 15° steps | |
| Mouse wheel | | Up pushes it away, down pulls it closer, in short steps, a little longer when it's far. It stops a short way in front of you and at the hand's reach. Your weapon doesn't change while you hold something | Same |

- While the hand is out, a card at the bottom of the screen says what it's doing and what your keys do right now, like the tool gun's. It names the keys you picked in the settings window. With hints off in the game's settings, it's gone, and in a vehicle's seat the vehicle's own card takes its place.
- Change it from a server script of your own with `hand:setup`. For example, a shorter, stronger hand that can pull heavier things and shoves softly:

```lua
Messages.post("hand:setup", { reach = 10, strength = 120, heaviestPull = 400, shoveSpeed = 12 })
```

- `hand:setup` takes `reach` (1 to 200 meters, 40 to start with: how far left click grabs; right click never reaches further), `strength` (1 to 500, 60: how fast a picked-up object can move to keep up, so a stronger hand keeps up with more), `heaviestPull` (1 to 10000 kilograms, 150: right click won't budge anything heavier), and `shoveSpeed` (1 to 200 meters a second, 28: how hard left click throws what you pulled in). Any you leave out stay as they were. A number out of range is ignored, and one line in the log says which and why. The beam each player sees reaches as far as the hand does. See [How the base mods talk to each other](https://truedocs.studioblack.dev/start/base-mod-contracts/).
- The wheel's step is 0.5 m a notch, up to 2 m when the object is 40 m away, and it never goes closer than 1 m or past `reach`.
- `Messages.post("base:protection", { on = false })`, on the server, lets everyone grab anyone's things.
- Game modes decide who gets a hand. Sandbox gives it by name (`Weapons.get("hand")` in `server/starting_tools.luau`), and anyone can take it from the spawn menu. A game mode can also give yours directly, or none at all.
- The hand is built only from the public modding API, the same one your mods use, so read it to see how to make your own tools. It's a few short files, and every part explains why it does what it does.
- Don't edit the files in this folder: this mod ships with the game and gets replaced when the game updates, so your changes would be lost. Don't copy it either: a copy is a second hand.
- For a hand that works differently, make a new tool of your own, next to this one:
  1. Press **Make a new mod** in the game's **Mods** window (Escape, then **Mods**). It goes in your own mods folder.
  2. Write your tool, learning from this mod's files. Give the weapon a name of its own, like `name = "my_hand"`, and its spawn menu item a name of its own. Give the player values it sets names of their own too (this one uses `handMode`, `handHeld`, `handTurning`, `handShoves`, and `handReach`), so the two hands never read each other's. This mod only acts on the weapon named `hand`, so the two never fight.
  3. Save, and try it: it reloads right away.
  4. Hand your version out instead. For example, in your mod's server script:

```lua
local MyHand = require("../shared/hand")

-- Sandbox gives each player who joins Base's hand too, and your mod
-- loads before it, so it hears PlayerJoined first. Swap a moment
-- later, once every mod has had its say.
Events.PlayerJoined:connect(function(player)
    Timers.after(0, function()
        local baseHand = Weapons.get("hand")
        if baseHand and player:hasWeapon(baseHand) then
            player:removeWeapon(baseHand)
        end
        player:giveWeapon(MyHand)
    end)
end)
```

## Files

- `shared/hand.luau`: describes the weapon. `kind = "tool"` means it never shoots on its own.
- `server/hand.luau`: everything it does, in sections:
  1. Numbers you can tune, and `hand:setup`, the message that changes them
  2. Remembering what each hand is doing
  3. Finding what the player is looking at (`Physics.raycast`)
  4. What the hand can do (`player:grab`, `player:release`, `player:throw`, `entity.frozen`, `player.turningHeld`)
  5. Connecting buttons to actions (`Weapons.onAction`)
  6. The mouse wheel (`Net.listen`, `player.holdDistance`), and Shift snapping a turn (`player.turnStep`)
  7. Cleaning up (including a weapon given and taken away in one moment, which is already gone when the news arrives: `weapon:isValid()` first)
- `client/arms.luau`: poses your own arms to match: a relaxed hand at rest; the Universal Animation Library's spells while holding (the right hand raised and casting, with a thin beam from each fingertip, tied to the drawn fingers with `beam:tieToArms`, meeting in one beam on to what you hold, or as far as the server says the hand reaches, `handReach`), both hands casting when pulling, each on its own side, and a cast forward when shoving; and the left hand twisting along while you turn something with E. Without the ual mod, or on arms its clips can't be fitted onto, it makes a finger gun instead, its fingertips beaming the same way, open hands when pulling, and a push when shoving (`Arms.pose`, `Arms.clear`, `Arms.play`, `Arms.bonePosition`). It shows how to turn bones, use hand shapes, and play clips from the arms pack and from any animation pack. See [Arms](https://truedocs.studioblack.dev/api/arms/).
- `client/snap.luau` and `shared/snap.luau`: Shift while turning (the action `hand_snap_turn`, the left stick's button on a gamepad). Your game tells the server when it goes down or up, and the server sets `player.turnStep` to 15 while you turn.
- `client/wheel.luau` and `shared/wheel.luau`: the mouse wheel. Wheel up and wheel down are two actions of the hand's own (`Input.action`), so players can rebind them in the settings window (the d-pad's up and left on a controller). The player's game counts notches while it holds something, and every physics step sends the count to the server with `Net.send`. The server checks it, then moves what's held with `player.holdDistance` (`server/hand.luau`, section 6).
- `client/hints.luau`: the card that says what your keys do, a rich label whose `<key=fire>` tags draw the keys the player picked as caps (an action with no `keyText` is named instead), `Accessibility.current().hints`, and `Events.SettingsClosed` to read both again.
- `client/modules/hand_state.luau`: what both client files read: whether the hand is out, and its mode. A file in `modules` only runs when another file `require`s it.
- `server/interactions.luau`: adds **Freeze** and **Unfreeze** to the interaction menu (hold G on something, in Sandbox) with `Interactions.add`: what the menu shows, when it's offered (`canRun`), and what it does (`run`). The server checks everything again before it runs. `lang/de.toml`, `lang/es.toml`, and `lang/fr.toml` translate the words on each player's own game. See [Interactions](https://truedocs.studioblack.dev/api/interactions/).
