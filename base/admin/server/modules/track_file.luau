--!strict

-- ============================================================
-- Admin: reading [tracks] in admin.toml
-- ============================================================
-- A track is a ladder of ranks, lowest first, that promote and
-- demote move someone along:
--
--   [tracks.staff]
--   ranks = ["helper", "moderator", "admin"]
--
-- "promote bea staff" makes a helper a moderator, and someone with
-- no rank a helper; "demote bea staff" goes the other way, and
-- takes the rank away from a helper. Each rank should be higher
-- than the one before it, or the ladder goes down as it climbs.
-- ============================================================

export type Tracks = { [string]: { string } }

-- How a rank written in the file is named now ("owner" is
-- "superadmin"), and its level, or nil when there's no such rank.
type RankLevel = (writtenName: string) -> (string, number?)

local function readRanks(trackName: string, written: any, levelOf: RankLevel, found: { string }): { string }?
    if type(written) ~= "table" or type(written.ranks) ~= "table" or #written.ranks == 0 then
        table.insert(found, `[tracks.{trackName}] needs its ranks, lowest first, like ranks = ["helper", "moderator", "admin"].`)
        return nil
    end
    local ranks: { string } = {}
    local lastLevel = -math.huge
    for _, writtenName in written.ranks do
        local name, level = levelOf(tostring(writtenName))
        if not level then
            table.insert(found, `[tracks.{trackName}] names "{tostring(writtenName)}", which isn't a rank.`)
            return nil
        elseif level <= lastLevel then
            table.insert(found, `[tracks.{trackName}] goes from {ranks[#ranks]} down to {name}. List its ranks lowest first, each higher than the one before.`)
            return nil
        end
        lastLevel = level
        table.insert(ranks, name)
    end
    return ranks
end

-- The tracks admin.toml has, leaving out any with a mistake (which
-- goes in found).
local function read(values: { [string]: any }, levelOf: RankLevel, found: { string }): Tracks
    local tracks: Tracks = {}
    local written = values.tracks
    if written == nil then
        return tracks
    elseif type(written) ~= "table" then
        table.insert(found, "[tracks] should be tables: a line [tracks.staff], then ranks = [...] under it.")
        return tracks
    end
    for name, track in written do
        local ranks = readRanks(tostring(name), track, levelOf, found)
        if ranks then
            tracks[string.lower(tostring(name))] = ranks
        end
    end
    return tracks
end

return table.freeze({ read = read })
