# Traitor

A few of you are traitors. The rest have to work out who before it's too late.

## For modders

Traitor is a game mode built on Base. It leaves out Base's kill feed and teams, since both would give away who's who. The whole design is in the main repository's `docs/design/traitor.md`; the bots' is in `docs/design/traitor_bots.md`. Its messages and values are listed on [Base mod contracts](https://truedocs.studioblack.dev/start/base-mod-contracts/).

**Messages and values**

- Change the rules with `Messages.post("traitor:setup", { leastPlayers, preparingSeconds, playingSeconds, overSeconds, warmUpRespawnSeconds, warmUp, fillWithBots, fillTo, botSkill, playersPerTraitor, inspectorFrom, pickupsPerPlayer, leastPickups, ammoPerGun, penaltyPerDamage, killPenalty, roundRecovery, fullDamageFrom, leastDamageShare, kickBelow, roundsPerMap, maps, haste, hasteStartSeconds, hasteSecondsPerDeath })`. They all live in `server/modules/settings.luau`, with what each starts at. A new `preparingSeconds`, `playingSeconds`, or `overSeconds` counts at once for the phase under way. A value that doesn't fit (a name that isn't there, the wrong kind, or out of range) is ignored, and one line in the log names it.
- `traitor:roles_dealt` { roles = { [matchId] = "crew" | "traitor" | "inspector" } } and `traitor:won` { winner = "crew" | "traitor", why } are posted on the server.
- Follow the round with `traitor:phase` { phase, seconds, players }: `phase` is `waiting`, `warm_up`, `preparing`, `playing`, or `over`, and `players` lists the round's user ids.
- End a round early with `traitor:end_round` { why }.
- Add a moment to the round's story with `Messages.post("traitor:story_line", { text = "{1} fell off the crane.", players = { player.matchId } })` on the server. `{1}` to `{4}` name the players listed, so each player's game can show those names its own way (streamer mode). Up to 20 lines a round, 160 letters each; they're kept on the server until the round is over, so they never give anything away early. When the round is over, `traitor:story` { winner, why, seconds, lines, notes } is posted on the server with the names written in, each line starting with its time ("0:42 First blood: Bea shot Alex."), for a mod that keeps or posts it somewhere.
- `traitor:body_found` { matchId, finder } is posted when a body is searched; post `traitor:search` { player } to search for another mod's player, like a bot.
- `traitor:clue` { player, matchId, seconds, weapon } is posted when the inspector searches a body, with what their game is told, and `traitor:tracking` { player, target, seconds } when their tracker dart hits someone. A bot has no game, so a mod that drives one reads these instead.
- `traitor:bought` { player, item } is posted after each purchase, and `traitor:buy` { player, item } buys for another mod's player.
- Values: a player's role is `traitor:role` (only they and the server can read it); the inspector also has `traitor:inspector = true`, which everyone can read. A player's marks are `traitor:marks` (only they can read it). Each player's `traitor:status` ("Alive", "Dead", or "Watching") picks their group on the scoreboard (`client/scoreboard.luau`).
- Each piece of gear is a weapon with the item's name (`quiet_pistol`, `wall_charge`, `decoy`, `med_kit`, `tracker_dart`), so `player:hasWeapon("decoy")` says whether someone carries one. Placed gear has the tag `traitor_wall_charge`, `traitor_decoy`, or `traitor_med_kit`.
- Maps choose where guns and ammo go with `weapon_spot` and `ammo_spot` entities (TrenchBroom or Blender). Bots never walk into a zone tagged `no_go`.

**Rounds**

- **Getting ready** (25 seconds): everyone comes back with only a crowbar and the carry tool (pick up loose things, drag bodies out of sight), and nobody can be hurt. Guns and ammo have to be found.
- **Playing**: whoever dies stays dead until the next round. With haste (on to start with; `haste` in `[mode_settings]`), a round starts at 5 minutes and each death adds 30 seconds, never past the round's whole length (8 minutes to start with), so a quiet round ends sooner and a busy one runs on. Without haste, a round always lasts its whole length. Other mods hear `traitor:round_ends` { endsAt } on the server whenever the end moves (`hasteStartSeconds` and `hasteSecondsPerDeath` with `traitor:setup`).
- **Over** (12 seconds): the round's story, then a new round starts.
- Nobody may noclip or use god unless the host lets them, and never while a round is getting ready or playing: Traitor locks both for its rules, and anyone flying is brought down and told why (`server/freedoms.luau`, `Freedoms.lock`).
- With fewer than 3 players, everyone warms up instead of waiting: a free for all with guns and ammo on the map, back a few seconds after dying, and kills and deaths on the scoreboard. The round's card in the corner says how many more players a round needs. As soon as there are enough, everyone is brought back with only the starting kit and a real round starts. Someone who joins while a round gets ready plays it; someone who joins later watches until the next one.

