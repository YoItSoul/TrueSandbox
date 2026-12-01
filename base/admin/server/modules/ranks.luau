--!strict

-- ============================================================
-- Admin: who has which rank
-- ============================================================
-- Who has which rank comes from three places, first match wins:
--   1. The host playing on their own game is always a superadmin.
--   2. [people] in admin.toml, by account id. The host edits it,
--      so the game never writes to it (modules/rank_file.luau reads
--      it).
--   3. Ranks given in the game, kept with Storage.
--
-- What each rank is (its title, level, and powers) comes from the
-- built-in ranks, then ranks.toml (ranks changed in the game, see
-- modules/rank_edits.luau), then admin.toml's [ranks].
--
-- Levels stop admins acting on someone equal or above them: a
-- moderator (20) can't kick an admin (50), and two admins can't
-- kick each other. The server window is above everyone.
-- ============================================================

local RankEdits = require("./rank_edits")
local RankFile = require("./rank_file")
local RoleFile = require("./role_file")
local RulesFile = require("./rules_file")
local Template = require("./config_template")
local Told = require("../../shared/told")

export type Rank = RankFile.Rank
export type GivenRank = { rank: string, name: string, by: string, when: string, expires: number? }
export type Ranked = { accountId: string, name: string, rank: Rank, isInFile: boolean, by: string }

local STORAGE_KEY = "ranks"

local settings = RankFile.defaults()
local problems: { string } = {}
local lastProblems = ""

-- admin.toml's last good values, and what ranks.toml says, so a
-- change made in the game is merged in without reading admin.toml.
local fileValues: { [string]: any } = {}
local edited = RankFile.noEdits()
local editProblem: string? = nil

-- Other mods' permissions named in [ranks] are checked from
-- the second reading on (the first person joining), once every
-- mod has loaded and defined its own.
local hasEveryModLoaded = false

-- ============================================================
-- 1. admin.toml
-- ============================================================

-- A rank's powers can name another mod's permission by its full
-- name. One no mod defines is most likely misspelled.
local function noteUnknownPermissions(found: { string })
    local known: { [string]: boolean } = {}
    for _, permission in Permissions.all() do
        known[permission.name] = true
    end
    local unknown: { string } = {}
    for _, rank in settings.ranks do
        for power in rank.powers do
            if string.find(power, ":", 1, true) and not known[power] then
                table.insert(unknown, `[ranks.{rank.name}] gives "{power}", which no mod on this server defines. Check its spelling, and that its mod is on.`)
            end
        end
    end
    table.sort(unknown)
    for _, problem in unknown do
        table.insert(found, problem)
    end
end

-- Reads admin.toml again (making it from the template the first
-- time). A file with a mistake in it keeps the last good ranks, so
-- a typo while the server runs doesn't take everyone's rank away.
local function merge(found: { string })
    settings = RankFile.read(fileValues, edited, found)
    if hasEveryModLoaded then
        noteUnknownPermissions(found)
    end
end

local function readRanksFile(found: { string })
    local read = RankEdits.read()
    editProblem = read.problem
    if read.problem then
        table.insert(found, `{RankEdits.FILE} in the admin mod's data folder: {read.problem} Ranks can't be changed in the game until it's fixed. Fix it and type admin_reload.`)
    else
        edited = read.edited
    end
end

