# Name Tags

Other players' names float over their heads while they're within 25 meters and nothing solid is between you, so a name never gives away someone behind a wall. With streamer mode on in the game's settings, tags say "Player 3" instead, the same number the scoreboard and chat use.

## For modders

- Mute someone's chat (the scoreboard's **Mute chat**) and their tag hides too, until you unmute them: a name is something they wrote. Muting only their voice leaves the tag.
- It asks Base's chat mod whose chat you muted (`chat:mutes`), then hears each `chat:mute` the scoreboard posts. See [How the base mods talk to each other](https://truedocs.studioblack.dev/start/base-mod-contracts/).
- In a crowd, only the nearest 5 tags show clearly, the next 5 faded, and the rest not at all. A tag that would cover one already shown hides too, so it's always the farther one that gives way.
- Each frame the game finds who's near (`Players.inRadius`), and only the nearest few in front of you get the costly checks, so a server of 500 costs about what one of 20 does. There are only ever 10 tags, made as they're first needed.
- It checks the line between your eyes and theirs (`Physics.raycast`) and moves a label to where their head shows on screen (`Cameras.toScreen`) every frame.
- Each name sits on a small dark pill, a `UI.canvas` painted in the theme's colors (`UI.getTheme`), so it reads against a bright sky or a white wall.

## Files

- `client/nametags.luau`: the whole mod.