**Moving on to the next map**

- After a number of rounds on a map (`rounds_per_map` in `[mode_settings]`, 6 to start with; 0 stays on the same map), the server moves on when the round is over, and everyone comes along: their games reconnect by themselves. Everyone is told where to ("Next map: Route 9 Motel."), and `traitor:next_map` { map, name } is posted on the server.
- `maps` lists where it moves: map ids, where `*` stands for anything, like `maps = ["traitor_*", "skate_park"]` (Traitor's own maps, `["traitor_*"]`, to start with: every map made for Traitor has an id starting with traitor_). They're matched against the maps installed for Traitor that it can be played on, in the order listed; the next map is the one after this map in that list (`server/map_cycle.luau`).
- With two or more maps to go to, everyone votes. When the map's last round is over and its story told, a card takes the middle of the screen for 15 seconds with up to four of the listed maps (never this one): each with its picture, name, and the players it suits. Press 1 to 4, or click one, to vote; again to change. Votes show as they come in. The most votes wins; a tie, or no votes, goes to the one listed first. Bots don't vote. The server counts the votes; a player's game only sends the one they pick (`shared/map_vote.luau`, `client/map_vote.luau`). The maps are sent when the last round starts, so their pictures are loaded before the card shows.

**On Discord**

- Under the game's own "Traitor on Foundry", Discord friends see how the round is going: "Round 3 · 4 alive", "Round 4 is about to start", "Round 4 is over", or "Warming up for the next round" (`client/presence.luau`, with `Session.setPresence`). Alive counts everyone whose body hasn't been found, which every player knows, so it never gives away a death the living haven't seen. Whether Discord shows anything at all is the player's choice, in the game's settings.

**The round's story**

When a round is over, everyone sees a card that tells what just happened:

- **Who won, and why**, and how long the round lasted: "The crew won", "The crew found every traitor · The round lasted 3:12".
- **Who was who**: "Bea and Cy were the traitors. Dee was the inspector."
- **The moments that made it**, in order, each with its time: the first kill ("First blood: Bea shot Alex in the head."), traitors going down, a traitor stopped just in time to save someone, kills on your own side, players who left, and the moment that ended the round. When more happened than fits (six), the ones that matter most are kept.
- **A line or two after**: a close call ("Fay made it with 4 health."), the most kills, a body nobody found.
- **Your own line**, which only you see: how your round ended ("Bea, a traitor, shot you at 0:42.", or "You made it to the end, with 2 kills.").
- The moments come in one at a time, like someone telling it. The server writes them down as they happen and sends the story only once the round is over, when every role is shown anyway, so a cheat reading what its game is sent learns nothing early. Names travel apart from the words, so streamer mode shows "Player 3" here too, and the winners' color follows the colour-blind setting.

**Weapons**

- While a round gets ready, guns and boxes of ammo are put around the map: the licensed tactical weapons when they're installed, and the base rifle, pistol, and shotgun. Maps without `weapon_spot` and `ammo_spot` get guns near the spawn points: 4 for each player and never fewer than 16, with a box of ammo for every two guns, never within 1 m of anyone.
- Look at one and press use to take it; whatever you carried in that slot is left on the ground, with the ammo that was in it, for anyone to take. A gun on the ground has one spare magazine, and an ammo box gives each gun you carry one more. Whoever dies drops their guns where they fall, with whatever ammo was left in them.
- A gun lies on the ground as its still world model (`model` in `Weapons.define`); a gun from another mod whose only model is animated (a rig) can still be carried, but never lies around.
- The crowbar swings once a second for as long as you hold attack, and three hits take a full 100 health. A swing that hits nothing takes a little longer to recover from.

**Roles**

- When play starts, roles are dealt in secret: one traitor for every four players (at least one), an inspector once there are 5 or more players, and everyone else is crew. You see your own role in the middle of the screen and then in the corner. Traitors also see who the other traitors are. The inspector is known to everyone. Nobody's game is ever told anyone else's role until the round is over, when everyone sees who the traitors and the inspector were.
- Traitors see a red "Traitor" over each other, even through walls, and everyone sees "Inspector" over the inspector when they can see them: within 30 m, with nothing in the way, and sent to their game (`player.isOutOfSight` is false). When a traitor dies, the other traitors' games are told, so the marker goes away.
- During a round, nobody's game is sent where other players are unless it could see or hear them (`Players.keepPositionsSecret`), so a cheat can't see through walls; traitors are always sent each other (`player:showPositionTo`). Once you die, the camera follows someone still alive; Space moves on to the next.
- The player's own settings carry through: in a colour-blind mode traitors are orange, crew blue, and the inspector light blue, and found bodies name their role in words; streamer mode shows other players as "Player 3"; toggle talk makes the radio key press-on, press-off; hints off drops the key help; and high contrast makes the cards solid.
- The crew wins when every traitor is dead, or when time runs out. The traitors win when everyone else is dead. Leaving counts as dying.

**Bodies**

- Nobody is told who died. Your game only hears of a death once you could see the body, so not even a cheat can list the dead. A body lies where its player fell; look at it and press use to search it, and everyone is told who it was, their role, and how they died. The inspector also learns how long ago and with what. Found bodies show their name and role above them.
- The scoreboard groups everyone instead of showing kills and deaths: Alive (until someone finds your body), Confirmed dead, and Watching (joined mid-round), with Standing and Ping. Once you're dead you also see Missing: the dead nobody has found yet, which the dead already know. A role shows beside a name only once your game may know it: found bodies, the inspector, your own, your fellow traitors if you're one, and everyone's when the round is over.

**Evidence**

- During a round, what happens leaves marks: blood on the floor where someone was hurt (and a trail of drops while they're badly hurt), a casing where a gun was fired, and a bullet hole where a shot landed on a wall, floor, or thing. Your game is told of a mark, and draws it, only once you could see the spot (close, with nothing in the way), so a cheat can't map every fight.
- Only traitors can clean up, so anyone seen at it is one: look at a casing and press use to pick it up, or look at blood, press use and hold it for 3 seconds to wipe it away. Blood under a body is wiped once the body is moved off it, since use on a body searches it. Blood is a dark splatter lying on the floor (`tools/make_traitor_blood.py` makes the models), shown, like every mark, only to those who saw it.
- Other mods hear `traitor:evidence_added` { id, kind, x, y, z }, `traitor:evidence_removed` { id, kind }, and `traitor:wiping` { player, id, x, y, z } half a second into a wipe, with the id of the blood being wiped (`server/evidence.luau`, `client/evidence.luau`).

**Talking**

- Living players hear each other close by. The dead hear everyone, but only the dead hear them, in voice and in chat. Traitors hold X to talk on their radio, which only other traitors hear, and their team chat (Y) reaches only the traitors. Their role card says so ("Hold X for the radio"), with the key they chose. The radio isn't on B, the fire mode key, so talking never switches your gun to single shots.

**Gear**

- Traitors and the inspector start each round with 2 marks and earn 1 for each player on the other side they kill. Press C to open the shop and spend them. Each piece of gear has a card with a picture, its price, and what it does; gear you can't afford yet stays readable and says how many more marks you need. Click a card to pick it and see how to use it, then click it again or press Buy. Number keys 1 to 9 pick a card and the same number again buys it, Escape closes the shop without opening the pause menu, and on a controller left and right pick, A buys, and B closes.
- The shop stays open, and the server's answer ("You got the decoy. It's on 5.", with the key you've chosen for that slot, or why not, like "You don't have enough marks for the wall charge.") shows at the bottom of the screen. You carry one of each at a time, so the card of gear you already carry says "You have it", and so does its greyed-out Buy button. With hints off, the answer leaves out the key. A bigger text size in the settings makes the cards narrower, so the shop still fits the screen.
- Bought gear goes with your weapons, put away. Nothing is taken out for you, nothing is heard, and nobody else is told, so buying never gives you away. Take it out when you choose: the quiet pistol is with your pistols, on 2, and the rest on 5 (unless you've moved those keys). Once it's in your hands, anyone looking can see it.
- **Quiet pistol** (Traitor, 1 mark): a pistol whose shots are only heard up close.
- **Wall charge** (Traitor, 2 marks): take it out and click a wall or the floor close by to stick it there. It beeps faintly for 20 seconds, then goes off.
- **Decoy** (Traitor, 1 mark): take it out and click to set it down. It fires make-believe gunshots for half a minute.
- **Med kit** (Inspector, 1 mark): take it out and click to set it down; anyone who uses it heals 10 at a time, 100 in all.
- **Tracker dart** (Inspector, 1 mark): a dart gun with two darts. Hit a player and you see where they are for 60 seconds.
- While you hold the wall charge, the decoy, or the med kit, a see-through copy shows where it will go. It slowly fades in and out, with a ring in the highlight color round it (on the floor under the decoy and med kit, facing you round the charge), so it's easy to spot on busy walls and floors. Only you see it. A slim note near the bottom of the screen says what a click does (unless hints are off). If there's nothing close enough to stick the charge to, you keep it and the line says to get closer.
- The wall charge, the decoy, and the med kit are used up when you put them down, and the dart gun once both darts are gone. Gear lies on the ground when its owner dies, like guns, and anyone can take it. Gear belongs to its round: when the round is over, charges, decoys and med kits that were put down are taken away, and a dart stops showing its mark.
- The sounds (the quiet shots, the charge's beep, the med kit's chime) are made for this mod, in `assets/sounds`.

**Standing**

- Everyone starts with a standing of 100, shown on the scoreboard. Hurting your own side lowers it (a quarter of the damage, and 15 more for a kill), and each round you play raises it by 5, up to 100.
- Like TTT's karma, the standing a round starts with is the one in effect all round: it sets how hard you hit (full damage from 90 up, down to half at 0), and it's the number everyone sees on the scoreboard. What you gain or lose during a round counts from the next round on. Until then only you see it, as a tag on your own row ("55 next round"), so a number dropping mid-round can't give away who hurt their own side; when the round ends, everyone's catches up.
- It's remembered by who you are, in Traitor's own SQL table on the server (`data/traitor-sql.sqlite`, table `standing`, one row per player: their account, or their id on that server, and the value). Leaving, a new map, or the server starting again doesn't reset it: someone who comes back, even mid-round, has the standing they left with. Bots aren't kept. The host can read or change it with any SQLite tool, with the server stopped. Change the numbers with `traitor:setup` (`penaltyPerDamage`, `killPenalty`, `roundRecovery`, `fullDamageFrom`, `leastDamageShare`).
- A server can kick players whose standing is below a number when a round ends: `kick_below_standing` in `[mode_settings]` (or `kickBelow` with `traitor:setup`). It's 0 to start with, which never kicks anyone. Bots and whoever hosts the game are never kicked, and everyone is told who was kicked and why. Standing isn't reset by leaving, so someone kicked comes back with what they left with.

**Bots**

- Turn on **Fill the game with bots** in the main menu's Who can play when you start Traitor (it's on with Just me), and pick **How many**, or have a server or a mod post `Messages.post("traitor:setup", { fillWithBots = true, fillTo = 8 })`. That fills the game with bots up to `fillTo` players, people included, as many as the server takes (`most_bots` in server.toml).
- `fillTo` is 8 to start with, which makes a lively round: two traitors, an inspector, and five crew. Three players are already a round, but a thin one: one traitor and two crew, and no inspector. `fillTo` is never fewer than `leastPlayers`. When someone joins, one bot leaves to make room: mid-round only a dead one, so a leaving bot never decides the round; otherwise it goes when the round is over.
- Bots are players to the rest of the mode: they're dealt roles, die, and come back like anyone. Traitor says `fills_with_bots = true` in its `mod.toml`, so menus offer bots, and `server/modules/settings.luau` reads the host's pick with `Session.bots()` (its `skill` and `players` start `botSkill` and `fillTo`); a `traitor:setup` still changes them.
- They play the way a person with common sense does, and they play fair. A bot knows only what a person in its place could know: what it sees in front of it with nothing in the way, what it hears (gunshots, a quiet pistol only up close, explosions, footsteps nearby), what it's told in chat, and what its own role says. It never reads anyone's role, and it aims with a person's reaction time and misses.
- **As a traitor**, a bot blends in at first, then follows someone who's on their own and strikes only when nobody else could see. Anyone turning up makes it wait, and it lets the prey go if the moment never comes. It drags a body lying in plain view out of sight with the carry tool and wipes up the blood it left (not on easy), walks away from bodies, uses its gear where nobody sees, tells the other traitors who it's after, and calls them for help. Accused, it denies it, and sometimes lies.
- **As crew**, a bot keeps track of who it trusts from what it saw and was told, and says what it saw ("Bea killed Cy!"), and grows wary of anyone it sees dragging off a body nobody has searched. It searches bodies, stays with people it trusts, keeps away from suspects, and shoots someone it's sure of or who shoots at it. The inspector bot darts its main suspect, sets down the med kit, and says what a body's clue points to.
- A bot types a line as long as a person would need. `traitor:bot_typing` { player, text } is posted on the server when it starts, and a bot that dies while typing never sends the line.
- `botSkill` sets how well they play: `"easy"`, `"normal"` (the start), or `"hard"`. It changes reaction time, aim, how far and wide they see, how much they look around, and how bold a traitor is. A value that isn't one of the three is ignored, with one line in the log.

## Files

- `server/round.luau`: the round, coming back (on a spot nobody else stands on), and damage outside it. The round, the bodies, and the story go by the game's clock, `Timers.now()`, so the frame rate never changes how long anything takes.
- `server/roles.luau`: dealing roles, telling each player theirs, and showing them all at the end. `server/modules/roles.luau` keeps who is what for the rest of the server.
- `server/wins.luau`: who wins.
- `server/bodies.luau` and `client/bodies.luau`: bodies, searching them, and each player's `traitor:status`.
- `client/scoreboard.luau`: what Base's scoreboard shows: columns, groups, role tags, and the round's clock.
- `server/talk.luau` and `client/radio.luau`: who hears whom, the dead's chat room, and the traitors' radio.
- `server/weapons.luau`: guns lying around, taking them, and dropping them.
- `server/bots.luau`: the bots `fillWithBots` adds, and when each one thinks. How they play is in `server/modules/bot_*.luau`: what the round lets them know (`bot_round`), what each knows (`bot_mind`), seeing and hearing (`bot_senses`, `bot_hearing`), who to trust (`bot_evidence`), chat (`bot_chat`), aiming (`bot_aim`), walking (`bot_moves`), guns and gear (`bot_gear`), fights (`bot_fight`), the crew and the inspector (`bot_crew`, `bot_inspector`), traitors (`bot_traitor`, `bot_witnesses`, `bot_traitor_bodies`, `bot_traitor_clean`, `bot_traitor_gear`, `bot_traitor_talk`), and skill (`bot_skill`). `server/modules/noises.luau` tells their ears what the gear plays.
- `client/markers.luau`: Traitor and Inspector over heads. `client/watching.luau`: following the living once you're dead.
- `server/standing.luau`: standing, the one in effect each round, and how hard low standing lets you hit. `server/modules/standing_store.luau`: keeping it in SQL between matches.
- `server/gear.luau` and `shared/gear.luau`: marks, and checking each purchase. `shared/gear_weapons.luau`: the gear's weapons and tools. `server/gear_tools.luau`: using them, and `server/modules/gear_items.luau`: what each does once used. `shared/gear_placing.luau`: where gear is put down, worked out the same way on the server and in your game. `client/gear_tools.luau`: the see-through copy, its ring, and the note of help while you hold gear.
- `client/gear.luau`: opening the shop, picking, and buying. The shop's parts are in `client/modules`: `gear_window.luau` (the window), `gear_card.luau` (one card), `gear_icons.luau` (the pictures, made of shapes), `gear_paint.luau` (the role tag, prices, and marks), `gear_toast.luau` (the server's answer), `gear_slot_key.luau` (the key that takes gear out), and `gear_words.luau`. `client/tracker.luau` shows where the tracker dart's mark is.
- `client/round.luau`: the phase and time left, at the top of the screen. `client/role.luau`: your role and your fellow traitors. They're painted cards in the game's theme (`client/modules/hud_card.luau`). Words over heads and bodies sit on small pills (`client/modules/world_tag.luau`), and the search prompt is a key and its words on a card under the crosshair (`client/modules/key_prompt.luau`).
- `server/story.luau`: writing the round's moments down and picking the ones to tell. `client/story.luau`: the story card, with who was who, in the game's own card look (`box = "card"`), with labels that wrap.
- `shared/traitor.luau`: the messages from the server. The round's message carries its phase, when it ends, its note, and which round it is.
- `client/presence.luau`: the round on the player's Discord.
- `assets/picture.webp`: the picture menus show for Traitor, taken in the game on Route 9 Motel at night.

## Credits

- The body in `assets/picture.webp` is the open 3D mannequin by GDQuest and contributors (CC-BY 4.0), from the Bodies mod; its `CREDITS.md` has the details.
