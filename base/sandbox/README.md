# Sandbox

The sandbox game mode: build, push things around, and try out every mod you have. It works on every map and starts on the Training Yard.

## For modders

- Don't edit or copy this folder; it's replaced when the game updates.
- Its `mod.toml` says `rating = "16+"` for its blood (`server/blood.luau` turns it on) and the weapons that look real: a label for the Mods window and the main menu's card, which changes nothing else (decision 0030). A server's host gives their server a rating of their own, if they want one (`rating` in `server.toml`).
- A game mode of your own built on Sandbox (`derives_from = "sandbox"`) can turn blood off with `Damage.setBlood({ enabled = false })`, or make hits splash paint with `Damage.setBlood({ style = "paint" })`, in a server script: its scripts run after Sandbox's. See [Damage](https://truedocs.studioblack.dev/api/damage/).
- Hold Q (Back on a controller) for the spawn menu: search, favorites, what you spawned lately, tools, undo, and more. It comes from the `spawn_menu` addon, which Sandbox turns on with `includes`; see that mod's README.
- Every player starts with the hand on 1 and the tool gun on 6 (`server/starting_tools.luau`).
- Each player may have 150 things out at once: `sandbox:props`, a limit (see [Permissions](https://truedocs.studioblack.dev/api/permissions/#limits)), which a host raises or lowers for a rank or role in admin.toml with `limits = { "sandbox:props" = 400 }`. A spawn from the menu past it is refused with a sentence, and anything else that would take someone past it (a tool's balloon, thruster, or camera, or another mod's spawn for them) is removed as it appears, with the same sentence (`server/props.luau`). Each player's own game is told how many things they have out (`sandbox:propsOut`), so the spawn menu shows "12 of 150 props."
- Everyone may noclip (N), unless the host switches it off on the spawn menu's Server tab or in server.toml's `[freedoms]`. God (`/god`) is off until the host switches it on (`server/freedoms.luau`, `Freedoms.setDefault`; see [Freedoms](https://truedocs.studioblack.dev/api/freedoms/)).
- The first-game card: until a player has opened the spawn menu once, a card near the top of the screen says so: "Hold Q to spawn things", what the menu holds, and the keys for the hand, the tool gun, and the player list. It never stops the game or catches the pointer, and it goes away for good the first time the spawn menu opens (it listens for `"spawn_menu:opened"` and saves that in the player's own `Storage`). With hints off in the game's settings it never shows.
- The card's keys are read from the player's settings (an action's `keyText`), so a player who moved the spawn menu to another key sees that key. On a controller it names the buttons instead ("Hold the Back button to spawn things"). There's no "which device" setting to read, so it goes by what you last pressed: a move or jump with no key behind it means a controller, and any key press means the keyboard.
- Autosave: every two minutes, and as the session ends, Sandbox saves everything players made on the map: every thing someone owns, with its joints, parts, colors, and values. It leaves out the map's own pieces (tagged `map`) and anything a mod tags `unsaved`, so tag the things your mod makes for the moment, like effects or projectiles. Saves go in Sandbox's own data folder, as `autosave/<map>/<time>.dat` (JSON packed with `Text.compress`), and the last five are kept, so one bad save never loses everything.
- When a Sandbox game starts on a map with a save, the host is asked on a card: "Bring back what was built here? 48 things were saved here 3 minutes ago." **Bring back** puts everything back where it was, each thing with its owner if they're here and with the host if not, in collision groups of its own. **Start fresh** leaves the map as it is. Nothing is saved until the host answers. On a server with no host playing, the first player with the map power (`admin:map`) is asked instead.
- The host can switch autosave off when the game starts: it's Sandbox's `autosave` setting, in the main menu's Sandbox's settings, or `autosave = false` in `server.toml`'s `[mode_settings]`. Another mod or the server can save at once with `Messages.post("sandbox:save_now", nil)`.
- A mod can keep its own part of the world in the same save. Right before each save, Sandbox asks `Messages.ask("sandbox:saving", { parts = {} })`, and a mod puts its part, plain data, in `parts[its own id]`. After the host brings the build back, Sandbox posts `"sandbox:brought_back"` with `{ parts, matchId }`, `matchId` being who brought it back. The things come back as new entities, so name them in your part by a value you gave them, which comes back with them, never by `id`. The tool gun's Timeline keeps everyone's shots this way.

## Files

- `server/blood.luau`: turns blood on.
- `server/starting_tools.luau`: the hand on 1 and the tool gun on 6.
- `server/props.luau`: the props limit.
- `server/freedoms.luau`: who may noclip and use god to start with.
- `server/autosave.luau`: autosave, and bringing a build back.
- `client/bring_back.luau`: the card that asks the host to bring it back.
- `shared/autosave.luau`: the messages between the two.
- `client/first_game.luau`: the first-game card.
