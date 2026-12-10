# Base

What every game mode starts with: a body, health and ammo, a crosshair, coming back after death, the pause menu, freedoms like noclip, how bodies move, chat and the scoreboard. Every game mode is built on Base unless its `mod.toml` says `derives_from = "none"`, so you never pick Base from the menu; Sandbox is built on it, and so is any mode you make.

## For modders

You get all of this without doing anything. Your mode's own scripts load after Base's, so anything Base sets up, you can change. See [How the base mods talk](https://truedocs.studioblack.dev/start/base-mod-contracts/) and [Make a game mode](https://truedocs.studioblack.dev/start/game-mode/).

- **Addons**: `chat`, `scoreboard`, `nametags`, `kill_feed`, plus the use prompt, the settings window, and the weapon slots row, all in `includes`. Drop one with `excludes = ["weapon_slots"]` in your `mod.toml`.
- **HUD**: hide parts to draw your own with `Messages.post("base:hud", { health = false, ammo = false, crosshair = false })` on the client. Health sits in the bottom left, ammo in the bottom right for weapons that use it, as solid cards, with a blue and orange health bar in a colour-blind mode. The crosshair is in the middle of the screen, hidden while you aim, sit in a vehicle, or use a menu.
- **Coming back**: a few seconds after you die you come back at one of the map's spawn points nobody else stands on, with a countdown on screen. Handle it yourself (rounds where the fallen wait, say) with `Messages.post("base:respawn", { automatic = false })` on the server, and on the client too if you don't want the countdown. On the client, a `note` says when they're back instead: `{ automatic = false, note = "You'll watch until the next round." }`.
- **Bodies**: players wear one of the soldier's outfits, from its spawn list, when that pack is installed, or the operator body. Anyone can pick another from the spawn list's Ragdolls (the spawn menu's right-click **Wear as your body**), and they keep it when they come back. Dress everyone yourself (teams in uniforms, say) with `Messages.post("base:bodies", { choosing = false })` on the server, and players can't pick their own. Any client mod can ask for a body the way the spawn menu does: `Messages.post("base:wear", { item = "bodies:robot" })`, with the answer on `base:wore`.
- **How bodies move**: Base plays, from the Universal Animation Library (the `ual` mod), a flinch where someone is hit (`ual:Hit_Knockback` for a hit of 25 or more), a reach when they use something, a push when they open a door (`doors:opened`), an overhand throw for a weapon tagged `thrown`, a reach down then arms held out while carrying, and a drink or a bite when a mod asks.
  - `Messages.post("base:body_clips", { on = false })` on the server turns them off, and `{ throw = "my_mod:Throw", hitHead = "" }` changes one or turns one off (`knockback`, `push`, `pickUp`, `drink`, and `consume` too).
  - Other mods show a throw, a drink, a bite, or carrying with `base:body_clip` (`moment = "throw"`, `"drink"`, `"consume"`, `"carry"`).
  - Standing, walking, running, crouching, jumping, landing, swimming, sitting, and talking are the game's own: [`Animation.setMoveClips`](https://truedocs.studioblack.dev/api/animation/set-move-clips/) on the client changes them.
- **Protection**: let everyone grab, carry, tool, and remove anyone's things with `Messages.post("base:protection", { on = false })` on the server, and `{ on = true }` to stop. People and the map stay off limits either way.
- **Escape**: to use Escape in a window of your own (to close it, or to step back inside it), post `Messages.post("base:escape_taken", { by = "my_window" })` on the client in the same press, and the pause menu stays shut for that press. The spawn menu does this.
- **Freedoms**: what the server lets players do to themselves, like flying through walls (noclip) and turning off damage (god). N switches noclip, the Keys page gives god a key, and `/noclip` and `/god` work in chat (Base's admin mod's own commands take them when it's on). Chat says why when one is off or taken away. The host switches them on the spawn menu's Server tab. The engine decides who may ([`Freedoms`](https://truedocs.studioblack.dev/api/freedoms/)).
- **sv_cheats and thirdperson**: `sv_cheats 1` in the console allows cheats for everyone on the server, and `sv_cheats 0` (how every server starts) stops them. Only the host's own console and admins (the `sv_cheats` permission) can change it. Every player's game hears it in a value only they see, `sv_cheats`, so a cheat of your own can check it. `thirdperson` is one: a chase camera behind and above you, looking where you look, while cheats are on.
- **The pause menu**: "Taking a break?", with Let others join, Settings, Mods, and Leave this game. Escape, Start, or B closes it. At the top is the game's own hosting card ([`UI.hostingCard`](https://truedocs.studioblack.dev/api/ui/hosting-card/)): in a game you play alone it's **Let others join**, which opens the game you're in to friends with everything you built still there; while others can join it shows what they type, on your network and over the internet, with Copy buttons and **Stop letting people join**. The game fills it in, so no mod sees your address.
- **Talking and seeing who's here**: chat (T), the scoreboard (hold Tab), name tags over other players, and the kill feed in the top right.
- **Start from nothing**: `derives_from = "none"`.

## Files

- `server/bodies.luau`, `client/bodies.luau`: the body each player wears.
- `client/hud.luau`: health and ammo.
- `server/respawn.luau`, `client/death.luau`: coming back after death.
- `client/pause_menu.luau`, `server/hosting.luau`: the pause menu, and telling the host's game it hosts.
- `server/freedoms.luau`, `client/freedoms.luau`: noclip, god, and the other freedoms.
- `server/cheats.luau`, `client/thirdperson.luau`: `sv_cheats`, and the `thirdperson` cheat.
- `server/body_clips.luau`: how bodies move when things happen to them.
- `server/protection.luau`: who may touch whose things.
