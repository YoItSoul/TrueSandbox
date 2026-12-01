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
-- Ranks changed on the admin menu's Ranks page are kept in another
-- file, ranks.toml in this mod's own data folder, in the same
-- [ranks.<name>] form (modules/rank_edits.luau writes it). Ranks
-- come from three places, and the later wins:
--   1. the built-in ranks,
--   2. ranks.toml, which can also remove a built-in rank,
--   3. admin.toml, which the game never writes: a rank there can
--      only be changed there.
--
-- The top rank used to be called "owner". That name still works
-- everywhere a rank name is read, so older files and saved ranks
-- keep working: "owner" in [people], [ranks.owner], ranks given in
-- the game before the rename, and "rank bea owner" typed all mean
-- superadmin.
-- ============================================================

local AccountabilityFile = require("./accountability_file")
local RoleFile = require("./role_file")
local RulesFile = require("./rules_file")
local Shared = require("../../shared/admin")
local LimitLists = require("./limit_lists")
local TrackFile = require("./track_file")

-- Where a rank comes from, for the Ranks page.
export type RankSource = "built in" | "the game" | "admin.toml"

export type Rank = {
    name: string,
    title: string,
    level: number,
    powers: { [string]: boolean },
    longestBanSeconds: number?,
    -- What it gives of each limit, by full name (limit_lists.luau).
    limits: { [string]: number }?,
    source: RankSource,
}

-- What ranks.toml says: ranks made or changed in the game, and
-- built-in ranks removed in the game.
export type Edited = {
    ranks: { [string]: Rank },
    removed: { [string]: boolean },
}

export type Accountability = AccountabilityFile.Accountability

export type Settings = {
    ranks: { [string]: Rank },
    people: { [string]: string },
    roles: { [string]: RoleFile.RoleSpec },
    peopleRoles: { [string]: { string } },
    welcome: string,
    announceActions: boolean,
    decidesPermissions: boolean,
    warnings: RulesFile.WarningRules,
    votes: RulesFile.VoteRules,
    accountability: AccountabilityFile.Accountability,
    tracks: TrackFile.Tracks,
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
    [TOP_RANK] = {
        name = TOP_RANK,
        title = "Superadmin",
        level = 100,
        powers = powerSet(Shared.POWERS),
        source = "built in",
    },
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
            "noclip",
            "god",
            "slay",
            "freeze",
            "cleanup",
            "map",
            "announce",
            "roles",
            "see_log",
        }),
        source = "built in",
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
            "noclip",
            "freeze",
            "cleanup",
            "see_log",
        }),
        longestBanSeconds = Shared.DAY,
        source = "built in",
    },
}

-- Another mod's permission, by its full name: "props:build_big".
local function isOtherModsPermission(power: string): boolean
    return string.match(power, "^[%l%d_]+:[%l%d_]+$") ~= nil
end

local function readPowers(name: string, written: any, found: { string }): { [string]: boolean }
    local powers = {}
    for _, power in written do
        local isOwn = type(power) == "string" and (table.find(Shared.POWERS, power) or power == Shared.SILENT)
        if isOwn or (type(power) == "string" and isOtherModsPermission(power)) then
            powers[power] = true
        else
            local known = table.concat(Shared.POWERS, ", ")
            table.insert(found, `[ranks.{name}] has a power "{power}", which isn't one. Powers: {known}, {Shared.SILENT}, or another mod's permission by its full name, like "props:build_big".`)
        end
    end
    return powers
end

local function readRank(writtenName: string, written: any, found: { string }, source: RankSource): Rank?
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
        source = source,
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
    -- 0 means no longest ban.
    if type(written.longest_ban_hours) == "number" then
        local hours = written.longest_ban_hours
        rank.longestBanSeconds = if hours > 0 then hours * Shared.HOUR else nil
    end
    if written.limits ~= nil then
        rank.limits = LimitLists.read(`[ranks.{writtenName}]`, written.limits, found)
    end
    return rank
end

local function noEdits(): Edited
    return { ranks = {}, removed = {} }
end

-- ranks.toml, as Config.parse read it. Superadmin can't be changed
-- there: it always has every power, so nobody can lock the server
-- out of it.
local function readEdited(values: { [string]: any }, found: { string }): Edited
    local edited = noEdits()
    if type(values.removed) == "table" then
        for _, name in values.removed do
            if type(name) == "string" and BUILT_IN[name] and name ~= TOP_RANK then
                edited.removed[name] = true
            end
        end
    end
    if type(values.ranks) ~= "table" then
        return edited
    end
    for name, written in values.ranks do
        local writtenName = tostring(name)
        if currentName(writtenName) == TOP_RANK then
            table.insert(found, `[ranks.{writtenName}] can't be changed here: superadmin always has every power. Its title can be changed in admin.toml.`)
            continue
        end
        local rank = readRank(writtenName, written, found, "the game")
        if rank then
            edited.ranks[rank.name] = rank
        end
    end
    return edited
