# Emotes

Type an emote in chat and your body plays it, for everyone to see: `/dance`, `/cheer`, `/yes`, `/no`, `/surprised`, `/foldarms`, `/talk`, `/sit`, `/cry`, and `/rock`, `/paper`, `/scissors`. `/emotes` lists them.

Or hold B (the d-pad's down on a controller) for the emote wheel, point at one, and let go. Tap it instead and the wheel stays open: click one, or move with the d-pad and press A. Players can move the key in the settings window.

Some play once and end by themselves; the rest loop until you move, jump, die, or type `/stopemote`. Only living players who aren't spectating can emote, so the dead can't signal the living in a mode like Traitor (which doesn't include this mod; a host who adds it gets the same rule). The clips come from the Universal Animation Library (the `ual` base mod), so they fit every humanoid body.

Sandbox turns it on with `includes = ["emotes"]`.

## Learning from it

- `shared/emotes.luau` lists the emotes, and the wheel's one message.
- `client/wheel.luau` is the wheel: cards in a ring around the middle of the screen, an action you hold or tap, and the card you point at when you let go.
- `server/emotes.luau` plays them: one `Console.command` per emote (chat runs a line starting with `/` as a console command, with the player who typed it), `Animation.play` on its own layer so it sits on top of walking and holding, `track.ended` for the ones that end by themselves, and a check each tick that stops the looping ones when you move.
- To add your own, make a mod with a `Console.command` that plays a clip on layer 5, the same way.
