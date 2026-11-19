# Name Tags

Other players' names float over their heads while they're within 25 meters and nothing solid is between you, so a name never gives away someone behind a wall. With streamer mode on in the game's settings, tags say "Player 3" instead, the same number the scoreboard and chat use.

`client/nametags.luau` checks the line between your eyes and theirs (`Physics.raycast`) and moves a label to where their head shows on screen (`Cameras.toScreen`) every frame. Each name sits on a small dark pill, a `UI.canvas` painted in the theme's colors (`UI.getTheme`), so it reads against a bright sky or a white wall; with high contrast on, the pill is solid.
