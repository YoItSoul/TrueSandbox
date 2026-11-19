--!strict

-- ============================================================
-- The tool gun: what each setting is set to
-- ============================================================
-- One table of values per tool, starting from each setting's
-- default and remembered between games (Storage). `set` checks a
-- new value against its setting (numbers stay in range and snap to
-- their step, choices stay in their list), keeps it, and sends the
-- tool's settings to the server. Every menu changes settings
-- through here, so they can never disagree.
-- ============================================================

local Lists = require("./setting_lists")

local STORAGE_KEY = "toolSettings"

local values: { [string]: { [string]: any } } = {}

local function settingOf(tool: string, id: string): Lists.Setting?
    local list = Lists.LISTS[tool]
    if not list then
        return nil
    end
    for _, setting in list.settings do
        if setting.id == id then
            return setting
        end
    end
    return nil
end

-- A value the setting can take, or nil if it can't take this one.
local function fitted(setting: Lists.Setting, value: any): any
    if setting.kind == "number" and type(value) == "number" and value == value then
        local step = setting.step or 0
        local snapped = if step > 0 then math.round(value / step) * step else value
        snapped = math.clamp(snapped, setting.min or -math.huge, setting.max or math.huge)
        -- Snapping can leave 0.30000000000000004; keep it to the step's digits.
        return tonumber(string.format("%.4f", snapped))
    elseif setting.kind == "switch" and type(value) == "boolean" then
        return value
    elseif setting.kind == "choice" and type(value) == "number" and setting.options then
        local index = math.floor(value)
        return if index >= 1 and index <= #setting.options then index else nil
    elseif setting.kind == "key" and type(value) == "string" and #value <= 32 then
        return value
    end
    return nil
end

local function save()
    Storage.set(STORAGE_KEY, values :: any)
end

local function send(tool: string)
    local list = Lists.LISTS[tool]
    if list then
        list.send(values[tool])
    end
end

-- Everything starts at its default, then takes what was saved.
local function load()
    local saved = Storage.get(STORAGE_KEY, {} :: { [string]: any })
    for tool, list in Lists.LISTS do
        local toolValues = {}
        local savedValues = saved[tool]
        for _, setting in list.settings do
            local kept = if type(savedValues) == "table" then fitted(setting, savedValues[setting.id]) else nil
            toolValues[setting.id] = if kept ~= nil then kept else setting.default
        end
        values[tool] = toolValues
    end
end

local function get(tool: string, id: string): any
    local toolValues = values[tool]
    return if toolValues then toolValues[id] else nil
end

-- Gives back whether the value was taken.
local function set(tool: string, id: string, value: any): boolean
    local setting = settingOf(tool, id)
    local kept = if setting then fitted(setting, value) else nil
    if kept == nil then
        return false
    end
    values[tool][id] = kept
    save()
    send(tool)
    return true
end

-- The server starts with the defaults, so it hears every saved
-- setting once you're in a game.
local function sendAll()
    for tool in Lists.LISTS do
        send(tool)
    end
end

load()

return table.freeze({ get = get, set = set, sendAll = sendAll, settingOf = settingOf })
