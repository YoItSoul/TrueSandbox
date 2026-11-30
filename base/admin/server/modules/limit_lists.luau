--!strict

-- ============================================================
-- Admin: limits in admin.toml
-- ============================================================
-- A rank or a role can give its own number of any limit (see
-- Permissions.defineLimit), like how many props someone may have
-- out, in admin.toml:
--
--   [ranks.builder]
--   limits = { "sandbox:props" = 400, kicks_per_hour = 10 }
--
-- A limit is named in full ("sandbox:props"), or this mod's own by
-- its short name ("kicks_per_hour" is "admin:kicks_per_hour"). Each
-- is a whole number from 0 to 1000000000. Whether a mod defined it
-- is checked when someone's limit is asked, since mods can load after
-- this one.
-- ============================================================

local MOST = 1000000000
local OWN_NAME = "^[%l%d_]+$"
local FULL_NAME = "^[%l%d_]+:[%l%d_]+$"

local function fullName(name: string): string?
    if string.match(name, FULL_NAME) then
        return name
    elseif string.match(name, OWN_NAME) then
        return `{Mod.id}:{name}`
    end
    return nil
end

-- where is how admin.toml names the table, like "[ranks.builder]".
local function read(where: string, written: any, found: { string }): { [string]: number }
    local limits: { [string]: number } = {}
    if written == nil then
        return limits
    elseif type(written) ~= "table" then
        table.insert(found, `{where} limits should be a table, like limits = \{ "sandbox:props" = 400 \}.`)
        return limits
    end
    for name, value in written do
        local full = if type(name) == "string" then fullName(name) else nil
        if not full then
            table.insert(found, `{where} limits has "{name}", which isn't a limit's name. Name another mod's in full, like "sandbox:props".`)
        elseif type(value) ~= "number" or value < 0 or value > MOST then
            table.insert(found, `{where} limits gives "{name}" {value}, but a limit is a whole number from 0 to {MOST}.`)
        else
            limits[full] = math.floor(value)
        end
    end
    return limits
end

-- The same table as admin.toml writes it, for ranks.toml.
local function text(limits: { [string]: number }): string
    local names: { string } = {}
    for name in limits do
        table.insert(names, name)
    end
    table.sort(names)
    local parts: { string } = {}
    for _, name in names do
        table.insert(parts, `"{name}" = {limits[name]}`)
    end
    return `\{ {table.concat(parts, ", ")} \}`
end

return table.freeze({ read = read, text = text, MOST = MOST })
