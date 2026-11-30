--!strict

-- ============================================================
-- Admin: deciding permissions for every mod
-- ============================================================
-- Any mod can register a permission (Permissions.define) and
-- ask about it (Permissions.has). One mod on the server decides
-- the answers. This is that mod, unless admin.toml says
-- decide_permissions = false, which leaves it to another
-- permissions mod.
--
-- This mod's own powers are permissions too ("admin:kick",
-- "admin:ban", ...), so its commands and its menu follow
-- whichever mod decides.
--
-- How a rank answers:
--   this mod's powers     only the ones the rank lists
--   another mod's         the ones the rank lists by their full
--                         name ("props:build_big"), and every one
--                         whose default is the rank's level or
--                         lower (a default of "admin" reaches
--                         admins and superadmins)
--   about someone else    only someone the rank outranks, or
--                         yourself
--   roles                 a role that lists a permission gives
--                         it, beside the rank; a role that denies
--                         one takes it away, whatever the rank or
--                         another role says (the engine works out
--                         what the roles say: check.fromRoles)
-- Players without a rank get the ones whose default is
-- "everyone". A default of "nobody" is only for ranks and roles
-- that name it, like a freedom the host turned off
-- ("freedom:noclip") that a VIP role still lists. A role never changes who outranks whom, so a VIP role
-- that lists admin:kick can't kick anyone with a rank.
-- ============================================================

local Ranks = require("./ranks")
local RankFile = require("./rank_file")
local Shared = require("../../shared/admin")
local LimitLists = require("./limit_lists")

-- What each power does, for menus that list permissions, and
-- the lowest built-in rank that has it (who gets it when no mod
-- decides: then only the host does).
local POWERS: { [string]: PermissionDefinition } = table.freeze({
    kick = { description = "Kick players off the server", default = "moderator" },
    warn = { description = "Warn players", default = "moderator" },
    ban = { description = "Ban players", default = "moderator" },
    unban = { description = "Lift bans", default = "admin" },
    mute = { description = "Mute players' chat and voice", default = "moderator" },
    spectate = { description = "Watch players unseen", default = "moderator" },
    teleport = { description = "Bring and go to players", default = "moderator" },
    noclip = { description = "Fly through walls, seen by everyone", default = "moderator" },
    god = { description = "Take no harm, seen by everyone", default = "admin" },
    slay = { description = "Kill a player on the spot", default = "admin" },
    silent = { description = "Act without saying so in chat (still logged)", default = "superadmin" },
    freeze = { description = "Freeze players", default = "moderator" },
    cleanup = { description = "Remove what a player spawned", default = "moderator" },
    map = { description = "Change the map and restart", default = "admin" },
    announce = { description = "Announce to everyone", default = "admin" },
    ranks = { description = "Give and take ranks", default = "superadmin" },
    see_log = { description = "Read the admin log", default = "moderator" },
    roles = { description = "Give and take roles, like VIP", default = "admin" },
} :: { [string]: PermissionDefinition })

local OWN_PREFIX = `{Mod.id}:`

local deciding: Connection? = nil
local answeringLimits: Connection? = nil

-- The admin's own limits: how many of these a staff member may do in
-- an hour, and the longest ban they may give, in hours. Nobody is
-- limited until a rank or role says so, so each starts at the most.
local OWN_LIMITS: { [string]: LimitDefinition } = table.freeze({
    kicks_per_hour = { description = "How many people a staff member may kick in an hour.", default = LimitLists.MOST },
    bans_per_hour = { description = "How many people a staff member may ban in an hour.", default = LimitLists.MOST },
    slays_per_hour = { description = "How many people a staff member may slay in an hour.", default = LimitLists.MOST },
    longest_ban_hours = { description = "The longest ban a staff member may give, in hours.", default = LimitLists.MOST },
} :: { [string]: LimitDefinition })

local function levelFor(default: PermissionDefault): number
    if default == "everyone" then
        return 0
    end
    local rank = Ranks.named(default)
    return if rank then rank.level else RankFile.HIGHEST_LEVEL
end

local function rankGrants(rank: Ranks.Rank?, permission: PermissionDescriptor): boolean
    local name = permission.name
    if string.sub(name, 1, #OWN_PREFIX) == OWN_PREFIX then
        return rank ~= nil and rank.powers[string.sub(name, #OWN_PREFIX + 1)] == true
    end
    if permission.default == "everyone" then
        return true
    elseif permission.default == "nobody" then
        return rank ~= nil and rank.powers[name] == true
    end
    return rank ~= nil and (rank.powers[name] == true or rank.level >= levelFor(permission.default))
end

local function answer(check: PermissionCheck): boolean
    if check.fromRoles == false then
        return false
    elseif check.fromRoles ~= true and not rankGrants(Ranks.rankOf(check.player), check.permission) then
        return false
    end
    local target = check.target
    return target == nil or target == check.player or Ranks.outranks(check.player, target)
end

local function defineOwnPowers()
    for _, power in Shared.POWERS do
        Permissions.define(power, POWERS[power])
    end
    Permissions.define(Shared.SILENT, POWERS[Shared.SILENT])
    for name, limit in OWN_LIMITS do
        Permissions.defineLimit(name, limit)
    end
end

-- A rank's number for a limit: its own limits in admin.toml, and for
-- the longest ban, the rank's longest_ban_hours. nil leaves it to the
-- player's roles and the limit's default.
local function answerLimit(check: LimitCheck): number?
    local rank = Ranks.rankOf(check.player :: ServerPlayer)
    if not rank then
        return nil
    end
    local given = if rank.limits then rank.limits[check.limit.name] else nil
    if given == nil and check.limit.name == `{OWN_PREFIX}longest_ban_hours` and rank.longestBanSeconds then
        return rank.longestBanSeconds / 3600
    end
    return given
end

-- Starts or stops deciding, as admin.toml says. If another mod
-- already decides, this one follows it and says so.
local function follow(decides: boolean)
    if decides and not deciding then
        local started, connection = pcall(Permissions.onCheck, answer)
        if started then
            deciding = connection
            answeringLimits = Permissions.onLimit(answerLimit)
        else
            Log.warn(`{connection} Until then, the admin menu and commands follow that mod.`)
        end
    elseif not decides and deciding then
        deciding:disconnect()
        deciding = nil
        if answeringLimits then
            answeringLimits:disconnect()
            answeringLimits = nil
        end
    end
    if deciding then
        Permissions.refresh()
    end
end

-- Someone's rank changed, so their answers may have too: their
-- game's menus catch up. Only the mod that decides may say so,
-- so while another mod decides, this does nothing.
local function refresh(player: ServerPlayer)
    if deciding then
        Permissions.refresh(player)
        Permissions.setLevel(player, Ranks.levelOf(player))
    end
end

return table.freeze({
    defineOwnPowers = defineOwnPowers,
    follow = follow,
    refresh = refresh,
})
