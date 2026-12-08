# Vehicle Locks

**Lock** and **Unlock** are lines in the interaction menu (G) and the context menu (C) when you look at or pick a vehicle. The car's lock chirps when it changes.

- A locked vehicle lets in only its owner and whoever they share their things with (the sharing mod's **Share my things**), the same players who may change it. On a vehicle nobody owns, only whoever locked it gets in.
- Everyone else who tries to get in sees "It's locked." as a toast.
- Whoever is already inside stays, and can still change seats. A lock only keeps others from getting in.
- Only players who may get in see **Unlock**.
- Sandbox turns it on with `includes = ["vehicle_locks"]`.

## For modders

- It answers the vehicles mod's `vehicles:taking_seat` question, so it works on any vehicle, and a game mode's own answer still counts.
- Each vehicle's `vehicle_locks_locked` value is `true` while it's locked, and left out while it isn't. Everyone can see it, so a HUD or use prompt of yours can show a lock.
- Don't edit the files in this folder (they're replaced when the game updates). To make your own, make a mod that answers `vehicles:taking_seat` the same way, and a game mode that includes it instead of this one.

## Files

- `server/vehicle_locks.luau`: Lock and Unlock, who has the key, and the answer to `vehicles:taking_seat`.
- `assets/sounds/lock_chirp.wav`: the chirp, made by `source/make_lock_chirp.py`.