local function reload(): { string }
    local loaded = Config.load(Template)
    local found: { string } = {}
    if loaded.problem then
        table.insert(found, `{loaded.problem} The server keeps the ranks it had. Fix the file and type admin_reload.`)
    elseif loaded.values then
        fileValues = loaded.values :: any
    end
    readRanksFile(found)
    merge(found)
    RoleFile.define(settings.roles, found)
    hasEveryModLoaded = true
    problems = found
    local summary = table.concat(found, "\n")
    if summary ~= lastProblems then
        lastProblems = summary
        for _, problem in found do
            local isRanksFile = string.sub(problem, 1, #RankEdits.FILE) == RankEdits.FILE
            Log.warn(if isRanksFile then problem else `admin.toml: {problem}`)
        end
    end
    return found
end

-- Saves ranks changed in the game to ranks.toml and uses them at
-- once. Gives back why not, or nil once they're saved. The file's
-- own problem is the host's English, as the server window shows it.
local function useEdited(changed: RankFile.Edited): Told.Told?
    if editProblem then
        return Told.make(
            "{file} has a mistake, so ranks can't be changed in the game until it's fixed: {problem}",
            { file = RankEdits.FILE, problem = editProblem }
        )
    end
    local failure = RankEdits.write(changed)
    if failure then
        return Told.make("The ranks couldn't be saved: {problem}", { problem = failure })
    end
    edited = changed
    local found: { string } = {}
    merge(found)
    problems = found
    return nil
end

-- ============================================================
-- 2. Ranks given in the game
-- ============================================================
-- Read from Storage once, then kept here and written back on each
-- change, since ranks are asked about on every command. A rank
-- saved under an old name ("owner") is read as its new one.

local function savedRanks(): { [string]: GivenRank }
    local given: { [string]: GivenRank } = {}
    for account, entry in Storage.get(STORAGE_KEY, {} :: { [any]: any }) do
        if type(account) == "string" and type(entry) == "table" and type(entry.rank) == "string" then
            given[account] = {
                rank = RankFile.currentName(entry.rank),
                name = if type(entry.name) == "string" then entry.name else "",
                by = if type(entry.by) == "string" then entry.by else "",
                when = if type(entry.when) == "string" then entry.when else "",
                expires = if type(entry.expires) == "number" then entry.expires else nil,
            }
        end
    end
    return given
end

local given = savedRanks()

local function saveGiven()
    local saved: { [string]: JsonValue } = {}
    for account, entry in given do
        saved[account] = { rank = entry.rank, name = entry.name, by = entry.by, when = entry.when, expires = entry.expires }
    end
    Storage.set(STORAGE_KEY, saved)
end

-- A rank given in the game for a while ("moderator 30d") ends on
-- the server's clock, even across restarts.
local function hasEnded(entry: GivenRank): boolean
    return entry.expires ~= nil and entry.expires <= os.time()
end

local function currentGiven(accountId: string): GivenRank?
    local entry = given[accountId]
    return if entry and not hasEnded(entry) then entry else nil
end

-- Gives someone a rank in the game ("" takes it away), for good or
-- for seconds. Returns why not, or nil when it's done.
local function give(accountId: string, rank: string, name: string, by: string, seconds: number?): Told.Told?
    if settings.people[accountId] then
        return Told.make("{name}'s rank is set in admin.toml, so it can only be changed there.", { name = name })
    end
    if rank ~= "" and not settings.ranks[rank] then
        return Told.make("There's no rank called \"{rank}\".", { rank = rank })
    end
    given[accountId] = if rank == "" then nil
        else {
            rank = rank,
            name = name,
            by = by,
            when = os.date("!%Y-%m-%d"),
            expires = if seconds then os.time() + seconds else nil,
        }
    saveGiven()
    return nil
end

-- Takes a rank from everyone it was given to in the game (when the
-- rank is removed), and gives back who had it, for undo.
local function takeFromEveryone(rankName: string): { [string]: GivenRank }
    local taken: { [string]: GivenRank } = {}
    for account, entry in given do
        if entry.rank == rankName then
            taken[account] = entry
        end
    end
    for account in taken do
        given[account] = nil
    end
    saveGiven()
    return taken
end

-- Takes away every rank whose time is up, and gives back whose
-- they were, so they can be told.
local function sweep(): { { accountId: string, rank: string } }
    local ended: { { accountId: string, rank: string } } = {}
    for account, entry in given do
        if hasEnded(entry) then
            table.insert(ended, { accountId = account, rank = entry.rank })
        end
    end
    for _, each in ended do
        given[each.accountId] = nil
    end
    if #ended > 0 then
        saveGiven()
    end
    return ended
end

-- Gives ranks back exactly as they were, for undo.
local function giveBack(entries: { [string]: GivenRank })
    for account, entry in entries do
        given[account] = entry
    end
    saveGiven()
end

-- ============================================================
-- 3. Asking about a player
-- ============================================================

local function rankOf(player: ServerPlayer): Rank?
    if player.isHost then
        return settings.ranks[RankFile.TOP_RANK]
    end
    local account = player.accountId
    if not account then
        return nil
    end
    local inGame = currentGiven(account)
    local named = settings.people[account] or (if inGame then inGame.rank else nil)
    return if named then settings.ranks[named] else nil
end

-- The server window has no player: it outranks everyone.
local function levelOf(player: ServerPlayer?): number
    if not player then
        return RankFile.HIGHEST_LEVEL
    end
    local rank = rankOf(player)
    return if rank then rank.level else 0
end

-- Powers are this mod's permissions ("kick" is "admin:kick"),
-- so whichever mod decides permissions decides them too: this
-- one (modules/permission_answers.luau), or another.
local function has(player: ServerPlayer?, power: string): boolean
    if not player then
        return true
    end
    return Permissions.has(player, power)
end

local function outranks(actor: ServerPlayer?, target: ServerPlayer): boolean
    return levelOf(actor) > levelOf(target)
end

-- Where a player's rank comes from, for the players list, or ""
-- for no rank.
local function sourceOf(player: ServerPlayer): Told.Said
    local account = player.accountId or ""
    if player.isHost then
        return Told.make("the host")
    elseif settings.people[account] then
        return "admin.toml"
    elseif currentGiven(account) then
        local entry = given[account]
        if entry.expires then
            return Told.make("given in the game by {by} until {date}", { by = entry.by, date = os.date("!%Y-%m-%d", entry.expires) })
        end
        return Told.make("given in the game by {by}", { by = entry.by })
    end
    return ""
end

-- ============================================================
-- 4. Everyone with a rank, here or not
-- ============================================================
-- For the menu's Ranks page. People in admin.toml have no name in
-- the file (only a comment the game can't read), so they're shown
-- by name while they're here and by id while they're not.

local function rankOfAccount(accountId: string): Rank?
    local inGame = currentGiven(accountId)
    local named = settings.people[accountId] or (if inGame then inGame.rank else nil)
    return if named then settings.ranks[named] else nil
end

local function everyoneRanked(namesHere: { [string]: string }): { Ranked }
    local list: { Ranked } = {}
    for account, rankName in settings.people do
        local rank = settings.ranks[rankName]
        if rank then
            local name = namesHere[account] or account
            table.insert(list, { accountId = account, name = name, rank = rank, isInFile = true, by = "" })
        end
    end
    for account, entry in given do
        local rank = settings.ranks[entry.rank]
        if rank and not settings.people[account] and not hasEnded(entry) then
            local name = namesHere[account] or entry.name
            table.insert(list, { accountId = account, name = name, rank = rank, isInFile = false, by = entry.by })
        end
    end
    table.sort(list, function(first: Ranked, second: Ranked)
        if first.rank.level ~= second.rank.level then
            return first.rank.level > second.rank.level
        end
        return first.name < second.name
    end)
    return list
end

-- Who has a rank: the accounts admin.toml's [people] give it to,
-- and those it was given to in the game.
local function holders(rankName: string): ({ string }, { string })
    local inFile: { string } = {}
    local inGame: { string } = {}
    for account, named in settings.people do
        if named == rankName then
            table.insert(inFile, account)
        end
    end
    for account, entry in given do
        if entry.rank == rankName and not settings.people[account] then
            table.insert(inGame, account)
        end
    end
    return inFile, inGame
end

local function sorted(): { Rank }
    local list: { Rank } = {}
    for _, rank in settings.ranks do
        table.insert(list, rank)
    end
    table.sort(list, function(first: Rank, second: Rank)
        return first.level > second.level
    end)
    return list
end

-- Everything admin.toml and ranks.toml say about who has which
-- rank and what each rank may do, as one text: when it's the same
-- after reading them again, nobody's rank changed.
local function fingerprint(): string
    local lines: { string } = { tostring(settings.decidesPermissions) }
    for account, rankName in settings.people do
        table.insert(lines, `{account}={rankName}`)
    end
    for account, roles in settings.peopleRoles do
        table.insert(lines, `{account}+{table.concat(roles, ",")}`)
    end
    for name, role in settings.roles do
        local gives = `{table.concat(role.permissions, ",")}-{table.concat(role.deny, ",")}`
        table.insert(lines, `role {name}|{role.title}|{role.color or ""}|{role.badge or ""}|{role.public}|{gives}`)
    end
    for name, rank in settings.ranks do
        local powers: { string } = {}
        for power, isGiven in rank.powers do
            if isGiven then
                table.insert(powers, power)
            end
        end
        table.sort(powers)
        table.insert(lines, `{name}|{rank.title}|{rank.level}|{table.concat(powers, ",")}`)
    end
    table.sort(lines)
    return table.concat(lines, "\n")
end

return table.freeze({
    reload = reload,
    fingerprint = fingerprint,
    useEdited = useEdited,
    edited = function(): RankFile.Edited
        return edited
    end,
    give = give,
    sweep = sweep,
    takeFromEveryone = takeFromEveryone,
    giveBack = giveBack,
    rankOf = rankOf,
    levelOf = levelOf,
    has = has,
    outranks = outranks,
    sourceOf = sourceOf,
    sorted = sorted,
    named = function(name: string): Rank?
        return settings.ranks[RankFile.currentName(name)]
    end,
    welcome = function(): string
        return settings.welcome
    end,
    announcesActions = function(): boolean
        return settings.announceActions
    end,
    decidesPermissions = function(): boolean
        return settings.decidesPermissions
    end,
    problems = function(): { string }
        return problems
    end,
    warningRules = function(): RulesFile.WarningRules
        return settings.warnings
    end,
    voteRules = function(): RulesFile.VoteRules
        return settings.votes
    end,
    tracks = function(): { [string]: { string } }
        return settings.tracks
    end,
    accountability = function(): RankFile.Accountability
        return settings.accountability
    end,
    rankOfAccount = rankOfAccount,
    everyoneRanked = everyoneRanked,
    givenTo = currentGiven,
    fileRolesOf = function(accountId: string): { string }
        return settings.peopleRoles[accountId] or {}
    end,
    fileRoles = function(): { [string]: RoleFile.RoleSpec }
        return settings.roles
    end,
    isInFile = function(accountId: string): boolean
        return settings.people[accountId] ~= nil
    end,
    holders = holders,
})
