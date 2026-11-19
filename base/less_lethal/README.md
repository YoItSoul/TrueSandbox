# Less-Lethal

A beanbag shotgun. It does a little damage, and anyone it hits from the people mod flinches, can't act for a moment, and loses some of their will to fight, just like a stun grenade.

It sits in the `utility` slot. In modes that sort weapons by slot, that slot holds it and the stun grenade: press 5 to draw one and 5 again for the other. In Sandbox it's in the spawn list under Equipment.

## For mod makers

A hit posts `less_lethal:hit` with `{ entity, player }`. The weapon is tagged `less_lethal`, so a mod that scores or limits force can tell it apart with `weapon.tags`. Tag your own less-lethal weapons the same way.
