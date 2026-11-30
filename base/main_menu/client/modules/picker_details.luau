--!strict

-- ============================================================
-- The main menu: what a picker says about one thing
-- ============================================================
-- Beside the grid: the picture of the tile you point at, its name,
-- who made it, how it fits (in words and a shape, never color
-- alone, so it reads the same in every colour-blind mode), what
-- it's about, and when you last played it. Under them, the button
-- that picks it, which says what it picks, or why it can't, and
-- Open in Mods.
-- ============================================================

local Layout = require("./layout")
local Picture = require("./picture")

local ABOUT_LINES = 5

export type Shown = {
    id: string,
    name: string,
    look: Picture.Look,
    makers: string,
    mark: string,
    about: string,
    played: string,
    canPick: boolean,
    pickText: string,
}

export type Details = {
    panel: UIPanel,
    pick: UIButton,
    show: (shown: Shown?) -> (),
    showNothing: (line: string) -> (),
}

local function build(parent: UIParent, onPick: () -> ()): Details
    local inside = Layout.PICKER_DETAILS_INSIDE
    local colors = UI.getTheme().colors
    local panel = UI.panel({
        parent = parent,
        box = "card",
        gap = Layout.SMALL_GAP,
        width = Layout.PICKER_DETAILS_WIDTH,
        height = Layout.GRID_HEIGHT + Layout.GROUP_LINE_HEIGHT + Layout.SMALL_GAP,
    })
    local picture = UI.canvas({
        parent = panel,
        width = inside,
        height = math.min(math.floor(inside * 9 / 16), math.floor(Layout.GRID_HEIGHT * 0.35)),
        draw = function() end,
    })
    local name = UI.label({ parent = panel, text = "", role = "heading", width = inside })
    local makers = UI.label({
        parent = panel,
        text = "",
        role = "small",
        color = colors.muted,
        width = inside,
    })
    local mark = UI.label({
        parent = panel,
        text = "",
        role = "small",
        color = colors.accent,
        width = inside,
    })
    local pick = UI.button({
        parent = panel,
        text = "",
        style = "primary",
        align = "center",
        width = inside,
    })
    local mods = UI.button({
        parent = panel,
        text = "Open in Mods",
        style = "quiet",
        align = "center",
        width = inside,
    })
    local about = UI.label({ parent = panel, text = "", role = "small", width = inside })
    local played = UI.label({
        parent = panel,
        text = "",
        role = "small",
        color = colors.muted,
        width = inside,
    })
    local shownId: string? = nil
    pick.pressed:connect(onPick)
    mods.pressed:connect(function()
        if shownId then
            UI.openMods(shownId)
        end
    end)

    -- When the text is big and the screen holds less, only what's
    -- needed to pick shows: the line about it is on the tile anyway.
    local function showButtons(isShown: boolean)
        pick.visible = isShown
        mods.visible = isShown and not Layout.IS_SHORT
    end
    about.visible = not Layout.IS_SHORT
    played.visible = not Layout.IS_SHORT

    -- With nothing pointed at, it keeps what it showed last.
    local function show(shown: Shown?)
        if not shown then
            return
        end
        showButtons(true)
        shownId = shown.id
        picture.draw = Picture.drawing(shown.look)
        local sizes = UI.getTheme().sizes
        name.text = UI.fit(shown.name, inside, { textSize = sizes.headingText, bold = true, lines = 2 })
        makers.text = shown.makers
        mark.text = shown.mark
        about.text = UI.fit(shown.about, inside, { textSize = sizes.smallText, lines = ABOUT_LINES })
        played.text = shown.played
        pick.text = UI.fit(shown.pickText, inside - 2 * Layout.COLUMN_GAP)
        pick.enabled = shown.canPick
    end

    -- When the list is empty: what to do, and nothing to press.
    local function showNothing(_line: string)
        shownId = nil
        picture.draw = Picture.drawing({ name = "" })
        name.text = "Nothing here matches"
        makers.text = ""
        mark.text = ""
        about.text = "Try fewer letters, another tab, or Show everything again."
        played.text = ""
        showButtons(false)
    end

    return { panel = panel, pick = pick, show = show, showNothing = showNothing }
end

return table.freeze({ build = build })
