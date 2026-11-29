# Sharing

What you spawn or make with the tool gun is yours: other players can't grab it, tool it, or remove it, and the host can touch anything. To build together, hold Tab for the scoreboard, right-click a name, and pick **Share my things**; pick **Stop sharing my things** to take it back.

## For modders

- Look at someone else's thing and a line under the crosshair says whose it is.
- A shared player can work on everything you own. Sharing ends when either of you leaves.
- A game mode that wants everything open to everyone sends `Messages.post("base:protection", { on = false })` on the server.
- `entity.owner` says whose a thing is, and `entity:allows(player)` whether that player may change it (never people or the map). The hand, carry, the tool gun, and interactions ask it, and a protection mod of your own can decide it with `Entities.onAllows`. See [Entities](https://truedocs.studioblack.dev/api/entities/).
- `player:shareWith(other)` shares, and `player:stopSharingWith(other)` stops; the server keeps the list. See [Players](https://truedocs.studioblack.dev/api/players/).
- `client/sharing.luau` adds the scoreboard item through `scoreboard:add_action`.
