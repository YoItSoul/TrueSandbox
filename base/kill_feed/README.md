# Kill Feed

Who died, who did it, and with which weapon, in the top right for six seconds, with "headshot" when it was one. Your own name is lit up, and with streamer mode on in the game's settings, players show as "Player 3" and you as "You".

## For modders

- The server hears every death (`Events.PlayerDied` and its hit) and tells everyone (`Net.broadcast`).
- The client shows the newest five, on one of the theme's light `card` boxes that lets the pointer through (`clickThrough`).

## Files

- `server/kill_feed.luau`: hears every death and tells everyone.
- `client/kill_feed.luau`: shows the newest five.
