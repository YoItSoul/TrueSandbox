--!strict

-- ============================================================
-- The context menu
-- ============================================================
-- Hold C (or tap it to keep it out) and a pointer appears. Then:
--   * the thing under the pointer gets a thin outline,
--   * left click selects it (and only it),
--   * Ctrl + left click adds it to what you've selected, or takes it
--     off again,
--   * press on nothing and drag a box to select everything inside,
--   * right click opens a menu of what you can do with everything
--     selected, like Freeze (5), and picking one does it to each.
-- Left click on nothing clears the selection. Let go of C after
-- holding it, or tap it again, or press Escape, and it all goes
-- away. You can keep walking while the pointer is out.
--
-- This mod only draws and asks. What's in the menu comes from other
-- mods, on the server, with Interactions.add: the same list as the
-- interaction menu (G). The server checks each thing you picked as
-- if you looked at it (range, owner, permissions) and that you can
-- see it, offers only what passes, and checks everything again
-- before anything happens:
--   Interactions.ask(callback, { targets = picked })
--   Interactions.run(name)
-- See the Interactions page on the modding site.
-- ============================================================

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================
-- A game mode changes these from its own client script:
--   Messages.post("context_menu:setup", { tapSeconds = 0 })

local settings = {
    -- Let go of C sooner than this and the pointer stays out (0 to 2).
    -- At 0 it's out only while you hold C.
    tapSeconds = 0.25,
    -- How far away the pointer picks things, in meters (5 to 200).
    -- The server still only offers what's in each interaction's reach.
    pickRange = 60,
    mostRows = 10, -- More than this and the list scrolls (1 to 30).
}

Messages.takeSettings("context_menu:setup", settings, {
    ranges = {
        tapSeconds = { min = 0, max = 2 },
        pickRange = { min = 5, max = 200 },
        mostRows = { min = 1, max = 30 },
    },
    changed = function()
        settings.mostRows = math.floor(settings.mostRows)
    end,
})

-- The server takes up to 64 things at once.
local MOST_SELECTED = 64
local ROW_WIDTH = 300
local NOTE_SECONDS = 2

local HOVERED: HighlightOptions = { color = Color.new(1, 1, 1), outline = true, fill = 0 }
local SELECTED: HighlightOptions = { color = Color.new(0.25, 0.75, 1), outline = true, fill = 0.15 }
local LEFT_OUT: HighlightOptions = { color = Color.new(0.5, 0.5, 0.5), outline = true, fill = 0.05 }

-- ============================================================
-- 2. The keys
-- ============================================================
-- Actions of our own, so players move them in the settings window
-- (Keys, Menus). The mouse buttons and Ctrl only do anything here
-- while the pointer is out.

local menuKey = Input.action("context_menu", {
    keys = { "C" },
    title = "Context menu: a pointer to pick things with (hold, or tap to keep it out)",
    category = "Menus",
})
local selectKey = Input.action("context_select", { keys = { "MouseLeft" }, title = "Context menu: select", category = "Menus" })
local addKey = Input.action("context_add", { keys = { "Ctrl" }, title = "Context menu: hold to add to the selection", category = "Menus" })
local actionsKey = Input.action("context_actions", { keys = { "MouseRight" }, title = "Context menu: what you can do", category = "Menus" })
local pause = Input.action("pause")

