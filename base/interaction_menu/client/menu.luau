--!strict

-- ============================================================
-- The interaction menu
-- ============================================================
-- Look at something and hold G (the left shoulder button on a
-- controller). A small menu lists what you can do with it, like
-- Freeze or Unfreeze. Then either:
--   * let go of G with the pointer over one: that one happens,
--   * or click one, or press A on it with a controller.
-- Tap G instead of holding it and the menu stays open until you
-- pick one, tap G again, or press Escape (B on a controller).
--
-- This mod only draws. Other mods add what's in the list, on the
-- server, with Interactions.add. The server decides what's offered
-- and checks everything again before anything happens, so this
-- menu (or one you make yourself) can only ask:
--   Interactions.ask(callback) -> what you could do right now
--   Interactions.run(name)     -> please do this one
-- See the Interactions page on the modding site.
-- ============================================================

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================
-- Sizes are pixels on a 1920 x 1080 screen; the rest come from the
-- game's theme, so the menu matches every other window.
--
-- A game mode, or any other mod, changes the first four from its own
-- client script, without touching this file:
--
--   Messages.post("interaction_menu:setup", { offset = { x = 0, y = 120 }, tapSeconds = 0 })
--
-- Any you leave out stay as they were. A value that doesn't fit is
-- left as it was, and one line in the log says so.

local settings = {
    -- Where the menu sits from the middle of the screen (x -960 to 960,
    -- y -540 to 540). Right of the crosshair, so what you look at
    -- stays in view.
    offset = { x = 260, y = 0 },
    mostRows = 8, -- More than this and the list scrolls (1 to 30).
    -- Let go sooner than this and the menu stays open (0 to 2). At 0 it
    -- only stays open while you hold the key.
    tapSeconds = 0.25,
    emptySeconds = 1.5, -- How long "You can't do anything with this." stays after a tap (0 to 10).
}

local ROW_WIDTH = 340
local ICON_SIZE = 32

-- Messages.takeSettings keeps the settings above up to date from
-- "interaction_menu:setup". Each value is taken only if it fits: the
-- same kind, and inside its range ("offset.x" is the x inside
-- offset). Those that don't are named in one line of the log, so
-- whoever made the game mode can see why nothing changed.
Messages.takeSettings("interaction_menu:setup", settings, {
    ranges = {
        ["offset.x"] = { min = -960, max = 960 },
        ["offset.y"] = { min = -540, max = 540 },
        mostRows = { min = 1, max = 30 },
        tapSeconds = { min = 0, max = 2 },
        emptySeconds = { min = 0, max = 10 },
    },
    changed = function()
        settings.mostRows = math.floor(settings.mostRows)
    end,
})

-- What the menu says when there's nothing to list. Translations.text
-- looks these up in lang/<language>.toml, in the language the player
-- picked in the game's settings. English comes from lang/en.toml,
-- which words them more warmly than the keys do, and the keys stay
-- as they are so the other languages still find them.
local NOTHING_HERE = "Nothing to do with this"
local NOTHING_IN_REACH = "Nothing in reach"

-- ============================================================
-- 2. The key
-- ============================================================
-- An action of our own, on G and the left shoulder button to start
-- with. Players move it in the settings window; a game mode can
-- with Input.setDefaultKeys("interaction_menu", { ... }).

local menuKey = Input.action("interaction_menu", {
    keys = { "G" },
    buttons = { "LeftShoulder" },
    title = "Interaction menu (hold, or tap to keep it open)",
    category = "Menus",
})
local pause = Input.action("pause")

-- ============================================================
-- 3. The window
-- ============================================================

local window: UIPanel? = nil
local hoveredName: string? = nil
local isHolding = false
local isTapped = false
local askedAt = 0

local function close()
    if window then
        window:destroy()
    end
    window = nil
    hoveredName = nil
    isTapped = false
end

local function pick(name: string)
    Interactions.run(name)
    close()
end

-- When some lines have a picture, the others keep the same room
-- empty, so all the words line up.
local function addRow(list: UIParent, interaction: OfferedInteraction, hasIcons: boolean): UICard
    local row = UI.card({ parent = list, style = "quiet", layout = "row", gap = 12, width = ROW_WIDTH })
    if interaction.icon then
        UI.image({ parent = row, file = interaction.icon, width = ICON_SIZE, height = ICON_SIZE })
    elseif hasIcons then
        UI.panel({ parent = row, width = ICON_SIZE, height = ICON_SIZE, clickThrough = true })
    end
    local label = UI.label({ parent = row, text = interaction.text })
    -- One the server refuses for now (its canRun said why) is greyed,
    -- with the reason on hover; picking it says the reason too.
    if interaction.refusal then
        label.color = UI.getTheme().colors.muted
        row.tooltip = interaction.refusal
    end
    row.pressed:connect(function()
        pick(interaction.name)
    end)
    row.hoverChanged:connect(function(isHovered: boolean)
        if isHovered then
            hoveredName = interaction.name
        elseif hoveredName == interaction.name then
            hoveredName = nil
        end
    end)
    return row
