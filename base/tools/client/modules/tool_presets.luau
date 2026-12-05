--!strict

-- ============================================================
-- The tool gun: your presets
-- ============================================================
-- The presets you save in the tool menu (E), kept between games in
-- this mod's Storage as "toolPresets": for each tool, a list of
-- names and the settings they had. Loading one, Base's, or
-- "Defaults" sets the tool's settings through tool_values.luau, so
-- each value is checked like a change you make yourself and the
-- server hears the new settings once. The rules for names are in
-- shared/tool_presets.luau.
-- ============================================================

local Rules = require("../../shared/tool_presets")
local Lists = require("./setting_lists")
local Values = require("./tool_values")

type Preset = Rules.Preset

-- One line of a tool's presets: its name, and whether it's Base's
-- (or Defaults), which can't be deleted or saved over.
export type Entry = { name: string, isLocked: boolean }

local STORAGE_KEY = "toolPresets"
-- Where a tool's preset keeps more than its settings, like Camera
-- path's points.
local EXTRA_KEY = "extra"

type Extra = { get: () -> any, set: (any) -> () }

local saved: { [string]: { Preset } } = {}
local extras: { [string]: Extra } = {}

-- A tool whose presets keep something besides its settings: `get`
-- gives what to keep as a preset is saved, and `set` gets it back
-- as one loads.
local function keepAlso(tool: string, get: () -> any, set: (any) -> ())
    extras[tool] = { get = get, set = set }
end

-- What was kept for one tool, leaving out anything that isn't a
-- preset (a file edited by hand, or an older game's).
local function presetsIn(list: { any }): { Preset }
    local presets: { Preset } = {}
    for _, value in list do
        if Rules.isPreset(value) and #presets < Rules.MOST_PER_TOOL then
            table.insert(presets, value :: Preset)
        end
    end
    return presets
end

local function read()
    local kept = Storage.get(STORAGE_KEY, {} :: { [string]: any })
    for tool, list in if type(kept) == "table" then kept else {} do
        if type(tool) == "string" and type(list) == "table" then
            saved[tool] = presetsIn(list)
        end
    end
end

local function keep(): string?
    return Storage.set(STORAGE_KEY, saved :: any).problem
end

-- Every preset a tool offers, in the order the menu lists them:
-- Defaults, Base's, then yours.
local function entries(tool: string): { Entry }
    local list: { Entry } = { { name = Rules.DEFAULTS, isLocked = true } }
    for _, preset in Rules.builtIn(tool) do
        table.insert(list, { name = preset.name, isLocked = true })
    end
    for _, preset in saved[tool] or {} do
        table.insert(list, { name = preset.name, isLocked = false })
    end
    return list
end

local function defaultsOf(tool: string): { [string]: any }
    local values = {}
    local list = Lists.listOf(tool)
    for _, setting in if list then list.settings else {} do
        values[setting.id] = setting.default
    end
    return values
end

local function valuesOf(tool: string, name: string): { [string]: any }?
    if name == Rules.DEFAULTS then
        return defaultsOf(tool)
    end
    for _, list in { Rules.builtIn(tool), saved[tool] or {} } do
        local index = Rules.indexOf(list, name)
        if index then
            return list[index].values
        end
    end
    return nil
end

-- Sets the tool's settings to the preset's. Gives back whether any
-- setting it has still fits the tool.
local function load(tool: string, name: string): boolean
    local values = valuesOf(tool, name)
    if values == nil then
        return false
    end
    local extra = extras[tool]
    local kept = values[EXTRA_KEY]
    if extra and kept ~= nil then
        extra.set(kept)
    end
    return Values.setMany(tool, values) > 0 or (extra ~= nil and kept ~= nil)
end

-- Whether you have a preset of that name for the tool, so saving
-- would replace it.
local function has(tool: string, typed: string): boolean
    local name = Rules.cleanName(typed)
    return name ~= nil and Rules.indexOf(saved[tool] or {}, name) ~= nil
end

-- Saves the tool's settings as they are now. Gives back the name it
-- was saved as, or nil and why not.
local function save(tool: string, typed: string): (string?, string?)
    local now = Values.all(tool)
    if not now then
        return nil, "This tool has no settings to save."
    end
    local extra = extras[tool]
    if extra then
        now = table.clone(now)
        now[EXTRA_KEY] = extra.get()
    end
    local list, problem = Rules.withSaved(tool, saved[tool] or {}, typed, now)
    if not list then
        return nil, problem
    end
    local before = saved[tool]
    saved[tool] = list
    local storing = keep()
    if storing then
        saved[tool] = before
        return nil, storing
    end
    return Rules.cleanName(typed), nil
end

-- Deletes one of your presets. Gives back why not, or nil once it's
-- gone.
local function delete(tool: string, name: string): string?
    if Rules.isReserved(tool, name) then
        return "Built-in presets can't be deleted."
    end
    local before = saved[tool]
    saved[tool] = Rules.without(before or {}, name)
    local storing = keep()
    if storing then
        saved[tool] = before
    end
    return storing
end

read()

return table.freeze({
    entries = entries,
    load = load,
    has = has,
    save = save,
    delete = delete,
    keepAlso = keepAlso,
})
