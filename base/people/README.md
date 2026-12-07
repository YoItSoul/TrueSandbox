# People

Civilians and suspects who notice you, react like people, give up when talked down, run, or fight back fairly. They're built on [Characters](https://truedocs.studioblack.dev/api/characters/), so they move and get hit like players do, and they wear a plain mannequin body from the licensed pack, so a role-player never looks like an officer; without that pack they wear the default body.

## For modders

How they behave: each person has a role (civilian or suspect), a personality, and morale, which is how hard they are to talk down. All of that stays on the server. You only see what they do.

- Officers (any character a mod tags `officer`) count like players: people see them, shoot at them, and react to them.
- **Unaware** people go about their business until they see you, hear a shot, or hear a door open right next to them.
- **Alerted** people watch you. Runners run, armed fighters start shooting, and an armed hesitant suspect sometimes decides to fight when a yell doesn't work.
- **Yell** at them (any mod can send a yell, see below) and each one rolls against their morale. If they give up, they drop their weapon and kneel with their hands on their head; once cuffed, their hands go behind their back. If not, each yell still wears them down, and catching them by surprise helps.
- **Fighting** suspects play fair: they only shoot at someone they can see right now, they take a moment to react, they turn at human speed, and their aim starts loose and settles the longer they watch you. Break line of sight and they start over; after a couple of seconds they walk to where they last saw you.
- **Hostage-takers** hold a civilian kneeling just in front of them and fight from behind them. The hostage is let go once the hostage-taker is down, gives up, or is cuffed, and then waits to be secured.
- **Barricaded** suspects crouch and hold their spot. They fight when they see you but never come looking.
- Some armed suspects only pretend to give up: they kneel but keep their gun, and get back up to fight a few seconds later unless an officer is right next to them. Cuffing one turns up the hidden gun.
- Getting shot at or hurt lowers morale.
- People open unlocked doors on their way, and stop at locked ones.
- A stun grenade close by with a clear line stuns them for 3 seconds: they flinch, can't act, lose morale, and give up more easily if you yell.

Ask for a person with a [message](https://truedocs.studioblack.dev/api/messages/), so your mod never needs this one's code:

```lua
Messages.post("people:spawn", {
    x = 4, y = 1, z = -6,
    role = "suspect",         -- or "civilian"
    personality = "fighter",  -- "complier", "hesitant", "runner", "fighter", "barricaded", or "hostage_taker"
    armed = true,
    facing = 180,             -- degrees, optional
    morale = 0.5,             -- 0 to 1, optional
    fakes = false,            -- true: an armed suspect fakes every surrender, optional
})
```

- `people:spawned` answers with `{ entity, role }`. A hostage-taker's hostage arrives with `extra = true`.
- `people:disarmed` says when someone dropped a weapon: `{ entity, weapon }`.
- Each person's entity has the value `people:state`, which everyone can read: `unaware`, `alerted`, `fighting`, `fleeing`, `complying`, `cuffed`, `down`, or `held` (a hostage). To cuff someone who is complying, set it to `cuffed`: they drop what they carry and put their hands behind their back.
- `people:tune { reaction, aim }` makes people quicker or slower while the game runs. Both multiply the settings file: 2 is twice as slow to react or twice as loose a first aim, 0.5 twice as sharp.
- A yell is the message `compliance:yell` with `{ player, x, y, z }`. Send it from a key, a voice command, or anything else.
- Every number is in `server/modules/settings.luau`, with a note on what it does.
- **Kept in map saves.** The spawn menu's map saves ask every mod for what it keeps (`"saves:collect"`) and give it back after a load (`"saves:restore"`). People keep everyone still up: place, facing, role, personality, name, morale, whether they're armed or fake giving up, and health. A hostage isn't kept alone; their hostage-taker brings a new one. People loaded back start unaware. See Map saves on the [base mod contracts](https://truedocs.studioblack.dev/start/base-mod-contracts/#map-saves) page.

## Files

- `server/people.luau`: spawning, thinking every tenth of a second, hearing, and getting hurt.
- `server/modules/minds.luau`: what each person decides in each state.
- `server/modules/combat.luau`: fair aiming and shooting.
- `server/modules/person.luau`: what's remembered about each person.
- `server/modules/settings.luau`: the numbers.
