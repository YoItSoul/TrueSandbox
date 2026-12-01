# Chat

Press **T** (change it in the settings window) to type, **Enter** to send, **Escape** to stop. The last few lines show above your health and fade after a while.

## For modders

- **Say a line**: `Messages.post("chat:say", { text = "Round over" })` puts a line in everyone's chat, and `Messages.post("chat:tell", { matchId = player.matchId, text = "Only you see this" })` in one player's (server mods). On a player's game, `Messages.post("chat:show", { text = "..." })` puts a line from the game in that player's chat alone, like one you translated into their language first (client mods).
- **Hear every line**: `Messages.listen("chat:said", ...)` ({ player, text }), for logs.
- **Bots**: a bot has no game to type in, so the mod that drives it says its lines with `Messages.post("chat:speak", { player = bot.matchId, text = "Bea killed Cy!", toTeam = false })`: the same checks, pace, rooms, and team lines as a person's, for bots only.
- **Change or stop a line**: before a line goes out, chat asks every mod with `Messages.ask("chat:sending", { player, text, team, allowed })`: change `text`, or set `allowed = false` and a `reason` the speaker is told, all without a copy of chat. See [Messages.ask](https://truedocs.studioblack.dev/api/messages/ask/).
- **Muted players**: a player whose `chat:muted` value is `true` (set on the server, like the admin mod's `mute` does) is told they're muted, and their lines reach nobody.
- **Commands**: lines starting with `/` are commands, like `/kick bea` or `/admins`: nobody sees them in chat, and the server runs whichever mod's command has that name ([`Console.runCommand`](https://truedocs.studioblack.dev/api/console/run-command/)). `/help` lists them all.
- **Filtering**: the server tidies every line, cuts it to 200 characters, lets each player say at most 5 lines in 10 seconds, and stars out swearing and slurs (`server/modules/filtered_words.luau`, through [`Text.censor`](https://truedocs.studioblack.dev/api/text/censor/)), so everyone sees the same thing.
- **Pace**: the chat everyone hears, each `chat:room`, and each team's lines inside a room carry at most 5 lines a second, with room for 25 at once. A line past that doesn't go out, and the speaker is told chat's busy. A 16-player server never meets it; on a server of 500, it keeps chat readable and the server from sending 250 lines a second to everyone.
- **Muting is yours alone**: right-click a name on the scoreboard. The list is saved on your computer by each player's `serverId`, so a mute stays on that person on that server, whatever their name or match. The scoreboard asks whose chat is hidden with `Messages.ask("chat:mutes", { matchIds = {} })`.
- **Streamer mode**: with it on in the game's settings, each line says who sent it as "Player 3", or "You" for your own, and any player's name written in a line shows the same way ([`Players.shownText`](https://truedocs.studioblack.dev/api/players/shown-text/)): in what players type, in the game's lines, and in lines other mods post with `chat:say` and `chat:tell`. Turning it on or off shows the lines already there the new way.

## Files

- `shared/chat.luau`: defines the two messages (`Net.define`): what you typed, and a line for everyone.
- `server/chat.luau`: checks and filters lines and sends them out (`Net.broadcast`).
- `client/chat.luau`: the text box and the lines (`UI.textField`, `UI.label`), muting (`Storage`, by `player.serverId`), and tells the pause menu when you're typing (`Messages`).
