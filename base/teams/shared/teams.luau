--!strict

-- ============================================================
-- Teams: what both sides share
-- ============================================================
-- A player's team is their "team" value, which every mod and
-- every player's game can read. Nobody has one until a game mode
-- asks for teams.
-- ============================================================

local TEAM = "team"

-- How each usual team is drawn: the badge, the scoreboard, team
-- chat. A team not listed here is drawn white.
local COLORS: { [string]: Color } = {
    Blue = Color.new(0.4, 0.62, 1),
    Red = Color.new(1, 0.42, 0.38),
    Green = Color.new(0.45, 0.85, 0.5),
    Yellow = Color.new(1, 0.84, 0.35),
}
table.freeze(COLORS)

local function colorOf(team: string?): Color
    return if team and COLORS[team] then COLORS[team] else Color.new(1, 1, 1)
end

local function teamOf(player: Player): string?
    local team = player:getValue(TEAM)
    return if type(team) == "string" then team else nil
end

return table.freeze({
    TEAM = TEAM,
    COLORS = COLORS,
    colorOf = colorOf,
    teamOf = teamOf,
})
