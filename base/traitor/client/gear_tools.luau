--!strict

-- ============================================================
-- Traitor: gear in your hands
-- ============================================================
-- While you hold a piece of gear, your game helps you use it:
--
--   * A see-through copy of the charge, decoy, or med kit shows where
--     it goes if you click now. It's worked out the same way the
--     server does it (shared/gear_placing.luau), so what you see is
--     what you get. To stand out on busy walls and floors, it slowly
--     fades in and out, and a ring in the highlight color marks the
--     floor under the decoy or med kit. The charge is small, so its
--     ring faces you, with a cross in the middle. Rings and cross are
--     drawn over everything. The fading follows the clock, not the
--     frame rate.
--   * A slim note near the bottom of the screen says what a click
--     does, or that you need to get closer (unless hints are off).
--     It sits on a card, so it's easy to read over the game, and the
--     mouse goes straight through it.
--   * When the server says it didn't work, the note says why for a
--     moment, hints or not.
--
-- All of it is only on your own screen. The server decides where
-- things really go (server/gear_tools.luau).
-- ============================================================

local Gear = require("../shared/gear")
local Placing = require("../shared/gear_placing")
-- The gear's weapons and tools, defined on both sides.
require("../shared/gear_weapons")

-- How see-through the copy is (0 solid, 1 gone), from its clearest
-- to its faintest, and how long one fade in and out takes.
local GHOST_CLEAREST = 0.2
local GHOST_FAINTEST = 0.5
local GHOST_HIDDEN = 1
local PULSE_SECONDS = 1.4
-- The cross: half its width in meters.
local MARK_SIZE = 0.08
local MARK_ARMS = table.freeze({
    vector.create(MARK_SIZE, 0, 0),
    vector.create(0, MARK_SIZE, 0),
    vector.create(0, 0, MARK_SIZE),
})
-- The ring round each tool: its size in meters, how much it grows
-- as it pulses, and how many straight pieces make it round.
local RING_RADIUS: { [string]: number } = {
    wall_charge = 0.14,
    decoy = 0.32,
    med_kit = 0.42,
}
local RING_GROWTH = 0.08
local RING_PIECES = 20
local GUIDE_LINE_WIDTH = 0.012
local UP = vector.create(0, 1, 0)
local ACROSS_FLOOR = vector.create(1, 0, 0)
local ALONG_FLOOR = vector.create(0, 0, 1)
-- Below this, you're looking straight up or down at the spot.
local LEAST_SIDEWAYS = 0.01
local ANSWER_SECONDS = 2.5
local FROM_BOTTOM = -200

-- What fire does with each piece of gear, after fire's key: its
-- keyText, like "Left click" or "RT", wherever the player put it.
local HINTS: { [string]: string } = {
    wall_charge = "%s to stick the charge here",
    decoy = "%s to set the decoy down",
    med_kit = "%s to set the med kit down",
    tracker_dart = "Shoot a player to see where they are for 60 seconds",
}
local fire = Input.action("fire")

local function hintFor(tool: string): string
    return string.format(HINTS[tool], fire.keyText or "Fire")
end

local note = UI.panel({
    anchor = "bottom_center",
    offset = { x = 0, y = FROM_BOTTOM },
    box = "card",
    clickThrough = true,
    visible = false,
})
local noteWords = UI.label({ parent = note, text = "", role = "body" })

-- ============================================================
-- 1. What you're holding
-- ============================================================
-- Only gear counts. The name is kept from when the weapon changes, so
-- every frame doesn't have to look. weapon:isValid() comes first, in
-- case a mod took the weapon away as soon as it heard the news.

local function gearName(weapon: Weapon?): string?
    return if weapon and weapon:isValid() and HINTS[weapon.name] then weapon.name else nil
end

local heldGear = if LocalPlayer:isValid() then gearName(LocalPlayer.activeWeapon) else nil
local showsHints = Accessibility.current().hints

Events.ActiveWeaponChanged:connect(function(player, weapon)
    if LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId then
        heldGear = gearName(weapon)
    end
end)

Events.SettingsClosed:connect(function()
    showsHints = Accessibility.current().hints
end)

-- ============================================================
-- 2. The see-through copy and its ring
-- ============================================================
-- One copy at a time, made when you take a tool out and removed when
-- you put it away. With no spot (a charge too far from any wall) it
-- turns invisible instead of being removed, so it doesn't flicker.
-- A model that isn't installed just gets no copy, but still a ring.

type Ghost = { tool: string, preview: ModelPreview }

local ghost: Ghost? = nil
local hasNoModel: { [string]: boolean } = {}

