# Teams

Splits players into even teams when a game mode asks for them, keeps them even as people join, and turns friendly fire off. Base has no teams until a game mode asks for them; Sandbox never does, so everyone plays together there.

## For modders

- Turn teams on from a game mode:

  ```lua
  Messages.post("teams:setup", { names = { "Blue", "Red" }, friendlyFire = false })
  ```

  This puts everyone on the smallest team, now and as they join, and `teams:off` takes teams away again. Another `teams:setup` changes only what it names; a value that doesn't fit is ignored, and one line in the log names it.
- A player's team is their `team` value, readable by every mod and every player's game. With friendly fire off, teammates' shots do no damage.
- A mode can dress each team with `bodies`, like `bodies = { Blue = { "kinemation_weapons:operator_body" }, Red = { "kinemation_weapons:role_player_body" } }`. Each player and bot gets one of their team's bodies whose mod is loaded.
- Bots ask for a team with `teams:assign_bot { entity }`, and each player put on a team is announced with `teams:assigned { player, team }` (`player` is their `matchId`).
- Once there are teams, the rest of Base follows: players come back at their own team's spawn points, Y talks to your team only, the scoreboard groups players by team, and your team shows small in the top-left corner: its name, with a dot in its color (blue and orange for Blue and Red in a colour-blind mode).

## Files

- `server/teams.luau`: picks teams, friendly fire, and bodies.
- `shared/teams.luau`: the `team` value and each team's color.
- `client/team_badge.luau`: your team in the top-left corner.
