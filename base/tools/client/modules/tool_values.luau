--!strict

-- ============================================================
-- The tool gun: what each setting is set to
-- ============================================================
-- One table of values per tool, starting from each setting's
-- default and remembered between games (Storage). `set` checks a
-- new value against its setting (numbers stay in range and snap to
-- their step, choices stay in their list), keeps it, and sends the
-- tool's settings to the server. Every menu changes settings
-- through here, so they can never disagree. The checks are in
-- shared/setting_fit.luau, which the server uses for tools other mods
-- define. Those tools' values are kept by their full names, made the
-- first time they're asked for, since mods can define tools later.
-- ============================================================

local Shared = require("../../shared/tools")
local SettingFit = require("../../shared/setting_fit")
local Lists = require("./setting_lists")

local STORAGE_KEY = "toolSettings"

local values: { [string]: { [string]: any } } = {}
local saved: { [string]: any } = {}

local function settingOf(tool: string, id: string): Lists.Setting?
    local list = Lists.listOf(tool)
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

local fitted = SettingFit.fitted

-- What was saved for tools no mod defines this game stays saved.
local function save()
    local kept = table.clone(saved)
    for tool, toolValues in values do
        kept[tool] = toolValues
    end
    saved = kept
    Storage.set(STORAGE_KEY, kept :: any)
end

-- Everything starts at its default, then takes what was saved.
local function loaded(tool: string, list: Lists.ToolSettings): { [string]: any }
    local toolValues = {}
    local savedValues = saved[tool]
    for _, setting in list.settings do
        local kept = if type(savedValues) == "table" then fitted(setting, savedValues[setting.id]) else nil
        toolValues[setting.id] = if kept ~= nil then kept else setting.default
    end
    return toolValues
end

local function valuesOf(tool: string): { [string]: any }?
    local toolValues = values[tool]
    if toolValues then
        return toolValues
    end
    local list = Lists.listOf(tool)
    if not list then
        return nil
    end
    local made = loaded(tool, list)
    values[tool] = made
    return made
end

local function send(tool: string)
    local list = Lists.listOf(tool)
    local toolValues = valuesOf(tool)
    if list and toolValues then
        list.send(toolValues)
    end
end

-- A mod that reloads can change its tools' settings, so their
-- values are made again from what was saved.
Shared.onToolsChanged(function()
    for tool in values do
        if not Lists.LISTS[tool] then
            values[tool] = nil
        end
    end
end)

local function load()
    saved = Storage.get(STORAGE_KEY, {} :: { [string]: any })
    for tool in Lists.LISTS do
        valuesOf(tool)
    end
end

local function get(tool: string, id: string): any
    local toolValues = valuesOf(tool)
    return if toolValues then toolValues[id] else nil
end

-- Gives back whether the value was taken.
local function set(tool: string, id: string, value: any): boolean
    local setting = settingOf(tool, id)
    local kept = if setting then fitted(setting, value) else nil
    if kept == nil then
        return false
    end
    (valuesOf(tool) :: { [string]: any })[id] = kept
    save()
    send(tool)
    return true
end

-- Several at once, each checked the way `set` checks one, and the
-- server told once (a preset loading). Gives back how many were taken.
local function setMany(tool: string, changes: { [string]: any }): number
    local toolValues = valuesOf(tool)
    if not toolValues then
        return 0
    end
    local taken = 0
    for id, value in changes do
        local setting = settingOf(tool, id)
        local kept = if setting then fitted(setting, value) else nil
        if kept ~= nil then
            toolValues[id] = kept
            taken += 1
        end
    end
    if taken > 0 then
        save()
        send(tool)
    end
    return taken
end

-- The server starts with the defaults, so it hears every saved
-- setting once you're in a game.
local function sendAll()
    for _, tool in Shared.allTools() do
        send(tool.name)
    end
end

load()

-- Every value of one tool, by setting id, or nil for a tool with no
-- settings.
local function all(tool: string): { [string]: any }?
    return valuesOf(tool)
end

return table.freeze({ get = get, set = set, setMany = setMany, sendAll = sendAll, settingOf = settingOf, all = all })
