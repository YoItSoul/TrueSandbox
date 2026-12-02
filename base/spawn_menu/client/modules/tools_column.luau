--!strict

-- ============================================================
-- The spawn menu: tools
-- ============================================================
-- Tools on the right, grouped by category in sections you can
-- fold away. Click a tool to pick it, and its settings open right
-- under it (tool_settings.luau). Right-click a tool to pin it to
-- the top. With hints off in the game's settings, the tools' tips
-- and key help stay hidden.
--
-- This module doesn't know the tool gun's code. It talks to it
-- through Messages:
--
--   "tools:list"  the tool gun tells us its tools and settings
--   "tools:ask"   we ask it to tell us again
--   "tools:pick"  we pick a tool
--   "tools:set"   we change one of a tool's settings
--
-- Any mod that answers those topics shows up here too, so a
-- different tool gun can replace the base one.
-- ============================================================

local Layout = require("./layout")
local ListRow = require("./list_row")
local Memory = require("./memory")
local ToolList = require("./tool_list")
local ToolSettings = require("./tool_settings")

type Tool = ToolList.Tool

export type ToolsColumn = {
    refresh: () -> (),
    isWaitingForKey: () -> boolean,
}

local SEARCH_WIDTH = Layout.TOOLS_WIDTH - 120

local tools: { Tool } = {}
local pickedIndex = 0
local searchText = ""

-- Whether the player wants tips and key help (the game's settings).
local function hintsOn(): boolean
    return Accessibility.current().hints
end

-- What the column's shape depends on. When only values changed,
-- the settings already shown just take the new values.
local function shape(): string
    local parts = { tostring(pickedIndex), searchText, tostring(hintsOn()) }
    for _, tool in tools do
        local pin = if ToolList.isPinned(tool) then "*" else ""
        table.insert(parts, `{tool.index}{tool.name}{tool.category}{#tool.settings}{pin}`)
    end
    return table.concat(parts, "|")
end

local function pickedTool(): Tool?
    for _, tool in tools do
        if tool.index == pickedIndex then
            return tool
        end
    end
    return nil
end

local function toolRow(group: UISection, tool: Tool, onHint: (string) -> ()): UICard
    local isPicked = tool.index == pickedIndex
    local row = ListRow.build({
        parent = group,
        text = tool.name,
        width = Layout.TOOLS_ROW_WIDTH,
        isPicked = isPicked,
        tooltip = if hintsOn() then tool.hint else nil,
    }).card
    row.pressed:connect(function()
        ToolSettings.stopWaiting()
        Messages.post("tools:pick", { tool = tool.index })
    end)
    row.hoverChanged:connect(function(isPointing)
        onHint(if isPointing then `{UI.escape(tool.name)}: {tool.richHint}   Right-click pins it.` else "")
    end)
    return row
end

-- ============================================================
-- The column
-- ============================================================

local function build(parent: UIParent, onHint: (string) -> ()): ToolsColumn
    local header = UI.panel({ parent = parent, layout = "row", gap = Layout.GAP })
    UI.label({ parent = header, text = "Tools", role = "heading" })
    local search =
        UI.textField({ parent = header, placeholder = "Find a tool", width = SEARCH_WIDTH })
    local list = UI.scroll({
        parent = parent,
        width = Layout.TOOLS_WIDTH,
        height = Layout.TOOLS_LIST_HEIGHT,
        gap = Layout.SMALL_GAP,
    })
    Layout.onRefresh(function()
        list.height = Layout.TOOLS_LIST_HEIGHT
    end)
    local expanded: { [string]: boolean } = {}
    local updates: ToolSettings.Updates = {}
    local builtFor = ""

    local function showValues()
        local tool = pickedTool()
        for _, setting in if tool then tool.settings else {} do
            local update = updates[setting.id]
            if update then
                update(setting)
            end
        end
    end

    local refresh: () -> ()

    local function addGroup(name: string, members: { Tool })
        local group = UI.section({
            parent = list,
            title = name,
            expanded = expanded[name] ~= false,
            gap = Layout.TINY_GAP,
        })
        group.toggled:connect(function(isOpen)
            expanded[name] = isOpen
        end)
        for _, tool in members do
            local row = toolRow(group, tool, onHint)
            row.secondaryPressed:connect(function()
                Memory.toggleFavorite("tool:" .. tool.name)
                refresh()
            end)
            if tool.index == pickedIndex and (#tool.settings > 0 or tool.note) then
                updates = ToolSettings.build(group, tool)
            end
        end
    end

    refresh = function()
        local now = shape()
        if now == builtFor then
            showValues()
            return
        end
        builtFor = now
        list:destroyChildren()
        updates = {}
        local order, byGroup = ToolList.groups(tools, searchText)
        for _, name in order do
            addGroup(name, byGroup[name])
        end
    end

    search.changed:connect(function(text)
        searchText = text
        refresh()
    end)
    Messages.listen("tools:list", function(data, fromMod)
        local received = ToolList.read(data, fromMod)
        if received then
            tools = received.tools
            pickedIndex = received.picked
            refresh()
        end
    end)

    -- A key setting that's waiting takes the next key you press.
    Events.KeyPressed:connect(function(key)
        if ToolSettings.isWaitingForKey() then
            ToolSettings.takeKey(key)
            showValues()
        end
    end)

    Messages.post("tools:ask")
    return { refresh = refresh, isWaitingForKey = ToolSettings.isWaitingForKey }
end

return table.freeze({ build = build })
