# Base

What every game mode starts with. Every game mode is built on Base unless its `mod.toml` says `derives_from = "none"`, so you never pick Base from the menu; Sandbox is built on it, and so is any mode you make.

| Part | What it does |
| --- | --- |
| A body | Players wear one of the soldier's outfits, from its spawn list, when that pack is installed, or the operator body. Anyone can pick another from the spawn list's Ragdolls: the spawn menu's right-click **Wear as your body** asks for it, and they keep it when they come back. (`server/bodies.luau`, `client/bodies.luau`) |
| Health and ammo | Health in the bottom left, ammo in the bottom right for weapons that use it. Solid cards, and a blue and orange health bar in a colour-blind mode. (`client/hud.luau`) |
| A crosshair | In the middle of the screen, hidden while you aim, sit in a vehicle, or use a menu. |
| Coming back | A few seconds after you die you come back at one of the map's spawn points nobody else stands on, with a countdown on screen. (`server/respawn.luau`, `client/death.luau`) |
| The pause menu | "Taking a break?", with Let others join, Settings, Mods, and Leave this game. Escape, Start, or B closes it. At the top is the game's own hosting card (`UI.hostingCard`): in a game you play alone it's **Let others join**, which opens the game you're in to friends with everything you built still there; while others can join it shows what they type, on your network and over the internet, with Copy buttons and **Stop letting people join**. The game fills it in, so no mod sees your address. (`client/pause_menu.luau`) |
| Freedoms | What the server lets players do to themselves, like flying through walls (noclip) and turning off damage (god): N switches noclip, the Keys page gives god a key, and `/noclip` and `/god` work in chat (Base's admin mod's own commands take them when it's on). Chat says why when one is off or taken away. The host switches them on the spawn menu's Server tab. The engine decides who may (`Freedoms`). (`server/freedoms.luau`, `client/freedoms.luau`) |
| How bodies move | A flinch where someone is hit (knocked back by a big hit), a reach when they use something, a push when they open a door, an overhand throw, a reach down and arms out while carrying, and a drink or a bite when a mod asks, from the Universal Animation Library. (`server/body_clips.luau`) |
| Talking and seeing who's here | Chat (T), the scoreboard (hold Tab), name tags over other players, and the kill feed in the top right. |
| Addons | All of these come as addons in `includes`: `chat`, `scoreboard`, `nametags`, `kill_feed`, plus the use prompt, the settings window, and the weapon slots row. |

## Building your mode on it

You get all of the above without doing anything. To change it:

- Drop an addon: `excludes = ["weapon_slots"]` in your `mod.toml`.
- Hide parts of the HUD to draw your own: `Messages.post("base:hud", { health = false, ammo = false, crosshair = false })` on the client.
- Handle coming back yourself (rounds where the fallen wait, say): `Messages.post("base:respawn", { automatic = false })`, on the server, and on the client too if you don't want the countdown. On the client, a `note` says when they're back instead: `{ automatic = false, note = "You'll watch until the next round." }`.
- Dress everyone yourself (teams in uniforms, say): `Messages.post("base:bodies", { choosing = false })` on the server, and players can't pick their own body. Any client mod can ask for a body the way the spawn menu does: `Messages.post("base:wear", { item = "bodies:robot" })`, with the answer on `base:wore`.
- Change what bodies do when things happen to them, or turn it off: Base plays a flinch where someone is hit (`ual:Hit_Knockback` for a hit of 25 or more), a reach when they use something, a push when they open a door (`doors:opened`), an overhand throw for a weapon tagged `thrown`, and a reach down then arms held out while carrying, all from the `ual` mod. `Messages.post("base:body_clips", { on = false })` on the server turns them off, and `{ throw = "my_mod:Throw", hitHead = "" }` changes one or turns one off (`knockback`, `push`, `pickUp`, `drink`, and `consume` too). Other mods show a throw, a drink, a bite, or carrying with `base:body_clip` (`moment = "throw"`, `"drink"`, `"consume"`, `"carry"`). Standing, walking, running, crouching, jumping, landing, swimming, sitting, and talking are the game's own: `Animation.setMoveClips` on the client changes them. (`server/body_clips.luau`)
- Let everyone grab, carry, tool, and remove anyone's things: `Messages.post("base:protection", { on = false })` on the server, and `{ on = true }` to stop. People and the map stay off limits either way. (`server/protection.luau`)
- Use Escape in a window of your own (to close it, or to step back inside it): post `Messages.post("base:escape_taken", { by = "my_window" })` on the client in the same press, and the pause menu stays shut for that press. The spawn menu does this.
- Start from nothing: `derives_from = "none"`.

Your mode's own scripts load after Base's, so anything Base sets up, you can change.
