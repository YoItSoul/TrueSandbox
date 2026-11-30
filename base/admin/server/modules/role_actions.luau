--!strict

-- ============================================================
-- Admin: giving and taking roles in the game
-- ============================================================
--   role bea +vip 30d     gives Bea VIP for 30 days
--   role bea +vip         gives it for good
--   role bea -vip         takes it away
--   role bea              lists Bea's roles
--
-- The rules:
--   * the roles power (admin and superadmin have it),
--   * never on someone whose rank is above yours,
--   * only a role whose permissions you have yourself, so nobody
--     hands out more than they could do (and taking a role away
--     needs what it denies, since that gives it back),
--   * roles from admin.toml change only in the file.
-- A role never changes who outranks whom, so giving one is never
-- giving power over staff.
-- ============================================================

local Actions = require("./actions")
local AdminLog = require("./admin_log")
local CommandWords = require("./command_words")
local Ranks = require("./ranks")
local Shared = require("../../shared/admin")
local Telling = require("./telling")

local FROM_FILE = "file"

local function grantOf(player: ServerPlayer, role: string): RoleGrant?
    for _, grant in player.roles do
        if grant.role == role then
            return grant
        end
    end
    return nil
end

local function missingPermission(actor: ServerPlayer?, names: { string }): string?
    if not actor then
        return nil
    end
    for _, name in names do
        local known, has = pcall(Permissions.has, actor, name, nil)
        if known and not has then
            return name
        end
    end
    return nil
end

local function problemWith(
    actor: ServerPlayer?,
    target: ServerPlayer,
    role: RoleDescriptor,
    giving: boolean
): string?
    local problem = Actions.gate(actor, "roles", nil)
    if problem then
        return problem
    elseif actor and target ~= actor and Ranks.outranks(target, actor) then
        return `{target.name}'s rank is above yours, so you can't change their roles.`
    end
    local missing = missingPermission(actor, if giving then role.permissions else role.deny)
    if missing then
        local doing = if giving then "gives" else "takes away"
        return `{role.title} {doing} {missing}, which you don't have yourself, so you can't change who has it.`
    end
    local grant = grantOf(target, role.name)
    if grant and grant.source == FROM_FILE then
        return `{target.name}'s {role.title} role is set in admin.toml, so it can only be changed there.`
    end
    return nil
end

local function roleNamed(name: string): (RoleDescriptor?, string?)
    local found = if string.match(name, "^[%l%d_:]+$") then Roles.get(name) else nil
    if not found then
        return nil, `There's no role called "{name}". Type roles to see them.`
    end
    return found, nil
end

local function give(
    actor: ServerPlayer?,
    target: ServerPlayer,
    name: string,
    seconds: number?
): string
    local role, unknown = roleNamed(name)
    if not role then
        return unknown or ""
    end
    local problem = problemWith(actor, target, role, true)
    if problem then
        return problem
    end
    Roles.grant(
        target,
        role.name,
        { duration = seconds, by = Actions.byName(actor), source = "game" }
    )
    local length = Actions.lengthText(seconds)
    AdminLog.record(
        `{AdminLog.who(actor)} gave {AdminLog.who(target)} the role {role.title} {length}`
    )
    AdminLog.publish(actor, `gave {target.name} the role {role.title} {length}`)
    if target ~= actor then
        Telling.tell(target, `{Actions.byName(actor)} gave you the role {role.title} {length}.`)
    end
    return `Done: gave {target.name} the role {role.title} {length}.`
end

local function take(actor: ServerPlayer?, target: ServerPlayer, name: string): string
    local role, unknown = roleNamed(name)
    if not role then
        return unknown or ""
    elseif not grantOf(target, role.name) then
        return `{target.name} doesn't have the role {role.title}.`
    end
    local problem = problemWith(actor, target, role, false)
    if problem then
        return problem
    end
    Roles.revoke(target, role.name)
    AdminLog.record(`{AdminLog.who(actor)} took the role {role.title} from {AdminLog.who(target)}`)
    AdminLog.publish(actor, `took the role {role.title} from {target.name}`)
    if target ~= actor then
        Telling.tell(target, `{Actions.byName(actor)} took away your role {role.title}.`)
    end
    return `Done: took the role {role.title} from {target.name}.`
