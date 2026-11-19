# Sharing

What you spawn or make with the tool gun is yours: other players can't grab it, tool it, or remove it. The host can touch anything. Look at someone else's thing and a line under the crosshair says whose it is.

To build together, hold Tab for the scoreboard, right-click a name, and pick **Share my things**. That player can then work on everything you own. Pick **Stop sharing my things** to take it back. Sharing ends when either of you leaves.

A game mode that wants everything open to everyone sends `Messages.post("base:protection", { on = false })` on the server.

## How it fits together

- `entity.owner` says whose a thing is, and `entity:allows(player)` whether that player may change it (never people or the map). The hand, carry, the tool gun, and interactions ask it, and a protection mod of your own can decide it with `Entities.onAllows`.
- `player:shareWith(other)` shares, and `player:stopSharingWith(other)` stops; the server keeps the list.
- `client/sharing.luau` adds the scoreboard item through `scoreboard:add_action`.
