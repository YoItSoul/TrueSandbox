--!strict

-- ============================================================
-- Traitor: the next-map vote's messages
-- ============================================================
-- server/map_cycle.luau runs the vote; client/map_vote.luau shows it.
-- The maps are sent when a map's last round starts, so each player's
-- game has their pictures loaded before the card can show; the vote
-- opens once that round's story has been told.
-- ============================================================

-- To everyone, when a map's last round starts: the maps the vote will
-- offer, in order (ids, names, pictures as mod paths or "", and the
-- players each suits, like "6–16 players" or "").
local Maps: NetDescriptor<{ ids: { string }, names: { string }, pictures: { string }, players: { string } }> =
    Net.define("traitor_vote_maps", {
        ids = "{string}",
        names = "{string}",
        pictures = "{string}",
        players = "{string}",
    })

-- To everyone: the vote is open until endsAt (the game's clock), after
-- the given number of rounds on the map named.
local Open: NetDescriptor<{ endsAt: number, rounds: number, mapName: string }> =
    Net.define("traitor_vote_open", { endsAt = "number", rounds = "number", mapName = "string" })

-- To everyone, whenever a vote comes in: the votes for each map, in
-- the order of Maps, how many voted, and how many can.
local Tally: NetDescriptor<{ counts: { number }, voted: number, players: number }> =
    Net.define("traitor_vote_tally", { counts = "{number}", voted = "number", players = "number" })

-- From a player's game: the map they vote for, by its place in Maps.
local Cast: NetDescriptor<{ choice: number }> = Net.define("traitor_vote_cast", { choice = "number" })

-- To everyone when the vote is over: the map that won, by its place.
local Won: NetDescriptor<{ choice: number }> = Net.define("traitor_vote_won", { choice = "number" })

return table.freeze({
    Maps = Maps,
    Open = Open,
    Tally = Tally,
    Cast = Cast,
    Won = Won,
    SECONDS = 15,
    MOST_MAPS = 4,
})
