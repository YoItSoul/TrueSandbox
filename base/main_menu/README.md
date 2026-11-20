# Main Menu

The menu you see when the game starts. It's one window, laid out like the game's Settings window: a darker column on the left with the pages, and the open page beside it.

| Page or button | What it does |
| --- | --- |
| Play | A card for each game mode (Sandbox first, and modes that are part of a bigger one on a line under it), the maps that fit the picked mode with a line about the picked one, hosting, and the Play button. `Session.start` does the rest. |
| Find a server | Every server on the public list, one press to join. Each row shows the name, what it plays (mode · map), a lock if it needs a password, the age rating its host gave it (if any), players, and ping as bars and a number; pointing at one shows its description underneath, with a **Copy address** button that puts the address on your clipboard (greyed out in streamer mode). **Quick join** picks the busiest server with room, no password, and a good ping, from what the search and filters show. Sort by players, ping, or name; search names, modes, maps, and tags; pick a game mode or a tag; hide full, empty, or locked servers. A right-click, or Y on a controller, stars a server: favorites have a star, come first, and have their own **Favorites** tab, and the game keeps them and asks the ones the list doesn't have directly (`Session.addFavorite`, `Session.removeFavorite`, `isFavorite`, `isListed`). Each row shows the server's tags after its mode and map (`tags`). A locked server asks for its password in the menu itself. The game fetches the list and asks each server for its ping (`Session.serverList()`, `Session.refreshServerList()`, and `Events.ServerListChanged`, which only menu mods get), so this page only decides what to show. A rating is the host's own label: it never hides a server or stops a join. When the list can't be reached, it says why with **Try again** and **Open the help page** (`UI.openHelp`). With streamer mode on, addresses never show. |
| Hosting | Turn on "Let others join" to host the game on port 27020. Then you can choose whether it shows on the public server list, a password friends type to get in, a **Rating** (none, 13+, or 16+: a label on the server list that never turns anyone away, `rating`), how good voices sound, and a line says where friends find your address. The address itself is shown by the game once you're playing (and always in the pause menu while others can join), never by the menu: mods don't get to see this computer's address. A game you're already playing can let others in from its pause menu too, with the same choices. |
| Join a game | Type someone's address (and a password, if their server has one) and press Join. You need the mods they use; any you don't have download as you join. Under Join are the last few servers you joined (`Session.recentServers()`, which only menu mods can call); pressing one fills in its address, and its **Forget** button takes it off the list (`Session.forgetRecentServer`). With streamer mode on in the game's settings, the address shows as dots and recent servers show names only. |
| Settings, Voice and audio, Mods | Open the game's own windows for those. Mods lists every installed mod, what it does and where its files are, with its guide, and makes a new mod of your own. |
| Map editor | Opens the picked map in the map editor, when it's installed. If it can't, the reason shows in red. |
| Your name | What other players see when you join or host, and the title of a game you host ("Alex's game"). It starts with the name the game remembers (`Session.playerName()`), and goes to `Session.join` and `Session.start` as `name`. |

Mouse, keyboard, and controller all work: the arrow keys and d-pad move between things, A or Enter presses, and B or Escape goes back from Find a server and Join a game to Play (on Find a server, it first closes a password box). Opening Find a server puts you on Quick join, so once the list is in, A joins a game. The menu starts on the Play button, so Enter right away starts Sandbox.

## Learning from it

Like everything in the base game, it only uses the public API, so a menu mod of your own (`kind = "menu"`) can do everything it does. It's split into small commented files in `client/modules` (Find a server is `browse_page.luau` and the files it names), and it uses the game's soft look through `role`, `box`, `look`, and `selected` instead of picking its own colors.

## Changing it

Don't edit this folder (it's replaced when the game updates), and don't copy it. It listens for no messages.

To make a menu of your own, press **Mods** on the main menu, then **Make a new mod**, add `kind = "menu"` to its `mod.toml`, and take what you need from these files. Every menu mod you have installed runs on the menu screen at the same time, so yours shows together with this one, not in its place; there's no setting yet to pick one menu over another. Only mods you install can be menus: a server can't send you one.
