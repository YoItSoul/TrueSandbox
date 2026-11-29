--!strict

-- ============================================================
-- Traitor gear: one card in the shop
-- ============================================================
-- A card shows one piece of gear: its picture and price at the
-- top, then its name, what it does, and one more line:
--   * "You have it" when you carry one already, since you can only
--     carry one of each. Its price tag turns to a grey outline.
--   * "Need 1 more mark", in red, when you can't afford it yet.
--     The card stays easy to read, and the words say why, so
--     color is never the only clue.
--   * "Press again to buy" on the card you've picked, which also
--     has a highlight edge round it. The arrow keys and the d-pad
--     add the white focus ring as they move from card to card.
--   * "You can buy this" on the rest.
-- ============================================================

local Gear = require("../../shared/gear")
local GearIcons = require("./gear_icons")
local GearPaint = require("./gear_paint")
local GearWords = require("./gear_words")

local PICTURE_SIZE = 96

-- What a card shows: the marks you have, whether it's the picked
-- card, and whether you carry this gear already.
export type CardState = { marks: number, isPicked: boolean, isOwned: boolean }

export type Card = {
    widget: UICard,
    show: (state: CardState) -> (),
}

type Strip = { width: number, price: () -> GearPaint.PriceLook }

-- The picture fills the strip's height, and the price sits at its
-- right end, at whatever size the card gives the strip.

local function statusText(item: Gear.Item, state: CardState): string
    if state.isOwned then
        return GearWords.HAVE_IT
    elseif state.marks < item.cost then
        return GearWords.needMore(item.cost, state.marks)
    end
    return if state.isPicked then "Press again to buy" else "You can buy this"
end

local function statusColor(item: Gear.Item, state: CardState): Color
    local colors = UI.getTheme().colors
    if state.isOwned then
        return colors.green
    elseif state.marks < item.cost then
        return colors.red
    end
    return if state.isPicked then colors.text else colors.muted
end

local function priceLook(item: Gear.Item, state: CardState): GearPaint.PriceLook
    if state.isOwned then
        return "owned"
    end
    return if state.marks >= item.cost then "buyable" else "short"
end

-- The picture on the left and the price on the right, in one strip.
local function topStrip(card: UICard, item: Gear.Item, strip: Strip): UICanvas
    local pictureSize = math.min(PICTURE_SIZE * UI.getTheme().scale, strip.width / 2)
    return UI.canvas({
        parent = card,
        width = strip.width,
        height = pictureSize,
        draw = function(paint, width, height)
            GearIcons.draw(paint, item.name, { x = 0, y = 0, size = height })
            GearPaint.priceTag(paint, {
                item = item,
                right = width,
                look = strip.price(),
            })
        end,
    })
end

local function create(parent: UIPanel, item: Gear.Item, width: number): Card
    local sizes = UI.getTheme().sizes
    local textWidth = width - sizes.gapMedium * 2
    local price: GearPaint.PriceLook = "buyable"
    local card = UI.card({ parent = parent, box = "card", width = width, gap = sizes.gapSmall })
    local top = topStrip(card, item, {
        width = textWidth,
        price = function()
            return price
        end,
    })
    UI.label({ parent = card, text = item.title, role = "heading" })
    UI.label({ parent = card, text = item.about, role = "small", width = textWidth })
    local status = UI.label({ parent = card, text = "", role = "caption", width = textWidth })

    local function show(state: CardState)
        price = priceLook(item, state)
        card.selected = state.isPicked
        status.text = statusText(item, state)
        status.color = statusColor(item, state)
        top:redraw()
    end

    return { widget = card, show = show }
end

return table.freeze({ create = create })
