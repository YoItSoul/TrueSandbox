--!strict

-- ============================================================
-- The spawn menu: the card that follows the pointer
-- ============================================================
-- Rest the pointer on a tile, or move onto it with the arrow keys
-- or the d-pad, and a raised card (box = "card") appears: the
-- thing's name, what sort it is and which mod it's from, whether
-- it's locked, and what you can press. It sits over the half of
-- the tiles that tile isn't on, so it never hides the side list,
-- the tools, or the tile you're on. It draws over the menu
-- (level = "popup") and lets the pointer through (clickThrough),
-- so it can never block a click either. With hints off in the
-- game's settings, the keys are left out.
-- ============================================================

local Catalog = require("./catalog")
local Layout = require("./layout")
local MenuKeys = require("./menu_keys")

local POINTER_GAP = 24
local LIKELY_HEIGHT = 360

export type HoverCard = {
    show: (entry: Catalog.Entry?, isFavorite: boolean, tileMiddle: number?) -> (),
    hide: () -> (),
}

-- One line of the key help: the key, then what it does. The key's
-- name changes with what the player plays with, so both are kept.
type KeyRow = { key: UILabel, does: UILabel }

local function keyRow(grid: UIPanel, key: string, does: string): KeyRow
    return {
        key = UI.label({ parent = grid, text = key, role = "caption" }),
        does = UI.label({ parent = grid, text = does, role = "small" }),
    }
end

-- A row shows only when its key is there to press.
local function nameKey(row: KeyRow, key: string?)
    row.key.text = key or ""
    row.key.visible = key ~= nil
    row.does.visible = key ~= nil
end

local function build(isOpen: () -> boolean): HoverCard
    local textWidth = Layout.HOVER_CARD_WIDTH - 2 * Layout.GAP
    local card = UI.panel({
        anchor = "top_left",
        box = "card",
        gap = Layout.TINY_GAP,
        width = Layout.HOVER_CARD_WIDTH,
        level = "popup",
        visible = false,
        clickThrough = true,
    })
    local title = UI.label({ parent = card, text = "", role = "heading", width = textWidth })
    local details = UI.label({ parent = card, text = "", role = "small", width = textWidth })
    local favorite = UI.label({ parent = card, text = "One of your favorites", role = "small" })
    local locked = UI.label({ parent = card, text = "Locked in this game", role = "small" })
    local keys = UI.panel({ parent = card, layout = "grid", columns = 2, gap = Layout.SMALL_GAP })
    local pickRow = keyRow(keys, "Click", "Spawn")
    local favoriteRow = keyRow(keys, "F", "Add to favorites")
    local moreRow = keyRow(keys, "Right-click", "More")

    -- Where the tile is across the screen.
    local besideX: number? = nil

    local function show(entry: Catalog.Entry?, isFavorite: boolean, tileMiddle: number?)
        card.visible = entry ~= nil
        besideX = tileMiddle
        if not entry then
            return
        end
        local colors = UI.getTheme().colors
        title.text = entry.name
        favorite.visible = isFavorite
        favorite.color = colors.accent
        locked.color = colors.yellow
        local sort = if entry.kind == "weapon" then "Weapon" else "Prop"
        details.text = `{sort} · {entry.category} · from {entry.sourceName}`
        locked.visible = entry.isLocked
        favoriteRow.does.text = if isFavorite then "Remove from favorites" else "Add to favorites"
        local said = MenuKeys.words()
        nameKey(pickRow, said.pick)
        nameKey(favoriteRow, said.favorite)
        nameKey(moreRow, said.more)
        keys.visible = Accessibility.current().hints
    end

    -- On the other half of the tiles from the tile, at the
    -- pointer's height.
    local function follow()
        local mouse = UI.mouse()
        local width = Layout.HOVER_CARD_WIDTH
        local middle = (Layout.MIDDLE_LEFT + Layout.MIDDLE_RIGHT) / 2
        local x = if (besideX or mouse.x) < middle
            then Layout.MIDDLE_RIGHT - width
            else Layout.MIDDLE_LEFT
        local lowest = math.max(Layout.BODY_TOP, Layout.BODY_BOTTOM - LIKELY_HEIGHT)
        local y = math.clamp(mouse.y - POINTER_GAP, Layout.BODY_TOP, lowest)
        card.offset = { x = x, y = y }
    end

    local function hide()
        card.visible = false
    end

    Events.Update:connect(function()
        if not card.visible then
            return
        end
        if isOpen() then
            follow()
        else
            hide()
        end
    end)

    return { show = show, hide = hide }
end

return table.freeze({ build = build })
