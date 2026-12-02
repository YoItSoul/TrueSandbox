# Emotes

Type an emote in chat and your body plays it for everyone to see: `/dance`, `/cheer`, `/yes`, `/no`, `/surprised`, `/foldarms`, `/talk`, `/sit`, `/cry`, and `/rock`, `/paper`, `/scissors` (`/emotes` lists them). Or hold H (the d-pad's right on a controller) for the emote wheel, point at one, and let go; tap H instead and the wheel stays open, so you can click one, or move with the d-pad and press A.

## For modders

- Sandbox turns it on with `includes = ["emotes"]`.
- Players can move the wheel's key in the settings window.
- Some emotes play once and end by themselves; the rest loop until you move, jump, die, or type `/stopemote`.
- Only living players who aren't spectating can emote, so the dead can't signal the living in a mode like Traitor (which doesn't include this mod; a host who adds it gets the same rule).
- The clips come from the Universal Animation Library (the `ual` base mod), so they fit every humanoid body.
- Each emote is a `Console.command` (chat runs a line starting with `/` as a console command, with the player who typed it), played with `Animation.play` on its own layer so it sits on top of walking and holding. See [Console](https://truedocs.studioblack.dev/api/console/) and [Animation](https://truedocs.studioblack.dev/api/animation/).
- To add your own, make a mod with a `Console.command` that plays a clip on layer 5, the same way.

## Files

- `shared/emotes.luau`: the list of emotes, and the wheel's one message.
- `client/wheel.luau`: the wheel: cards in a ring around the middle of the screen, an action you hold or tap, and the card you point at when you let go.
- `server/emotes.luau`: plays them, with `track.ended` for the ones that end by themselves and a check each tick that stops the looping ones when you move.
