--!strict

-- ============================================================
-- The tool gun: the tool menu's window
-- ============================================================
-- A window in the game's sharp look:
--
--   Tool gun
--   the tools by category  |  the picked tool's card
--                                                  Done
--
-- Every tool is a quiet button (style = "quiet"), three to a line
-- under its category's caption, in the order the spawn menu lists
-- them: each category where its first tool comes. client/tool_menu.luau
-- makes the picked one the highlight pill.
--
-- The tools and the settings each sit in a scroll as tall as the
-- screen has room for (bodyHeight), so the whole window fits on any
-- screen and at any text size, it stays the same size whichever
-- tool is picked, and the tool buttons never move under the
-- pointer. Picking a tool with the arrow keys scrolls the list to
-- it. The settings are as wide as the screen has room for too, up
-- to SETTINGS_WIDTH, and client/tool_menu.luau makes the window
-- again when the screen changes size. An empty panel that grows
-- keeps Done at the right edge however wide the tools came out. A scroll keeps room for
-- the focus ring inside each edge, and its bar takes gapMedium, so
-- a card in it is LIST_ROOM narrower than the scroll. Each tool's
-- card comes from settings_view.luau. Tools other mods define come
-- after the tool gun's own (Shared.allTools).
--
-- Each card is made the first time its tool is shown (cardFor),
-- not with the window: the cards' sliders, fields, and dropdowns
-- are most of the window, and a player looks at a few of them.
-- ============================================================

local Shared = require("../../shared/tools")
local SettingsView = require("./settings_view")