-- The ring and cross use the highlight color the player picked.
local function guideLine(): LineOptions
    return table.freeze({
        color = UI.getTheme().accent,
        width = GUIDE_LINE_WIDTH,
        onTop = true,
    })
end

local guide = guideLine()

Events.SettingsClosed:connect(function()
    guide = guideLine()
end)

-- The ring's corners on a circle 1 m from its middle, worked out once.
-- Each corner's x and z are how far it goes across and along.
local function ringCorners(): { vector }
    local corners: { vector } = {}
    for piece = 0, RING_PIECES do
        local angle = piece * 2 * math.pi / RING_PIECES
        table.insert(corners, vector.create(math.cos(angle), 0, math.sin(angle)))
    end
    return table.freeze(corners)
end

local RING_CORNERS = ringCorners()

local function removeGhost()
    if ghost and ghost.preview:isValid() then
        ghost.preview:destroy()
    end
    ghost = nil
end

local function ghostFor(tool: string): ModelPreview?
    if ghost and ghost.tool == tool and ghost.preview:isValid() then
        return ghost.preview
    end
    removeGhost()
    if hasNoModel[tool] then
        return nil
    end
    local ok, preview = pcall(Models.preview, Placing.PLACED[tool].model, LocalPlayer.position, nil)
    if not ok then
        hasNoModel[tool] = true
        return nil
    end
    ghost = { tool = tool, preview = preview }
    return preview
end

-- 0 to 1 and back, once every PULSE_SECONDS.
local function pulse(): number
    return 0.5 + 0.5 * math.sin(os.clock() * 2 * math.pi / PULSE_SECONDS)
end

-- Lines last one frame, so the cross and ring are drawn every frame.
local function markSpot(spot: vector)
    for _, arm in MARK_ARMS do
        Lines.draw(spot - arm, spot + arm, guide)
    end
end

local function drawRing(middle: vector, across: vector, along: vector)
    local from = middle + across
    for corner = 2, RING_PIECES + 1 do
        local at = RING_CORNERS[corner]
        local to = middle + across * at.x + along * at.z
        Lines.draw(from, to, guide)
        from = to
    end
end

-- Two directions, 1 m long, for a ring standing up round the spot
-- and turned to face your eyes.
local function facingAxes(spot: vector): (vector, vector)
    local toEyes = vector.normalize(LocalPlayer.eyePosition - spot)
    local across = vector.cross(UP, toEyes)
    if vector.magnitude(across) < LEAST_SIDEWAYS then
        across = ACROSS_FLOOR
    end
    across = vector.normalize(across)
    return across, vector.cross(toEyes, across)
end

local function markGuide(tool: string, spot: vector, glow: number)
    local placed = Placing.PLACED[tool]
    local radius = (RING_RADIUS[tool] or placed.lift) * (1 + RING_GROWTH * glow)
    if placed.sticks then
        local across, along = facingAxes(spot)
        markSpot(spot)
        drawRing(spot, across * radius, along * radius)
    else
        drawRing(spot - UP * placed.lift, ACROSS_FLOOR * radius, ALONG_FLOOR * radius)
    end
end

local function showGhost(tool: string, spot: vector?)
    local glow = pulse()
    if spot then
        markGuide(tool, spot, glow)
    end
    local preview = ghostFor(tool)
    if not preview then
        return
    end
    if spot then
        preview.position = spot
    end
    local seeThrough = math.lerp(GHOST_FAINTEST, GHOST_CLEAREST, glow)
    preview.seeThrough = if spot then seeThrough else GHOST_HIDDEN
end

-- ============================================================
-- 3. The note of help
-- ============================================================

local answerUntil = 0

Net.listen(Gear.CantUse, function(answer)
    noteWords.text = answer.text
    note.visible = true
    answerUntil = os.clock() + ANSWER_SECONDS
end)

local function showHint(text: string?)
    if os.clock() < answerUntil then
        return
    end
    local wanted = if showsHints then text else nil
    note.visible = wanted ~= nil
    if wanted then
        noteWords.text = wanted
    end
end

-- ============================================================
-- 4. Every frame, while gear is out
-- ============================================================

Events.Update:connect(function()
    local tool = if LocalPlayer.isAlive then heldGear else nil
    local placed = if tool then Placing.PLACED[tool] else nil
    if not tool then
        removeGhost()
        showHint(nil)
        return
    end
    if not placed then
        removeGhost()
        showHint(hintFor(tool))
        return
    end
    local spot = Placing.spotFor(tool, LocalPlayer)
    showGhost(tool, spot)
    showHint(if spot then hintFor(tool) else Placing.OUT_OF_REACH)
end)
