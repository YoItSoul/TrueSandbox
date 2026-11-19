--!strict

-- ============================================================
-- Admin: reading admin.toml
-- ============================================================
-- Turns what the host wrote into ranks and people. Everything is
-- checked, and each mistake becomes a plain sentence ("[people]
-- gives key:... the rank "mod", which isn't one. Ranks: ..."), so
-- nobody has to guess why a rank didn't work. The sentences are
-- logged and shown on the admin menu's Server page.
--
-- A rank is a name, a title shown on the scoreboard, a level, and
-- a set of powers. Three are built in; [ranks.<name>] in the file
-- changes one or adds one, starting from the built-in rank of that
-- name if there is one.
--
-- The top rank used to be called "owner". That name still works
-- everywhere a rank name is read, so older files and saved ranks
-- keep working: "owner" in [people], [ranks.owner], ranks given in
-- the game before the rename, and "rank bea owner" typed all mean
-- superadmin.
-- ============================================================

local RulesFile = require("./rules_file")
local Shared = require("../../shared/admin")

export type Rank = {
    name: string,
    title: string,
    level: number,
    powers: { [string]: boolean },
    longestBanSeconds: number?,
}

export type Settings = {
    ranks: { [string]: Rank },
    people: { [string]: string },
    welcome: string,
    announceActions: boolean,
    decidesPermissions: boolean,
    warnings: RulesFile.WarningRules,
    votes: RulesFile.VoteRules,
}

-- Higher than any rank: the server window's level.
local HIGHEST_LEVEL = 1000

-- The rank with every power. The host always has it.
local TOP_RANK = "superadmin"

-- Old rank names, and the rank each one means now.
local OLD_NAMES = table.freeze({ owner = TOP_RANK } :: { [string]: string })

-- What a rank name someone wrote means now.
local function currentName(name: string): string
    return OLD_NAMES[name] or name
end

local function powerSet(names: { string }): { [string]: boolean }
    local set = {}
    for _, name in names do
        set[name] = true
    end
    return set
end

local BUILT_IN: { [string]: Rank } = {
    [TOP_RANK] = { name = TOP_RANK, title = "Superadmin", level = 100, powers = powerSet(Shared.POWERS) },
    admin = {
        name = "admin",
        title = "Admin",
        level = 50,
        powers = powerSet({
            "kick",
            "warn",
            "ban",
            "unban",
            "mute",
            "spectate",
            "teleport",
            "freeze",
            "cleanup",
            "map",
            "announce",
            "see_log",
        }),
    },
    moderator = {
        name = "moderator",
        title = "Moderator",
        level = 20,
        powers = powerSet({
            "kick",
            "warn",
            "ban",
            "mute",
            "spectate",
            "teleport",
            "freeze",
            "cleanup",
            "see_log",
        }),
        longestBanSeconds = Shared.DAY,
    },
}

-- Another mod's permission, by its full name: "props:build_big".
local function isOtherModsPermission(power: string): boolean
    return string.match(power, "^[%l%d_]+:[%l%d_]+$") ~= nil
end

local function readPowers(name: string, written: any, found: { string }): { [string]: boolean }
    local powers = {}
    for _, power in written do
        if type(power) == "string" and (table.find(Shared.POWERS, power) or isOtherModsPermission(power)) then
            powers[power] = true
        else
            local known = table.concat(Shared.POWERS, ", ")
            table.insert(found, `[ranks.{name}] has a power "{power}", which isn't one. Powers: {known}, or another mod's permission by its full name, like "props:build_big".`)
        end
    end
    return powers
end

local function readRank(writtenName: string, written: any, found: { string }): Rank?
    if type(written) ~= "table" then
        table.insert(found, `[ranks.{writtenName}] should be a table, like [ranks.{writtenName}] then powers = ["kick"].`)
        return nil
    end
    local name = currentName(writtenName)
    local base = BUILT_IN[name]
    local rank: Rank = {
        name = name,
        title = if base then base.title else name,
        level = if base then base.level else 1,
        powers = if base then table.clone(base.powers) else {},
        longestBanSeconds = if base then base.longestBanSeconds else nil,
    }
    if type(written.title) == "string" then
        rank.title = written.title
    end
    if type(written.level) == "number" then
        rank.level = math.clamp(written.level, 1, HIGHEST_LEVEL - 1)
    end
    if type(written.powers) == "table" then
        rank.powers = readPowers(writtenName, written.powers, found)
    end
    if type(written.longest_ban_hours) == "number" and written.longest_ban_hours > 0 then
        rank.longestBanSeconds = written.longest_ban_hours * Shared.HOUR
    end
    return rank
end

local function readRanks(values: { [string]: any }, found: { string }): { [string]: Rank }
    local read = table.clone(BUILT_IN)
    if type(values.ranks) ~= "table" then
        return read
    end
    for name, written in values.ranks do
        local writtenName = tostring(name)
        local now = currentName(writtenName)
        if now ~= writtenName and values.ranks[now] ~= nil then
            table.insert(found, `[ranks.{writtenName}] and [ranks.{now}] are the same rank. Only [ranks.{now}] counts.`)
            continue
        end
        local rank = readRank(writtenName, written, found)
        if rank then
            read[rank.name] = rank
        end
    end
    return read
end

local function readPeople(
    values: { [string]: any },
    known: { [string]: Rank },
    found: { string }
): { [string]: string }
    local people: { [string]: string } = {}
    if type(values.people) ~= "table" then
        return people
    end
    local names = {}
    for name in known do
        table.insert(names, name)
    end
    table.sort(names)
    for account, rank in values.people do
        local now = if type(rank) == "string" then currentName(rank) else nil
        if not now or not known[now] then
            local given = tostring(rank)
            table.insert(found, `[people] gives {account} the rank "{given}", which isn't one. Ranks: {table.concat(names, ", ")}.`)
        else
            people[tostring(account)] = now
        end
    end
    return people
end

-- Everything in the file, with any mistakes added to found.
local function read(values: { [string]: any }, found: { string }): Settings
    local ranks = readRanks(values, found)
    return {
        ranks = ranks,
        people = readPeople(values, ranks, found),
        welcome = if type(values.welcome) == "string" then values.welcome else "",
        announceActions = values.announce_actions ~= false,
        decidesPermissions = values.decide_permissions ~= false,
        warnings = RulesFile.readWarnings(values, found),
        votes = RulesFile.readVotes(values, found),
    }
end

-- The settings when there's no file, or nothing good in it yet.
local function defaults(): Settings
    return {
        ranks = table.clone(BUILT_IN),
        people = {},
        welcome = "",
        announceActions = true,
        decidesPermissions = true,
        warnings = RulesFile.WARNING_DEFAULTS,
        votes = RulesFile.VOTE_DEFAULTS,
    }
end

return table.freeze({
    read = read,
    defaults = defaults,
    currentName = currentName,
    HIGHEST_LEVEL = HIGHEST_LEVEL,
    TOP_RANK = TOP_RANK,
})
