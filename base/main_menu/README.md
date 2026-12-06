# Main Menu

The menu you see when the game starts. It has two pages: **Play**, for the game you'll play next, and **Servers**, for joining someone else's. It opens on Play, on the game you played last time, so most nights it's one press. The map you picked fills the screen behind it.

## For modders

- What each part does:

| Part | What it does |
| --- | --- |
| The top bar | The game's name, then LB, the page tabs and RB, then **Mods**, **Map editor**, **Settings** and **Quit**. Mods lists every installed mod, what it does and where its files are, with its guide, and makes a new mod of your own. The map editor opens the picked map, when it's installed; if it can't, the reason shows in red. Quit asks first, "Done for now?", with **Quit** and **Keep playing** (`Session.quit`, which only menus can call, and never during a game). |
| Game modes | The left column of Play: every mode, with how many maps are made for it. Pressing one picks it; if your map doesn't fit it, the menu moves to a map it plays on. |
| The maps | The middle of Play: every map as a picture with its name, in sections by the mode it's made for (`madeFor`), then Other. A map made for two modes shows in both. A map the picked mode can't play on is dimmed, and says why along its bottom ("No hiding props", `Session.mapFit`). Picking it picks the mode it's made for too, so a mode and a map always fit. Over the grid: a search for names and makers, and **Sort** (Best fit, Name, Last played). A right-click or Y makes a favorite, with a star. The grid shows 60 maps at a time, and says a search finds the rest. |
| The game you'll play | The right column of Play: the map's picture, the mode and map's names, two lines about the map, who made it and how many it suits. Then the choices, **PLAY**, and your name. The menu keeps the choices in its Storage, so it opens on them next time; the first time, it starts on your last game (`Session.recentGames`). |
| Who can play | **Just me**, or **Let others join**, which hosts the game on port 27020 when you press Play. Letting others join shows **Most players** (`maxPlayers`), **Public list**, a **Password** friends type, **Voice** (how good voices sound), and **Rating** (none, 13+, or 16+: a label on the server list that never turns anyone away). The game shows the address friends type once you're playing, never the menu: mods don't get to see this computer's address. A game you're already playing can let others in from its pause menu too. |
| Bots | A mode that can fill its empty places with bots (`fillsWithBots`, like Traitor) shows **Fill with bots**, **How many** ("You and 7 bots" alone, "8 players" when others can join), and **They play on** (Easy, Normal, or Hard), kept for each mode and asked for with `Session.start`'s `bots`. They're on to start with for Just me, so Traitor alone still starts a round, and off with others. A mode that can't use bots shows none of it. |
| The mode's settings | A mode's own settings (`[[setting]]` in its mod.toml), under its name: a number is a slider with its value, a switch is On and Off, and a choice is a dropdown. What you pick is kept for the mode and goes to `Session.start`. |
| Servers | The left column: **Favorites**, **Played on** and **All servers**, each with a count; the game modes on the list; and switches to hide full, empty or locked servers. The middle: a search (names, modes, maps and tags), **Sort** (Players, Ping, Name), an address box with its own **Join**, and the table in sections, each row with the server's name (a lock if it needs a password), what it plays, players, and ping as a number and bars. The right column: the picked server's map, its description, what it plays, its tags, rating, version and address, **Copy address**, a password box if it has one, and **JOIN**. The best server to join is picked when the list arrives, so JOIN right away joins somewhere people are playing, with room, no password and a good ping. Pressing a picked row again joins it too. A right-click or Y stars a server (`Session.addFavorite`, `removeFavorite`). The game fetches the list and asks each server for its ping (`Session.serverList()`, `Session.refreshServerList()`, and `Events.ServerListChanged`, which only menu mods get), so this page only decides what to show. When the list can't be reached, it says why, with **Try again** and **Open the help page** (`UI.openHelp`). With streamer mode on, addresses never show and the address box shows dots. |
| Playing as | Your name, at the bottom of the right column: what other players see when you join or host, and the title of a game you host ("Alex's game"). It starts with the name the game remembers (`Session.playerName()`), and goes to `Session.join` and `Session.start` as `name`. |

- The same keys work on both pages: A or Enter chooses, B or Escape goes back one step (a search clears, Servers goes back to Play, and on Play it asks if you're done for now), LB and RB change the page, Start plays or joins, X searches, and Y makes a favorite. There's no line of hints: players can see and change the keys in the game's settings.
- Like everything in the base game, it only uses the public API, so a menu mod of your own (`kind = "menu"`) can do everything it does. See [Session](https://truedocs.studioblack.dev/api/session/).
- It uses the game's sharp look through `role`, `box`, `style` and `selected`, and the theme's colors, instead of picking its own. See [UI](https://truedocs.studioblack.dev/api/ui/).
- It listens for no messages. Don't edit this folder (it's replaced when the game updates), and don't copy it.
- To make a menu of your own, press **Mods** on the main menu, then **Make a new mod**, add `kind = "menu"` to its `mod.toml`, and take what you need from these files.
- Every menu mod you have installed runs on the menu screen at the same time, so yours shows together with this one, not in its place; there's no setting yet to pick one menu over another. Only mods you install can be menus: a server can't send you one.

## Files

It's split into small commented files in `client/modules`:

- `client/menu.luau`: names them all, and wires the pages to the keys.
- `client/modules/layout.luau`: every size, worked out again when the screen changes.
- `client/modules/map_grid.luau`: how the grid keeps its tiles and makes new ones a few a frame.
- `client/modules/servers_page.luau`: Servers, and the files it names.
