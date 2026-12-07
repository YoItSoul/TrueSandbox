# Soldiers

Friendly soldiers who fight on your side, and enemy soldiers who each fight their own way. They're [characters](https://truedocs.studioblack.dev/api/characters/), so they walk, crouch, and get hit like players do. They see and hear with the characters' own [senses](https://truedocs.studioblack.dev/api/characters/#senses), and soldiers of a side share what they see.

Spawn them from the spawn menu's NPCs tab: **Soldier: friendly**, and one enemy for each tactic.

## How they fight

- **Friendly** soldiers follow the player who spawned them, a few meters back. Press use on one to have it hold where it stands, and again to have it follow you. They fight whatever they see, but never chase far from you or from where they hold.
- **Assault** soldiers run straight at you, firing whenever they see you, and stop to fight once they're close.
- **Flankers** go round to your side or your back, out of your view, and attack from there. Catch one on the way and it fights back at once.
- **Sneakers** crouch and creep in only while you look away. When you look their way they freeze, and if you keep looking for a couple of seconds they know they've been seen and fight. They only shoot up close, unless they're spotted or hurt.
- **Riflemen** find low cover near them, a spot where they're hidden crouching but can see over standing. They peek out to fire, duck, and peek again. When they lose sight of you, they keep firing at the spot they last saw you for a few seconds, so you stay down.

A squad shares what it sees: the rifleman pins you behind a wall while the flanker, who knows where you are from the rifleman, goes round it.

They play fair, by the same rules as [People](../people/README.md)'s suspects. They only shoot at someone they can see right now (the rifleman's covering fire is the one exception), they take a moment to react, they turn at human speed, and their aim starts loose and settles the longer they watch you. They don't fire with a friend in the way.

Friendly soldiers fight on the players' side. Enemy soldiers fight players and friendly soldiers. Both fight zombies (any character on the side `"zombies"`) and People's armed suspects who haven't given up. People's suspects see friendly soldiers the way they see officers.

## How they look

With the licensed Soldier 03 pack, soldiers wear its soldier: friendly ones bareheaded in green, enemies with their faces covered in dark red, each enemy tactic in its own kit. Without it, they wear Base's open mannequin, green-blue or red. They carry the basic rifle; sneakers carry the basic pistol.

## For modders

Ask for a soldier with a [message](https://truedocs.studioblack.dev/api/messages/), so your mod never needs this one's code:

```lua
Messages.post("soldiers:spawn", {
    x = 4, y = 1, z = -6,
    tactic = "flanker",      -- "friendly", "assault", "flanker", "sneaker", or "rifleman"
    leader = player.matchId, -- the player a friendly soldier follows, optional
    squad = "north_team",    -- a squad of its own instead of its side's, optional
    facing = 180,            -- degrees, optional
    name = "Hunter",         -- optional
})
```

- `soldiers:spawned` answers with `{ entity, tactic }`.
- `soldiers:order` tells one soldier what to do: `{ entity, order, player?, x?, y?, z? }`. `order` is `"follow"` (a friendly soldier follows `player`), `"hold"` (it holds where it stands, or at `x`, `y`, `z`), or a tactic, which an enemy soldier fights with from then on.
- Each soldier's entity has the value `soldiers:side`, `"friendly"` or `"enemy"`, which everyone can read.
- The sides are `allied_soldiers` and `enemy_soldiers`, for [`Characters.setRelation`](https://truedocs.studioblack.dev/api/characters/set-relation/): a mod with its own characters can make them friends or enemies of either.
- Base's open mannequin has one part, `body`, so it can be tinted.
- Every number is in `server/modules/settings.luau`, with a note on what it does.
- **Kept in map saves.** The spawn menu's map saves ask every mod for what it keeps (`"saves:collect"`) and give it back after a load (`"saves:restore"`). Soldiers keep each living soldier's place, facing, tactic, name, squad, and health, and a friendly one's order: where it holds, or whom it follows (by account, or the host), which it follows again once they're in. See Map saves on the [base mod contracts](https://truedocs.studioblack.dev/start/base-mod-contracts/#map-saves) page.

## Files

- `server/soldiers.luau`: sides, spawning, the spawn menu, orders, and thinking ten times a second.
- `server/modules/tactics.luau`: how each kind of soldier fights.
- `server/modules/combat.luau`: fair aiming and shooting.
- `server/modules/soldier.luau`: what's remembered about each soldier, and whom it knows of.
- `server/modules/topics.luau`: the messages soldiers listen for.
- `server/modules/settings.luau`: the numbers.
- `shared/kinds.luau` and `client/spawnlist.luau`: the spawn menu's soldiers.
