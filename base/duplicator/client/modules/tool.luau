--!strict

-- ============================================================
-- The duplicator: the tool gun's side of it
-- ============================================================
-- The tool gun belongs to Base's tools mod, and a mod can't reach into
-- another mod's code. It talks to other mods with Messages instead:
--
--   "tools:list"      every tool, its settings and their values, and
--                     which tool is picked; we find ours in it
--   "tools:set"       changes one of our settings, so the tool gun
--                     keeps it and sends it with each click
--   "tools:own_card"  we draw our own card in the spawn menu
-- ============================================================

local Shared = require("../../shared/duplicator")

local TOOL_GUN = "tool_gun"

local index: number? = nil
local isPicked = false
local values: { [string]: any } = {}

Messages.listen("tools:list", function(data: JsonValue?, _from: string)
    local list = if type(data) == "table" then data :: any else nil
    if not list or type(list.tools) ~= "table" then
        return
    end
    index = nil
    for _, tool in list.tools do
        if tool.defined == Shared.TOOL then
            index = tool.index
            values = {}
            for _, setting in tool.settings or {} do
                values[setting.id] = setting.value
            end
        end
    end
    isPicked = index ~= nil and list.picked == index
end)

Messages.post("tools:own_card", { tool = Shared.TOOL })
Messages.post("tools:ask")

-- True while the tool gun is out with the duplicator picked.
local function isOut(): boolean
    if not isPicked or not LocalPlayer:isValid() then
        return false
    end
    local weapon = LocalPlayer.activeWeapon
    return weapon ~= nil and weapon.name == TOOL_GUN
end

-- True while the tool gun is out, whichever tool is picked.
local function isGunOut(): boolean
    if not LocalPlayer:isValid() then
        return false
    end
    local weapon = LocalPlayer.activeWeapon
    return weapon ~= nil and weapon.name == TOOL_GUN
end

-- True while the duplicator is the tool gun's picked tool.
local function picked(): boolean
    return isPicked
end

local function get(id: string, default: any): any
    local value = values[id]
    return if value == nil then default else value
end

local function set(id: string, value: any)
    if index then
        Messages.post("tools:set", { tool = index, id = id, value = value })
    end
end

-- Picks the duplicator and takes the tool gun out.
local function pick()
    if index then
        Messages.post("tools:pick", { tool = index })
    end
end

return table.freeze({ isOut = isOut, isGunOut = isGunOut, picked = picked, get = get, set = set, pick = pick })
