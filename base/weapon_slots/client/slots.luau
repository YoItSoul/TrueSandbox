--!strict

-- ============================================================
-- Weapon slots
-- ============================================================
-- A row along the top of the screen: one box per slot, with the
-- key that picks it and the weapons in it. An empty slot is only its
-- key, in a small box, so a row of mostly empty slots stays short. The slot in your hands
-- gets an outline and the weapon you're holding is lit up. The row
-- shows whenever what you carry or hold changes, then fades away.
--
-- Game modes sort weapons one of two ways (Weapons.getSlotStyle()):
--   "categories": keys pick the slots in order: Primary, Secondary,
--                 Melee, Tool, Utility, or the game mode's own list
--                 (Weapons.getSlots(), which the server's
--                 Weapons.setSlots sends to every player's game).
--   "numbers":    each weapon picks its own key with slotNumber, like
--                 the hand on 1 in Sandbox.
--
-- It's all one canvas: the draw function below paints the boxes,
-- and the canvas only paints again when we ask it to (redraw).

type Slot = { key: number, holds: (weapon: Weapon) -> boolean }

local function category(slot: WeaponSlot, key: number): Slot
    return { key = key, holds = function(weapon)
        return weapon.slot == slot
    end }
end

local function numbered(key: number): Slot
    return { key = key, holds = function(weapon)
        return weapon.slotNumber == key
    end }
end

local BUILT_IN: { WeaponSlot } = { "primary", "secondary", "melee", "tool", "utility" }
local NUMBERS: { Slot } = { numbered(1), numbered(2), numbered(3), numbered(4), numbered(5), numbered(6) }

local BOX_WIDTH = 184
local GAP = 12
local PADDING = 16
local KEY_SIZE = 32 -- the key cap's width and height
local LINE_HEIGHT = 30 -- one weapon's line, at the theme's small text size
local MOST_LINES = 4
local FROM_TOP = 56 -- under the game's status icons at the top
local SHOW_SECONDS = 3
local FADE_SECONDS = 0.4
-- Over the game the boxes are the theme's raised color, solid.
local HELD_OUTLINE = 3

-- ============================================================
-- Drawing
-- ============================================================

local fade = 0 -- 1 is fully shown, 0 is gone

local function faded(color: Color, alpha: number?): Color
    return Color.new(color.r, color.g, color.b, (alpha or color.a or 1) * fade)
end

local function categories(): { Slot }
    local slots: { Slot } = {}
    local listed = Weapons.getSlots()
    for index, rule in listed do
        table.insert(slots, category(rule.name, index))
    end
    if #listed == 0 then
        for index, name in BUILT_IN do
            table.insert(slots, category(name, index))
        end
    end
    return slots
end

local function slotsNow(): { Slot }
    return if Weapons.getSlotStyle() == "numbers" then NUMBERS else categories()
end

local EMPTY_WIDTH = KEY_SIZE + PADDING * 2

local function isEmpty(info: Slot): boolean
    for _, weapon in LocalPlayer.inventory do
        if info.holds(weapon) then
            return false
        end
    end
    return true
end

local function slotWidth(info: Slot): number
    return if isEmpty(info) then EMPTY_WIDTH else BOX_WIDTH
end

local function rowWidth(slots: { Slot }): number
    local width = (#slots - 1) * GAP
    for _, info in slots do
        width += slotWidth(info)
    end
    return width
end

local function heightFor(lines: number): number
    return PADDING + KEY_SIZE + 8 + lines * LINE_HEIGHT + PADDING / 2
end

-- Tall enough for the slot holding the most weapons, up to a limit.
local function boxHeight(): number
    local most = 1
    for _, info in slotsNow() do
        local count = 0
        for _, weapon in LocalPlayer.inventory do
            if info.holds(weapon) then
                count += 1
            end
        end
        most = math.max(most, count)
    end
    return heightFor(math.min(most, MOST_LINES))
end

-- The key that picks the slot, as a little key cap: filled with the
-- highlight for the slot in your hands, which also gets an outline.
local function drawKey(paint: Painter, x: number, key: number, isHeld: boolean)
    local theme = UI.getTheme()
    local text = tostring(key)
    local size = theme.sizes.smallText
    local textWidth, textHeight = UI.measure(text, { textSize = size, bold = true })
    local cap = if isHeld then theme.colors.accent else theme.colors.sunken
    paint:rect({ x = x + PADDING, y = PADDING, width = KEY_SIZE, height = KEY_SIZE, color = faded(cap), corners = theme.sizes.smallCorner })
    paint:text({
        text = text,
        x = x + PADDING + (KEY_SIZE - textWidth) / 2,
        y = PADDING + (KEY_SIZE - textHeight) / 2,
        textSize = size,
        bold = true,
        color = faded(if isHeld then theme.colors.onAccent else theme.colors.text),
    })
end

local function drawWeapons(paint: Painter, x: number, info: Slot)
    local theme = UI.getTheme()
    local active = LocalPlayer.activeWeapon
    local y = PADDING + KEY_SIZE + 8
    local shownLines = 0
    for _, weapon in LocalPlayer.inventory do
        if not info.holds(weapon) or shownLines >= MOST_LINES then
            continue
        end
        local isThisOne = active ~= nil and weapon.id == active.id
        paint:text({
            text = weapon.title,
            x = x + PADDING,
            y = y,
            textSize = theme.sizes.smallText,
            bold = isThisOne,
            color = faded(if isThisOne then theme.colors.accent else theme.colors.text),
            width = BOX_WIDTH - PADDING * 2,
        })
        y += LINE_HEIGHT
        shownLines += 1
    end
end

local function drawSlot(paint: Painter, x: number, height: number, info: Slot)
    local theme = UI.getTheme()
    local active = LocalPlayer.activeWeapon
    local isHeld = active ~= nil and info.holds(active)
    local corner = theme.sizes.corner
    local fill = faded(theme.colors.raised)
    local width = slotWidth(info)
    if isEmpty(info) then
        height = PADDING * 2 + KEY_SIZE
    end
    paint:rect({ x = x, width = width, height = height, color = fill, corners = corner })
    if isHeld then
        local edge = faded(theme.colors.accent)
        paint:rect({ x = x, width = width, height = height, color = edge, corners = corner, outline = HELD_OUTLINE })
    end
    drawKey(paint, x, info.key, isHeld)
    drawWeapons(paint, x, info)
end

local canvas = UI.canvas({
    anchor = "top_center",
    offset = { x = 0, y = FROM_TOP },
    width = BOX_WIDTH,
    height = heightFor(1),
    visible = false,
    draw = function(paint, _width, height)
        local x = 0
        for _, info in slotsNow() do
            drawSlot(paint, x, height, info)
            x += slotWidth(info) + GAP
        end
    end,
})

-- ============================================================
-- Showing and fading
-- ============================================================

-- What you carry and hold, as one line of text, to notice changes.
local function summary(player: Player): string
    local parts: { string } = {}
    for _, weapon in player.inventory do
        table.insert(parts, weapon.id)
    end
    local active = player.activeWeapon
    table.insert(parts, if active then active.id else "-")
    return table.concat(parts, ",")
end

local lastSummary = ""
local shownFor = math.huge
local hasSpawned = false

Events.LocalPlayerSpawned:connect(function()
    hasSpawned = true
end)

Events.Update:connect(function(dt)
    local player = LocalPlayer
    if not hasSpawned or not player.isAlive or #player.inventory == 0 then
        canvas.visible = false
        return
    end
    local now = summary(player)
    local hasChanged = now ~= lastSummary
    if hasChanged then
        lastSummary = now
        shownFor = 0
    end
    shownFor += dt
    local wanted = if shownFor < SHOW_SECONDS then 1 else math.max(0, 1 - (shownFor - SHOW_SECONDS) / FADE_SECONDS)
    if wanted ~= fade or hasChanged then
        fade = wanted
        canvas.width = rowWidth(slotsNow())
        canvas.height = boxHeight()
        canvas:redraw()
    end
    canvas.visible = fade > 0
end)
