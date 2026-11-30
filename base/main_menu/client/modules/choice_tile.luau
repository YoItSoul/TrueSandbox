--!strict

-- ============================================================
-- The main menu: a tile for the game mode or the map
-- ============================================================
-- A raised card with the picture, what the tile is ("Game mode"),
-- the name, a line about it, and how to change it. Pressing the
-- card opens the full-screen picker (picker.luau) for every
-- choice. With nine choices or fewer, arrows under the card step
-- through them in place, and say what they step through and where
-- you are ("Map 2 of 6"), so nothing is hidden behind a gesture.
--
-- The arrows sit under the card, not inside it: the arrow keys and
-- the d-pad move from the card down to them.
-- ============================================================

local Layout = require("./layout")
local Picture = require("./picture")

local MOST_STEPPED = 9
local ABOUT_LINES = 3

export type Shown = {
    name: string,
    about: string,
    look: Picture.Look,
    change: string,
    position: number,
    count: number,
}

export type Tile = {
    card: UICard,
    previous: UIButton,
    following: UIButton,
    show: (shown: Shown) -> (),
}

export type Handlers = {
    open: () -> (),
    step: (by: number) -> (),
}

local function arrow(parent: UIParent, text: string, help: string): UIButton
    return UI.button({ parent = parent, text = text, align = "center", tooltip = help })
end

local function build(parent: UIParent, caption: string, handlers: Handlers): Tile
    local column = UI.panel({ parent = parent, gap = Layout.SMALL_GAP, width = Layout.TILE_WIDTH })
    local card = UI.card({
        parent = column,
        box = "card",
        gap = Layout.TINY_GAP,
        width = Layout.TILE_WIDTH,
        height = Layout.TILE_CARD_HEIGHT,
    })
    local picture = UI.canvas({
        parent = card,
        width = Layout.TILE_INSIDE,
        height = Layout.TILE_PICTURE_HEIGHT,
        draw = function() end,
    })
    UI.label({
        parent = card,
        text = caption,
        role = "caption",
        color = UI.getTheme().colors.muted,
    })
    local name = UI.label({
        parent = card,
        text = "",
        role = "heading",
        width = Layout.TILE_INSIDE,
    })
    local about = UI.label({ parent = card, text = "", role = "small", width = Layout.TILE_INSIDE })
    local change = UI.label({
        parent = card,
        text = "",
        role = "small",
        color = UI.getTheme().colors.accent,
        width = Layout.TILE_INSIDE,
    })
    local stepper = UI.panel({
        parent = column,
        layout = "row",
        gap = Layout.SMALL_GAP,
        width = Layout.TILE_WIDTH,
    })
    local previous = arrow(stepper, "◀", `Previous {string.lower(caption)}`)
    local where = UI.label({
        parent = stepper,
        text = "",
        align = "center",
        verticalAlign = "center",
        grow = true,
    })
    local following = arrow(stepper, "▶", `Next {string.lower(caption)}`)
    card.pressed:connect(handlers.open)
    previous.pressed:connect(function()
        handlers.step(-1)
    end)
    following.pressed:connect(function()
        handlers.step(1)
    end)

    local function show(shown: Shown)
        picture.draw = Picture.drawing(shown.look)
        local sizes = UI.getTheme().sizes
        local inside = Layout.TILE_INSIDE
        name.text = UI.fit(shown.name, inside, { textSize = sizes.headingText, bold = true })
        about.text = UI.fit(shown.about, inside, { textSize = sizes.smallText, lines = ABOUT_LINES })
        change.text = shown.change
        local isStepped = shown.count > 1 and shown.count <= MOST_STEPPED
        stepper.visible = isStepped
        where.text = `{caption} {shown.position} of {shown.count}`
    end

    return { card = card, previous = previous, following = following, show = show }
end

return table.freeze({ build = build, MOST_STEPPED = MOST_STEPPED })
