--!strict

-- ============================================================
-- The tool gun: presets for tool settings
-- ============================================================
-- A preset is a name and some of one tool's settings. Loading one
-- sets only the settings it has, each checked like a change you
-- make yourself (numbers stay in range, choices stay in their list),
-- so a preset saved before a tool's settings changed still loads
-- whatever fits, and the rest stay as they are.
--
-- Every tool with settings offers "Defaults", then Base's own
-- presets below, which can't be deleted, then the ones each player
-- saves in the tool menu (E). Players' presets stay on their own
-- computer (client/modules/tool_presets.luau). Tools are named as
-- the tool gun names them: a defined tool by its full name, like
-- "tools:rope".
--
-- The rules for names and lists are here, apart from the menu, so
-- they're the same wherever presets are kept.
-- ============================================================

export type Preset = { name: string, values: { [string]: any } }

local MOST_PER_TOOL = 32
local LONGEST_NAME = 40
local DEFAULTS = "Defaults"

-- Base's presets, for the tools where a starting point helps most.
-- Each sets only what it's about, so Strength and keys stay yours.
local BUILT_IN: { [string]: { Preset } } = {
    ["tools:rope"] = {
        { name = "Slack", values = { tension = 0.3 } },
        { name = "Taut", values = { tension = 1 } },
        { name = "Through things", values = { collide = false } },
    },
    ["tools:thruster"] = {
        { name = "Gentle", values = { force = 100 } },
        { name = "Strong", values = { force = 500 } },
    },
    ["tools:elastic"] = {
        { name = "Bouncy", values = { stiffness = 300, damping = 0 } },
        { name = "Firm", values = { stiffness = 3000, damping = 200 } },
    },
}

local function isSameName(first: string, second: string): boolean
    return string.lower(first) == string.lower(second)
end

-- A name as typed, with spaces at the ends taken off and runs of
-- spaces made one, or nil when it's empty or too long.
local function cleanName(typed: string): string?
    local name = string.gsub(string.gsub(typed, "^%s+", ""), "%s+$", "")
    name = string.gsub(name, "%s+", " ")
    if name == "" or utf8.len(name) == nil or (utf8.len(name) :: number) > LONGEST_NAME then
        return nil
    end
    return name
end

local function builtIn(tool: string): { Preset }
    return BUILT_IN[tool] or {}
end

-- Whether a name belongs to "Defaults" or one of Base's presets, so a
-- player can't save over it.
local function isReserved(tool: string, name: string): boolean
    if isSameName(name, DEFAULTS) then
        return true
    end
    for _, preset in builtIn(tool) do
        if isSameName(preset.name, name) then
            return true
        end
    end
    return false
end

local function indexOf(list: { Preset }, name: string): number?
    for index, preset in list do
        if isSameName(preset.name, name) then
            return index
        end
    end
    return nil
end

-- A preset as it was kept: a name that would still be taken, and a
-- table of values keyed by text. Anything else is left out when
-- presets are read back.
local function isPreset(value: any): boolean
    if type(value) ~= "table" or type(value.name) ~= "string" or type(value.values) ~= "table" then
        return false
    end
    if cleanName(value.name) ~= value.name then
        return false
    end
    for id in value.values do
        if type(id) ~= "string" then
            return false
        end
    end
    return true
end

-- The list with a preset saved in it: a new one at the end, or one of
-- the same name replaced where it was. Gives back the new list, or
-- nil and why it can't be saved.
local function withSaved(tool: string, list: { Preset }, typed: string, values: { [string]: any }): ({ Preset }?, string?)
    local name = cleanName(typed)
    if not name then
        return nil, `Give it a name of 1 to {LONGEST_NAME} letters.`
    end
    if isReserved(tool, name) then
        return nil, `"{name}" is one of the built-in presets. Pick another name.`
    end
    local saved = table.clone(list)
    local preset = { name = name, values = table.clone(values) }
    local index = indexOf(saved, name)
    if index then
        saved[index] = preset
    elseif #saved >= MOST_PER_TOOL then
        return nil, `This tool has {MOST_PER_TOOL} presets, the most it can keep. Delete one first.`
    else
        table.insert(saved, preset)
    end
    return saved, nil
end

-- The list without the preset of that name.
local function without(list: { Preset }, name: string): { Preset }
    local kept = {}
    for _, preset in list do
        if not isSameName(preset.name, name) then
            table.insert(kept, preset)
        end
    end
    return kept
end

return table.freeze({
    DEFAULTS = DEFAULTS,
    MOST_PER_TOOL = MOST_PER_TOOL,
    LONGEST_NAME = LONGEST_NAME,
    builtIn = builtIn,
    cleanName = cleanName,
    isReserved = isReserved,
    isPreset = isPreset,
    indexOf = indexOf,
    withSaved = withSaved,
    without = without,
})
