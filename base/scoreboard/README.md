# Scoreboard

Hold **Tab** to see everyone in the game, in the groups the game mode picks, with its columns and ping. Right-click a name to mute their chat, copy their name, or report them.

## For modders

What players see:

- A window opens in the middle of the screen with the game mode's name, the map, how many are playing, and what the round is doing. Under it, everyone is listed in groups with a count for each: the game mode's own groups (Traitor shows Alive, Missing, Confirmed dead, and Watching), or one per team, or just "Players".
- Each row has a name, any tags (like a role), the game mode's columns, and ping as bars plus the number ("BOT" for a bot, a player a mod added with nobody behind it). A player using a freedom, like noclip, has its name as a tag ("Noclip"), when the server shows it (server.toml's `freedom_marks`). Your own row is tinted, with a bar down its left edge and a "You" tag.
- Right-click a name to mute or unmute their chat, copy their name, or report them to True Sandbox (the game's own report window, also `report` in the console); other addons add their own items (kick, share, mute voice, and the admin mod's Report to admins and Vote to kick, which reach the server's own admins and players).
- With streamer mode on in the game's settings, everyone shows as "Player 1", "Player 2", and so on by when they joined, and you as "You". High contrast outlines the text, and with tips off the line about right-clicking goes away. Every color and size comes from the game's theme.
- It never takes more than two thirds of the screen's width or height, so the game stays in view round it. On a 1920 x 1080 screen its rows are 60 pixels tall, shorter on a smaller screen (44 at the least), and past about eight players the list scrolls. However many play, it only makes the rows in view and changes what they show as you scroll, so 500 players open as quickly as 5.
- The search box at the top finds people by the name shown (so in streamer mode, "Player 3", never their real name). Holding Tab never types into it: click it and type, and the scoreboard stays open when you let go. Escape then clears the search, a second Escape closes it, and so does Tab.

Chat keeps who you muted (on your computer, by each player's `serverId`). The scoreboard asks it with `Messages.ask("chat:mutes", { matchIds = {} })` to say Unmute chat and show a Muted tag, and asks it to change with `chat:mute`.

Messages for game modes and addons. Everything below is a message on the client (`Messages.post`, see [Messages](https://truedocs.studioblack.dev/api/messages/)), except where it says the server too. Anything that doesn't fit is ignored.

| Message | What it does |
| --- | --- |
| `scoreboard:columns` `{ columns = { { label, value, width?, max? } } }` | The columns after the name, each showing a player value (a number or a short text). `width` is in pixels (170, or 140 for ping, if you leave it out). `max` draws a small bar beside the number, like Standing out of 100. Words line up left and numbers right. The default is Kills, Deaths, and Ping. Post it on the server as well: the server stops counting kills and deaths when no column shows them, so they're never sent. |
| `scoreboard:groups` `{ value, groups = { { id, title, from? } } }` | Lists players under headings with a count. Each player's value named by `value` says which group (`id`) they're in; players whose value fits none go under "Others" at the end. Put the players still in play first: names in the later groups are greyed. A group with `from` set to another group's `id` takes that group's players your game knows are dead, but only while you're dead yourself (the dead already hear of every death), like TTT's "Missing in action". Empty groups aren't shown. Post `{ groups = {} }` to go back to teams. |
| `scoreboard:tags` `{ id, tags = { [matchId] = { text, color? } } }` | A small word after a name, like a role. Each `id` is its own set, and posting the same `id` again replaces it. `color` is a theme color name (`"red"`, `"green"`, `"blue"`, `"yellow"`, `"accent"`, `"muted"`) or a `Color`. The word is what counts: never use color alone. |
| `scoreboard:note` `{ text, seconds? }` | What the round is doing, under the title, like "Playing". With `seconds`, a clock counts down beside it ("4:12 left"). `text = ""` clears it. |
| `scoreboard:add_action` `{ id, label, labels? }` | Adds an item to the right-click menu. `labels` is `{ [matchId] = label }` for players it should read differently for. The same `id` again replaces it. |
| `scoreboard:remove_action` `{ id }` | Takes your item away again. |
| `scoreboard:action` `{ id, matchId }` | Posted by the scoreboard when someone picks your item for that player. |
| `scoreboard:add_button` `{ id, label }` | A button by the search box, for a page that's for everyone (the admin mod's Admin log). Up to 4; the same `id` again changes its label. |
| `scoreboard:remove_button` `{ id }` | Takes your button away again. |
| `scoreboard:button` `{ id }` | Posted by the scoreboard when someone presses your button. It closes first. |

- With no groups from the game mode, players with a `team` value are listed by team ("Blue team", then "No team"). Inside every group, the most kills come first, then the fewest deaths, then names A to Z as shown (so streamer mode's order doesn't give away real names).
- Only what this game was allowed to see is shown: player values the server shared, and deaths it was told about. Nothing greys a name just because your game knows that player died, so the scoreboard can't give away a body nobody has found.
- The server keeps these player values, which everyone can read: `scoreboard:kills` and `scoreboard:deaths` (from `Events.PlayerDied`; killing yourself is a death, not a kill), and `scoreboard:ping` (in milliseconds). Ping is looked at once a second, and only sent once it moved by at least 5 ms and 10% of what's shown, so a big server's games aren't sent everyone's wobble every second. A game mode can set them itself to count its own way.

## Files

- `server/scoreboard.luau`: counts kills, deaths, and ping.
- `client/scoreboard.luau`: the window, Tab, the search box, and refreshing twice a second while it's open.
- `client/modules/requests.luau`: the messages above, read and checked.
- `client/modules/player_groups.luau`: who goes under which heading, in what order, and who fits the search.
- `client/modules/player_list.luau`: the scrolling list of headings and rows. It only makes the lines in view, with empty room above and below for the rest, and changes what they show as it scrolls.
- `client/modules/list_slots.luau`: one line of the list, a heading or a row, kept and shown again for whatever line comes into its place.
- `client/modules/rows.luau`: what each row says (names cut short with "…" when they don't fit).
- `client/modules/row_painting.luau`: paints a row: the picture with a letter, name, tags, columns, ping bars, and your row's tint.
- `client/modules/layout.luau`: sizes, and where each column goes, so headings and rows line up.
- `client/modules/game_line.luau`: the title and the line under it.
- `client/modules/player_menu.luau`: the right-click menu.
- `client/modules/buttons.luau`: other mods' buttons by the search box, and the line saying a server runs its own admin system or none, when Base's admin mod isn't part of the game.
