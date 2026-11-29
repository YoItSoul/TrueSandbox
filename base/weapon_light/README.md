# Weapon Light

Press **L** to switch the light on your gun on or off. Everyone sees it, it lights up fog and dust in front of you, and on the night maps it's how you see.

## For modders

- Game modes include it as an addon, with `includes = ["weapon_light"]`.
- It listens for `map:dark`: on maps that post it (Route 9 Motel), every bot carries its light on too, drawn from where it stands and faces.

## Files

- `client/beams.luau`: turns every player's light into a spotlight that follows their aim, with the [`Lights`](https://truedocs.studioblack.dev/api/lights/) service. Only your own light casts shadows.
- `server/switch.luau`: decides who has their light on and keeps it as a value every player can see.
- `shared/light.luau`: the one network message.
