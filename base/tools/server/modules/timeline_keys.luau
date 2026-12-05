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

export type Ease = "smooth" | "straight" | "hold"

-- The easings in the order a press of the easing key goes through.
local EASES: { Ease } = { "smooth", "straight", "hold" }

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
}

-- How a thing was frozen before it went on the timeline.
export type Freezing = { frozen: boolean, bones: { [string]: boolean } }

export type Thing = { entity: ServerEntity, keys: { Key }, freezing: Freezing }

local function keyNow(entity: ServerEntity, seconds: number): Key
    local bones: { [string]: Place } = {}
    for _, bone in entity.bones do
        bones[bone.name] = { position = bone.position, rotation = bone.rotation }
    end
    return {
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

local function eased(ease: Ease, share: number): number
    if ease == "hold" then
        return 0
    elseif ease == "straight" then
        return share
    end
    return share * share * (3 - 2 * share)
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
            return before, after, eased(before.ease, share)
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
end

local function sortKeys(keys: { Key })
    table.sort(keys, function(a: Key, b: Key): boolean
        return a.seconds < b.seconds
    end)
end

return table.freeze({
    keyNow = keyNow,
    nextEase = nextEase,
    show = show,
    sortKeys = sortKeys,
})
