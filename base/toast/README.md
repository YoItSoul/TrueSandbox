# Toast

One short line in the bottom right corner, above the ammo, in the game's HUD text, which grows with the screen (21 pixels at 1080 high), for the few tips worth showing: it fades in, stays a few seconds, and fades out. At most three show at once, newest at the bottom. Toasts stay out of the middle of the screen, let the pointer through, and take no keys.

Base keeps help to a minimum, since players know how a sandbox works. When a tip truly matters (something a player couldn't guess, like a new mechanic), show it as a toast instead of making a hint panel of your own.

## Showing one

```lua
Toasts.show("Hold E to climb in.")
```

That's on a player's game. On the server, `Toasts.show("The door is locked.", { to = player })` shows it to one player, and leaving out `to` shows it to everyone. See [Toasts](https://truedocs.studioblack.dev/api/toasts/).

- `seconds` is optional: 4 by default here.
- `key` lets a toast replace the one showing with the same key, like a count going up, instead of stacking.
- Keep it to a few words: a toast is one line, and a longer line is cut short with "…".
- The same words again start their time over instead of showing twice.
- Players who turn off **Tips from the game** in the settings don't get the game's own toasts; the engine drops them before this mod sees them.

## Changing how they look

Every part of the look is one setting, listed in `shared/toast.luau`: the corner and how far in from it, how many show at once, the width, text size and bold, the text and box colors, the corner radius, padding, gap, how long one stays, and how long it fades.

- A mod on a player's game changes any of them: `Messages.post("toast:look", { corner = "top_left", boxColor = "#202020cc" })`. Settings it leaves out stay as they are.
- A server's host changes them for everyone in `toast.toml`, in the server folder. The game writes the file the first time, every line commented out; take the `#` off the ones you want. Each player gets the host's look as they join, and `toast_reload` in the server console sends a new one.
- A different kind of toast altogether is a toast mod of your own: listen to `Events.ToastShown` and draw it your way, in a game mode that leaves this one out.

## Files

- `client/toast.luau`: draws each toast the engine passes on (`Events.ToastShown`), and takes the look.
- `server/toast.luau`: reads `toast.toml` and sends the host's look to players.
- `shared/toast.luau`: the look's settings and what each one does.
