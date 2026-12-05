--!strict

-- ============================================================
-- The tool gun: Timeline's keys, and what's between them
-- ============================================================
-- A key is a thing as it was at one moment on the timeline
-- (server/modules/timelines.luau): where it is and how it's turned,
-- every bone of a ragdoll, and its color, its light, and a camera's
-- settings when it has them.
--
-- Between two keys, the first key's easing says how the thing goes
-- to the next:
--
--   smooth    slow out of the key, fast in the middle, slow into the
--             next (the default)
--   straight  the same speed all the way
--   hold      stays as it is until the next key, then jumps there
--
-- Places move by vector.lerp, and turns by Rotation.blend, the
-- shortest way between the two rotations. Colors, lights and
-- cameras (with a camera's look, its tint included) blend their
-- numbers; what can't blend, like a light's
-- kind or whether it casts shadows, comes from the first key.
-- ============================================================

export type Ease =
    "smooth"
    | "straight"
    | "hold"
    | "ease in"
    | "ease out"
    | "strong in"
    | "strong out"
    | "overshoot"
    | "anticipate"
    | "strong in out"
    | "anticipate overshoot"
    | "slow middle"
    | "snap"
    | "custom"

-- The easings in the order a press of the easing key goes through.
local EASES: { Ease } = {
    "smooth",
    "straight",
    "hold",
    "ease in",
    "ease out",
    "strong in",
    "strong out",
    "overshoot",
    "anticipate",
    "strong in out",
    "anticipate overshoot",
    "slow middle",
    "snap",
}

-- The curve easings, as CSS's cubic-bezier: two handles, (x1, y1) and
-- (x2, y2), between the key at (0, 0) and the next at (1, 1). A y
-- below 0 or above 1 goes back past the key, or on past the next.
local HANDLES: { [string]: { number } } = {
    smooth = { 0.42, 0, 0.58, 1 },
    straight = { 0, 0, 1, 1 },
    ["ease in"] = { 0.42, 0, 1, 1 },
    ["ease out"] = { 0, 0, 0.58, 1 },
    ["strong in"] = { 0.7, 0, 0.84, 0 },
    ["strong out"] = { 0.16, 1, 0.3, 1 },
    overshoot = { 0.34, 1.56, 0.64, 1 },
    anticipate = { 0.36, 0, 0.66, -0.56 },
    -- Slow to leave, quick through the middle, slow to arrive: a big move.
    ["strong in out"] = { 0.87, 0, 0.13, 1 },
    -- Backs up first, then goes past and settles: a cartoon move.
    ["anticipate overshoot"] = { 0.68, -0.6, 0.32, 1.6 },
    -- Quick away, a hang in the middle, quick in: a jump's top, a toss.
    ["slow middle"] = { 0.15, 0.85, 0.85, 0.15 },
    -- Waits, then gets there all at once: a door slamming, a head turning.
    snap = { 0.9, 0, 1, 0.3 },
}

-- Where a thing (or one of its bones) is, and how it's turned.
export type Place = { position: vector, rotation: vector }

export type Key = {
    seconds: number,
    ease: Ease,
    place: Place,
    bones: { [string]: Place },
    color: Color?,
    light: EntityLight?,
    camera: CameraLens?,
    -- A ragdoll's drawn bones (fingers, the jaw, eyelids), each a turn
    -- around its own axes, and the model's shape keys.
    drawn: Pose?,
    shapes: { [string]: number }?,
    -- A ragdoll's bones drawn bigger or smaller (setBoneScales).
    scales: { [string]: number }?,
    -- A "custom" easing's handles: x1, y1, x2, y2.
    handles: { number }?,
}

-- How a thing was frozen before it went on the timeline.
export type Freezing = { frozen: boolean, bones: { [string]: boolean } }

-- A constraint holds a thing to something else as the timeline shows
-- it, over what its keys say: it follows another thing (keeping where
-- it was on it, and its turn), aims at one, or stays at a point.
export type Constraint = {
    kind: "follow" | "aim" | "stay",
    target: ServerEntity?,
    offset: vector?,
    turn: vector?,
    point: vector?,
}

export type Thing = { entity: ServerEntity, keys: { Key }, freezing: Freezing, constraint: Constraint? }

-- Below, in section 3; show uses it first.
local holdTo: (thing: Thing) -> ()

-- A ragdoll's pose holds its physics bones too: the drawn ones are
-- the rest.
local function drawnOf(entity: ServerEntity, bones: { [string]: Place }): Pose?
    local pose = if #entity.bones > 0 then entity:getPose() else nil
    if not pose then
        return nil
    end
    local drawn: Pose = {}
    for name, turn in pose do
        if not bones[name] then
            drawn[name] = turn
        end
    end
    return if next(drawn) then drawn else nil
end

local function keyNow(entity: ServerEntity, seconds: number): Key
    local bones: { [string]: Place } = {}
    for _, bone in entity.bones do
        bones[bone.name] = { position = bone.position, rotation = bone.rotation }
    end
    local shapes = entity:getShapes()
    local scales = if #entity.bones > 0 then entity:getBoneScales() else {}
    return {
        scales = if next(scales) then scales else nil,
        drawn = drawnOf(entity, bones),
        shapes = if next(shapes) then shapes else nil,
        seconds = seconds,
        ease = "smooth",
        place = { position = entity.position, rotation = entity.rotation },
        bones = bones,
        color = entity.color,
        light = entity.light,
        camera = entity.camera,
    }
end

-- The easing after `ease`, wrapping round to the first.
local function nextEase(ease: Ease): Ease
    local index = table.find(EASES, ease) or 0
    return EASES[index % #EASES + 1]
end

-- ============================================================
-- 1. Blending
-- ============================================================

local function lerp(from: number, to: number, share: number): number
    return from + (to - from) * share
end

-- Either number may be missing: both make a blend, one is kept.
local function lerpMaybe(from: number?, to: number?, share: number): number?
    if from and to then
        return lerp(from, to, share)
    end
    return from or to
end

-- A key's handles: its own for "custom", the easing's otherwise, or
-- nil for hold.
local function handlesOf(key: Key): { number }?
    if key.ease == "custom" then
        return key.handles
    end
    return HANDLES[key.ease]
end

-- How far along a cubic-bezier curve is at `x`: the curve's t for x
-- by Newton's method, then its y.
local function bezier(handles: { number }, x: number): number
    local x1, y1, x2, y2 = handles[1], handles[2], handles[3], handles[4]
    local function along(t: number, a: number, b: number): number
        local u = 1 - t
        return 3 * u * u * t * a + 3 * u * t * t * b + t * t * t
    end
    local t = x
    for _ = 1, 8 do
        local u = 1 - t
        local slope = 3 * u * u * x1 + 6 * u * t * (x2 - x1) + 3 * t * t * (1 - x2)
        if math.abs(slope) < 1e-6 then
            break
        end
        t = math.clamp(t - (along(t, x1, x2) - x) / slope, 0, 1)
    end
    return along(t, y1, y2)
end

local function eased(key: Key, share: number): number
    if key.ease == "hold" then
        return 0
    elseif key.ease == "straight" then
        return share
    elseif key.ease == "smooth" then
        return share * share * (3 - 2 * share)
    end
    local handles = handlesOf(key)
    return if handles then bezier(handles, share) else share
end

local function between(from: Place, to: Place, share: number): Place
    return {
        position = vector.lerp(from.position, to.position, share),
        rotation = Rotation.blend(from.rotation, to.rotation, share),
    }
end

local function blendColor(from: Color, to: Color, share: number): Color
    return {
        r = lerp(from.r, to.r, share),
        g = lerp(from.g, to.g, share),
        b = lerp(from.b, to.b, share),
        a = lerp(from.a or 1, to.a or 1, share),
    }
end

local function blendLight(from: EntityLight, to: EntityLight, share: number): EntityLightOptions
    local direction = vector.lerp(from.direction, to.direction, share)
    return {
        kind = from.kind,
        shadows = from.shadows,
        color = blendColor(from.color, to.color, share),
        brightness = lerp(from.brightness, to.brightness, share),
        range = lerp(from.range, to.range, share),
        angle = lerp(from.angle, to.angle, share),
        flicker = lerp(from.flicker, to.flicker, share),
        offset = vector.lerp(from.offset, to.offset, share),
        direction = if vector.magnitude(direction) > 0.001 then vector.normalize(direction) else from.direction,
    }
end

-- A camera's look: each number blended, the tint too. Reading a
-- camera's look back fills every field, so both keys have them all.
local LOOK_NUMBERS = { "exposure", "brightness", "contrast", "saturation", "bloom", "bloomThreshold", "vignette", "vignetteSoftness", "grain", "aberration", "sharpen", "letterbox" }

local function blendLook(from: ScreenLook?, to: ScreenLook?, share: number): ScreenLook?
    if not (from and to) then
        return from
    end
    local look: { [string]: any } = {}
    for _, name in LOOK_NUMBERS do
        look[name] = lerpMaybe((from :: any)[name], (to :: any)[name], share)
    end
    if from.tint and to.tint then
        look.tint = blendColor(from.tint, to.tint, share)
    end
    -- Black bars are either there or not: between none and some, they
    -- come in from the narrowest picture they allow.
    if (look.letterbox or 0) > 0 and look.letterbox < 1 then
        look.letterbox = 1
    end
    return look :: ScreenLook
end

local function blendCamera(from: CameraLens, to: CameraLens, share: number): CameraLens
    return {
        fieldOfView = lerpMaybe(from.fieldOfView, to.fieldOfView, share),
        focus = lerpMaybe(from.focus, to.focus, share),
        blur = lerpMaybe(from.blur, to.blur, share),
        look = blendLook(from.look, to.look, share),
        shake = lerpMaybe(from.shake, to.shake, share),
    }
end

-- The two keys either side of `seconds`, and how far along from the
-- first to the second, eased by the first's easing. Before the first
-- key or after the last, both are that key.
local function keysAround(keys: { Key }, seconds: number): (Key, Key, number)
    if seconds <= keys[1].seconds then
        return keys[1], keys[1], 0
    end
    for index = 2, #keys do
        local before, after = keys[index - 1], keys[index]
        if seconds <= after.seconds then
            local span = after.seconds - before.seconds
            local share = if span > 0 then (seconds - before.seconds) / span else 1
            return before, after, eased(before, share)
        end
    end
    local last = keys[#keys]
    return last, last, 0
end

-- ============================================================
-- 2. Showing a thing at a time
-- ============================================================

-- Its color, light, and camera, only where its keys have them, so a
-- thing keyed without a light never has one taken away.
local function showLooks(entity: ServerEntity, before: Key, after: Key, share: number)
    if before.color and after.color then
        entity.color = blendColor(before.color, after.color, share)
    elseif before.color then
        entity.color = before.color
    end
    if before.light and after.light then
        entity.light = blendLight(before.light, after.light, share)
    end
    if before.camera and after.camera then
        entity.camera = blendCamera(before.camera, after.camera, share)
    end
end

-- Drawn bones turn the shortest way between their keys, and shape
-- keys blend their weights; one a key leaves out counts as rest, or 0.
local function showDrawn(entity: ServerEntity, before: Key, after: Key, share: number)
    local pose: Pose = {}
    for name, from in before.drawn or {} do
        pose[name] = Rotation.blend(from, (after.drawn or {})[name] or vector.zero, share)
    end
    for name, to in after.drawn or {} do
        if not pose[name] then
            pose[name] = Rotation.blend(vector.zero, to, share)
        end
    end
    if next(pose) then
        pcall(entity.setPose, entity, pose, nil)
    end
    local shapes: { [string]: number } = {}
    for name, from in before.shapes or {} do
        shapes[name] = lerp(from, (after.shapes or {})[name] or 0, share)
    end
    for name, to in after.shapes or {} do
        shapes[name] = shapes[name] or lerp(0, to, share)
    end
    if next(shapes) then
        pcall(entity.setShapes, entity, shapes)
    end
    -- Bone scales blend too; one a key leaves out is its own size, 1.
    local scales: { [string]: number } = {}
    for name, from in before.scales or {} do
        scales[name] = lerp(from, (after.scales or {})[name] or 1, share)
    end
    for name, to in after.scales or {} do
        scales[name] = scales[name] or lerp(1, to, share)
    end
    if next(scales) then
        pcall(entity.setBoneScales, entity, scales)
    end
end

-- Puts the thing where its keys say it is at `seconds`, frozen.
local function show(thing: Thing, seconds: number)
    if #thing.keys == 0 then
        return
    end
    local before, after, share = keysAround(thing.keys, seconds)
    local entity = thing.entity
    local place = between(before.place, after.place, share)
    entity.frozen = true
    entity.position = place.position
    entity.rotation = place.rotation
    for _, bone in entity.bones do
        local from, to = before.bones[bone.name], after.bones[bone.name]
        if from and to then
            local bonePlace = between(from, to, share)
            bone.frozen = true
            bone.position = bonePlace.position
            bone.rotation = bonePlace.rotation
        end
    end
    showLooks(entity, before, after, share)
    showDrawn(entity, before, after, share)
    holdTo(thing)
end

-- ============================================================
-- 3. Constraints
-- ============================================================

-- The turn that undoes `rotation`: its axes, read back the other way,
-- give the facing and the up of the opposite turn.
local function undoing(rotation: vector): vector
    local x = Rotation.apply(rotation, vector.create(1, 0, 0))
    local y = Rotation.apply(rotation, vector.create(0, 1, 0))
    local z = Rotation.apply(rotation, vector.create(0, 0, 1))
    local forward = -vector.create(x.z, y.z, z.z)
    local up = vector.create(x.y, y.y, z.y)
    return Rotation.lookAt(forward, up)
end

-- A follow made now: where the thing is on the target, and how it's
-- turned on it, so it keeps both as the target moves.
local function following(entity: ServerEntity, target: ServerEntity): Constraint
    local back = undoing(target.rotation)
    return {
        kind = "follow",
        target = target,
        offset = Rotation.apply(back, entity.position - target.position),
        turn = Rotation.combine(back, entity.rotation),
    }
end

-- Puts the thing where its constraint holds it, after its keys.
holdTo = function(thing: Thing)
    local held, entity = thing.constraint, thing.entity
    if not held then
        return
    end
    local target = held.target
    if held.kind == "stay" and held.point then
        entity.position = held.point
    elseif held.kind == "follow" and target and target:isValid() and held.offset and held.turn then
        entity.position = target.position + Rotation.apply(target.rotation, held.offset)
        entity.rotation = Rotation.combine(target.rotation, held.turn)
    elseif held.kind == "aim" and target and target:isValid() then
        local toward = target.position - entity.position
        if vector.magnitude(toward) > 0.01 then
            entity.rotation = Rotation.lookAt(toward)
        end
    end
end

-- The key moved by `delta`: its place and every bone's.
local function moved(key: Key, delta: vector): Key
    local bones: { [string]: Place } = {}
    for name, place in key.bones do
        bones[name] = { position = place.position + delta, rotation = place.rotation }
    end
    local copy = table.clone(key)
    copy.place = { position = key.place.position + delta, rotation = key.place.rotation }
    copy.bones = bones
    return copy
end

local function sortKeys(keys: { Key })
    table.sort(keys, function(a: Key, b: Key): boolean
        return a.seconds < b.seconds
    end)
end

return table.freeze({
    keyNow = keyNow,
    nextEase = nextEase,
    handlesOf = handlesOf,
    show = show,
    sortKeys = sortKeys,
    moved = moved,
    following = following,
})