-- ============================================================
-- 3. What's picked, and how it's marked
-- ============================================================
-- Highlights are only drawn on this screen. Whatever highlight a
-- thing had before (another mod's) comes back when we let go of it.

local isOut = false
local isTapped = false
local pressedAt = 0
local hovered: Entity? = nil
-- What a controller's pick bar opened with, already picked, until the
-- crosshair leaves it or A is pressed on it once.
local startedWith: Entity? = nil
local selected: { Entity } = {}
local before: { [number]: HighlightOptions | false } = {}

local function isSelected(entity: Entity): boolean
    return table.find(selected, entity) ~= nil
end

local function mark(entity: Entity, look: HighlightOptions)
    if before[entity.id] == nil then
        before[entity.id] = entity:getHighlight() or false
    end
    entity:setHighlight(look)
end

local function unmark(entity: Entity)
    local had = before[entity.id]
    before[entity.id] = nil
    if entity:isValid() then
        entity:setHighlight(if had then had else nil)
    end
end

local function hover(entity: Entity?)
    local was = hovered
    if was == entity then
        return
    end
    hovered = entity
    if entity ~= startedWith then
        startedWith = nil
    end
    if was and not isSelected(was) then
        unmark(was)
    end
    if entity and not isSelected(entity) then
        mark(entity, HOVERED)
    end
end

local function clearSelection()
    for _, entity in selected do
        if entity ~= hovered then
            unmark(entity)
        else
            mark(entity, HOVERED)
        end
    end
    table.clear(selected)
end

-- Things removed while picked drop out of the selection.
local function prune()
    for index = #selected, 1, -1 do
        if not selected[index]:isValid() then
            before[selected[index].id] = nil
            table.remove(selected, index)
        end
    end
    if hovered and not hovered:isValid() then
        before[hovered.id] = nil
        hovered = nil
    end
end

-- ============================================================
-- 4. The bar and the menu
-- ============================================================

local bar: UIPanel? = nil
local barText: UILabel? = nil
local menu: UIPanel? = nil
local hoveredRow: string? = nil
local note: UIPanel? = nil
-- Picking with a controller (section 9).
local isPicking = false
local focusPickBar: () -> ()
local screenMiddle: () -> Point2

-- A line of small words in a window of its own, at the top of the
-- screen, under the HUD's own top line.
-- A line of text in a box, below the weapon slots along the top, and
-- clear of the tool gun's card at the bottom.
local function boxedLine(y: number, text: string): (UIPanel, UILabel)
    local box = UI.panel({ anchor = "top_center", offset = { x = 0, y = y }, box = "window" })
    return box, UI.label({ parent = box, text = text, role = "small" })
end

-- How many things are selected, while any are.
local function sayHow()
    local count = #selected
    if count == 0 then
        if bar then
            bar:destroy()
        end
        bar, barText = nil, nil
        return
    end
    local text = `{count} selected`
    if barText then
        (barText :: UILabel).text = text
    else
        bar, barText = boxedLine(170, text)
    end
end

local function closeMenu()
    if menu then
        menu:destroy()
    end
    menu = nil
    hoveredRow = nil
    for _, entity in selected do
        mark(entity, SELECTED)
    end
end

local function tell(text: string)
    if note then
        note:destroy()
    end
    local shown = boxedLine(220, text)
    note = shown
    Timers.after(NOTE_SECONDS, function()
        if note == shown then
            shown:destroy()
            note = nil
        end
    end)
end

local function run(interaction: OfferedInteraction)
    local asked = #selected
    Interactions.run(interaction.name, function(answer)
        local ran = answer.ran or (if answer.allowed then 1 else 0)
        if not answer.allowed then
            tell(answer.reason or "That can't be done now.")
        elseif asked > 1 and ran < asked then
            tell(`Done for {ran} of {asked}.`)
        end
    end)
    closeMenu()
    focusPickBar()
end

local function addRow(list: UIParent, interaction: OfferedInteraction): UICard
    local count = interaction.count or 1
    local text = if #selected > 1 then `{interaction.text} ({count})` else interaction.text
    local row = UI.card({ parent = list, style = "quiet", layout = "row", gap = 12, width = ROW_WIDTH })
    local label = UI.label({ parent = row, text = text })
    -- One the server refuses for now (its canRun said why) is greyed,
    -- with the reason on hover; pressing it says the reason too.
    if interaction.refusal then
        label.color = UI.getTheme().colors.muted
        row.tooltip = interaction.refusal
    end
    row.pressed:connect(function()
        run(interaction)
    end)
    row.hoverChanged:connect(function(isHovered: boolean)
        if isHovered then
            hoveredRow = interaction.name
        elseif hoveredRow == interaction.name then
            hoveredRow = nil
        end
    end)
    return row
end

-- Rows that share a group sit together under its name, in the order
-- the server sent them.
local function addRows(list: UIParent, interactions: { OfferedInteraction }): UICard?
    local lastGroup: string? = nil
    local first: UICard? = nil
    for _, interaction in interactions do
        if interaction.group and interaction.group ~= lastGroup then
            UI.label({ parent = list, text = interaction.group, role = "caption" })
        end
        lastGroup = interaction.group
        local row = addRow(list, interaction)
        first = first or row
    end
    return first
end

-- What nothing on the list can be done with is greyed out.
local function greyLeftOut(offered: { Entity }?)
    for _, entity in selected do
        local isOffered = offered == nil or table.find(offered, entity) ~= nil
        mark(entity, if isOffered then SELECTED else LEFT_OUT)
    end
end


local function openMenu(offer: InteractionOffer)
    closeMenu()
    if not isOut and not isPicking then
        return
    end
    greyLeftOut(offer.targets)
    local width, height = UI.screenSize()
    local at = if isPicking then { x = width / 2 + 40, y = height / 2 - 160 } else UI.mouse()
    local shown = UI.panel({
        anchor = "top_left",
        offset = { x = math.min(at.x + 12, width - ROW_WIDTH - 40), y = math.min(at.y + 12, height - 200) },
        box = "window",
        gap = 4,
    })
    menu = shown
    shown.backPressed:connect(function()
        closeMenu()
        focusPickBar()
    end)
    if #offer.interactions == 0 then
        local words = if #selected > 1 then "You can't do anything with these." else "You can't do anything with this."
        UI.label({ parent = shown, text = words, role = "small" })
        return
    end
    local sizes = UI.getTheme().sizes
    local list: UIParent = if #offer.interactions > settings.mostRows
        then UI.scroll({ parent = shown, height = settings.mostRows * (sizes.control + sizes.gapTiny), gap = 4 })
        else UI.panel({ parent = shown, gap = 4 })
    local first = addRows(list, offer.interactions)
    if isPicking and first then
        first:focus()
    end
end

-- The server answers at most one ask every 0.2 seconds. One that
-- comes too soon, like a right click just after the selection
-- changed, gets an empty offer with waitSeconds, so we ask once more
-- after that long instead of showing an empty menu.
local function askAboutSelected()
    if #selected == 0 then
        return
    end
    local options = { targets = table.clone(selected) }
    Interactions.ask(function(offer)
        local wait = offer.waitSeconds
        if wait then
            Timers.after(wait, function()
                Interactions.ask(openMenu, options)
            end)
            return
        end
        openMenu(offer)
    end, options)
end

-- ============================================================
-- 5. Taking the pointer out and putting it away
-- ============================================================

local endDrag: () -> ()
-- Frames run only while the pointer is out or a controller picks
-- (section 8).
local followMenu: () -> ()

local function putAway()
    if not isOut then
        return
    end
    endDrag()
    isOut = false
    isTapped = false
    closeMenu()
    clearSelection()
    hover(nil)
    if bar then
        bar:destroy()
        bar = nil
        barText = nil
    end
    Input.captureMouse()
    followMenu()
end

local function takeOut()
    isOut = true
    isTapped = false
    Input.freeMouse()
    sayHow()
    followMenu()
end

menuKey.pressed:connect(function()
    if isOut and isTapped then
        putAway()
        return
    end
    if not LocalPlayer.isAlive or LocalPlayer.isSpectating then
        return
    end
    pressedAt = os.clock() -- only to tell a tap from a hold, on this screen
    takeOut()
end)

menuKey.released:connect(function()
    if not isOut or isTapped then
        return
    end
    if os.clock() - pressedAt < settings.tapSeconds or menu ~= nil then
        isTapped = true
    elseif #selected > 0 then
        -- Held, then let go with things selected: show what you can do
        -- with them, and keep the pointer out to pick.
        isTapped = true
        askAboutSelected()
    else
        putAway()
    end
end)

-- ============================================================
-- 6. Clicking
-- ============================================================

local function toggle(entity: Entity)
    local index = table.find(selected, entity)
    if index then
        table.remove(selected, index)
        mark(entity, HOVERED)
    elseif #selected >= MOST_SELECTED then
        tell(`You can pick up to {MOST_SELECTED} things at once.`)
    else
        table.insert(selected, entity)
        mark(entity, SELECTED)
    end
end

local function selectOnly(entity: Entity?)
    clearSelection()
    if entity then
        table.insert(selected, entity)
        mark(entity, SELECTED)
    end
end

-- ============================================================
-- 7. Dragging a box
-- ============================================================
-- Press on nothing and drag: everything you can see whose middle is
-- inside the box is selected (added, with Ctrl). Things behind
-- others are left out, as the server would leave them out anyway.

local DRAG_START = 6

local dragFrom: Point2? = nil
-- The box is drawn as a thin edge round a faint fill, so you see what's
-- inside it as you drag.
local dragBox: UICanvas? = nil
local FILL = Color.new(1, 1, 1, 0.08)
local EDGE = Color.new(1, 1, 1, 0.85)

local function corners(from: Point2, to: Point2): (number, number, number, number)
    return math.min(from.x, to.x), math.min(from.y, to.y), math.max(from.x, to.x), math.max(from.y, to.y)
end

local function isSeenAt(entity: Entity, at: Point2): boolean
    local hit = Cameras.pick({ at = at, range = settings.pickRange })
    return hit ~= nil and hit.entity == entity
end

local function insideBox(from: Point2, to: Point2): { Entity }
    local left, top, right, bottom = corners(from, to)
    local inside = {}
    for _, entity in Physics.overlapSphere(LocalPlayer.position, settings.pickRange) do
        local at = if entity:hasTag("map") then nil else Cameras.toScreen(entity.position)
        local isInside = at ~= nil and at.x >= left and at.x <= right and at.y >= top and at.y <= bottom
        if isInside and isSeenAt(entity, at :: Point2) then
            table.insert(inside, entity)
        end
    end
    return inside
end

local function paintBox(paint: Painter, width: number, height: number)
    paint:rect({ x = 0, y = 0, width = width, height = height, color = FILL })
    paint:rect({ x = 0, y = 0, width = width, height = height, color = EDGE, outline = 1.5 })
end

local function drawBox(from: Point2, to: Point2)
    local left, top, right, bottom = corners(from, to)
    if not dragBox then
        dragBox = UI.canvas({ anchor = "top_left", width = 1, height = 1, draw = paintBox })
    end
    local box = dragBox :: UICanvas
    box.offset = { x = left, y = top }
    box.width = math.max(right - left, 1)
    box.height = math.max(bottom - top, 1)
    box:redraw()
end

-- While you drag, what the box would select is outlined as if the
-- pointer were on it, a few times a second (each check looks along a
-- ray, so not every frame).
local PREVIEW_SECONDS = 0.1
local previewed: { Entity } = {}
local nextPreview = 0

local function clearPreview()
    for _, entity in previewed do
        if entity:isValid() and not isSelected(entity) and entity ~= hovered then
            unmark(entity)
        end
    end
    table.clear(previewed)
end

local function preview(from: Point2, to: Point2)
    if Timers.now() < nextPreview then
        return
    end
    nextPreview = Timers.now() + PREVIEW_SECONDS
    local inside = insideBox(from, to)
    for _, entity in previewed do
        if entity:isValid() and not table.find(inside, entity) and not isSelected(entity) and entity ~= hovered then
            unmark(entity)
        end
    end
    for _, entity in inside do
        if not isSelected(entity) then
            mark(entity, HOVERED)
        end
    end
    previewed = inside
end

function endDrag()
    if dragBox then
        dragBox:destroy()
    end
    dragBox = nil
    dragFrom = nil
    clearPreview()
end

local function isDragged(from: Point2, to: Point2): boolean
    return math.abs(to.x - from.x) + math.abs(to.y - from.y) >= DRAG_START
end

selectKey.released:connect(function()
    local from = dragFrom
    if not from or not isOut then
        endDrag()
        return
    end
    local to = UI.mouse()
    endDrag()
    if not isDragged(from, to) then
        return
    end
    for _, entity in insideBox(from, to) do
        if not isSelected(entity) and #selected < MOST_SELECTED then
            table.insert(selected, entity)
            mark(entity, SELECTED)
        end
    end
    sayHow()
end)

selectKey.pressed:connect(function()
    if not isOut or hoveredRow then
        return
    end
    if menu then
        closeMenu()
        return
    end
    local entity = hovered
    if entity and addKey:isDown() then
        toggle(entity)
    elseif entity then
        selectOnly(entity)
    else
        if not addKey:isDown() then
            selectOnly(nil)
        end
        dragFrom = UI.mouse()
    end
    sayHow()
end)

actionsKey.pressed:connect(function()
    if not isOut then
        return
    end
    local entity = hovered
    if entity and not isSelected(entity) then
        selectOnly(entity)
        sayHow()
    end
    askAboutSelected()
end)

pause.pressed:connect(function()
    if not isOut then
        return
    end
    Messages.post("base:escape_taken", { by = "context_menu" })
    if menu then
        closeMenu()
    else
        putAway()
    end
end)

-- ============================================================
-- 8. Every frame: what's under the pointer
-- ============================================================
-- Only while the pointer is out or a controller picks. The first
-- frame with neither stops the frames.

local frameListener: Connection? = nil

local function everyFrame()
    if not isOut and not isPicking and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
    if isPicking then
        prune()
        if not menu then
            local hit = Cameras.pick({ at = screenMiddle(), range = settings.pickRange })
            local entity = if hit then hit.entity else nil
            hover(if entity and not entity:hasTag("map") then entity else nil)
        end
        return
    end
    if not isOut then
        return
    end
    prune()
    if menu then
        return
    end
    local from = dragFrom
    if from and isDragged(from, UI.mouse()) then
        drawBox(from, UI.mouse())
        preview(from, UI.mouse())
    end
    -- Pieces of the map aren't things to pick: pressing on the floor
    -- starts a box, and right clicking it keeps what you've selected.
    local hit = Cameras.pick({ range = settings.pickRange })
    local entity = if hit then hit.entity else nil
    hover(if entity and not entity:hasTag("map") then entity else nil)
end

function followMenu()
    if (isOut or isPicking) and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

Events.LocalPlayerDied:connect(putAway)

-- ============================================================
-- 9. Picking with a controller
-- ============================================================
-- A controller has no pointer, so the crosshair is one. The
-- interaction menu's last row, "Pick more…", starts this with the
-- thing you looked at picked ("context_menu:pick" { id }). A small bar
-- in the corner takes the controller's buttons while you pick: A on
-- Pick picks or unpicks what the crosshair is on, What to do opens the
-- menu for everything picked, and Done (or B) stops. You keep walking
-- and looking while you pick.
--
-- The bar opens on Pick with the crosshair still on what's picked, so
-- the first A there keeps it instead of unpicking it. What to do is off
-- while nothing is picked, and the d-pad passes over it.

local PickAsked = Messages.define("context_menu:pick", { id = "number?" })
local PICK_BAR_OFFSET = { x = -32, y = -150 }

local pickBar: UIPanel? = nil
local pickCount: UILabel? = nil
local pickButton: UIButton? = nil
local pickActions: UIButton? = nil

function screenMiddle(): Point2
    local width, height = UI.screenSize()
    return { x = width / 2, y = height / 2 }
end

local function countPicked()
    if pickCount then
        (pickCount :: UILabel).text = `{#selected} picked`
    end
    if pickActions then
        (pickActions :: UIButton).enabled = #selected > 0
    end
end

function focusPickBar()
    if isPicking and pickButton then
        (pickButton :: UIButton):focus()
    end
end

local function stopPicking()
    if not isPicking then
        return
    end
    isPicking = false
    closeMenu()
    clearSelection()
    hover(nil)
    if pickBar then
        pickBar:destroy()
    end
    pickBar, pickCount, pickButton, pickActions = nil, nil, nil, nil
    startedWith = nil
    followMenu()
end

local function startPicking(first: Entity?)
    if isOut or isPicking or not LocalPlayer.isAlive then
        return
    end
    isPicking = true
    clearSelection()
    if first and first:isValid() then
        table.insert(selected, first)
        mark(first, SELECTED)
        startedWith = first
    end
    local bar = UI.panel({ anchor = "bottom_right", offset = PICK_BAR_OFFSET, box = "window", layout = "row", gap = 8 })
    pickBar = bar
    pickCount = UI.label({ parent = bar, text = "", verticalAlign = "center" })
    local pickIt = UI.button({ parent = bar, text = "Pick", style = "primary" })
    local actions = UI.button({ parent = bar, text = "What to do" })
    local done = UI.button({ parent = bar, text = "Done" })
    pickButton = pickIt
    pickActions = actions
    pickIt.pressed:connect(function()
        local entity = hovered
        if entity and entity == startedWith then
            startedWith = nil
        elseif entity then
            toggle(entity)
            countPicked()
        end
    end)
    actions.pressed:connect(askAboutSelected)
    done.pressed:connect(stopPicking)
    bar.backPressed:connect(stopPicking)
    countPicked()
    pickIt:focus()
    followMenu()
end

Messages.listen(PickAsked, function(asked: { id: number? })
    startPicking(if asked.id then Entities.get(asked.id) else nil)
end)

Events.LocalPlayerDied:connect(stopPicking)