-- Three narrow columns keep the list dense: every tool fits without
-- scrolling at 1920 x 1080, and the longest name ("Physical
-- properties") still fits its button.
local TOOL_COLUMNS = 3
local TOOL_WIDTH = 196
local SETTINGS_WIDTH = 620
local LEAST_SETTINGS_WIDTH = 420
local MOST_BODY_HEIGHT = 720
local LEAST_BODY_HEIGHT = 240
local SETTING_NAME_WIDTH = 220
local DONE_WIDTH = 200

export type Window = {
    panel: UIPanel,
    toolButtons: { UIButton },
    leadRightTo: (target: UIWidget) -> (),
    cardFor: (tool: Shared.Tool) -> SettingsView.View,
    done: UIButton,
}

local sizes = UI.getTheme().sizes
local LIST_ROOM = sizes.gapMedium + 2 * (sizes.focusRing + sizes.focusGap)
local TOOLS_WIDTH = TOOL_COLUMNS * TOOL_WIDTH + (TOOL_COLUMNS - 1) * sizes.gapTiny + LIST_ROOM
-- What the window needs around its two scrolls: above and below,
-- the heading, Done, and the gaps between them; on every side, the
-- window's own edge and a margin to the screen's.
local EDGE_ROOM = 4 * sizes.gapHuge
local OUTSIDE_ROOM = 2 * sizes.control + 2 * sizes.gapMedium + EDGE_ROOM

local function bodyHeight(): number
    local _, height = UI.screenSize()
    return math.clamp(math.floor(height - OUTSIDE_ROOM), LEAST_BODY_HEIGHT, MOST_BODY_HEIGHT)
end

local function settingsWidth(): number
    local width = UI.screenSize()
    local room = math.floor(width - TOOLS_WIDTH - sizes.gapLarge - EDGE_ROOM)
    return math.clamp(room, LEAST_SETTINGS_WIDTH, SETTINGS_WIDTH)
end

-- Each category's tools, as places in `tools`, with the categories
-- in the order their first tools come.
type Group = { name: string, places: { number } }

local function byCategory(tools: { Shared.Tool }): { Group }
    local groups: { Group } = {}
    local groupOf: { [string]: Group } = {}
    for place, tool in tools do
        local group = groupOf[tool.category]
        if not group then
            group = { name = tool.category, places = {} }
            groupOf[tool.category] = group
            table.insert(groups, group)
        end
        table.insert(group.places, place)
    end
    return groups
end

-- Whether this player may use a tool. Until the server has told
-- this game the player's permissions, a tool that needs one is left out.
local function mayUse(tool: Shared.Tool): boolean
    local needs = Shared.permissionFor(tool)
    return needs == nil or Permissions.has(LocalPlayer, needs)
end

-- Right from the last tool shown in a row goes to the picked tool's
-- card (`leadRightTo`), not to whichever setting is level with it.
type ToolList = { buttons: { UIButton }, leadRightTo: (target: UIWidget) -> () }

local function buildToolButtons(list: UIScroll): ToolList
    local tools = Shared.allTools()
    local buttons: { UIButton } = {}
    local groups = byCategory(tools)
    local rightTarget: UIWidget? = nil
    local function linkRowEnds()
        for _, group in groups do
            local shown = 0
            local visiblePlaces = {}
            for _, place in group.places do
                if buttons[place].visible then
                    table.insert(visiblePlaces, place)
                end
            end
            for _, place in visiblePlaces do
                shown += 1
                local isRowEnd = shown % TOOL_COLUMNS == 0 or shown == #visiblePlaces
                buttons[place]:setFocusNext("right", if isRowEnd then rightTarget else nil)
            end
        end
    end
    for _, group in groups do
        UI.label({ parent = list, text = group.name, role = "caption" })
        local grid = UI.panel({ parent = list, layout = "grid", columns = TOOL_COLUMNS, gap = sizes.gapTiny })
        for _, place in group.places do
            buttons[place] =
                UI.button({ parent = grid, text = Shared.titleOf(tools[place]), style = "quiet", width = TOOL_WIDTH })
        end
    end
    -- A tool only some players may use (Shared.permissionFor) shows only for
    -- them, and comes or goes as their permissions change.
    local function showAllowed()
        for place, button in buttons do
            button.visible = mayUse(tools[place])
        end
        linkRowEnds()
    end
    showAllowed()
    Events.PermissionsChanged:connect(showAllowed)
    return {
        buttons = buttons,
        leadRightTo = function(target)
            rightTarget = target
            linkRowEnds()
        end,
    }
end

-- The scroll the cards go in, and what makes a tool's card the
-- first time it's asked for and hands back the same one after.
local function cardMaker(scroll: UIScroll): (tool: Shared.Tool) -> SettingsView.View
    local look: SettingsView.Look = {
        width = scroll.width - LIST_ROOM - 2 * sizes.gapMedium,
        nameWidth = SETTING_NAME_WIDTH,
    }
    local cards: { [string]: SettingsView.View } = {}
    return function(tool: Shared.Tool): SettingsView.View
        local card = cards[tool.name]
        if not card then
            card = SettingsView.build(scroll, tool, look)
            cards[tool.name] = card
        end
        return card
    end
end

local function build(): Window
    local panel = UI.panel({ anchor = "center", gap = sizes.gapMedium, visible = false })
    UI.label({ parent = panel, text = "Tool gun", role = "heading" })
    local body = UI.panel({ parent = panel, layout = "row", gap = sizes.gapLarge })
    local height = bodyHeight()
    local list = UI.scroll({ parent = body, width = TOOLS_WIDTH, height = height, gap = sizes.gapSmall })
    local settings = UI.scroll({ parent = body, width = settingsWidth(), height = height })
    local toolList = buildToolButtons(list)
    local cardFor = cardMaker(settings)
    local bottom = UI.panel({ parent = panel, layout = "row", gap = sizes.gapLarge })
    UI.panel({ parent = bottom, box = "none", grow = true })
    local done = UI.button({
        parent = bottom,
        text = "Done",
        style = "primary",
        align = "center",
        width = DONE_WIDTH,
    })
    return {
        panel = panel,
        toolButtons = toolList.buttons,
        leadRightTo = toolList.leadRightTo,
        cardFor = cardFor,
        done = done,
    }
end

return table.freeze({ build = build })
