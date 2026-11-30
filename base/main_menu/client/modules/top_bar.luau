--!strict

-- ============================================================
-- The main menu: the top bar
-- ============================================================
-- Along the top of the screen, the same on every page:
--
--   * the game's name
--   * the pages: Play, Find a server, and Join a game. They're
--     quiet buttons (style = "quiet"), and the open one is the
--     highlight pill (selected = true). With a controller, LB and
--     RB sit at each end, since they change the page.
--   * Mods, the map editor, Settings, and Voice and audio, which
--     open windows of their own. Mods is where you see what every
--     mod does, read its guide, and make a new mod of your own.
--   * Quit, at the right end, where people look for it. It asks
--     first (quit_card.luau).
--   * your name, in the bottom right corner ("Playing as"), used
--     for joining and for the title of a game you host. The game
--     remembers it (Session.playerName): until you type one, it's a
--     friendly random one like "Swift Otter 42".
--
-- At a big text size the tools go on a second line, and the page
-- moves down to make room (`height`).
-- ============================================================

local Layout = require("./layout")
local MenuKeys = require("./menu_keys")

local NAME_FIELD_WIDTH = Layout.scaled(240)
local TOOL_NAMES = { "Mods", "Map editor", "Settings", "Voice and audio", "Quit" }
local CHIP_ROOM = Layout.scaled(56)

export type TopBar = {
    bar: UIPanel,
    height: number,
    pages: { UIButton },
    mods: UIButton,
    mapEditor: UIButton?,
    quit: UIButton,
    problem: UILabel,
    nameRow: UIPanel,
    playerName: UITextField,
    showKeys: () -> (),
}

local function chip(parent: UIParent, text: string): UIPanel
    local panel = UI.panel({ parent = parent, box = "inset", visible = false })
    UI.label({ parent = panel, text = text, role = "caption", verticalAlign = "center" })
    return panel
end

local function quiet(parent: UIParent, text: string): UIButton
    return UI.button({ parent = parent, text = text, style = "quiet" })
end

local function tool(parent: UIParent, text: string): UIButton
    return UI.button({ parent = parent, text = text, style = "quiet", role = "small" })
end

-- How wide a row of quiet buttons is, with the room inside each.
local function buttonsWidth(names: { string }, size: number): number
    local sizes = UI.getTheme().sizes
    local width = 0
    for _, name in names do
        width += UI.measure(name, { textSize = size }) + 2 * sizes.gapLarge + sizes.gapTiny
    end
    return width
end

-- Whether the game's name, the pages and the tools fit on one line.
local function fitsOneRow(pageNames: { string }): boolean
    local sizes = UI.getTheme().sizes
    local title = UI.measure("True Sandbox", { textSize = sizes.titleText, bold = true })
    local total = title
        + buttonsWidth(pageNames, sizes.bodyText)
        + 2 * CHIP_ROOM
        + buttonsWidth(TOOL_NAMES, sizes.smallText)
        + 3 * Layout.BIG_GAP
    return total <= Layout.INSIDE_WIDTH
end

local function buildPages(parent: UIParent, names: { string }): ({ UIButton }, UIPanel, UIPanel)
    local row = UI.panel({ parent = parent, layout = "row", gap = Layout.TINY_GAP })
    local before = chip(row, "LB")
    local pages: { UIButton } = {}
    for index, name in names do
        local page = quiet(row, name)
        page.selected = index == 1
        table.insert(pages, page)
    end
    local after = chip(row, "RB")
    return pages, before, after
end

local function buildTools(parent: UIParent): (UIButton, UIButton?, UIButton)
    local row = UI.panel({ parent = parent, layout = "row", gap = Layout.TINY_GAP })
    local mods = tool(row, "Mods")
    mods.pressed:connect(function()
        UI.openMods()
    end)
    local mapEditor = if Session.hasMapEditor() then tool(row, "Map editor") else nil
    tool(row, "Settings").pressed:connect(UI.openSettings)
    tool(row, "Voice and audio").pressed:connect(UI.openVoiceSettings)
    return mods, mapEditor, tool(row, "Quit")
end

-- Bottom right, above the hint bar's status.
local function buildName(): (UIPanel, UITextField)
    local row = UI.panel({
        anchor = "bottom_right",
        offset = { x = -Layout.EDGE, y = -Layout.SMALL_GAP },
        layout = "row",
        box = "none",
        gap = Layout.SMALL_GAP,
        height = Layout.HINT_BAR_HEIGHT,
    })
    UI.label({ parent = row, text = "Playing as", role = "small", verticalAlign = "center" })
    return row, UI.textField({
        parent = row,
        placeholder = "Player",
        text = Session.playerName(),
        width = NAME_FIELD_WIDTH,
        tooltip = "What other players see, and the title of a game you host.",
    })
end

local function build(pageNames: { string }): TopBar
    local bar = UI.panel({
        anchor = "top_center",
        offset = { x = 0, y = Layout.GAP },
        box = "none",
        gap = Layout.SMALL_GAP,
        width = Layout.INSIDE_WIDTH,
    })
    local first =
        UI.panel({
            parent = bar,
            layout = "row",
            gap = Layout.BIG_GAP,
            width = Layout.INSIDE_WIDTH,
        })
    UI.label({ parent = first, text = "True Sandbox", role = "title", verticalAlign = "center" })
    local pages, before, after = buildPages(first, pageNames)
    local isOneRow = fitsOneRow(pageNames)
    local second = if isOneRow
        then first
        else UI.panel({
            parent = bar,
            layout = "row",
            gap = Layout.BIG_GAP,
            width = Layout.INSIDE_WIDTH,
        })
    UI.panel({ parent = second, grow = true })
    local mods, mapEditor, quit = buildTools(second)
    local nameRow, playerName = buildName()
    local problem = UI.label({
        parent = bar,
        text = "",
        role = "small",
        color = UI.getTheme().colors.red,
        visible = false,
    })

    local function showKeys()
        local isController = MenuKeys.isController()
        before.visible = isController
        after.visible = isController
    end
    showKeys()

    local sizes = UI.getTheme().sizes
    return {
        bar = bar,
        height = Layout.GAP + (if isOneRow then 1 else 2) * (sizes.control + Layout.SMALL_GAP),
        pages = pages,
        mods = mods,
        mapEditor = mapEditor,
        quit = quit,
        problem = problem,
        nameRow = nameRow,
        playerName = playerName,
        showKeys = showKeys,
    }
end

return table.freeze({ build = build })
