--!strict

-- ============================================================
-- Weapon slots
-- ============================================================
-- One thin row along the top of the screen: a cell per slot, each
-- only the number of the key that picks it. The slot in your hands
-- also names the weapon you're holding, in the theme's accent, with
-- an accent line under it. A slot with something in it has a white
-- number, an empty one a grey number. The row shows whenever what you
-- carry or hold changes, then fades away.
--
-- Game modes sort weapons one of two ways (Weapons.getSlotStyle()):
--   "categories": keys pick the slots in order: Primary, Secondary,
--                 Melee, Tool, Utility, or the game mode's own list
--                 (Weapons.getSlots(), which the server's
--                 Weapons.setSlots sends to every player's game).
--   "numbers":    each weapon picks its own key with slotNumber, like
--                 the hand on 1 in Sandbox.
--
-- It's all one canvas: the draw function below paints the cells,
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

local FROM_TOP = 18
local GAP = 1 -- between cells
local SHOW_SECONDS = 3
local FADE_SECONDS = 0.4

-- ============================================================
-- Which slots there are, and what's in them
-- ============================================================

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

local function isEmpty(info: Slot): boolean
    for _, weapon in LocalPlayer.inventory do
        if info.holds(weapon) then
            return false
        end
    end
    return true
end

-- The name the slot shows: the weapon in your hands, in capitals, and
-- nothing for the other slots.
local function nameOf(info: Slot): string?
    local active = LocalPlayer.activeWeapon
    if active == nil or not info.holds(active) then
        return nil
    end
    return string.upper(active.title)
end

-- ============================================================
-- Sizes
-- ============================================================
-- Everything follows the game's HUD text (sizes.hudText), which grows
-- with the screen's height (21 pixels at 1080 high), so the row reads
-- like the toasts and the kill feed. A cell is 1.4 times as tall as
-- the text.

type Sizes = { text: number, cell: number, sides: number, nameGap: number, edge: number, line: number, lineInset: number }

local function sized(): Sizes
    local text = UI.getTheme().sizes.hudText
    return {
        text = text,
        cell = math.round(text * 1.4),
        sides = math.round(text * 0.67), -- room on each side of a cell's text
        nameGap = math.round(text * 0.4), -- between the number and the name
        edge = math.round(text * 0.4), -- the row's dark frame round the cells
        line = math.max(2, math.round(text * 0.1)), -- the accent line under the slot in your hands
        lineInset = math.round(text * 0.3),
    }
end

local function measured(text: string): number
    local width = UI.measure(text, { textSize = UI.getTheme().sizes.hudText })
    return width
end

local function cellWidth(info: Slot): number
    local size = sized()
    local width = size.sides * 2 + measured(tostring(info.key))
    local name = nameOf(info)
    if name then
        width += size.nameGap + measured(name)
    end
    return width
end

local function rowWidth(slots: { Slot }): number
    local width = sized().edge * 2 + (#slots - 1) * GAP
    for _, info in slots do
        width += cellWidth(info)
    end
    return width
end

local function rowHeight(): number
    local size = sized()
    return size.edge * 2 + size.cell + size.line
end

-- ============================================================
-- Drawing
-- ============================================================

local fade = 0 -- 1 is fully shown, 0 is gone

local function faded(color: Color): Color
    return Color.new(color.r, color.g, color.b, (color.a or 1) * fade)
end

local function drawCell(paint: Painter, x: number, info: Slot)
    local colors = UI.getTheme().colors
    local size = sized()
    local width = cellWidth(info)
    local name = nameOf(info)
    local isHeld = name ~= nil
    local color = if isHeld then colors.accent elseif isEmpty(info) then colors.muted else colors.text
    paint:rect({ x = x, y = size.edge, width = width, height = size.cell + size.line, color = faded(colors.raised) })
    local number = tostring(info.key)
    local _, textHeight = UI.measure(number, { textSize = size.text })
    local textTop = size.edge + (size.cell - textHeight) / 2
    paint:text({ text = number, x = x + size.sides, y = textTop, textSize = size.text, color = faded(color) })
    if name then
        local nameLeft = x + size.sides + measured(number) + size.nameGap
        paint:text({ text = name, x = nameLeft, y = textTop, textSize = size.text, color = faded(color) })
    end
    if isHeld then
        local lineTop = size.edge + size.cell
        local inset = size.lineInset
        paint:rect({ x = x + inset, y = lineTop, width = width - inset * 2, height = size.line, color = faded(colors.accent) })
    end
end

local canvas = UI.canvas({
    anchor = "top_center",
    offset = { x = 0, y = FROM_TOP },
    width = 200,
    height = 40,
    visible = false,
    draw = function(paint, width, height)
        paint:rect({ width = width, height = height, color = faded(UI.getTheme().colors.panel) })
        local x = sized().edge
        for _, info in slotsNow() do
            drawCell(paint, x, info)
            x += cellWidth(info) + GAP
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

-- Frames run only while the row shows or fades. A change to what you
-- carry or hold starts them: drawing a weapon (ActiveWeaponChanged),
-- and being given or losing one (LocalPlayer.inventoryChanged).
local frameListener: Connection? = nil

local function everyFrame(dt: number)
    local player = LocalPlayer
    if not hasSpawned or not player.isAlive or #player.inventory == 0 then
        canvas.visible = false
        fade = 0
    else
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
            canvas.height = rowHeight()
            canvas:redraw()
        end
        canvas.visible = fade > 0
    end
    if fade == 0 and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function showChanges()
    if not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

-- Your player only exists once you spawn, so we start listening then.
local isListening = false
local function listenToInventory()
    if LocalPlayer:isValid() and not isListening then
        isListening = true
        LocalPlayer.inventoryChanged:connect(showChanges)
    end
end
listenToInventory()

Events.LocalPlayerSpawned:connect(function()
    hasSpawned = true
    listenToInventory()
    showChanges()
end)
Events.LocalPlayerDied:connect(showChanges)
Events.ActiveWeaponChanged:connect(function(player)
    if LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId then
        showChanges()
    end
end)

