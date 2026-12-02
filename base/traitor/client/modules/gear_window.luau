--!strict

-- ============================================================
-- Traitor gear: the shop window
-- ============================================================
-- The window, from top to bottom:
--   1. The top: "Traitor gear", your role, and the marks you have
--      left, big, on the right.
--   2. A card for each piece of gear (client/modules/gear_card.luau).
--   3. The picked card's details, with the Buy and Close buttons.
--   4. The bottom: what you've bought this round, and the keys.
-- The window only shows things and passes on presses. What a press
-- does is up to client/gear.luau, and whether you get anything is
-- up to the server.
--
-- It uses the game's soft theme: `role` sets how big and bold words
-- are, `box` what a group sits on, and `style = "primary"` makes Buy
-- the one main button. Sizes come from UI.getTheme(), so the window
-- grows with the player's chosen UI scale. A bigger text size in the
-- game's settings leaves less room on screen, so the cards get
-- narrower (and their words wrap onto more lines) to keep the
-- window on the screen (client/modules/screen.luau), wrapping the
-- cards onto more rows when they would get too narrow.
-- ============================================================

local Gear = require("../../shared/gear")
local GearCard = require("./gear_card")
local GearPaint = require("./gear_paint")
local GearWords = require("./gear_words")
local Screen = require("./screen")

-- In pixels at the usual UI scale.
local CARD_WIDTH = 420
local LEAST_CARD_WIDTH = 280
local LEAST_WIDTH = 1000
local MARKS_WIDTH = 420
local BUY_WIDTH = 320
local CLOSE_WIDTH = 160
local KEYS_WIDTH = 440
-- The screen the game's UI is laid out on, and the room kept round
-- the window: its own edges and a margin.
local ROOM_AROUND = 160

-- What the window shows. client/gear.luau keeps it up to date.
-- `owned` says which gear you carry now, by name.
export type View = {
    role: string,
    items: { Gear.Item },
    marks: number,
    picked: number,
    bought: { string },
    owned: { [string]: boolean },
}

export type Presses = {
    card: (index: number) -> (),
    buy: () -> (),
    close: () -> (),
}

export type Window = {
    show: (view: View) -> (),
    focusPicked: () -> (),
    destroy: () -> (),
}

type Details = {
    name: UILabel,
    howToUse: UILabel,
    buy: UIButton,
}

type Footer = {
    bought: UILabel,
    keys: UILabel,
}

-- The widest the inside can be at the player's text size.
local function widestInside(): number
    return Screen.fitWidth(math.huge, ROOM_AROUND / 2)
end

-- How wide the inside of the window is: room for every card, never
-- narrower than the top line needs, and never wider than the screen.
local function innerWidth(count: number): number
    local theme = UI.getTheme()
    local cards = count * CARD_WIDTH * theme.scale + (count - 1) * theme.sizes.gapLarge
    return math.min(math.max(cards, LEAST_WIDTH * theme.scale), widestInside())
end

-- ============================================================
-- 1. The top
-- ============================================================

local function buildTop(root: UIPanel, view: View, width: number): UICanvas
    local theme = UI.getTheme()
    local sizes = theme.sizes
    local marksWidth = MARKS_WIDTH * theme.scale
    local top = UI.panel({ parent = root, layout = "row", gap = sizes.gapMedium })
    local titleSide = UI.panel({
        parent = top,
        layout = "row",
        gap = sizes.gapMedium,
        width = width - marksWidth - sizes.gapMedium,
    })
    UI.label({ parent = titleSide, text = GearWords.windowTitle(view.role), role = "title" })
    GearPaint.roleTag(titleSide, view.role)
    return GearPaint.marksLeft(top, marksWidth, function()
        return view.marks
    end)
end

-- ============================================================
-- 2. The cards
-- ============================================================

local function buildCards(root: UIPanel, view: View, presses: Presses): { GearCard.Card }
    local sizes = UI.getTheme().sizes
    local count = #view.items
    local inner = innerWidth(count)
    local least = LEAST_CARD_WIDTH * UI.getTheme().scale
    local columns = Screen.columns(inner, least, sizes.gapLarge, 1, math.max(1, count))
    local cardWidth = (inner - (columns - 1) * sizes.gapLarge) / columns
    local row = UI.panel({ parent = root, layout = "grid", columns = columns, gap = sizes.gapLarge })
    local cards: { GearCard.Card } = {}
    for index, item in view.items do
        local card = GearCard.create(row, item, cardWidth)
        card.widget.pressed:connect(function()
            presses.card(index)
        end)
        table.insert(cards, card)
    end
    return cards
end

-- ============================================================
-- 3. The details, Buy, and Close
-- ============================================================
-- The buttons sit in a column of their own, so they keep their
-- usual height however tall the words beside them are.

