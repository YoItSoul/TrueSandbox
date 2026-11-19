# Teams

Base has no teams until a game mode asks for them. Sandbox never does, so everyone plays together there.

```lua
Messages.post("teams:setup", { names = { "Blue", "Red" }, friendlyFire = false })
```

puts everyone on the smallest team, now and as they join, and `teams:off` takes teams away again. Another `teams:setup` changes only what it names; a value that doesn't fit is ignored, and one line in the log names it. A player's team is their `team` value, readable by every mod and every player's game. With friendly fire off, teammates' shots do no damage.

Once there are teams, the rest of Base follows: players come back at their own team's spawn points, Y talks to your team only, the scoreboard groups players by team, and your team shows small in the top-left corner: its name, with a dot in its color (blue and orange for Blue and Red in a colour-blind mode).

A mode can dress each team with `bodies`, like `bodies = { Blue = { "kinemation_weapons:operator_body" }, Red = { "kinemation_weapons:role_player_body" } }`. Each player and bot gets one of their team's bodies whose mod is loaded.
