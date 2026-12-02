# Less-Lethal

A beanbag shotgun. It does a little damage, and anyone it hits from the people mod flinches, can't act for a moment, and loses some of their will to fight, just like a stun grenade.

## For modders

- A hit on a person, a player or a character, posts `less_lethal:hit` with `{ entity, player }`: who was hit, and who fired. A hit on anything else posts nothing. See [How the base mods talk to each other](https://truedocs.studioblack.dev/start/base-mod-contracts/).
- The weapon is tagged `less_lethal`, so a mod that scores or limits force can tell it apart with `weapon.tags`. Tag your own less-lethal weapons the same way.
- It sits in the `utility` slot. In modes that sort weapons by slot, that slot holds it and the stun grenade: press 5 to draw one and 5 again for the other. In Sandbox it's in the spawn list under Equipment.
- It borrows Basic Weapons' rifle model and shotgun sounds, so it needs `basic_weapons`.

## Files

- `shared/less_lethal.luau`: the weapon and its spawn list item.
- `server/less_lethal.luau`: what a hit does, and the `less_lethal:hit` message.
- `source/make_beanbag_shotgun_picture.py`: makes its spawn menu picture.
