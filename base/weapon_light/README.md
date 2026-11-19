# Weapon Light

Press **L** to switch the light on your gun on or off. Everyone sees it, it lights up fog and dust in front of you, and on the night maps it's how you see.

- `client/beams.luau` turns every player's light into a spotlight that follows their aim, with the `Lights` service. Only your own light casts shadows.
- `server/switch.luau` decides who has their light on and keeps it as a value every player can see.
- `shared/light.luau` is the one network message.

On maps that post `map:dark` (Route 9 Motel), every bot carries its light on too, drawn from where it stands and faces.

Game modes include it as an addon, with `includes = ["weapon_light"]`.
