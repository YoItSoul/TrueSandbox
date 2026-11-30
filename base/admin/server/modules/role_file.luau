--!strict

-- ============================================================
-- Admin: roles in admin.toml
-- ============================================================
-- A rank says who outranks whom. A role says what someone is:
-- VIP, donator, builder. Anyone can hold any number of roles, and
-- a role never changes who outranks whom, so a VIP bought in a
-- store can never act on staff.
--
--   [roles.vip]
--   title = "VIP"
--   color = "#ffcc00"
--   badge = "VIP"
--   public = true                       # everyone's game sees it
--   permissions = ["chat:color"]        # what it gives
--   deny = []                           # what it takes away
--
-- deny beats any rank or role that gives the same permission, so a
-- "probation" role works. This mod's own powers go by their short
-- name ("kick"), other mods' permissions by their full name.
--
-- In [people], a line can give roles beside a rank:
--
--   "key:..." = "moderator"                               # the old way
--   "key:..." = { rank = "moderator", roles = ["vip"] }
--   "key:..." = { roles = ["vip", "rp:police"] }
--
-- These roles are file-only, like ranks there. Each role in
-- [roles] becomes an engine role (Roles.define, shared, so its
-- name has no mod id in front: "vip"), which every mod can check.
-- ============================================================

local LimitLists = require("./limit_lists")
local Shared = require("../../shared/admin")

export type RoleSpec = {
    name: string,
    title: string,
    color: string?,
    badge: string?,
    permissions: { string },
    deny: { string },
    public: boolean,
    limits: { [string]: number },
}

local ROLE_NAME = "^[%l%d_]+$"
local MOD_ROLE_NAME = "^[%l%d_]+:[%l%d_]+$"
local HEX_COLOR = "^#?%x%x%x%x%x%x$"

-- "kick" is this mod's own power, so it's "admin:kick"; another
-- mod's permission is written in full already.
local function permissionNamed(power: string): string?
    if table.find(Shared.POWERS, power) then
        return `{Mod.id}:{power}`
    end
    return if string.match(power, MOD_ROLE_NAME) then power else nil
end

local function readPermissions(
    name: string,
    field: string,
    written: any,
    found: { string }
): { string }
    local names: { string } = {}
    if written == nil then
        return names
    end
    if type(written) ~= "table" then
        table.insert(
            found,
            `[roles.{name}] {field} should be a list, like {field} = ["chat:color"].`
        )
        return names
    end
    for _, power in written do
        local permission = if type(power) == "string" then permissionNamed(power) else nil
        if permission then
            table.insert(names, permission)
        else
            table.insert(
                found,
                `[roles.{name}] {field} has "{tostring(power)}", which isn't a power. Use one of {table.concat(
                    Shared.POWERS,
                    ", "
                )}, or another mod's permission by its full name, like "chat:color".`
            )
        end
    end
    return names
end

local function readText(name: string, field: string, written: any, found: { string }): string?
    if written == nil or type(written) == "string" then
        return written
    end
    table.insert(found, `[roles.{name}] {field} should be text in quotes, not {tostring(written)}.`)
    return nil
end

local function readRole(name: string, written: any, found: { string }): RoleSpec?
    if not string.match(name, ROLE_NAME) then
        table.insert(
            found,
            `[roles.{name}]: a role's name is lowercase letters, digits, and _, like [roles.vip].`
        )
        return nil
    elseif type(written) ~= "table" then
        table.insert(
            found,
            `[roles.{name}] should be a table, like [roles.{name}] then title = "VIP".`
        )
        return nil
    end
    local color = readText(name, "color", written.color, found)
    if color and not string.match(color, HEX_COLOR) then
        table.insert(found, `[roles.{name}] color should look like "#ffcc00", not "{color}".`)
        color = nil
    elseif color and string.sub(color, 1, 1) ~= "#" then
        color = `#{color}`
    end
    return {
        name = name,
        title = readText(name, "title", written.title, found) or name,
        color = color,
        badge = readText(name, "badge", written.badge, found),
        permissions = readPermissions(name, "permissions", written.permissions, found),
        deny = readPermissions(name, "deny", written.deny, found),
        public = written.public == true,
        limits = LimitLists.read(`[roles.{name}]`, written.limits, found),
    }
end

local function readRoles(values: { [string]: any }, found: { string }): { [string]: RoleSpec }
    local roles: { [string]: RoleSpec } = {}
    if type(values.roles) ~= "table" then
        return roles
    end
    for name, written in values.roles do
        local role = readRole(tostring(name), written, found)
        if role then
            roles[role.name] = role
        end
    end
    return roles
end

-- The roles a [people] line gives: names from [roles], or another
-- mod's by its full name ("rp:police"), checked when it's given.
local function readPersonRoles(
    account: string,
    written: any,
    roles: { [string]: RoleSpec },
    found: { string }
): { string }
    local names: { string } = {}
    if type(written) ~= "table" then
        return names
    end
    for _, name in written do
        local text = tostring(name)
        if roles[text] or string.match(text, MOD_ROLE_NAME) then
            table.insert(names, text)
        else
            table.insert(
                found,
                `[people] gives {account} the role "{text}", which isn't in [roles]. Add [roles.{text}], or name another mod's role in full, like "rp:police".`
            )
        end
    end
    return names
end

-- Turns a role from the file into the engine's, with this mod's
-- own powers by their full name.
local function define(roles: { [string]: RoleSpec }, found: { string })
    for _, role in roles do
        local made, problem = pcall(Roles.define, role.name, {
            title = role.title,
            color = if role.color then Color.fromHex(role.color) else nil,
            badge = role.badge,
            permissions = role.permissions,
            deny = role.deny,
            public = role.public,
            shared = true,
            limits = role.limits,
        })
        if not made then
            local said = tostring(problem)
            table.insert(found, `[roles.{role.name}]: {string.match(said, ":%d+: (.*)$") or said}`)
        end
    end
end

return table.freeze({
    readRoles = readRoles,
    readPersonRoles = readPersonRoles,
    define = define,
})