end

-- "VIP (vip, 29 days left, given by Sam)" for each of a player's
-- roles.
local function describe(target: ServerPlayer): string
    local lines: { string } = {}
    for _, grant in target.roles do
        local left = if grant.expiresAt
            then `, {math.max(1, math.ceil((grant.expiresAt - os.time()) / 86400))} days left`
            else ""
        local by = if grant.by ~= "" then `, given by {grant.by}` else ""
        table.insert(lines, `{grant.title} ({grant.role}{left}{by})`)
    end
    if #lines == 0 then
        return `{target.name} has no roles.`
    end
    return `{target.name}'s roles: {table.concat(lines, "; ")}.`
end

-- Every role, for "roles" and the menu: "VIP (vip, public): gives
-- chat:color".
local function listAll(): { string }
    local lines: { string } = {}
    for _, role in Roles.all() do
        local seen = if role.isPublic then "public" else "private"
        local gives = if #role.permissions > 0
            then `gives {table.concat(role.permissions, ", ")}`
            else "gives nothing"
        local denies = if #role.deny > 0 then `; denies {table.concat(role.deny, ", ")}` else ""
        table.insert(lines, `{role.title} ({role.name}, {seen}): {gives}{denies}`)
    end
    table.sort(lines)
    return lines
end

local HOW =
    "Type role <player> +<role> [length] to give one (like role bea +vip 30d), or role <player> -<role> to take it away."

-- Someone else's roles can be private, so only those who can change
-- roles see them.
local function shownTo(caller: ServerPlayer?, target: ServerPlayer): string
    if caller and caller ~= target and Actions.gate(caller, "roles", nil) then
        return "Only ranks with the roles power can see someone else's roles."
    end
    return describe(target)
end

local function typed(caller: ServerPlayer?, words: { string }): string
    local change = words[2] or ""
    local sign = string.sub(change, 1, 1)
    local name = string.lower(string.sub(change, 2))
    if not words[1] then
        return HOW
    elseif change == "" then
        return CommandWords.onOne(caller, words, function(player)
            return shownTo(caller, player)
        end)
    elseif (sign ~= "+" and sign ~= "-") or name == "" then
        return HOW
    end
    local length = CommandWords.lengthOf(words[3])
    if words[3] and not length.isLength then
        return `"{words[3]}" isn't a length. Use 30m, 2h, 1d, 1w, or forever.`
    end
    return CommandWords.onOne(caller, words, function(player)
        return if sign == "+"
            then give(caller, player, name, length.seconds)
            else take(caller, player, name)
    end)
end

local function listTyped(_caller: ServerPlayer?, _words: { string }): string
    local lines = listAll()
    return if #lines > 0
        then table.concat(lines, "; ")
        else "There are no roles yet. Add one to admin.toml with [roles.vip]."
end

-- What the Ranks page's Roles view shows. Only ranks with the roles
-- power see who holds which, since some roles are private.
local function send(asker: ServerPlayer, pickedMatchId: string)
    local mayChange = Actions.gate(asker, "roles", nil) == nil
    local names: { string } = {}
    local held: { string } = {}
    if mayChange then
        for _, role in Roles.all() do
            table.insert(names, role.name)
        end
        table.sort(names)
        for _, player in Players.all() do
            if #player.roles > 0 then
                table.insert(held, describe(player))
            end
        end
    end
    local picked = Players.get(pickedMatchId)
    Net.sendTo(Shared.RoleFacts, asker, {
        lines = listAll(),
        names = names,
        held = held,
        picked = if picked then picked.name else "",
    })
end

return table.freeze({
    send = send,
    typed = typed,
    listTyped = listTyped,
    give = give,
    take = take,
    describe = describe,
    listAll = listAll,
})
