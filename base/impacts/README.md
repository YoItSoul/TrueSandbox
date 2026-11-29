# Impacts

Bullet holes, scuffs, and sparks where shots and swings land, plus muzzle flashes, ejected casings, and the blood or paint where players are hit.

## For modders

- The mod has no scripts, only effects in `assets/effects/`. See [Effects](https://truedocs.studioblack.dev/api/effects/).
- Every bullet hit plays `bullet_impact`: a bullet hole with sparks and chips. Melee weapons can use `melee_impact`, like Odd Weapons' crowbar (`effects = { impact = "melee_impact" }`).
- Each has a version per surface: `_flesh`, `_glass`, `_metal`, `_paint`, `_plastic`, and `_wood` (like `bullet_impact_metal`). An impact effect named like that plays on surfaces marked with that `surface`, and hits on players use `flesh`. See [Weapons](https://truedocs.studioblack.dev/api/weapons/).
- `muzzle_flash` and `casing_eject` are for a weapon's `effects.muzzle` and `effects.casing`.
- `blood_splatter` and `blood_drops` are the defaults for [`Damage.setBlood`](https://truedocs.studioblack.dev/api/damage/set-blood/)'s `splatter` and `drops`; `paint_splatter` and `paint_drops` are the paint versions.
- To change one, set a weapon's `effects.impact` (or `muzzle`, `casing`) to your own effect, or to `""` for none. A plain name plays your own mod's effect first, and a full id like `impacts:bullet_impact` plays exactly that one.
- Check `Mod.isLoaded("impacts")` before playing its effects by name, as the drones mod does.
