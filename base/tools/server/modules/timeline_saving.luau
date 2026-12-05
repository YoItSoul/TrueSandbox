--!strict

-- ============================================================
-- The tool gun: keeping timelines with the world
-- ============================================================
-- Sandbox saves the world every two minutes and as the session ends
-- (base/sandbox/server/autosave.luau), and asks every mod for its own
-- part of the save first:
--
--   Messages.ask("sandbox:saving", { parts = {} })
--
-- We add each player's shots (server/modules/timelines.luau) as plain
-- data, under their accountId, so they come back to the same player
-- on any server. When the host brings the build back, Sandbox posts
-- "sandbox:brought_back" with the parts, and each player's shots go
-- back to them: at once if they're here, or when they join.
--
-- A saved key can't name an entity, since the things come back as
-- new entities. So each thing on a timeline carries a value,
-- "tools:timeline_mark", a short text of its own, which Entities.save
-- keeps and Entities.restore brings back. A restored shot finds its
-- things by their marks; a thing that didn't come back is left out.
--
-- Everything read back is checked, as anything from outside is: a
-- number has to be a real number, an easing one of the three, and a
-- thing one the player may change.
-- ============================================================

local Keys = require("./timeline_keys")

type Key = Keys.Key
type Place = Keys.Place

local MARK = "tools:timeline_mark"
local MOST_SECONDS = 600
local EASES: { [string]: Keys.Ease } = { smooth = "smooth", straight = "straight", hold = "hold" }

-- A shot read back: its playhead, and each thing found, with its keys.
export type SavedThing = { entity: ServerEntity, keys: { Key } }
export type SavedShot = { playhead: number, things: { SavedThing } }

-- ============================================================
-- 1. Marks
-- ============================================================

local made = 0

-- The thing's mark, giving it one if it has none.
local function markOf(entity: ServerEntity): string
    local mark = entity:getValue(MARK)
    if type(mark) == "string" then
        return mark
    end
    made += 1
    local fresh = `{os.time()}-{entity.id}-{made}`
    entity:setValue(MARK, fresh, { visibleTo = "server" })
    return fresh
end

-- Every marked thing now in the world, by its mark. A mark two
-- things carry (a copy some other mod made) names neither: false.
local function markedThings(): { [string]: ServerEntity | false }
    local found: { [string]: ServerEntity | false } = {}
    for _, entity in Entities.all() do
        local mark = entity:getValue(MARK)
        if type(mark) == "string" then
            found[mark] = if found[mark] == nil then entity else false
        end
    end
    return found
end

-- ============================================================
-- 2. Writing
-- ============================================================

local function numbers(values: { number }): JsonValue
    local list: { JsonValue } = {}
    for _, value in values do
        table.insert(list, value)
    end
    return list
end

local function placeData(place: Place): JsonValue
    local p, r = place.position, place.rotation
    return numbers({ p.x, p.y, p.z, r.x, r.y, r.z })
end

local function colorData(color: Color): JsonValue
    return numbers({ color.r, color.g, color.b, color.a or 1 })
end

local function lightData(light: EntityLight): JsonValue
    local o, d = light.offset, light.direction
    return {
        kind = light.kind,
        shadows = light.shadows,
        color = colorData(light.color),
        numbers = numbers({ light.brightness, light.range, light.angle, light.flicker }),
        offset = numbers({ o.x, o.y, o.z }),
        direction = numbers({ d.x, d.y, d.z }),
    }
end

-- A camera's look: its numbers as they are, and its tint as four.
local function lookData(look: ScreenLook?): JsonValue?
    if not look then
        return nil
    end
    local data: { [string]: JsonValue } = {}
    for name, value in look :: any do
        if type(value) == "number" then
            data[name] = value
        end
    end
    if look.tint then
        data.tint = colorData(look.tint)
    end
    return data
end

local function keyData(key: Key): JsonValue
    local bones: { [string]: JsonValue } = {}
    for name, place in key.bones do
        bones[name] = placeData(place)
    end
    local lens = key.camera
    return {
        seconds = key.seconds,
        ease = key.ease,
        place = placeData(key.place),
        bones = bones,
        color = if key.color then colorData(key.color) else nil,
        light = if key.light then lightData(key.light) else nil,
        camera = if lens then { fieldOfView = lens.fieldOfView, focus = lens.focus, blur = lens.blur, look = lookData(lens.look) } else nil,
    }
end

-- One shot: each thing by its mark, with its keys.
local function shotData(playhead: number, things: { Keys.Thing }): JsonValue
    local saved: { JsonValue } = {}
    for _, thing in things do
        if thing.entity:isValid() then
            local keys: { JsonValue } = {}
            for _, key in thing.keys do
                table.insert(keys, keyData(key))
            end
            local row: JsonValue = { mark = markOf(thing.entity), keys = keys }
            table.insert(saved, row)
        end
    end
    return { playhead = playhead, things = saved }
