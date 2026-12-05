--!strict

-- ============================================================
-- The tool gun: which way a bone turns, on any body
-- ============================================================
-- Finger (server/modules/fingers.luau) and Face
-- (server/modules/faces.luau) turn drawn bones, each around its own
-- axes, which every rig lays out its own way.
--
-- A finger bone turns around its own axes (a drawn bone), and every
-- rig lays those axes out its own way. So instead of guessing, we
-- work them out from the model's rest, which Models.get lists for
-- each bone: where it sits on its parent, and how it's turned there.
--
-- From the rest we know, in the hand's own space:
--
--   along    which way each finger bone runs, toward the next joint
--   across   from the index knuckle to the little finger's
--   palm     the way the palm faces: along and across crossed
--
-- A finger curls around cross(along, palm), and spreads around the
-- palm's line; the thumb spreads away from the palm. We carry each
-- axis into the bone's own space, since that's the space its turn
-- is read in, and turn "this many degrees around this axis" into the
-- three numbers setPose takes.
-- ============================================================

export type Axes = { curl: vector, spread: vector }
type Rest = { parent: string?, position: vector, rotation: vector }

local FINGERS = { "thumb", "index", "middle", "ring", "pinky" }

-- By model, then side: each finger bone's axes, or false when the
-- model's rest doesn't have what we need.
local known: { [string]: { [string]: { [string]: Axes } | false } } = {}

-- ============================================================
-- 1. Turns
-- ============================================================

-- A turn of `degrees` around `axis` (a unit vector), as setPose and
-- an entity's rotation read it: degrees around X, Y and Z, turned Y
-- first, then X, then Z.
local function turnAround(axis: vector, degrees: number): vector
    local angle = math.rad(degrees)
    local c, s = math.cos(angle), math.sin(angle)
    local t = 1 - c
    local x, y, z = axis.x, axis.y, axis.z
    local m00, m01, m02 = c + x * x * t, x * y * t - z * s, x * z * t + y * s
    local m10, m11, m12 = y * x * t + z * s, c + y * y * t, y * z * t - x * s
    local m22 = c + z * z * t
    if m12 >= 0.99999 then
        return vector.create(-90, -math.deg(math.atan2(m01, m00)), 0)
    elseif m12 <= -0.99999 then
        return vector.create(90, math.deg(math.atan2(m01, m00)), 0)
    end
    return vector.create(math.deg(math.asin(-m12)), math.deg(math.atan2(m02, m22)), math.deg(math.atan2(m10, m11)))
end

-- ============================================================
-- 2. The hand's own space
-- ============================================================

local function restsOf(model: string): { [string]: Rest }?
    local descriptor = Models.get(model)
    if not descriptor then
        return nil
    end
    local rests: { [string]: Rest } = {}
    for _, bone in descriptor.bones do
        rests[bone.name] = { parent = bone.parent, position = bone.restPosition, rotation = bone.restRotation }
    end
    return rests
end

-- Where a bone is and how it's turned, from `hand` (or from the
-- model's own origin, with nil): each bone on the way down carries
-- the ones below it.
local function fromHand(rests: { [string]: Rest }, hand: string?, name: string): (vector?, vector?)
    local chain: { Rest } = {}
    local at: string? = name
    while at and at ~= hand do
        local rest = rests[at]
        if not rest then
            return nil, nil
        end
        table.insert(chain, 1, rest)
        at = rest.parent
    end
    if at ~= hand then
        return nil, nil
    end
    local position, rotation = vector.zero, vector.zero
    for _, rest in chain do
        position += Rotation.apply(rotation, rest.position)
        rotation = Rotation.combine(rotation, rest.rotation)
    end
    return position, rotation
end

-- A direction in the hand's space, in the bone's own.
local function intoBone(rotation: vector, direction: vector): vector
    local x = Rotation.apply(rotation, vector.create(1, 0, 0))
    local y = Rotation.apply(rotation, vector.create(0, 1, 0))
    local z = Rotation.apply(rotation, vector.create(0, 0, 1))
    return vector.create(vector.dot(direction, x), vector.dot(direction, y), vector.dot(direction, z))
end

-- ============================================================
-- 3. Each finger's axes
-- ============================================================

local function fingerAxes(rests: { [string]: Rest }, side: string, finger: string, across: vector): { [string]: Axes }?
    local axes: { [string]: Axes } = {}
    local along = vector.zero
    for joint = 1, 3 do
        local name = `{finger}_0{joint}_{side}`
        local position, rotation = fromHand(rests, `hand_{side}`, name)
        if not (position and rotation) then
            return nil
        end
        local nextPosition = if joint < 3 then fromHand(rests, `hand_{side}`, `{finger}_0{joint + 1}_{side}`) else nil
        if nextPosition and vector.magnitude(nextPosition - position) > 1e-4 then
            along = vector.normalize(nextPosition - position)
        end
        if vector.magnitude(along) < 0.5 then
            return nil
        end
        local palm = vector.normalize(if side == "l" then vector.cross(along, across) else vector.cross(across, along))
        local curl = vector.normalize(vector.cross(along, palm))
        local spread = if finger == "thumb" then palm else -palm
        axes[name] = { curl = intoBone(rotation, curl), spread = intoBone(rotation, spread) }
    end
    return axes
end

local function work(model: string, side: string): { [string]: Axes } | false
    local rests = restsOf(model)
    if not rests then
        return false
    end
    local hand = `hand_{side}`
    local index = fromHand(rests, hand, `index_01_{side}`)
    local pinky = fromHand(rests, hand, `pinky_01_{side}`)
    if not (index and pinky) or vector.magnitude(pinky - index) < 1e-4 then
        return false
    end
    local across = vector.normalize(pinky - index)
    local all: { [string]: Axes } = {}
    for _, finger in FINGERS do
        local axes = fingerAxes(rests, side, finger, across)
        if not axes then
            return false
        end
        for name, bone in axes do
            all[name] = bone
        end
    end
    return all
end

-- The body's own side-to-side line (its left, x in the model), in a
-- bone's own space: a jaw opens and an eyelid closes around it. Nil
-- when the model's rest doesn't reach the bone.
local sideways: { [string]: { [string]: vector | false } } = {}

local function sideToSideIn(model: string, bone: string): vector?
    local byModel = sideways[model]
    if not byModel then
        byModel = {}
        sideways[model] = byModel
    end
    if byModel[bone] == nil then
        local rests = restsOf(model)
        local rotation: vector? = nil
        if rests then
            local _, turned = fromHand(rests, nil, bone)
            rotation = turned
        end
        byModel[bone] = if rotation then intoBone(rotation, vector.create(1, 0, 0)) else false
    end
    local found = byModel[bone]
    return if found then found else nil
end

-- Each finger bone's axes for a model's hand, or nil when its rest
-- doesn't tell us (Finger then uses the axes our bodies have).
local function axesOf(model: string, side: string): { [string]: Axes }?
    local byModel = known[model]
    if not byModel then
        byModel = {}
        known[model] = byModel
    end
    if byModel[side] == nil then
        byModel[side] = work(model, side)
    end
    local found = byModel[side]
    return if found then found else nil
end

return table.freeze({ axesOf = axesOf, sideToSideIn = sideToSideIn, turnAround = turnAround })
