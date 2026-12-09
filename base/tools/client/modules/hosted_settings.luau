--!strict

-- ============================================================
-- The tool gun: its settings in the spawn menu
-- ============================================================
-- Tools have one home: the spawn menu's tools column. The menu lists
-- the tools, and beside the list it leaves its settings area to us,
-- so each tool shows its whole card there (settings_view.luau): its
-- presets, share code, every kind of setting, and its note. A mod
-- can't put widgets inside another mod's window, so the menu tells
-- us where that area is on the screen and whether it's showing:
--
--   "spawn_menu:tool_area" { shown, x, y, width, height }
--
-- and we keep a panel of our own exactly there. While it's hidden
-- (the menu is shut, or on Saves, Server, or Options) ours is too.
--
-- A mod that defines a tool can draw that tool's card itself, from the
-- same message: it posts "tools:own_card" { tool = "<full name>" },
-- and while that tool is picked we leave the area empty for it.
-- Without the spawn menu, E opens the tool gun's own window instead
-- (client/tool_menu.luau).
-- ============================================================

local Shared = require("../../shared/tools")
local SettingsView = require("./settings_view")

local SETTING_NAME_WIDTH = 110

type Area = { shown: boolean, x: number, y: number, width: number, height: number }

local sizes = UI.getTheme().sizes
-- A scroll keeps room for its bar and the focus ring inside each edge,
-- and text keeps TEXT_EDGE from the column's edges, as the menu's does.
local LIST_ROOM = sizes.gapMedium + 2 * (sizes.focusRing + sizes.focusGap)
local TEXT_EDGE = 10

local area: Area = { shown = false, x = 0, y = 0, width = 0, height = 0 }
local panel: UIPanel? = nil
local holder: UIPanel? = nil
local cards: { [string]: SettingsView.View } = {}
local shownCard: SettingsView.View? = nil
local madeFor = ""
local ownCards: { [string]: boolean } = {}

Messages.listen("tools:own_card", function(data: JsonValue?, _from: string)
    local tool = if type(data) == "table" then (data :: any).tool else nil
    if type(tool) == "string" then
        ownCards[tool] = true
    end
end)

local function pickedTool(): Shared.Tool
    local picked = if LocalPlayer:isValid() then LocalPlayer:getValue("tool", 1) else 1
    local tools = Shared.allTools()
    return tools[picked] or tools[1]
end

-- Made again when the area changes size, so the cards fit it.
local function make()
    if panel then
        panel:destroy()
    end
    cards = {}
    shownCard = nil
    local made = UI.panel({ anchor = "top_left", offset = { x = area.x, y = area.y }, box = "none", gap = 0, visible = false })
    panel = made
    local row = UI.panel({ parent = made, layout = "row", gap = 0 })
    UI.panel({ parent = row, box = "none", width = TEXT_EDGE, height = 1 })
    local scroll = UI.scroll({ parent = row, width = area.width - TEXT_EDGE, height = area.height, gap = 0 })
    -- Cards sit in a row in the scroll, so each keeps its own width
    -- instead of stretching to the scroll's, up to the window's edge.
    holder = UI.panel({ parent = scroll, layout = "row", box = "none", gap = 0 })
    madeFor = `{area.width}x{area.height}`
end

local function cardFor(tool: Shared.Tool): SettingsView.View
    local card = cards[tool.name]
    if not card then
        card = SettingsView.build(holder :: UIPanel, tool, {
            width = area.width - TEXT_EDGE - LIST_ROOM - TEXT_EDGE,
            nameWidth = SETTING_NAME_WIDTH,
            isFlat = true,
        })
        cards[tool.name] = card
    end
    return card
end

local function show()
    if not area.shown then
        if panel then
            panel.visible = false
        end
        return
    end
    if not panel or madeFor ~= `{area.width}x{area.height}` then
        make()
    end
    local shownPanel = panel :: UIPanel
    local tool = pickedTool()
    shownPanel.offset = { x = area.x, y = area.y }
    shownPanel.visible = not ownCards[tool.name]
    if ownCards[tool.name] then
        return
    end
    local card = cardFor(tool)
    if card ~= shownCard then
        if shownCard then
            shownCard.panel.visible = false
        end
        shownCard = card
        card.panel.visible = true
        -- A controller crossing over from the tool list comes in at
        -- the card's top, not at whatever row is level with the tool.
        shownPanel:setFocusEntry(card.panel)
    end
    card.refresh()
end

-- While the area shows, the cards are looked at each frame; while
-- it's hidden, nothing runs.
local areaFrames: Connection? = nil
local function followArea()
    if area.shown and not areaFrames then
        areaFrames = Events.Update:connect(show)
    elseif not area.shown and areaFrames then
        areaFrames:disconnect()
        areaFrames = nil
    end
end

Messages.listen("spawn_menu:tool_area", function(data: any)
    if type(data) ~= "table" then
        return
    end
    local function number(value: any): number
        return if type(value) == "number" then value else 0
    end
    area = {
        shown = data.shown == true,
        x = number(data.x),
        y = number(data.y),
        width = math.max(number(data.width), 1),
        height = math.max(number(data.height), 1),
    }
    show()
    followArea()
end)

-- A mod that defines tools changes the list: the cards are made again.
Shared.onToolsChanged(function()
    madeFor = ""
    show()
end)

local function isHosted(): boolean
    return Mod.isLoaded("spawn_menu")
end

return table.freeze({ isHosted = isHosted })
