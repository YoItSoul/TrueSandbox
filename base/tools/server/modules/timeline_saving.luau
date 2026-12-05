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
local EASES: { [string]: Keys.Ease } = {
    smooth = "smooth",
    straight = "straight",
    hold = "hold",
    ["ease in"] = "ease in",
    ["ease out"] = "ease out",
    ["strong in"] = "strong in",
    ["strong out"] = "strong out",
    overshoot = "overshoot",
    anticipate = "anticipate",
    ["strong in out"] = "strong in out",
    ["anticipate overshoot"] = "anticipate overshoot",
    ["slow middle"] = "slow middle",
    snap = "snap",
    custom = "custom",
}

-- A shot read back: its playhead, each thing found with its keys, and
-- its sound clips, each speaker found by its mark too.
export type SavedThing = { entity: ServerEntity, keys: { Key }, constraint: Keys.Constraint? }
export type SavedClip = { sound: string, start: number, volume: number, speaker: ServerEntity? }
export type SavedShot = { playhead: number, things: { SavedThing }, audio: { SavedClip } }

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

-- Drawn turns as three numbers each, by bone.
local function drawnData(drawn: Pose?): JsonValue?
    if not drawn then
        return nil
    end
    local data: { [string]: JsonValue } = {}
    for name, turn in drawn do
        data[name] = numbers({ turn.x, turn.y, turn.z })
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
        camera = if lens then { fieldOfView = lens.fieldOfView, focus = lens.focus, blur = lens.blur, look = lookData(lens.look), shake = lens.shake } else nil,
        drawn = drawnData(key.drawn),
        handles = if key.handles then numbers(key.handles) else nil,
        shapes = key.shapes :: JsonValue?,
        scales = key.scales :: JsonValue?,
    }
end

local function audioData(audio: { SavedClip }): JsonValue
    local saved: { JsonValue } = {}
    for _, clip in audio do
        local speaker = if clip.speaker and clip.speaker:isValid() then markOf(clip.speaker) else nil
        local row: JsonValue = { sound = clip.sound, start = clip.start, volume = clip.volume, speaker = speaker }
        table.insert(saved, row)
    end
    return saved
end

-- A constraint's target by its mark, and its numbers.
local function constraintData(held: Keys.Constraint?): JsonValue?
    if not held then
        return nil
    end
    local target = if held.target and held.target:isValid() then markOf(held.target) else nil
    local function three(v: vector?): JsonValue?
        return if v then numbers({ v.x, v.y, v.z }) else nil
    end
    return { kind = held.kind, target = target, offset = three(held.offset), turn = three(held.turn), point = three(held.point) }
end

-- One shot: each thing by its mark, with its keys, and its clips.
local function shotData(playhead: number, things: { Keys.Thing }, audio: { SavedClip }): JsonValue
    local saved: { JsonValue } = {}
    for _, thing in things do
        if thing.entity:isValid() then
            local keys: { JsonValue } = {}
            for _, key in thing.keys do
                table.insert(keys, keyData(key))
            end
            local row: JsonValue = { mark = markOf(thing.entity), keys = keys, constraint = constraintData(thing.constraint) }
            table.insert(saved, row)
        end
    end
    return { playhead = playhead, things = saved, audio = audioData(audio) }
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
    return {
        fieldOfView = number(value.fieldOfView),
        focus = number(value.focus),
        blur = number(value.blur),
        look = lookFrom(value.look),
        shake = if number(value.shake) then math.clamp(value.shake, 0, 1) else nil,
    }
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

local function drawnFrom(value: any): Pose?
    if type(value) ~= "table" then
        return nil
    end
    local drawn: Pose = {}
    for name, data in value do
        local n = numbersFrom(data, 3)
        if type(name) == "string" and n then
            drawn[name] = vector.create(n[1], n[2], n[3])
        end
    end
    return if next(drawn) then drawn else nil
end

local function shapesFrom(value: any): { [string]: number }?
    if type(value) ~= "table" then
        return nil
    end
    local shapes: { [string]: number } = {}
    for name, weight in value do
        if type(name) == "string" and isNumber(weight) then
            shapes[name] = math.clamp(weight, 0, 1)
        end
    end
    return if next(shapes) then shapes else nil
end

local function scalesFrom(value: any): { [string]: number }?
    if type(value) ~= "table" then
        return nil
    end
    local scales: { [string]: number } = {}
    for name, scale in value do
        if type(name) == "string" and isNumber(scale) then
            scales[name] = math.clamp(scale, 0.1, 5)
        end
    end
    return if next(scales) then scales else nil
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
        drawn = drawnFrom(value.drawn),
        handles = numbersFrom(value.handles, 4),
        shapes = shapesFrom(value.shapes),
        scales = scalesFrom(value.scales),
    }
end

local function vectorFrom(value: any): vector?
    local n = numbersFrom(value, 3)
    return if n then vector.create(n[1], n[2], n[3]) else nil
end

-- A saved constraint, its target found by its mark. One whose target
-- didn't come back is left off.
local function constraintFrom(value: any, found: { [string]: ServerEntity | false }): Keys.Constraint?
    if type(value) ~= "table" then
        return nil
    end
    local target = if type(value.target) == "string" then found[value.target] else nil
    if value.kind == "stay" then
        local point = vectorFrom(value.point)
        return if point then { kind = "stay", point = point } else nil
    elseif value.kind == "aim" and target then
        return { kind = "aim", target = target :: ServerEntity }
    elseif value.kind == "follow" and target then
        local offset, turn = vectorFrom(value.offset), vectorFrom(value.turn)
        return if offset and turn then { kind = "follow", target = target :: ServerEntity, offset = offset, turn = turn } else nil
    end
    return nil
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
            table.insert(things, { entity = entity :: ServerEntity, keys = keys, constraint = constraintFrom(data.constraint, found) })
        end
    end
    local audio: { SavedClip } = {}
    for _, data in if type(value.audio) == "table" then value.audio else {} do
        if type(data) == "table" and type(data.sound) == "string" and isNumber(data.start) and isNumber(data.volume) then
            local speaker = if type(data.speaker) == "string" then found[data.speaker] else nil
            local spoken = if speaker and speaker:allows(player) then speaker :: ServerEntity else nil
            table.insert(audio, { sound = data.sound, start = math.clamp(data.start, 0, MOST_SECONDS), volume = math.clamp(data.volume, 0, 2), speaker = spoken })
        end
    end
    return { playhead = playhead, things = things, audio = audio }
end

return table.freeze({
    MARK = MARK,
    markOf = markOf,
    markedThings = markedThings,
    shotData = shotData,
    shotFrom = shotFrom,
    keyData = keyData,
    keysFrom = keysFrom,
})