end

-- ============================================================
-- 3. Reading back
-- ============================================================

local function isNumber(value: any): boolean
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function numbersFrom(value: any, count: number): { number }?
    if type(value) ~= "table" or #value ~= count then
        return nil
    end
    for index = 1, count do
        if not isNumber(value[index]) then
            return nil
        end
    end
    return value
end

local function placeFrom(value: any): Place?
    local n = numbersFrom(value, 6)
    if not n then
        return nil
    end
    return { position = vector.create(n[1], n[2], n[3]), rotation = vector.create(n[4], n[5], n[6]) }
end

local function colorFrom(value: any): Color?
    local n = numbersFrom(value, 4)
    return if n then { r = n[1], g = n[2], b = n[3], a = n[4] } else nil
end

local function lightFrom(value: any): EntityLight?
    if type(value) ~= "table" or (value.kind ~= "point" and value.kind ~= "spot") then
        return nil
    end
    local color, n = colorFrom(value.color), numbersFrom(value.numbers, 4)
    local offset, direction = numbersFrom(value.offset, 3), numbersFrom(value.direction, 3)
    if not (color and n and offset and direction) then
        return nil
    end
    return {
        kind = value.kind,
        shadows = value.shadows == true,
        color = color,
        brightness = n[1],
        range = n[2],
        angle = n[3],
        flicker = n[4],
        offset = vector.create(offset[1], offset[2], offset[3]),
        direction = vector.create(direction[1], direction[2], direction[3]),
    }
end

-- A saved look: only the look's own numbers, each a real number, and
-- its tint. The engine checks each one's range when it's shown.
local LOOK_NUMBERS = { "exposure", "brightness", "contrast", "saturation", "bloom", "bloomThreshold", "vignette", "vignetteSoftness", "grain", "aberration", "sharpen", "letterbox" }

local function lookFrom(value: any): ScreenLook?
    if type(value) ~= "table" then
        return nil
    end
    local look: { [string]: any } = { tint = colorFrom(value.tint) }
    for _, name in LOOK_NUMBERS do
        if isNumber(value[name]) then
            look[name] = value[name]
        end
    end
    return look :: ScreenLook
end

local function lensFrom(value: any): CameraLens?
    if type(value) ~= "table" then
        return nil
    end
    local function number(field: any): number?
        return if isNumber(field) then field else nil
    end
    return { fieldOfView = number(value.fieldOfView), focus = number(value.focus), blur = number(value.blur), look = lookFrom(value.look) }
end

local function bonesFrom(value: any): { [string]: Place }?
    local bones: { [string]: Place } = {}
    if type(value) ~= "table" then
        return bones
    end
    for name, data in value do
        local place = placeFrom(data)
        if type(name) ~= "string" or not place then
            return nil
        end
        bones[name] = place
    end
    return bones
end

local function keyFrom(value: any): Key?
    if type(value) ~= "table" or not isNumber(value.seconds) then
        return nil
    end
    local ease, place, bones = EASES[value.ease], placeFrom(value.place), bonesFrom(value.bones)
    if not (ease and place and bones) then
        return nil
    end
    return {
        seconds = math.clamp(value.seconds, 0, MOST_SECONDS),
        ease = ease,
        place = place,
        bones = bones,
        color = colorFrom(value.color),
        light = lightFrom(value.light),
        camera = lensFrom(value.camera),
    }
end

local function keysFrom(value: any, mostKeys: number): { Key }?
    if type(value) ~= "table" or #value == 0 or #value > mostKeys then
        return nil
    end
    local keys: { Key } = {}
    for _, data in value do
        local key = keyFrom(data)
        if not key then
            return nil
        end
        table.insert(keys, key)
    end
    Keys.sortKeys(keys)
    return keys
end

-- A shot read back for `player`: each thing found by its mark and one
-- they may change, with its keys. A thing that isn't, or whose keys
-- don't read, is left out.
local function shotFrom(player: ServerPlayer, value: any, mostThings: number, mostKeys: number): SavedShot?
    if type(value) ~= "table" or type(value.things) ~= "table" then
        return nil
    end
    local playhead = if isNumber(value.playhead) then math.clamp(value.playhead, 0, MOST_SECONDS) else 0
    local found = markedThings()
    local things: { SavedThing } = {}
    for _, data in value.things do
        local entity = if type(data) == "table" and type(data.mark) == "string" then found[data.mark] else nil
        local keys = if entity and entity:allows(player) then keysFrom(data.keys, mostKeys) else nil
        if keys and #things < mostThings then
            table.insert(things, { entity = entity :: ServerEntity, keys = keys })
        end
    end
    return { playhead = playhead, things = things }
end

return table.freeze({
    MARK = MARK,
    markOf = markOf,
    markedThings = markedThings,
    shotData = shotData,
    shotFrom = shotFrom,
})