end

-- Rows that share a group sit together under its name, in the order
-- the server sent them (it sorts by each interaction's order).
local function addRows(list: UIParent, interactions: { OfferedInteraction }): UICard?
    local first: UICard? = nil
    local lastGroup: string? = nil
    local hasIcons = false
    for _, interaction in interactions do
        hasIcons = hasIcons or interaction.icon ~= nil
    end
    for _, interaction in interactions do
        if interaction.group and interaction.group ~= lastGroup then
            UI.label({ parent = list, text = interaction.group, role = "caption" })
        end
        lastGroup = interaction.group
        local row = addRow(list, interaction, hasIcons)
        first = first or row
    end
    return first
end

-- On a controller, a last row starts picking several things with the
-- crosshair, this one first (the context menu does the picking:
-- "context_menu:pick" { id }). With a mouse, C does that.
local PICK_MORE = "Pick more…"

local function addPickMore(parent: UIParent, target: Entity?): UICard?
    if Input.lastDevice() ~= "controller" then
        return nil
    end
    local row = UI.card({ parent = parent, style = "quiet", layout = "row", gap = 12, width = ROW_WIDTH })
    UI.label({ parent = row, text = PICK_MORE })
    row.pressed:connect(function()
        close()
        Messages.post("context_menu:pick", { id = if target then target.id else nil })
    end)
    return row
end

local function listHeight(interactions: { OfferedInteraction }): number
    local sizes = UI.getTheme().sizes
    return math.min(#interactions, settings.mostRows) * (sizes.control + sizes.gapTiny) + sizes.gapLarge
end

local function open(offer: InteractionOffer)
    close()
    local opened = UI.panel({ anchor = "center", offset = settings.offset, box = "window", gap = 8 })
    window = opened
    opened.backPressed:connect(close)
    if #offer.interactions == 0 then
        local words = if offer.target then NOTHING_HERE else NOTHING_IN_REACH
        UI.label({ parent = opened, text = Translations.text(words), role = "small" })
        -- On a controller, picking can start from here too, aiming at
        -- nothing, so the menu stays until B or a choice shuts it.
        local pickMore = addPickMore(opened, offer.target)
        if pickMore then
            pickMore:focus()
            return
        end
        Timers.after(settings.emptySeconds, function()
            if window == opened then
                close()
            end
        end)
        return
    end
    local list: UIParent = if #offer.interactions > settings.mostRows
        then UI.scroll({ parent = opened, height = listHeight(offer.interactions), gap = 4 })
        else UI.panel({ parent = opened, gap = 4 })
    local first = addRows(list, offer.interactions)
    addPickMore(opened, offer.target)
    if first then
        first:focus()
    end
end

-- ============================================================
-- 4. Holding, tapping, and letting go
-- ============================================================
-- Pressing asks the server what you could do with what you look at.
-- The answer comes back a moment later; if you've let go by then
-- after a long hold, it's not shown at all.

-- While another window covers the screen ("base:hud_covered") the
-- key does nothing here: on a controller LB is this and the spawn
-- menu's previous tab too.
local coveredBy: { [string]: boolean } = {}
Messages.listen("base:hud_covered", function(data: any)
    if type(data) == "table" and type(data.by) == "string" then
        coveredBy[data.by] = if data.covered == true then true else nil
    end
end)

menuKey.pressed:connect(function()
    if window and isTapped then
        close()
        return
    end
    if not LocalPlayer.isAlive or LocalPlayer.isSpectating or next(coveredBy) ~= nil then
        return
    end
    isHolding = true
    askedAt = os.clock()
    Interactions.ask(function(offer: InteractionOffer)
        if isHolding or isTapped then
            open(offer)
        end
    end)
end)

menuKey.released:connect(function()
    isHolding = false
    if os.clock() - askedAt < settings.tapSeconds then
        isTapped = true
        return
    end
    if hoveredName then
        pick(hoveredName)
    else
        close()
    end
end)

-- B closes it (backPressed, in open). So does Escape, which is
-- also the pause key, so the pause menu is told this press was
-- ours ("base:escape_taken").
pause.pressed:connect(function()
    if window then
        Messages.post("base:escape_taken", { by = "interaction_menu" })
        close()
    end
end)

Events.LocalPlayerDied:connect(close)
