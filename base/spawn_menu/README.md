# Spawn Menu

Hold **Q** to spawn props, weapons, and tools, search everything, and keep favorites. Dense, everything at once: a search and kind tabs along the top (Props, Weapons, Vehicles, NPCs, any a mod adds, then Saves and Server for the host, and Options), a flat index on the left, one grid of pictures in the middle, and the tools always on the right, with the picked tool's settings beside them and History under them.

## For modders

How to use it:

| Do this | And |
| --- | --- |
| Type in the search box (**/** gets you there) | Everything on every tab, and the tools, filter as you type. Letters only have to appear in order, so `smll crt` finds Small crate. `@crates` searches one mod, `#weapons` one category. |
| Click a tab | Shows that kind of thing. Mods put items on their own tabs with `tab` in `Spawnlist.add` (the tab a mod calls `Spawn` shows as Props). |
| Click a picture | It spawns resting on whatever you look at, so bottles and vases arrive whole (weapons go in your hands). If the server says no (a game mode that stops spawning during a round, say), a note over the grid says why. |
| The grid | Sections by category (by mod when a category is picked), each headed with its name and how many it holds. A picture shows its name under it when you point at it or move onto it. With more than 100 things, they come 100 to a page: **Next** and **Previous** at the end turn the pages. A new tab, search, or index pick starts again at the first page. |
| Point at a picture and press **F** (**X** on a controller) | It's a favorite, under Favorites in the index. |
| Right-click a tile | A menu: spawn, favorite, hide its mod, copy its name, or **Change how this works**, which opens the game's Mods window at the mod it came from: its guide, its files, and how to change it with a mod of your own. |
| The index: Lists, Categories, Mods | Your favorites and what you spawned lately; one category on this tab; or everything from one mod. Each row says how many things it holds; pick it again for everything. Right-click a mod to hide it; right-click again to bring it back. |
| Tools on the right | The tools' one home: the tool gun's E (RB) opens the menu here (`"spawn_menu:show_tools"`). One column, under headings for what they do. Rest the pointer on a tool to see what it does, and click it to pick it. Its settings show beside the column. The base tool gun draws its own whole card there (presets, every kind of setting, its note): the menu tells it where with `"spawn_menu:tool_area"` { shown, x, y, width, height }, and leaves the area empty when its `"tools:list"` says `hostsSettings`. Another tool gun's settings show as the menu's own rows: drag a slider, flip a switch, pick from a list, or click a key box and press a key. Right-click a tool to pin it to the top. |
| **Z** | Undoes the last thing you spawned or made, like a weld. You can only undo your own things. |
| History | Under the tools: your newest steps, newest first, with how long ago, and in Sandbox how many things you have out of how many you may ("12/150"). Click one to undo it and everything after it. |
| Saves | For the host, or with Base's admin mod anyone with the map power: the whole map as it is, to come back to. **Save this map** keeps everything in the world but the map's layout, from everyone: builds, the map's own props as they are now (moved, knocked over, or gone), joints, colors, text, and settings, and whose each thing is; each player's place, facing, health, and weapons with ammo; and the NPCs of mods that keep theirs (zombies, soldiers, and people do: `"saves:collect"` and `"saves:restore"`, on the base mod contracts page). Each save is a card with a picture of its biggest things, its name, how many things it holds, and when it was made; This map comes first, then Every map and each map saved on. **Load** starts the save's map again for everyone and puts it all back before anyone plays; each thing becomes its owner's again as they join, each player comes back where they stood with what they carried, and things whose mods the server doesn't have are left out, with a toast saying how many. **Delete** asks once more. On this tab the search finds saves by name. Saves live on the server, never on a player's computer, since they know whose each thing is. To copy one build, use the duplicator. (`client/modules/saves_page.luau`, `server/saves.luau`) |
| Server | For the host, or with Base's admin mod anyone with the map power. A switch for each freedom (**Noclip**, **God**, and any a mod adds): on lets everyone, off lets nobody. A game mode's lock greys one out. With the admin mod, each change is logged. (`client/modules/server_options.luau`, `server/server_tab.luau`) |
| Options (a tab) | Soft (the standard look), Dark, Light, or Glass; the highlight color; text size; and whether Q is held or tapped. Every mod's menus follow the same look. |

- A controller or the arrow keys start on the tabs; the d-pad moves from there into the grid, the index, the tools, and the settings. On a controller, **LB** and **RB** go to the previous and next tab, **A** spawns the picture you're on, **Y** opens its menu, and **B** steps back. Every key is one the player can change in the settings window.
- While the menu is open, the world behind it is blurred and a little darker (`Looks.setBackdrop`), so the tiles stand out. The blur needs screen effects on in the graphics settings; without them it only darkens.
- With **hold Q**, the menu closes when you let go, unless you typed in the search box or a key box is waiting for a key.
- **Escape**, or **B** on a controller, steps back one thing at a time: from Server or Options back to the things; with something typed in the search, it clears the search and the menu stays open; otherwise it closes the menu. Escape never opens the pause menu in the same press (the menu tells Base's pause menu with `"base:escape_taken"`). While a key box waits for a key, Escape keeps the old key.
- Your favorites, recent things, hidden sources, and options are kept on your computer. Map saves are kept on the server, in 64 MB (the menu asks for `file_storage`). Tool settings are saved by the tool gun.
- Mods show each mod's own name, from its `mod.toml` (`Mod.nameOf`). Things the game itself adds say "Game".

What your mod can do with it:

- It's an addon: a game mode turns it on with `includes = ["spawn_menu"]` in its `mod.toml`. Sandbox does.
- Don't edit this folder (it's replaced when the game updates), and don't copy it. Without touching it, your mod can:
  - Add things to it, on tabs of their own: `Spawnlist.add`, with `tab` (see [Spawnlist](https://truedocs.studioblack.dev/api/spawnlist/)). On the server, lock items with `restrictTo`, take them off with `Spawnlist.remove` (they leave every player's open menu within a second), or stop a spawn with `Events.SpawnRequested` (the `reason` you give shows on the menu's note).
  - Put its own tools in the tools column: post `"tools:list"` and answer `"tools:ask"`, `"tools:pick"`, and `"tools:set"`, like the tool gun.
  - Know when it opens and closes: `"spawn_menu:opened"` and `"spawn_menu:closed"`, on the client (`Messages`).
- For a different spawn menu, make an addon of your own and a game mode that uses it. Press **Make a new mod** in the game's **Mods** window (Escape, then **Mods**) for each: the spawn menu (`kind = "addon"`, taking what you need from these files), and the game mode, built on Sandbox, that leaves this one out and includes yours:

  ```toml
  kind = "game_mode"
  derives_from = "sandbox"
  excludes = ["spawn_menu"]
  includes = ["my_spawn_menu"]
  ```

  Pick your mode in the main menu; Sandbox stays as it is. This one doesn't load in your mode, so yours can open on the same `spawn_menu` key. It keeps its own saves: players' favorites and recent things start empty in it.

How it's built: only from the public API, in small commented files. It uses the game's shared look ("soft") and asks for parts of it with `role`, `box`, and `style` instead of picking its own colors, so it follows whatever look the player picks.

Lists that change, keep the widgets. The grid fills again on every tab, search, side-list pick, and page. Making widgets is the slow part (see [Big interfaces](https://truedocs.studioblack.dev/api/ui/#big-interfaces)), so the menu keeps them and changes what they say:

- **A pool of tiles.** Tile 1 shows the first thing, tile 2 the second, and so on, and the tiles past the end hide. A tile is only made when a page needs more than the grid has ever shown, so after the first few refills nothing is made at all. Each section keeps its tiles the same way, and the index does the same with its rows.
- **Handlers that ask.** Each tile's `pressed` handler is connected once, when the tile is made, and asks the tile what it shows now (`tile.entry`). So a tile that shows something new spawns the new thing.
- **New tiles a few a frame.** The tiles it has change at once, and they're the ones you see; new ones go on the end, below them, five a frame (`Events.Update`), so a page that needs many more never makes one long frame.
- **Ready before Q.** What you may spawn depends on who you are, and you only exist once you've spawned, so the hidden menu fills the first time you spawn. The first Q has nothing left to make.
- **Set it all, the game skips the rest.** Setting a field to the value it already has does nothing, so a tile sets every part each time it's filled, and only what's different costs anything. A picture's new model blanks it until the game draws it; the same model again keeps the picture.
- **Typing waits a moment.** The first letter refills at once. Letters within a tenth of a second wait, then the grid catches up with what's typed (`pacing.luau`, on `Timers`, so it's the same at any frame rate). The index's counts don't depend on the search, so typing never touches it.
- **Pages for long lists.** A mod can have 2,000 widgets at once, so the grid shows 100 things at a time and never has more than 100 tiles, however many things a server lists. Pages rather than a list that keeps only the rows in view (which a scroll's `scrollTop` and `scrolled` make possible): the arrow keys and the d-pad reach every tile and the page buttons like anything else, and the number of widgets stays the same however long the list. Turning a page gives the first tile the keyboard, which scrolls back to the top. The index shows 40 categories and 40 mods at most; the rest are a search away.
- **Little work for each thing.** With thousands of things, what's done for each one adds up, so names are made lowercase once, the search is split into words once per refill, and the index's counts come from one pass. `Spawnlist.canUse` is only asked about restricted things: anything else is open to everyone who's here.
- **Lists that change.** The server can take things off the list during a game (`Spawnlist.remove`) or put them back, and mods that load later add theirs. `Events.SpawnlistChanged` says so, at most once a frame, and the menu reads `Spawnlist.all()` again: at once while it's open, and otherwise when it next opens or you spawn. It only does more for what changed. A thing taken away leaves the open menu right away, and you stay on your page.
- **A "New" list that can't fill the save.** The things you've seen are saved so "New" means new to you, but a mod's Storage holds 1 MB. So the menu keeps the 10,000 things you saw last (and at most 400,000 letters of ids), forgetting the oldest first and keeping what's on the list now (`memory.luau`).

The same idea works for any list in your own mod: keep a table of rows, let each row's handlers read what the row shows now, and on a refill change the rows you have, make one only when you run out, and hide the rest.

## Files

- `client/spawn_menu.luau`: wires everything together and handles Q, Escape, opening, and closing. It posts `"spawn_menu:opened"` and `"spawn_menu:closed"`.
- `client/modules/layout.luau`: every size, with spaces taken from the theme (`UI.getTheme().sizes`).
- `client/modules/window.luau`: the window: the search box, the tabs between LB and RB (`UI.tabs`, sized with `UI.measure`; `UI.keyIcon`), TOOLS, the empty columns, and the page for Server and Options.
- `client/modules/catalog.luau`: reads `Spawnlist.all()`, and again when the server may have changed it, does the search, and counts what every index row holds in one pass.
- `client/modules/grid.luau`: the grid in sections, a heading and a grid panel each, of tiles (`UI.card`, `UI.image` with model thumbnails). It keeps its sections and tiles and changes what they show, and puts one name label under the tile you're on.
- `client/modules/pager.luau`: turns the pages of a long list: Previous, "Page 2 of 24", and Next, after the sections.
- `client/modules/note.luau`: the note that says why the server didn't spawn something, from `Spawnlist.request`'s answer.
- `client/modules/tile_menu.luau`: the right-click `UI.menu`.
- `client/modules/index.luau`: Lists, Categories, and Mods, a heading and quiet cards each. It's made once, and changes its rows when the tab or what you saved changes.
- `client/modules/pacing.luau`: refills the grid at most every tenth of a second while you type.
- `client/modules/tools_column.luau`: lists tools from any mod that answers `"tools:list"` (`Messages`; checked in `tool_list.luau`), so it works with the base tool gun or yours. `tool_settings.luau` draws the picked tool's settings, a row each (a slider and its value, switches, `UI.dropdown`, key boxes), changing them with `"tools:set"`.
- `client/modules/options_panel.luau`: sets the theme for every mod (`UI.setTheme`) with dropdowns, a slider, and a switch.
- `client/modules/menu_keys.luau`: names the favorite, search, and tab actions (`Input.action`).
- `client/modules/memory.luau`: saves what you like (`Storage`).
- `client/modules/server_options.luau`: the Server tab's switches, with the host's choices kept on their computer (`Storage`, `hostFreedoms`) and set again in the next game they host, except where the game mode locks one; `server/server_tab.luau` says who sees it (the host, or with the admin mod `admin:map`) and makes the change, through the admin mod's log when it's on (`Messages.ask("spawn_menu:choose_freedom", ...)`, which it marks `handled`).
- `client/modules/undo_list.luau`: History, from `Undo.entriesOf(LocalPlayer)` twice a second, sending Z (`"undo"`) or the step's `id`, with "12/150" in Sandbox (its `sandbox:propsOut` value and `LocalPlayer:limit("sandbox:props")`); `server/undo.luau` checks it's one of the player's 10 newest and calls `Undo.undoLast` until it's gone.
- `client/modules/saves_page.luau`: the Saves tab: the index, the cards (a pool, like the grid's, each a `UI.image` with a `group` of the save's biggest things), and the picked save's buttons. `shared/saves.luau` names the messages. `server/saves.luau` saves the map (`Entities.save` of everything not tagged `map`, owners kept in a list beside it by account id or "host"), keeps saves in `Storage`, and loads one with `Session.next`; on `Events.SessionStarted` it clears what the fresh map put out and restores the save, and gives things back to their owners as they join (`Events.PlayerJoined`). `server/modules/who_may.luau` says who may change the server, for this tab and Server. Every message is checked on the server, and a player saves, loads, or deletes at most once a second.
- `server/undo.luau`: hands Z to the game's undo list: `Undo.undoLast(player)` takes back the newest thing on it, whether the spawn list or another mod (the tool gun's welds, say) put it there with `Undo.add`. The client only says "undo", so it can never remove someone else's things. See [Undo](https://truedocs.studioblack.dev/api/undo/).
