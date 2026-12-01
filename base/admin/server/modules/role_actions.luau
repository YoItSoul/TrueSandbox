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
local Told = require("../../shared/told")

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
): Telling.Said?
    local problem = Actions.gate(actor, "roles", nil)
    if problem then
        return problem
    elseif actor and target ~= actor and Ranks.outranks(target, actor) then
        return Told.make("{name}'s rank is above yours, so you can't change their roles.", { name = target.name })
    end
    local missing = missingPermission(actor, if giving then role.permissions else role.deny)
    if missing then
        local values = { role = role.title, permission = missing }
        return if giving
            then Told.make("{role} gives {permission}, which you don't have yourself, so you can't change who has it.", values)
            else Told.make("{role} takes away {permission}, which you don't have yourself, so you can't change who has it.", values)
    end
    local grant = grantOf(target, role.name)
    if grant and grant.source == FROM_FILE then
        return Told.make("{name}'s {role} role is set in admin.toml, so it can only be changed there.", { name = target.name, role = role.title })
    end
    return nil
end

local function roleNamed(name: string): (RoleDescriptor?, Told.Told?)
    local found = if string.match(name, "^[%l%d_:]+$") then Roles.get(name) else nil
    if not found then
        return nil, Told.make("There's no role called \"{role}\". Type roles to see them.", { role = name })
    end
    return found, nil
end

local function give(
    actor: ServerPlayer?,
    target: ServerPlayer,
    name: string,
    seconds: number?
): Telling.Said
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
        Telling.tell(target, Told.make("{by} gave you the role {role} {length}.", {
            by = Actions.byWho(actor),
            role = role.title,
            length = Told.length(seconds),
        }))
    end
    return Told.make("Done: gave {name} the role {role} {length}.", {
        name = target.name,
        role = role.title,
        length = Told.length(seconds),
    })
end

local function take(actor: ServerPlayer?, target: ServerPlayer, name: string): Telling.Said
    local role, unknown = roleNamed(name)
    if not role then
        return unknown or ""
    elseif not grantOf(target, role.name) then
        return Told.make("{name} doesn't have the role {role}.", { name = target.name, role = role.title })
    end
    local problem = problemWith(actor, target, role, false)
    if problem then
        return problem
    end
    Roles.revoke(target, role.name)
    AdminLog.record(`{AdminLog.who(actor)} took the role {role.title} from {AdminLog.who(target)}`)
    AdminLog.publish(actor, `took the role {role.title} from {target.name}`)
    if target ~= actor then
        Telling.tell(target, Told.make("{by} took away your role {role}.", { by = Actions.byWho(actor), role = role.title }))
    end
    return Told.make("Done: took the role {role} from {name}.", { role = role.title, name = target.name })
end

-- Lines one after another, each but the last with "{line};" around
-- it and the last with lastKey (or as it is), so a list reads
-- "a; b; c." in each player's language. first goes before them all.
-- It stays one Told deep, since a Told only shows a few inside it.
local function listed(first: Told.Told?, lines: { Told.Told }, lastKey: string?): Told.Said
    local each: { Told.Said } = {}
    if first then
        table.insert(each, first)
    end
    for index, line in lines do
        local key = if index < #lines then "{line};" else lastKey
        local entry: Told.Said = if key then Told.make(key, { line = line }) else line
        table.insert(each, entry)
    end
    return Told.join(each)
end

-- One of a player's roles: "VIP (vip, 29 days left, given by Sam)".
local function grantTold(grant: RoleGrant): Told.Told
    local values: { [string]: Told.Value } = { title = grant.title, role = grant.role, by = grant.by }
    if grant.expiresAt then
        values.days = math.max(1, math.ceil((grant.expiresAt - os.time()) / 86400))
    end
    if grant.expiresAt and grant.by ~= "" then
        return Told.make("{title} ({role}, {days} days left, given by {by})", values)
    elseif grant.expiresAt then
        return Told.make("{title} ({role}, {days} days left)", values)
    end
    return Told.make(if grant.by ~= "" then "{title} ({role}, given by {by})" else "{title} ({role})", values)
