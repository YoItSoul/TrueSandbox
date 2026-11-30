--!strict

-- ============================================================
-- Admin: reading [accountability] in admin.toml
-- ============================================================
-- How open this server is about its staff. Everything starts
-- open, so a host who never touches it gets a server where:
--   * every player can read the whole admin log (public_log),
--   * everyone sees staff noclip and god (staff_powers_shown),
--   * kicks, bans, and mutes are said in chat (announce_actions),
--   * noclip, god, teleports, slay, freeze, clean-up, watching,
--     and map changes need staff to go on duty first, which is
--     announced (duty_required),
--   * staff playing in a round can't use those either; kick, ban,
--     and mute always work (powers_while_playing = false),
--   * nobody can act silently (silent_ranks = []).
--
-- A host can change any of them. Each one turned away from open
-- becomes a plain line for players (rulesOff), which the admin log's
-- page shows at the top, so a server that hides its staff says so.
--
-- Old files have no [accountability]. The top-level
-- announce_actions they may have still counts.
-- ============================================================

export type LogReaders = "everyone" | "staff" | "owner"

export type Accountability = {
    read publicLog: LogReaders,
    read staffPowersShown: boolean,
    read announceActions: boolean,
    read dutyRequired: boolean,
    read powersWhilePlaying: boolean,
    read silentRanks: { string },
    read webhook: boolean,
}

local DEFAULTS: Accountability = table.freeze({
    publicLog = "everyone",
    staffPowersShown = true,
    announceActions = true,
    dutyRequired = true,
    powersWhilePlaying = false,
    silentRanks = {},
    webhook = false,
} :: Accountability)

local READERS: { LogReaders } = table.freeze({ "everyone", "staff", "owner" } :: { LogReaders })

local SWITCHES = table.freeze({
    staff_powers_shown = "staffPowersShown",
    announce_actions = "announceActions",
    duty_required = "dutyRequired",
    powers_while_playing = "powersWhilePlaying",
    webhook = "webhook",
} :: { [string]: string })

local function readSwitches(written: any, read: any, found: { string })
    if written.show_staff_powers ~= nil then
        table.insert(found, "[accountability] show_staff_powers is now staff_powers_shown.")
    end
    for key, field in SWITCHES do
        local value = written[key]
        if type(value) == "boolean" then
            read[field] = value
        elseif value ~= nil then
            table.insert(found, `[accountability] {key} should be true or false.`)
        end
    end
end

local function readReaders(written: any, read: any, found: { string })
    local value = written.public_log
    if value == nil then
        return
    elseif type(value) == "string" and table.find(READERS, value :: LogReaders) then
        read.publicLog = value
    else
        table.insert(found, `[accountability] public_log should be "everyone", "staff", or "owner", not {tostring(value)}.`)
    end
end

local function readSilentRanks(written: any, read: any, found: { string })
    local value = written.silent_ranks
    if value == nil then
        return
    elseif type(value) ~= "table" then
        table.insert(found, `[accountability] silent_ranks should be a list of ranks, like ["admin"], or [] for nobody.`)
        return
    end
    local ranks: { string } = {}
    for _, rank in value do
        if type(rank) == "string" then
            table.insert(ranks, rank)
        end
    end
    read.silentRanks = ranks
end

-- values is everything admin.toml says; the old top-level
-- announce_actions is the fallback for [accountability]'s own.
local function read(values: { [string]: any }, found: { string }): Accountability
    local readNow: any = table.clone(DEFAULTS)
    readNow.announceActions = values.announce_actions ~= false
    local written = values.accountability
    if written == nil then
        return readNow
    elseif type(written) ~= "table" then
        table.insert(found, "[accountability] should be a table: a line [accountability], then its settings under it.")
        return readNow
    end
    readSwitches(written, readNow, found)
    readReaders(written, readNow, found)
    readSilentRanks(written, readNow, found)
    return readNow
end

-- What this server has turned away from open, one line for players
-- each. silentTitles are the titles of the ranks that may act
-- silently.
local function rulesOff(rules: Accountability, silentTitles: { string }): { string }
    local lines: { string } = {}
    if rules.publicLog == "staff" then
        table.insert(lines, "Only staff can read this log here.")
    elseif rules.publicLog == "owner" then
        table.insert(lines, "Only the owner can read this log here.")
    end
    if not rules.staffPowersShown then
        table.insert(lines, "Staff noclip and god aren't shown to players.")
    end
    if not rules.announceActions then
        table.insert(lines, "Kicks, bans, and mutes aren't said in chat. They're still in this log.")
    end
    if not rules.dutyRequired then
        table.insert(lines, "Staff use noclip, god, teleports, and slay without going on duty.")
    end
    if rules.powersWhilePlaying then
        table.insert(lines, "Staff can use their powers in a round they're playing.")
    end
    if #silentTitles > 0 then
        table.insert(lines, `{table.concat(silentTitles, ", ")} can act without saying so in chat. It's still in this log, marked (silent).`)
    end
    return lines
end

return table.freeze({ read = read, rulesOff = rulesOff, DEFAULTS = DEFAULTS })
