--!strict

-- ============================================================
-- Breakables
-- ============================================================
-- A model with `health` in its models.toml can break. Bullets,
-- explosions, melee, and hard crashes take health off; at zero the
-- prop is swapped for its `pieces`, each flying off from where it
-- was, and its surface's "breaking" sound plays (Sounds.surfaceSounds).
-- Pieces lie around for a while, then fade away. Making pieces for
-- your own models: tools/blender/break_into_pieces.py.
--
-- One thing stays whole with
--
--   entity:setValue("breakables:unbreakable", true)
--
-- and game modes can change the rules for everything:
--
--   Messages.post("breakables:setup", { enabled = false })
--   Messages.post("breakables:setup", { pieceSeconds = 30, mostPieces = 300 })
--
-- and every break is announced, for anything that wants to react:
--
--   Messages.listen("breakables:broken", function(data) print(data.model, data.kind) end)
--
-- with the broken entity's id, and the hit's kind and direction.
-- (`position` and `direction` come as { x, y, z }, since messages
-- carry no vectors.)
--
-- Joints break too: a weld, rope, or hinge pulled harder than its
-- strength, or blown apart, snaps (Events.JointBroken), and we play
-- the snap where it was. "breakables:setup" with enabled = false
-- quiets that as well.
-- ============================================================

-- What a game mode changes with "breakables:setup": whether things
-- break at all, how long pieces stay before they start to fade, and
-- past how many pieces in the world the oldest fade early.
local settings = { enabled = true, pieceSeconds = 15, mostPieces = 200 }
local FADE_SECONDS = 2
-- How fast pieces fly apart, in meters a second, and how much of the
-- hit's push they take along.
local SPREAD_SPEED = 1.5
local HIT_PUSH = 2.0

local damageTaken: { [number]: number } = {}
local pieces: { ServerEntity } = {}

-- ------------------------------------------------------------
-- Pieces fade away
-- ------------------------------------------------------------

local function fade(piece: ServerEntity)
    if piece:isValid() and not piece:getValue("breakables:fading") then
        piece:setValue("breakables:fading", true)
        piece:fadeOut(FADE_SECONDS)
    end
end

local function keepTrack(piece: ServerEntity)
    table.insert(pieces, piece)
    Timers.after(settings.pieceSeconds, function()
        fade(piece)
    end)
    local alive = {}
    for _, other in pieces do
        if other:isValid() then
            table.insert(alive, other)
        end
    end
    pieces = alive
    for index = 1, #pieces - settings.mostPieces do
        fade(pieces[index])
    end
end

-- ------------------------------------------------------------
-- Breaking
-- ------------------------------------------------------------

local function playBreakSound(surface: string?, at: vector)
    local sounds = Sounds.getSurfaceSounds(surface or "default")
    local sound = sounds.breaking or sounds.impactHeavy or sounds.impact
    if sound then
        Sounds.play(sound, { position = at, caption = "Something breaks" })
    end
end

local function breakApart(prop: ServerEntity, hit: EntityHit)
    local info = Models.get(prop.model)
    if not info then
        return
    end
    local middle = prop:toWorld(prop.bounds.center)
    local id = prop.id
    local position, rotation, velocity = prop.position, prop.rotation, prop.velocity
    local owner = if prop.owner then Players.get(prop.owner.matchId) else nil
    local push = hit.direction * HIT_PUSH
    damageTaken[prop.id] = nil
    prop:destroy()
    for _, name in info.pieces do
        local piece = Entities.spawn(name, position, { rotation = rotation, owner = owner })
        local away = piece:toWorld(piece.bounds.center) - middle
        local outward = if vector.magnitude(away) > 0.001 then vector.normalize(away) else vector.create(0, 1, 0)
        piece.velocity = velocity + outward * SPREAD_SPEED + push
        keepTrack(piece)
    end
    playBreakSound(info.surface, middle)
    Messages.post("breakables:broken", {
        entity = id,
        model = info.name,
        position = { middle.x, middle.y, middle.z },
        direction = { hit.direction.x, hit.direction.y, hit.direction.z },
        kind = hit.kind,
    })
end

Events.EntityHit:connect(function(hit)
    local prop = hit.entity
    local isUnbreakable = not prop:isValid() or prop:getValue("breakables:unbreakable") == true
    if not settings.enabled or isUnbreakable then
        return
    end
    local info = Models.get(prop.model)
    if not info or not info.health or #info.pieces == 0 then
        return
    end
    local taken = (damageTaken[prop.id] or 0) + hit.damage
    damageTaken[prop.id] = taken
    if taken >= info.health then
        breakApart(prop, hit)
    end
end)

Events.EntityRemoved:connect(function(entity)
    damageTaken[entity.id] = nil
end)

-- ------------------------------------------------------------
-- Joints snapping
-- ------------------------------------------------------------
-- The sound is the breaking (or else heavy hit) sound of what tore
-- off, the lighter of the two objects. A rope sounds like a rope. A
-- joint taken away on purpose (the Unjoin tool, a script, or one of
-- its objects removed) makes no sound.

local SNAP = "breakables:joint_snap"
local ROPE_SURFACE = "fabric"

local function tornOff(first: ServerEntity, second: ServerEntity): ServerEntity?
    if not first:isValid() or not second:isValid() then
        return if first:isValid() then first elseif second:isValid() then second else nil
    end
    return if first.mass <= second.mass then first else second
end

Events.JointBroken:connect(function(broken)
    if not settings.enabled or broken.reason == "removed" then
        return
    end
    local surface: string? = ROPE_SURFACE
    if broken.kind ~= "rope" then
        local torn = tornOff(broken.first, broken.second)
        local info = if torn then Models.get(torn.model) else nil
        surface = if info then info.surface else nil
    end
    playBreakSound(surface, broken.position)
    Effects.play(SNAP, broken.position)
end)

-- ------------------------------------------------------------
-- Game mode settings
-- ------------------------------------------------------------

-- Any left out stay as they were. One that doesn't fit is left as it
-- was, and one line in the log names it.
Messages.takeSettings("breakables:setup", settings, {
    ranges = { pieceSeconds = { min = 0 }, mostPieces = { min = 0 } },
    changed = function()
        settings.mostPieces = math.floor(settings.mostPieces)
    end,
})
