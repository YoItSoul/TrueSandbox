--!strict

-- ============================================================
-- The spawn menu: tools
-- ============================================================
-- Tools on the right, in one column under their group headings
-- (JOIN, BUILD, LOOK, POSE, ...), the picked one marked; beside the
-- column, that tool's name in big caps and its settings
-- (tool_settings.luau). Rest the pointer on a tool to see what it
-- does. Right-click a tool to pin it to the top. The menu's search
-- finds tools too.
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

local Inset = require("./inset")
local Layout = require("./layout")
local Memory = require("./memory")
local ToolList = require("./tool_list")
local ToolSettings = require("./tool_settings")

type Tool = ToolList.Tool

export type ToolsColumn = {
    refresh: () -> (),
    search: (text: string) -> (),
    isWaitingForKey: () -> boolean,
    focusPicked: () -> (),
}

local tools: { Tool } = {}
local pickedIndex = 0
local hostsSettings = false
local pickedCard: UICard? = nil
-- Every tool's row, so Right from any of them can go to the top of
-- the picked tool's card.
local rowCards: { UICard } = {}
-- A tool picked with the keyboard or a controller keeps the focus once
-- the list is made again around it.
local isFocusWanted = false
local searchText = ""

-- What the list's shape depends on. When only values changed, the
-- settings already shown just take the new values.
local function shape(): string
    local parts = { tostring(pickedIndex), searchText }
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

local function toolRow(parent: UIParent, tool: Tool, refresh: () -> ())
    local height = Layout.ROW
    -- The picked tool is filled in the accent color.
    local card = UI.card({
        parent = parent,
        style = "marked",
        box = if tool.index == pickedIndex then "accent" else nil,
        selected = tool.index == pickedIndex,
        width = Layout.TOOL_ROW_WIDTH,
        height = height,
        tooltip = if tool.hint ~= "" then tool.hint else nil,
    })
    local nameWidth = Layout.TOOL_ROW_WIDTH - 2 * Layout.CARD_EDGE
    UI.label({
        parent = card,
        text = UI.fit(tool.name, nameWidth, { textSize = UI.getTheme().sizes.bodyText }),
        verticalAlign = "center",
        width = nameWidth,
        height = height,
    })
    if tool.index == pickedIndex then
        pickedCard = card
    end
    table.insert(rowCards, card)
    card.pressed:connect(function()
        isFocusWanted = true
        ToolSettings.stopWaiting()
        Messages.post("tools:pick", { tool = tool.index })
    end)
    card.secondaryPressed:connect(function()
        Memory.toggleFavorite("tool:" .. tool.name)
        refresh()
    end)
end

-- ============================================================
-- The column
-- ============================================================

local function build(parent: UIParent): ToolsColumn
    local list = UI.scroll({
        parent = parent,
        width = Layout.TOOL_LIST_WIDTH,
        height = Layout.TOOLS_HEIGHT,
        gap = 0,
    })
    local side = UI.scroll({
        parent = parent,
        width = Layout.SETTINGS_WIDTH,
        height = Layout.TOOLS_HEIGHT,
        gap = Layout.SMALL_GAP,
    })
    local updates: ToolSettings.Updates = {}
    local builtFor = ""
    local refresh: () -> ()
    local focusPicked: () -> ()
    -- A new screen size makes the list and the settings again at
    -- their new widths.
    Layout.onRefresh(function()
        list.width = Layout.TOOL_LIST_WIDTH
        list.height = Layout.TOOLS_HEIGHT
        side.width = Layout.SETTINGS_WIDTH
        side.height = Layout.TOOLS_HEIGHT
        builtFor = ""
        refresh()
    end)

    local function showValues()
        local tool = pickedTool()
        for _, setting in if tool then tool.settings else {} do
            local update = updates[setting.id]
            if update then
                update(setting)
            end
        end
    end

    -- Right from a tool goes to the top of the picked tool's card, not
    -- to whichever setting is level with the row.
    local function leadRightTo(first: UIWidget?)
        for _, rowCard in rowCards do
            rowCard:setFocusNext("right", first)
        end
    end

    local function showSettings()
        side:destroyChildren()
        updates = {}
        local tool = pickedTool()
        -- A tool gun that draws its own cards there gets the area empty.
        if not tool or hostsSettings then
            leadRightTo(nil)
            return
        end
        local inside = Inset.column(side, Layout.SMALL_GAP)
        UI.label({ parent = inside, text = string.upper(tool.name), role = "title" })
        local first: UIWidget? = nil
        if #tool.settings > 0 or tool.note then
            updates, first = ToolSettings.build(inside, tool)
        end
        leadRightTo(first)
    end

    refresh = function()
        local now = shape()
        if now == builtFor then
            showValues()
            return
        end
        builtFor = now
        list:destroyChildren()
        pickedCard = nil
        rowCards = {}
        local order, byGroup = ToolList.groups(tools, searchText)
        for _, name in order do
            Inset.heading(list, name, Layout.TOOL_ROW_WIDTH)
            for _, tool in byGroup[name] do
                toolRow(list, tool, refresh)
            end
        end
        -- Left from a tool's card comes back to the picked tool, not
        -- to whatever row is level with where you were on the card.
        list:setFocusEntry(pickedCard)
        showSettings()
        if isFocusWanted and pickedCard then
            isFocusWanted = false
            focusPicked()
        end
    end

    Messages.listen("tools:list", function(data, fromMod)
        local received = ToolList.read(data, fromMod)
        if received then
            tools = received.tools
            pickedIndex = received.picked
            hostsSettings = received.hostsSettings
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

    local function search(text: string)
        searchText = text
        refresh()
    end

    Messages.post("tools:ask")
    -- The picked tool's row takes the focus, a frame later, once the
    -- list is laid out and can scroll to it.
    function focusPicked()
        Timers.after(0, function()
            if pickedCard then
                (pickedCard :: UICard):focus()
            end
        end)
    end

    return {
        refresh = refresh,
        search = search,
        isWaitingForKey = ToolSettings.isWaitingForKey,
        focusPicked = focusPicked,
    }
end

return table.freeze({ build = build })
