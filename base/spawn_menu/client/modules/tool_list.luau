--!strict

-- ============================================================
-- The spawn menu: the tool gun's list of tools
-- ============================================================
-- The tool gun sends its tools and their settings as a message
-- ("tools:list"). A message comes from another mod, so every
-- field is checked before we use it: a broken or different tool
-- gun can't break the menu.
--
-- Tools are shown in groups: the ones you pinned first, then
-- each category in the order the tool gun lists them.
-- ============================================================

local Memory = require("./memory")

export type Setting = {
    id: string,
    label: string,
    kind: string,
    value: any,
    default: any,
    min: number?,
    max: number?,
    step: number?,
    unit: string?,
    -- A word shown at the top of a slider instead of the number, like Strength's "Unbreakable".
    maxText: string?,
    options: { string }?,
    help: string?,
}

export type Tool = {
    index: number,
    name: string,
    hint: string,
    category: string,
    settings: { Setting },
    note: string?,
    source: string,
}

-- hostsSettings: the mod draws each tool's settings in our settings
-- area itself ("spawn_menu:tool_area"), so we leave it empty.
export type List = {
    tools: { Tool },
    picked: number,
    hostsSettings: boolean,
}

local PINNED = "Pinned"

local function textOr(value: any, fallback: string): string
    return if type(value) == "string" then value else fallback
end

local function readSetting(setting: any): Setting
    return {
        id = setting.id,
        label = textOr(setting.label, setting.id),
        kind = setting.kind,
        value = setting.value,
        default = setting.default,
        min = setting.min,
        max = setting.max,
        step = setting.step,
        unit = if type(setting.unit) == "string" then setting.unit else nil,
        maxText = if type(setting.maxText) == "string" then setting.maxText else nil,
        options = if type(setting.options) == "table" then setting.options else nil,
        help = if type(setting.help) == "string" then setting.help else nil,
    }
end

local function readSettings(list: any): { Setting }
    local settings = {}
    if type(list) ~= "table" then
        return settings
    end
    for _, setting in list do
        local isSetting = type(setting) == "table"
            and type(setting.id) == "string"
            and type(setting.kind) == "string"
        if isSetting then
            table.insert(settings, readSetting(setting))
        end
    end
    return settings
end

local function readTool(tool: any, fromMod: string): Tool
    return {
        index = tool.index,
        name = tool.name,
        hint = textOr(tool.hint, ""),
        category = textOr(tool.category, "Tools"),
        settings = readSettings(tool.settings),
        note = if type(tool.note) == "string" then tool.note else nil,
        source = fromMod,
    }
end

-- The list in a "tools:list" message, or nil if it isn't one.
local function read(data: JsonValue?, fromMod: string): List?
    local list = if type(data) == "table" then (data :: any) else nil
    if not list or type(list.tools) ~= "table" then
        return nil
    end
    local tools = {}
    for _, tool in list.tools do
        local isTool = type(tool) == "table"
            and type(tool.name) == "string"
            and type(tool.index) == "number"
        if isTool then
            table.insert(tools, readTool(tool, fromMod))
        end
    end
    return {
        tools = tools,
        picked = if type(list.picked) == "number" then list.picked else 0,
        hostsSettings = list.hostsSettings == true,
    }
end

local function isPinned(tool: Tool): boolean
    return table.find(Memory.current().favorites, "tool:" .. tool.name) ~= nil
end

local function matches(tool: Tool, searchText: string): boolean
    local wanted = string.lower(searchText)
    return wanted == ""
        or string.find(string.lower(tool.name), wanted, 1, true) ~= nil
        or string.find(string.lower(tool.hint), wanted, 1, true) ~= nil
end

-- Pinned first, then each category in the order its first tool
-- comes in the tool gun's list.
local function groups(tools: { Tool }, searchText: string): ({ string }, { [string]: { Tool } })
    local order: { string } = {}
    local byGroup: { [string]: { Tool } } = {}
    for _, tool in tools do
        if matches(tool, searchText) then
            local group = if isPinned(tool) then PINNED else tool.category
            if not byGroup[group] then
                byGroup[group] = {}
                table.insert(order, group)
            end
            table.insert(byGroup[group], tool)
        end
    end
    local pinnedAt = table.find(order, PINNED)
    if pinnedAt then
        table.remove(order, pinnedAt)
        table.insert(order, 1, PINNED)
    end
    return order, byGroup
end

return table.freeze({
    read = read,
    isPinned = isPinned,
    groups = groups,
})