end

-- "VIP (vip, 29 days left, given by Sam)" for each of a player's
-- roles: as text for the Roles view, and as a Told for chat.
local function describe(target: ServerPlayer): (string, Told.Said)
    local lines: { string } = {}
    local tolds: { Told.Told } = {}
    for _, grant in target.roles do
        local left = if grant.expiresAt
            then `, {math.max(1, math.ceil((grant.expiresAt - os.time()) / 86400))} days left`
            else ""
        local by = if grant.by ~= "" then `, given by {grant.by}` else ""
        table.insert(lines, `{grant.title} ({grant.role}{left}{by})`)
        table.insert(tolds, grantTold(grant))
    end
    if #lines == 0 then
        return `{target.name} has no roles.`, Told.make("{name} has no roles.", { name = target.name })
    end
    local told = listed(Told.make("{name}'s roles:", { name = target.name }), tolds, "{line}.")
    return `{target.name}'s roles: {table.concat(lines, "; ")}.`, told
end

type Listed = { text: string, told: Told.Told }

-- Every role, for "roles" and the menu: "VIP (vip, public): gives
-- chat:color", in the order of the English lines.
local function allListed(): { Listed }
    local list: { Listed } = {}
    for _, role in Roles.all() do
        local seen = if role.isPublic then "public" else "private"
        local permissions = table.concat(role.permissions, ", ")
        local denied = table.concat(role.deny, ", ")
        local gives = if #role.permissions > 0 then `gives {permissions}` else "gives nothing"
        local denies = if #role.deny > 0 then `; denies {denied}` else ""
        local told = Told.make("{title} ({role}, {seen}): {gives}{denies}", {
            title = role.title,
            role = role.name,
            seen = Told.make(seen),
            gives = if #role.permissions > 0
                then Told.make("gives {permissions}", { permissions = permissions })
                else Told.make("gives nothing"),
            denies = if #role.deny > 0 then Told.make("; denies {permissions}", { permissions = denied }) else "",
        })
        table.insert(list, { text = `{role.title} ({role.name}, {seen}): {gives}{denies}`, told = told })
    end
    table.sort(list, function(first: Listed, second: Listed)
        return first.text < second.text
    end)
    return list
end

local function listAll(): { string }
    local lines: { string } = {}
    for _, each in allListed() do
        table.insert(lines, each.text)
    end
    return lines
end

local HOW = Told.make(
    "Type role <player> +<role> [length] to give one (like role bea +vip 30d), or role <player> -<role> to take it away."
)

-- Someone else's roles can be private, so only those who can change
-- roles see them.
local function shownTo(caller: ServerPlayer?, target: ServerPlayer): Telling.Said
    if caller and caller ~= target and Actions.gate(caller, "roles", nil) then
        return Told.make("Only ranks with the roles power can see someone else's roles.")
    end
    local _, told = describe(target)
    return told
end

local function typed(caller: ServerPlayer?, words: { string }): Telling.Said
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
        return Told.make("\"{word}\" isn't a length. Use 30m, 2h, 1d, 1w, or forever.", { word = words[3] })
    end
    return CommandWords.onOne(caller, words, function(player)
        return if sign == "+"
            then give(caller, player, name, length.seconds)
            else take(caller, player, name)
    end)
end

local function listTyped(_caller: ServerPlayer?, _words: { string }): Telling.Said
    local tolds: { Told.Told } = {}
    for _, each in allListed() do
        table.insert(tolds, each.told)
    end
    return if #tolds > 0
        then listed(nil, tolds, nil)
        else Told.make("There are no roles yet. Add one to admin.toml with [roles.vip].")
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
                table.insert(held, (describe(player)))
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
