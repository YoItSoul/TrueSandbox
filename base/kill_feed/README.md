# Kill Feed

Who died, who did it, and with which weapon, in the top right for six seconds, with "headshot" when it was one. Your own name is lit up. With streamer mode on in the game's settings, players show as "Player 3" and you as "You".

- `server/kill_feed.luau` hears every death (`Events.PlayerDied` and its hit) and tells everyone (`Net.broadcast`).
- `client/kill_feed.luau` shows the newest five, on one of the theme's light `card` boxes that lets the pointer through (`clickThrough`).
