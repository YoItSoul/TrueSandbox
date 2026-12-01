--!strict

-- ============================================================
-- Admin: keeping roles across joins and restarts
-- ============================================================
-- The engine holds each player's roles while they're on
-- (Roles.grant, player.roles), ends them on time, and sends public
-- ones to every player's game. This mod keeps them for good:
--
--   from admin.toml   given again whenever someone joins or the
--                     file is read again, and taken back once the
--                     file stops giving them
--   from the game or  saved by account (Storage) whenever they
--   another mod       change, and given back when the player joins,
--                     with the same end time, so 30 days of VIP from
--                     a store mod is 30 days however often they play
--
-- When a role's time is up the engine takes it away, and this mod
-- tells the player ("Your VIP role has ended."), even if it ended
-- while they were away.
-- ============================================================

local Ranks = require("./ranks")
local Told = require("../../shared/told")

local STORAGE_KEY = "roles"
local FROM_FILE = "file"

type Kept = { role: string, expires: number?, by: string, source: string }

local function readKept(): { [string]: { Kept } }
    local kept: { [string]: { Kept } } = {}
    for account, list in Storage.get(STORAGE_KEY, {} :: { [any]: any }) do
        if type(account) ~= "string" or type(list) ~= "table" then
            continue
        end
        local each: { Kept } = {}
        for _, entry in list do
            if type(entry) == "table" and type(entry.role) == "string" then
                table.insert(each, {
                    role = entry.role,
                    expires = if type(entry.expires) == "number" then entry.expires else nil,
                    by = if type(entry.by) == "string" then entry.by else "",
                    source = if type(entry.source) == "string" then entry.source else "game",
                })
            end
        end
        kept[account] = each
    end
    return kept
end

local kept = readKept()

local function save()
    local saved: { [string]: JsonValue } = {}
    for account, list in kept do
        local each: { JsonValue } = {}
        for _, entry in list do
            local written: { [string]: JsonValue } =
                { role = entry.role, by = entry.by, source = entry.source }
            if entry.expires then
                written.expires = entry.expires
            end
            table.insert(each, written)
        end
        if #each > 0 then
            saved[account] = each
        end
    end
    Storage.set(STORAGE_KEY, saved)
end

local function titleOf(role: string): string
    local found = Roles.get(role)
    return if found then found.title else role
end

-- A line in the player's chat, which their game translates. This is
-- Telling.tellLine, done here because telling.luau needs this file.
local function tell(player: ServerPlayer, said: Told.Told)
    Net.sendTo(Told.Said, player, { told = Json.encode(said :: any), silent = false, isResult = false })
    Messages.post("admin:said", {
        to = player.matchId,
        staff = false,
        text = Told.text(said),
        told = said :: any,
        silent = false,
    })
end

local function hasEnded(entry: Kept): boolean
    return entry.expires ~= nil and entry.expires <= os.time()
end

-- A role from another mod ("rp:police") that can't be given (its
-- mod is off, or the name is misspelled) is said once, not on every
-- join.
local warned: { [string]: boolean } = {}

-- Roles from admin.toml: what the file gives this player now, and
-- taking back what it gave before but doesn't any more.
local function applyFile(player: ServerPlayer)
    local account = player.accountId
    local listed = if account then Ranks.fileRolesOf(account) else {}
    for _, grant in player.roles do
        if grant.source == FROM_FILE and not table.find(listed, grant.role) then
            Roles.revoke(player, grant.role)
        end
    end
    for _, role in listed do
        local options: RoleGrantOptions = { by = "admin.toml", source = FROM_FILE }
        local given, problem = pcall(Roles.grant, player, role, options)
        if not given and not warned[role] then
            warned[role] = true
            Log.warn(`admin.toml gives the role "{role}", which can't be given: {problem}`)
        end
    end
end

-- Roles kept from before, given back as they were. One whose time
-- ran out while they were away is dropped, and they're told.
local function restore(player: ServerPlayer)
    local account = player.accountId
    local list = if account then kept[account] else nil
    if not list then
        return
    end
    for _, entry in list do
        if hasEnded(entry) then
            tell(player, Told.make("Your {role} role ended while you were away.", { role = titleOf(entry.role) }))
        elseif Roles.get(entry.role) then
            Roles.grant(
                player,
                entry.role,
                { expiresAt = entry.expires, by = entry.by, source = entry.source }
            )
        end
    end
end

-- Whenever a player's roles change: tell them about any that ran
-- out, and keep the rest. A kept role no mod defines now (its mod
-- is off) stays kept for when it's back.
local function noteChange(player: ServerPlayer, _added: { string }, removed: { string })
    local account = player.accountId
    if not account then
        return
    end
    local before = kept[account] or {}
    for _, entry in before do
        if hasEnded(entry) and table.find(removed, entry.role) then
            tell(player, Told.make("Your {role} role has ended.", { role = titleOf(entry.role) }))
        end
    end
    local now: { Kept } = {}
    for _, entry in before do
        if not Roles.get(entry.role) and not hasEnded(entry) then
            table.insert(now, entry)
        end
    end
    for _, grant in player.roles do
        if grant.source ~= FROM_FILE then
            table.insert(
                now,
                { role = grant.role, expires = grant.expiresAt, by = grant.by, source = grant.source }
            )
        end
    end
    kept[account] = if #now > 0 then now else nil
    save()
end

local function listen()
    Events.RolesChanged:connect(noteChange)
end

return table.freeze({
    applyFile = applyFile,
    restore = restore,
    listen = listen,
})