end

local function readRanks(values: { [string]: any }, edited: Edited, found: { string }): { [string]: Rank }
    local read = table.clone(BUILT_IN)
    for name in edited.removed do
        read[name] = nil
    end
    for name, rank in edited.ranks do
        read[name] = rank
    end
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
        local rank = readRank(writtenName, written, found, "admin.toml")
        if rank then
            read[rank.name] = rank
        end
    end
    return read
end

-- A [people] line is a rank ("moderator"), or a table with a rank,
-- roles, or both: { rank = "moderator", roles = ["vip"] }.
local function rankWritten(written: any): any
    return if type(written) == "table" then written.rank else written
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
    for account, written in values.people do
        local rank = rankWritten(written)
        local now = if type(rank) == "string" then currentName(rank) else nil
        if now and known[now] then
            people[tostring(account)] = now
        elseif rank ~= nil or type(written) ~= "table" then
            local given = tostring(rank)
            table.insert(found, `[people] gives {account} the rank "{given}", which isn't one. Ranks: {table.concat(names, ", ")}.`)
        end
    end
    return people
end

local function readPeopleRoles(
    values: { [string]: any },
    roles: { [string]: RoleFile.RoleSpec },
    found: { string }
): { [string]: { string } }
    local given: { [string]: { string } } = {}
    if type(values.people) ~= "table" then
        return given
    end
    for account, written in values.people do
        if type(written) == "table" and written.roles ~= nil then
            given[tostring(account)] = RoleFile.readPersonRoles(tostring(account), written.roles, roles, found)
        end
    end
    return given
end

-- silent_ranks in [accountability] gives those ranks the silent
-- power. Each rank is copied first: the built-in ones are shared.
local function giveSilence(ranks: { [string]: Rank }, names: { string }, found: { string })
    for _, writtenName in names do
        local name = currentName(writtenName)
        local rank = ranks[name]
        if not rank then
            table.insert(found, `[accountability] silent_ranks names "{writtenName}", which isn't a rank.`)
            continue
        end
        local silent = table.clone(rank)
        silent.powers = table.clone(rank.powers)
        silent.powers[Shared.SILENT] = true
        ranks[name] = silent
    end
end

-- Everything in admin.toml, with ranks.toml's ranks under its own,
-- and any mistakes added to found.
local function read(values: { [string]: any }, edited: Edited, found: { string }): Settings
    local ranks = readRanks(values, edited, found)
    local roles = RoleFile.readRoles(values, found)
    local accountability = AccountabilityFile.read(values, found)
    giveSilence(ranks, accountability.silentRanks, found)
    local function levelOf(writtenName: string): (string, number?)
        local name = currentName(writtenName)
        local rank = ranks[name]
        return name, if rank then rank.level else nil
    end
    return {
        ranks = ranks,
        people = readPeople(values, ranks, found),
        roles = roles,
        peopleRoles = readPeopleRoles(values, roles, found),
        welcome = if type(values.welcome) == "string" then values.welcome else "",
        announceActions = accountability.announceActions,
        decidesPermissions = values.decide_permissions ~= false,
        warnings = RulesFile.readWarnings(values, found),
        votes = RulesFile.readVotes(values, found),
        accountability = accountability,
        tracks = TrackFile.read(values, levelOf, found),
    }
end

-- The settings when there's no file, or nothing good in it yet.
local function defaults(): Settings
    return {
        ranks = table.clone(BUILT_IN),
        people = {},
        roles = {},
        peopleRoles = {},
        welcome = "",
        announceActions = true,
        decidesPermissions = true,
        warnings = RulesFile.WARNING_DEFAULTS,
        votes = RulesFile.VOTE_DEFAULTS,
        accountability = AccountabilityFile.DEFAULTS,
        tracks = {},
    }
end

return table.freeze({
    read = read,
    readEdited = readEdited,
    noEdits = noEdits,
    builtIn = function(name: string): Rank?
        return BUILT_IN[name]
    end,
    defaults = defaults,
    currentName = currentName,
    HIGHEST_LEVEL = HIGHEST_LEVEL,
    TOP_RANK = TOP_RANK,
})