local function buildButtons(details: UIPanel, presses: Presses): UIButton
    local theme = UI.getTheme()
    local column = UI.panel({ parent = details })
    local row = UI.panel({ parent = column, layout = "row", gap = theme.sizes.gapSmall })
    local buy = UI.button({
        parent = row,
        text = "",
        style = "primary",
        align = "center",
        width = BUY_WIDTH * theme.scale,
    })
    local close = UI.button({
        parent = row,
        text = "Close",
        align = "center",
        width = CLOSE_WIDTH * theme.scale,
    })
    buy.pressed:connect(presses.buy)
    close.pressed:connect(presses.close)
    return buy
end

local function buildDetails(root: UIPanel, presses: Presses, width: number): Details
    local theme = UI.getTheme()
    local sizes = theme.sizes
    local buttonsWidth = (BUY_WIDTH + CLOSE_WIDTH) * theme.scale + sizes.gapSmall
    local textWidth = width - sizes.gapMedium * 2 - sizes.gapLarge - buttonsWidth
    local details = UI.panel({ parent = root, layout = "row", box = "inset", gap = sizes.gapLarge })
    local words = UI.panel({ parent = details, gap = sizes.gapTiny, width = textWidth })
    local name = UI.label({ parent = words, text = "", role = "heading" })
    local howToUse = UI.label({ parent = words, text = "", role = "small", width = textWidth })
    local buy = buildButtons(details, presses)
    return { name = name, howToUse = howToUse, buy = buy }
end

local function buyText(item: Gear.Item, view: View): string
    if view.owned[item.name] then
        return GearWords.HAVE_IT
    elseif view.marks < item.cost then
        return GearWords.needMore(item.cost, view.marks)
    end
    return `Buy for {GearWords.marks(item.cost)}`
end

local function showDetails(details: Details, view: View)
    local item = view.items[view.picked]
    if not item then
        return
    end
    details.name.text = item.title
    details.howToUse.text = item.howToUse
    details.buy.text = buyText(item, view)
    details.buy.enabled = view.marks >= item.cost and not view.owned[item.name]
end

-- ============================================================
-- 4. The bottom
-- ============================================================
-- Key help draws the keys the player has chosen (rich text), leaves
-- out a key with nothing on the device in use, and goes away when
-- they turn hints off in the game's settings.

local function hasKey(action: string): boolean
    return Input.action(action).keyText ~= nil
end

local function keyHelp(count: number): string
    if not Accessibility.current().hints or count == 0 then
        return ""
    end
    local last = `traitor_gear_{count}`
    local parts = {}
    if count == 1 and hasKey(last) then
        table.insert(parts, `<key={last}> buys`)
    elseif hasKey("traitor_gear_1") and hasKey(last) then
        table.insert(parts, `<key=traitor_gear_1> to <key={last}> buy`)
    end
    if hasKey("traitor_gear") then
        table.insert(parts, "<key=traitor_gear> closes")
    end
    return table.concat(parts, "  ·  ")
end

local function buildFooter(root: UIPanel, width: number): Footer
    local theme = UI.getTheme()
    local sizes = theme.sizes
    local keysWidth = KEYS_WIDTH * theme.scale
    local row = UI.panel({ parent = root, layout = "row", gap = sizes.gapMedium })
    local bought = UI.label({
        parent = row,
        text = "",
        role = "small",
        width = width - keysWidth - sizes.gapMedium,
    })
    local keys = UI.label({
        parent = row,
        text = "",
        rich = true,
        role = "small",
        align = "end",
        width = keysWidth,
    })
    return { bought = bought, keys = keys }
end

-- "the decoy and the med kit", from the titles "Decoy" and "Med kit".
local function boughtList(titles: { string }): string
    local named = {}
    for _, title in titles do
        table.insert(named, `the {string.lower(title)}`)
    end
    if #named == 1 then
        return named[1]
    end
    return `{table.concat(named, ", ", 1, #named - 1)} and {named[#named]}`
end

local function showFooter(footer: Footer, view: View)
    footer.bought.text = if #view.bought > 0
        then `You've bought {boughtList(view.bought)} this round.`
        else "You haven't bought anything this round."
    footer.keys.text = keyHelp(#view.items)
end

-- ============================================================
-- The whole window
-- ============================================================

local function open(view: View, presses: Presses): Window
    local width = innerWidth(#view.items)
    local root = UI.panel({ anchor = "center", gap = UI.getTheme().sizes.gapLarge })
    local marks = buildTop(root, view, width)
    local cards = buildCards(root, view, presses)
    local details = buildDetails(root, presses, width)
    local footer = buildFooter(root, width)

    local function show(shown: View)
        for index, card in cards do
            card.show({
                marks = shown.marks,
                isPicked = index == shown.picked,
                isOwned = shown.owned[shown.items[index].name] == true,
            })
        end
        marks:redraw()
        showDetails(details, shown)
        showFooter(footer, shown)
    end

    local function focusPicked()
        local card = cards[view.picked]
        if card then
            card.widget:focus()
        end
    end

    local function destroy()
        root:destroy()
    end

    show(view)
    return { show = show, focusPicked = focusPicked, destroy = destroy }
end

return table.freeze({ open = open })
