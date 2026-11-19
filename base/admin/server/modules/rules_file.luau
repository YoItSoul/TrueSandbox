--!strict

-- ============================================================
-- Admin: reading [warnings] and [votes] in admin.toml
-- ============================================================
-- Two small tables of numbers and switches. Each value is checked
-- and kept within sensible bounds, and anything wrong becomes a
-- sentence for the server window and the menu's Server page, like
-- the rest of admin.toml (modules/rank_file.luau).
--
-- The defaults come from what other games settled on after years
-- of abuse (docs/design/admin.md has the sources):
--   * a vote kick needs 60% of everyone who could vote, not 60% of
--     those who bothered to (TF2, ULX and SourceMod all use 0.6),
--     and at least 3 yes votes, on a server of 4 or more;
--   * players vote only after 2 minutes on the server, so a crowd
--     joining just to vote someone out can't (TF2 added this after
--     bots did exactly that);
--   * a kick by vote keeps them out 20 minutes (TF2's length);
--   * whoever starts a vote waits 5 minutes before starting another,
--     and a vote that failed against someone can't be started
--     against them again for 5 minutes;
--   * map votes open 10 minutes into a match and pass with half
--     (ULX's defaults).
-- ============================================================

export type WarningRules = {
    read kickAt: number,
    read banAt: number,
    read banHours: number,
    read forgetDays: number,
}

export type VoteRules = {
    read kick: boolean,
    read map: boolean,
    read onlyWithoutAdmins: boolean,
    read fewestPlayers: number,
    read kickShare: number,
    read mapShare: number,
    read kickBanMinutes: number,
    read voteSeconds: number,
    read cooldownMinutes: number,
    read voterMinutes: number,
    read mapAfterMinutes: number,
}

type Bounds = { key: string, field: string, low: number, high: number }

local WARNING_DEFAULTS: WarningRules = table.freeze({
    kickAt = 0,
    banAt = 0,
    banHours = 24,
    forgetDays = 7,
} :: WarningRules)

local VOTE_DEFAULTS: VoteRules = table.freeze({
    kick = true,
    map = true,
    onlyWithoutAdmins = true,
    fewestPlayers = 4,
    kickShare = 0.6,
    mapShare = 0.5,
    kickBanMinutes = 20,
    voteSeconds = 30,
    cooldownMinutes = 5,
    voterMinutes = 2,
    mapAfterMinutes = 10,
} :: VoteRules)

local WARNING_NUMBERS: { Bounds } = table.freeze({
    { key = "kick_at", field = "kickAt", low = 0, high = 100 },
    { key = "ban_at", field = "banAt", low = 0, high = 100 },
    { key = "ban_hours", field = "banHours", low = 1, high = 24 * 365 },
    { key = "forget_after_days", field = "forgetDays", low = 0, high = 3650 },
} :: { Bounds })

-- A share below half would let fewer than half the players decide.
local VOTE_NUMBERS: { Bounds } = table.freeze({
    { key = "min_players", field = "fewestPlayers", low = 2, high = 1000 },
    { key = "kick_share", field = "kickShare", low = 0.5, high = 1 },
    { key = "map_share", field = "mapShare", low = 0.5, high = 1 },
    { key = "kick_ban_minutes", field = "kickBanMinutes", low = 0, high = 7 * 24 * 60 },
    { key = "vote_seconds", field = "voteSeconds", low = 10, high = 120 },
    { key = "cooldown_minutes", field = "cooldownMinutes", low = 0, high = 24 * 60 },
    { key = "voter_minutes", field = "voterMinutes", low = 0, high = 24 * 60 },
    { key = "map_after_minutes", field = "mapAfterMinutes", low = 0, high = 24 * 60 },
} :: { Bounds })

local VOTE_SWITCHES = table.freeze({
    kick = "kick",
    map = "map",
    only_without_admins = "onlyWithoutAdmins",
} :: { [string]: string })

local function readNumbers(section: string, written: any, read: any, bounds: { Bounds }, found: { string })
    for _, bound in bounds do
        local value = written[bound.key]
        if value == nil then
            continue
        elseif type(value) ~= "number" then
            local example = `{bound.key} = {read[bound.field]}`
            table.insert(found, `[{section}] {bound.key} should be a number, like {example}.`)
        elseif value < bound.low or value > bound.high then
            local kept = math.clamp(value, bound.low, bound.high)
            local range = `{bound.low} to {bound.high}`
            table.insert(found, `[{section}] {bound.key} = {value} is out of range, so it's {kept} ({range}).`)
            read[bound.field] = kept
        else
            read[bound.field] = value
        end
    end
end

local function tableIn(values: { [string]: any }, name: string, found: { string }): any?
    local written = values[name]
    if written ~= nil and type(written) ~= "table" then
        table.insert(found, `[{name}] should be a table: a line [{name}], then its settings under it.`)
        return nil
    end
    return written
end

local function readWarnings(values: { [string]: any }, found: { string }): WarningRules
    local read: any = table.clone(WARNING_DEFAULTS)
    local written = tableIn(values, "warnings", found)
    if written then
        readNumbers("warnings", written, read, WARNING_NUMBERS, found)
    end
    return read
end

local function readVotes(values: { [string]: any }, found: { string }): VoteRules
    local read: any = table.clone(VOTE_DEFAULTS)
    local written = tableIn(values, "votes", found)
    if not written then
        return read
    end
    for key, field in VOTE_SWITCHES do
        local value = written[key]
        if type(value) == "boolean" then
            read[field] = value
        elseif value ~= nil then
            table.insert(found, `[votes] {key} should be true or false.`)
        end
    end
    readNumbers("votes", written, read, VOTE_NUMBERS, found)
    return read
end

return table.freeze({
    readWarnings = readWarnings,
    readVotes = readVotes,
    WARNING_DEFAULTS = WARNING_DEFAULTS,
    VOTE_DEFAULTS = VOTE_DEFAULTS,
})
