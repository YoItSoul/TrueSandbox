--!strict

-- ============================================================
-- The doors in the world
-- ============================================================
-- Each door remembers where it stood closed, where its hinge is,
-- how far it's open, and its fragments still hanging. server/doors.luau swings them,
-- opens them, and rebuilds broken ones; this keeps the list.

local Shared = require("../../shared/doors")
local Fragments = require("./door_fragments")
local Layout = require("../../shared/door_layout")
local Repairs = require("./door_repairs")

local DoorList = {}

export type Door = {
    entity: ServerEntity,
    hinge: vector,
    offset: vector,
    closedRotation: vector,
    angle: number,
    target: number,
    speed: number,
    fragments: Fragments.Hanging,
    valueListener: Connection,
}

local doors: { [number]: Door } = {}
DoorList.doors = doors
-- Which door each hanging fragment belongs to, by entity id.
local fragmentDoor: { [number]: number } = {}
DoorList.fragmentDoor = fragmentDoor

-- Doors break unless a game mode says otherwise ("doors:setup").
local breakable = true

function DoorList.keepWhole(door: Door)
    local isUnbreakable = not breakable or door.entity:getValue("unbreakable") == true
    Fragments.setUnbreakable(door.entity, door.fragments, isUnbreakable)
end

local function turnedAroundUp(direction: vector, degrees: number): vector
    local radians = math.rad(degrees)
    local cosine, sine = math.cos(radians), math.sin(radians)
    return vector.create(direction.x * cosine + direction.z * sine, 0, -direction.x * sine + direction.z * cosine)
end

function DoorList.standOnFloor(entity: ServerEntity)
    local half = if entity.model == Shared.MODEL then Layout.HEIGHT / 2 else entity.bounds.size.y / 2
    local below = Physics.raycast(entity.position, vector.create(0, -1, 0), { range = 3, ignore = { entity } })
    if below then
        entity.position = vector.create(entity.position.x, below.point.y + half, entity.position.z)
    end
end

-- Starts looking after a door, opening at `speed` degrees a second.
function DoorList.remember(entity: ServerEntity, speed: number)
    if doors[entity.id] then
        return
    end
    entity.frozen = true
    if not entity:hasTag("door") then
        entity:addTag("door")
    end
    -- The game's door is only its hinges until its fragments hang on it,
    -- so its size comes from the layout; other doors measure themselves.
    local bounds = entity.bounds
    local hingeSide = if entity.model == Shared.MODEL
        then vector.create(-Layout.WIDTH / 2, 0, 0)
        else vector.create(bounds.center.x - bounds.size.x / 2, 0, bounds.center.z)
    local hinge = entity:toWorld(hingeSide)
    local offset = entity.position - hinge
    entity.usable = true
    entity.useText = "Open"
    local door: Door = {
        entity = entity,
        hinge = hinge,
        offset = vector.create(offset.x, 0, offset.z),
        closedRotation = entity.rotation,
        angle = 0,
        target = 0,
        speed = speed,
        fragments = Fragments.attach(entity),
        valueListener = entity.valueChanged:connect(function(key)
            local listed = doors[entity.id]
            if key == "unbreakable" and listed then
                DoorList.keepWhole(listed)
            end
        end),
    }
    doors[entity.id] = door
    for _, fragment in door.fragments do
        fragmentDoor[fragment.id] = entity.id
    end
    -- The map has locked it or kept it whole by now, with values when
    -- it spawned the door or right after, since the game passes
    -- EntitySpawned on a moment later. So this notes how it was meant
    -- to be at once.
    DoorList.keepWhole(door)
    Repairs.remember(entity)
end

function DoorList.isDoor(entity: ServerEntity): boolean
    return entity.model == Shared.MODEL or entity:hasTag("door")
end

-- Stops looking after a door. Its listener goes with it: the game
-- keeps a destroyed entity's listeners until they're disconnected.
local function forget(door: Door)
    doors[door.entity.id] = nil
    for _, fragment in door.fragments do
        fragmentDoor[fragment.id] = nil
    end
    door.valueListener:disconnect()
end

-- The door was destroyed some other way: its fragments fall.
function DoorList.drop(door: Door)
    forget(door)
    Fragments.drop(door.fragments)
end

-- Takes a door out of the world at once, fragments and all, the way a
-- rebuild clears the old one before the fresh one stands there.
function DoorList.destroy(door: Door)
    forget(door)
    Fragments.remove(door.fragments)
    if door.entity:isValid() then
        door.entity:destroy()
    end
end

-- Turns the door (and its fragments) to how far open it is.
function DoorList.place(door: Door)
    local rotation = door.closedRotation
    door.entity.rotation = vector.create(rotation.x, rotation.y + door.angle, rotation.z)
    local center = door.hinge + turnedAroundUp(door.offset, door.angle)
    door.entity.position = vector.create(center.x, door.entity.position.y, center.z)
    Fragments.place(door.entity, door.fragments)
end

function DoorList.setBreakable(isBreakable: boolean)
    breakable = isBreakable
    for _, door in doors do
        if door.entity:isValid() then
            DoorList.keepWhole(door)
        end
    end
end

return DoorList
