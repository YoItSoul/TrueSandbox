--!strict

-- ============================================================
-- The spawn menu: one tile
-- ============================================================
-- Every spawnable thing is a card: a picture of its model (drawn
-- by the game, see UI.image) and its name underneath. A card with
-- no `box` is a "tile": rounded, raised, with small edges, and
-- lighter when pointed at. Names are the theme's small text, so
-- even "Air conditioner" fits, and get two lines at most
-- (short_text.luau), so every tile is the same height. A short
-- line can take the second line's place: whether it's locked or a
-- favorite, in words rather than just a color.
--
-- Cards tell us when they're clicked, right-clicked, or pointed
-- at (with the mouse, or the arrow keys and d-pad, which also
-- draw the white focus ring), and the menu decides what that
-- means.
--
-- A tile is made once (`new`) and then shows one thing after
-- another (`fill`): tiles.luau keeps them and says why. So a tile
-- remembers what it shows, and its handlers ask it what that is
-- when they run. Setting a part to what it already shows costs
-- nothing, so `fill` sets every part each time.
-- ============================================================

local Catalog = require("./catalog")
local Layout = require("./layout")
local Memory = require("./memory")
local ShortText = require("./short_text")

local LINE_HEIGHT_PER_PIXEL = 1.36
local NAME_LINES = 2
local BOLD_ROOM = 0.9

export type Handlers = {
    pick: (Catalog.Entry) -> (),
    point: (entry: Catalog.Entry?, tileMiddle: number?) -> (),
    select: (Catalog.Entry) -> (),
}

-- A tile's widgets, and what it shows now. The picture, the
-- initials, and the marks line are made the first time a thing
-- needs them, so a tile that only ever shows models never makes
-- initials.
export type Tile = {
    card: UICard,
    square: UIPanel,
    picture: UIImage?,
    initials: UILabel?,
    text: UIPanel,
    name: UILabel,
    marks: UILabel?,
    middle: number,
    entry: Catalog.Entry?,
    isPointed: boolean,
    isDressed: boolean,
}

local function initialsOf(name: string): string
    local letters = ""
    for word in string.gmatch(name, "%a+") do
        letters ..= string.upper(string.sub(word, 1, 1))
    end
    return string.sub(letters, 1, 2)
end

-- The marks that fit on one line under a name, most important
-- first: "Locked · Favorite", or "" when there are none.
local function marksOf(entry: Catalog.Entry, memory: Memory.Memory): string
    local marks = {}
    if entry.isLocked then
        table.insert(marks, "Locked")
    end
    if table.find(memory.favorites, entry.id) then
        table.insert(marks, "Favorite")
    end
    local room = Layout.PICTURE_SIZE * BOLD_ROOM
    return ShortText.joinWhileFits(marks, room, UI.getTheme().sizes.smallText)
end

-- How far across the screen the middle of a tile is, from its
-- place in the grid.
local function middleOfTile(index: number): number
    local column = (index - 1) % Layout.GRID_COLUMNS
    local step = Layout.TILE_WIDTH + Layout.GRID_GAP
    return Layout.MIDDLE_LEFT + Layout.RING_ROOM + column * step + Layout.TILE_WIDTH / 2
end

-- ============================================================
-- Making a tile
-- ============================================================

-- An empty tile, number `index` in the grid: the square its
-- picture goes in, and room for two lines under it, so every tile
-- is the same height.
local function new(grid: UIPanel, index: number, handlers: Handlers): Tile
    local size = Layout.PICTURE_SIZE
    local textSize = UI.getTheme().sizes.smallText
    local card = UI.card({ parent = grid, gap = Layout.TINY_GAP, width = Layout.TILE_WIDTH })
    local square = UI.panel({ parent = card, width = size, height = size })
    local textHeight = math.ceil(NAME_LINES * textSize * LINE_HEIGHT_PER_PIXEL)
    local text = UI.panel({ parent = card, height = textHeight })
    local tile: Tile = {
        card = card,
        square = square,
        picture = nil,
        initials = nil,
        text = text,
        name = UI.label({ parent = text, text = "", role = "small", width = size }),
        marks = nil,
        middle = middleOfTile(index),
        entry = nil,
        isPointed = false,
        isDressed = false,
    }
    card.pressed:connect(function()
        if tile.entry then
            handlers.pick(tile.entry)
        end
    end)
    card.secondaryPressed:connect(function()
        if tile.entry then
            handlers.select(tile.entry)
        end
    end)
    card.hoverChanged:connect(function(isPointing)
        tile.isPointed = isPointing
        handlers.point(if isPointing then tile.entry else nil, tile.middle)
    end)
    return tile
