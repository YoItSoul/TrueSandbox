# Emotes

Type an emote in chat and your body plays it, for everyone to see: `/dance`, `/cheer`, `/yes`, `/no`, `/surprised`, `/foldarms`, `/talk`, `/sit`, `/cry`, and `/rock`, `/paper`, `/scissors`. `/emotes` lists them.

Some play once and end by themselves; the rest loop until you move, jump, die, or type `/stopemote`. The clips come from the Universal Animation Library (the `ual` base mod), so they fit every humanoid body.

Sandbox turns it on with `includes = ["emotes"]`.

## Learning from it

- `server/emotes.luau` is all of it: one `Console.command` per emote (chat runs a line starting with `/` as a console command, with the player who typed it), `Animation.play` on its own layer so it sits on top of walking and holding, `track.ended` for the ones that end by themselves, and a check each tick that stops the looping ones when you move.
- To add your own, make a mod with a `Console.command` that plays a clip on layer 5, the same way.
