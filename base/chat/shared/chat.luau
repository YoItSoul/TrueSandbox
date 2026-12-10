--!strict

-- ============================================================
-- Chat: what both sides share
-- ============================================================
-- Your game only ever sends what you typed. The server checks it,
-- stars out filtered words (Text.censor), and sends the line to
-- everyone, so everyone sees the same thing.
-- ============================================================

local MOST_CHARACTERS = 200

-- What you typed, on its way to the server. toTeam sends it to
-- your team only (Y), when there are teams.
local Say: NetDescriptor<{ text: string, toTeam: boolean }> = Net.define("chat_say", {
    text = "string",
    toTeam = "boolean",
})

-- A line for someone's chat. `matchId` is "" for lines from the game
-- or a mod rather than a player, `team` is the team it was said to,
-- or "" when everyone heard it, and `room` is the room it was said in
-- (like "dead"), or "" for the room everyone is in.
local Line: NetDescriptor<{ name: string, matchId: string, text: string, team: string, room: string }> = Net.define("chat_line", {
    name = "string",
    matchId = "string",
    text = "string",
    team = "string",
    room = "string",
})

return table.freeze({
    MOST_CHARACTERS = MOST_CHARACTERS,
    Say = Say,
    Line = Line,
})