end

-- The parts made the first time they're needed.
local function newPicture(tile: Tile, model: string): UIImage
    local size = Layout.PICTURE_SIZE
    return UI.image({ parent = tile.square, model = model, width = size, height = size })
end

local function newInitials(tile: Tile): UILabel
    local size = Layout.PICTURE_SIZE
    return UI.label({
        parent = tile.square,
        text = "",
        role = "title",
        align = "center",
        verticalAlign = "center",
        width = size,
        height = size,
    })
end

local function newMarks(tile: Tile): UILabel
    local width = Layout.PICTURE_SIZE
    return UI.label({ parent = tile.text, text = "", role = "caption", width = width })
end

-- ============================================================
-- Changing what a tile shows
-- ============================================================

-- A picture of the model, wearing the parts the item gives it (one
-- model can be several items, each an outfit). A new model or new
-- parts blank the picture until the game has drawn it; the same
-- again changes nothing. A tile only touches parts once some item
-- has given it some, so a tile that never shows an outfit leaves
-- them alone.
local function showModel(tile: Tile, model: string, item: SpawnItem)
    local picture = tile.picture or newPicture(tile, model)
    tile.picture = picture
    picture.model = model
    local isDressed = item.parts ~= nil or item.partColors ~= nil
    if isDressed or tile.isDressed then
        picture.parts = item.parts or {}
        picture.partColors = item.partColors or {}
        tile.isDressed = isDressed
    end
    picture.visible = true
    if tile.initials then
        tile.initials.visible = false
    end
end

-- Things without a model show their initials, in the middle of
-- the square, so every tile lines up.
local function showInitials(tile: Tile, name: string)
    local label = tile.initials or newInitials(tile)
    tile.initials = label
    label.text = initialsOf(name)
    label.visible = true
    if tile.picture then
        tile.picture.visible = false
    end
end

-- Under the picture, room for two lines: the name, or one line of
-- name and one of marks. A locked thing's name is dimmed.
local function showText(tile: Tile, entry: Catalog.Entry, memory: Memory.Memory)
    local theme = UI.getTheme()
    local marks = marksOf(entry, memory)
    local nameLines = if marks == "" then NAME_LINES else 1
    local size = Layout.PICTURE_SIZE
    local name = ShortText.fit(entry.name, size, nameLines, theme.sizes.smallText)
    tile.name.text = name
    tile.name.color = if entry.isLocked then theme.colors.dim else theme.colors.text
    if marks ~= "" or tile.marks then
        local line = tile.marks or newMarks(tile)
        tile.marks = line
        line.text = marks
        line.visible = marks ~= ""
    end
end

-- Shows `entry` on the tile. If the pointer is already on it, the
-- menu hears about the new thing too, as if it had just arrived.
local function fill(tile: Tile, entry: Catalog.Entry, memory: Memory.Memory, handlers: Handlers)
    local isNew = tile.entry ~= entry
    tile.entry = entry
    if entry.model then
        showModel(tile, entry.model, entry.item)
    else
        showInitials(tile, entry.name)
    end
    showText(tile, entry, memory)
    tile.card.visible = true
    if isNew and tile.isPointed then
        handlers.point(entry, tile.middle)
    end
end

-- A tile with nothing to show hides. If the pointer was on it, the
-- menu hears that it's on nothing now, so the card about the old
-- thing goes (the thing may be one the server just took away).
local function hide(tile: Tile, handlers: Handlers)
    tile.card.visible = false
    if tile.isPointed and tile.entry then
        handlers.point(nil, nil)
    end
    tile.entry = nil
end

return table.freeze({ new = new, fill = fill, hide = hide })
