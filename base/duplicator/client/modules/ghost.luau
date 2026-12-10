--!strict

-- ============================================================
-- The duplicator: the ghost of what you'll paste
-- ============================================================
-- While the duplicator is out, your copy shows as one see-through
-- ghost (Models.previewGroup) where a click would put it: where you
-- aim, raised by Height and turned by Turn, or where it was copied
-- with Where it was on. Ghost sets how strongly it shows.
--
-- A moment after you copy, the things you copied are outlined
-- (entity:setHighlight), so you see what the copy took.
-- ============================================================

local Tool = require("./tool")

local REACH = 40 -- meters, the tool gun's reach to start with
local FAINTEST = 1 -- seeThrough for Ghost at 0%
local STRONGEST = 0.55 -- seeThrough for Ghost at 100%
local OUTLINE_SECONDS = 0.8
local OUTLINE: HighlightOptions = { color = Color.fromHex("#5ad1ff"), outline = true, fill = 0.15 }

local parts: { ModelPreviewPart } = {}
local origin = vector.zero
local ghost: ModelPreview? = nil

local function hide()
    local shown = ghost
    if shown then
        shown:destroy()
        ghost = nil
    end
end

local function aimed(): vector?
    if not LocalPlayer:isValid() then
        return nil
    end
    local hit = Physics.raycast(LocalPlayer.eyePosition, LocalPlayer.lookDirection, { range = REACH, ignore = { LocalPlayer } })
    return if hit then hit.point else nil
end

-- Where the paste would go, and how it's turned, or nil for nowhere.
local function placement(): (vector?, vector)
    if Tool.get("where", false) == true then
        return origin, vector.zero
    end
    local at = aimed()
    if not at then
        return nil, vector.zero
    end
    return at + vector.create(0, Tool.get("height", 0), 0), vector.create(0, Tool.get("turn", 0), 0)
end

local function show(at: vector, turn: vector)
    local shown = ghost
    if not shown then
        local isMade, made = pcall(Models.previewGroup, parts, at, { rotation = turn })
        if not isMade then
            return
        end
        shown = made
        ghost = made
    end
    local seen = shown :: ModelPreview
    seen.position = at
    seen.rotation = turn
    local strength = math.clamp(Tool.get("ghost", 100) / 100, 0, 1)
    seen.seeThrough = FAINTEST + (STRONGEST - FAINTEST) * strength
end

local function setCopy(models: { string }, offsets: { vector }, rotations: { vector }, from: vector)
    hide()
    parts = {}
    origin = from
    for index, model in models do
        table.insert(parts, { model = model, offset = offsets[index], rotation = rotations[index] })
    end
end

local function outline(things: { Entity })
    for _, thing in things do
        if thing:isValid() then
            thing:setHighlight(OUTLINE)
        end
    end
    Timers.after(OUTLINE_SECONDS, function()
        for _, thing in things do
            if thing:isValid() then
                thing:setHighlight(nil)
            end
        end
    end)
end

-- The ghost follows your aim each frame, but only while the tool gun
-- is out, since the duplicator may be picked while it is. The first
-- frame after it's put away hides the ghost and stops the frames.
local frameListener: Connection? = nil

local function everyFrame()
    local isShowing = #parts > 0 and Tool.isOut() and Tool.get("ghost", 100) > 0
    local at, turn = nil, vector.zero
    if isShowing then
        at, turn = placement()
    end
    if at then
        show(at, turn)
    else
        hide()
    end
    if not Tool.isGunOut() and frameListener then
        frameListener:disconnect()
        frameListener = nil
    end
end

local function followToolGun()
    if Tool.isGunOut() and not frameListener then
        frameListener = Events.Update:connect(everyFrame)
    end
end

Events.ActiveWeaponChanged:connect(function(player)
    if LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId then
        followToolGun()
    end
end)
Events.LocalPlayerSpawned:connect(followToolGun)
followToolGun()

return table.freeze({ setCopy = setCopy, outline = outline })
