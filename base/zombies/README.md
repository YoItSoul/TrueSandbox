# Zombies

Walkers that shamble after you and scratch, and runners that sprint and bite. They climb out of the ground, hear gunshots from far off, and go for anyone alive who isn't a zombie: players, soldiers, and People. Spawn them from the spawn menu's NPCs tab.

They move on the Universal Animation Library's zombie clips (the `ual` base mod) while everyone else keeps their usual walk, and wear an ordinary person from the licensed Rocketbox pack, or Base's open mannequin without it.

## For modders

- **Moves of their own.** `shared/kinds.luau` names each kind's clips with [`Animation.defineMoves`](https://truedocs.studioblack.dev/api/animation/define-moves/), and the server puts them on each zombie with [`Animation.setMoves`](https://truedocs.studioblack.dev/api/animation/set-moves/). Copy that to give your own characters a walk of their own.
- **How they think** (`server/modules/zombie.luau`): a zombie stays put while it climbs out, then goes for the nearest living person it knows of, someone in sight first. In reach and facing them, it stops and attacks; the hit lands partway through the clip, and only if the target is still in reach and in front, so you can back off or sidestep. With no one to chase, it stands, then wanders a little. A hit flinches its top half, but it keeps coming.
- **Senses**: they see 30 m, 160° wide, hear 45 m, and remember someone for 20 s after losing them. Zombies are a squad, so what one notices the rest near it know.
- **Ask for one** with a [message](https://truedocs.studioblack.dev/api/messages/), so your mod never needs this one's code:

  ```lua
  Messages.post("zombies:spawn", { x = 4, y = 1, z = -6, kind = "runner", facing = 180 })
  ```

  `zombies:spawned` answers with `{ entity, kind }`. Each zombie's entity is tagged `zombie`, and zombies are on the side `zombies` for [`Characters.setRelation`](https://truedocs.studioblack.dev/api/characters/set-relation/).
- Every number, each kind's health, speeds, attack, damage and reach among them, is in `server/modules/settings.luau`.
- **Kept in map saves.** The spawn menu's map saves ask every mod for what it keeps (`"saves:collect"`) and give it back after a load (`"saves:restore"`). Zombies keep each living zombie's place, facing, kind, body, and health; one loaded back is up already and goes on hunting. Your own NPC mod can do the same: see Map saves on the [base mod contracts](https://truedocs.studioblack.dev/start/base-mod-contracts/#map-saves) page.

## Files

- `shared/kinds.luau`: the two kinds, their moves, and the spawn menu's entries.
- `server/zombies.luau`: spawning, messages, and the think loop.
- `server/modules/zombie.luau`: one zombie's mind.
- `server/modules/settings.luau`: every number.
- `client/zombies.luau`: the spawn menu's entries on each player's game.
