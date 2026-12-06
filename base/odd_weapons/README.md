# Odd Weapons

Unusual weapons to play with: a shotgun, a grenade launcher, a rocket launcher, a bomb marker, a gravity gun, a lightning gun, a crossbow, a railgun, a crowbar, and a hand grenade. They're in the spawn list under Weapons.

## For modders

- Each is a weapon made with `Weapons.define`, and those whose shots aren't one plain bullet get a fire hook (`Weapons.onFire`) on the server, where shots are checked. See [Weapons](https://truedocs.studioblack.dev/api/weapons/) and [Make a weapon](https://truedocs.studioblack.dev/start/weapon/).
- Weapon names: `odd_shotgun`, `odd_grenade_launcher`, `odd_rocket_launcher`, `odd_lightning_gun`, `odd_crossbow`, and `odd_railgun` (primary slot); `odd_bomb_marker`, `odd_gravity_gun`, and `odd_hand_grenade` (secondary); `odd_crowbar` (melee).
- What they do:
  - Shotgun: 8 pellets a shot, spreading less while aiming.
  - Grenade launcher: a bouncing grenade that blows up as a `frag` explosion after 2.5 seconds.
  - Rocket launcher: a rocket that blows up as a `rocket` explosion where it hits.
  - Bomb marker: marks a spot up to 400 m away, and a `bomb` explosion lands there 2 seconds later.
  - Gravity gun: picks up what it's fired at and throws what it holds. It picks up only what `entity:allows` the player to change: never people or the map, and someone else's things only when they share them, or while a game mode has protection off. Characters firing it do nothing.
  - Lightning gun: a bolt that chains to up to 3 more things within 7 m, each jump keeping 60% of the damage; props get a jolt. It skips anything tagged `projectile`.
  - Crossbow: a bolt that drops a little and sticks where it lands.
  - Railgun: charges for up to 1.2 seconds; more charge means more damage and push and a wider, brighter beam.
  - Crowbar: three hits for a full 100 health, a swing a second while fire is held. Without the Melee Pack (`licensed_melee`), it's Basic Weapons' plain crowbar, held in its `one_hand_melee` hold, and bodies swing it with the Universal Animation Library's sword attack (`ual:Sword_Attack`). With the pack, it's the pack's crowbar model, hold, and overhead swing (`licensed_melee:overhead_swing`).
  - Hand grenade: thrown (tagged `thrown`, so Base plays an overhand throw on the body), it blows up as a `frag` explosion after 3 seconds.
- The explosions use [`Damage.explode`](https://truedocs.studioblack.dev/api/damage/) presets from the explosions mod.
- First person uses Basic Weapons' rifle and pistol view models and sounds. The mod's own models are still models of blocks and tubes in a few plain colors, for the spawn menu's pictures and for a gun lying in the world.
- `licensed_melee` and `impacts` are optional dependencies.
- To rebuild the models, run `source/make_odd_weapons.py` with Blender (`blender --background --python make_odd_weapons.py`), from anywhere. It writes `assets/models/<name>.glb` and `assets/models.toml` in this mod, and `source/odd_weapons.blend`.

## Files

- `shared/weapons.luau`: every weapon's numbers, and its spawn list item.
- `server/shots.luau`: the shotgun and the crossbow.
- `server/explosives.luau`: the grenade launcher, rocket launcher, and bomb marker.
- `server/lightning_gun.luau` and `server/gravity_gun.luau`: the lightning gun's chain, and the gravity gun.
- `server/close_quarters.luau`: the railgun and the hand grenade.
