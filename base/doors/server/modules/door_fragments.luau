--!strict

-- ============================================================
-- Door fragments
-- ============================================================
-- A door hangs as about ninety fragments of wood on its hinges, each
-- its own prop (shared/door_layout.luau says where). A shot or a blast
-- breaks the fragments it reaches, leaving a ragged hole you can see
-- and shoot through, and each bursts into splinters (Base's breakables
-- breaks them, like any prop with health). A fragment stays up as long
-- as an unbroken run of fragments joins it to a hinge; cut it off, or
-- shoot all three hinges out, and it falls. Shoot out the lock (the
-- latch by the handle) and the door swings open (door_locks.luau).

local Layout = require("../../shared/door_layout")

-- The value breakables reads to leave something whole.
local UNBREAKABLE = "breakables:unbreakable"
-- How long a fragment that fell off lies around before it fades.
local LOOSE_SECONDS = 12
local FADE_SECONDS = 2
-- How close a fragment must be to its spot on a door to be that door's.
local SAME_SPOT = 0.05
-- How far the farthest fragment sits from the door's middle.
local FARTHEST = 0
for _, part in Layout.PARTS do
    FARTHEST = math.max(FARTHEST, vector.magnitude(part.offset))
end

-- The fragments still hanging, by their number in the layout.
export type Hanging = { [number]: ServerEntity }

local Fragments = {}

function Fragments.attach(frame: ServerEntity): Hanging
    local owner = if frame.owner then Players.get(frame.owner.matchId) else nil
    local hanging: Hanging = {}
    for index, part in Layout.PARTS do
        local fragment = Entities.spawn(part.model, frame:toWorld(part.offset), {
            rotation = frame.rotation,
            frozen = true,
            owner = owner,
            tags = { "door_part", "passable" },
        })
        fragment.usable = true
        fragment.useText = frame.useText
        hanging[index] = fragment
    end
    return hanging
end

-- A door back from a save, or still in the world when this mod
-- reloads, finds its fragments still hanging where they were. One
-- broken off before stays off. isFree says a fragment isn't another
-- door's.
function Fragments.adopt(frame: ServerEntity, isFree: (fragment: Entity) -> boolean): Hanging
    local nearby: { ServerEntity } = {}
    for _, entity in Entities.inRadius(frame.position, FARTHEST + SAME_SPOT) do
        if entity:hasTag("door_part") and entity.frozen and isFree(entity) then
            table.insert(nearby, entity)
        end
    end
    local hanging: Hanging = {}
    for index, part in Layout.PARTS do
        local spot = frame:toWorld(part.offset)
        for at, fragment in nearby do
            if fragment.model == part.model and vector.magnitude(fragment.position - spot) < SAME_SPOT then
                hanging[index] = fragment
                table.remove(nearby, at)
                break
            end
        end
    end
    return hanging
end

function Fragments.place(frame: ServerEntity, hanging: Hanging)
    for index, fragment in hanging do
        fragment.rotation = frame.rotation
        fragment.position = frame:toWorld(Layout.PARTS[index].offset)
    end
end

function Fragments.setUseText(hanging: Hanging, text: string)
    for _, fragment in hanging do
        fragment.useText = text
    end
end

-- A door standing open is in the way where it stands, so it's tagged
-- "open" with the half of its fragments away from the hinge, and routes
-- go round its free end instead of through it. The hinge half stays
-- passable: it lies against the jamb, and cut out with a walker's room
-- around it, it would close a narrow doorway and shut the room behind.
local function tagOpen(entity: ServerEntity, isOpen: boolean)
    if isOpen then
        entity:addTag("open")
    else
        entity:removeTag("open")
    end
end

function Fragments.setOpen(frame: ServerEntity, hanging: Hanging, isOpen: boolean)
    if frame:hasTag("open") == isOpen then
        return
    end
    tagOpen(frame, isOpen)
    for index, fragment in hanging do
        tagOpen(fragment, isOpen and Layout.PARTS[index].offset.x > 0)
    end
    Navigation.rebuild({ background = true })
end

function Fragments.setUnbreakable(frame: ServerEntity, hanging: Hanging, isUnbreakable: boolean)
    local value = if isUnbreakable then true else nil
    frame:setValue(UNBREAKABLE, value)
    for _, fragment in hanging do
        fragment:setValue(UNBREAKABLE, value)
    end
end

-- Fragments that fall together hold together, welded where they touch:
-- a door off its hinges falls as a door, a cut-off corner as a chunk.
-- Shoot the fallen door and its fragments still break one by one.
local function holdTogether(fallen: { [number]: ServerEntity })
    for index, fragment in fallen do
        for _, other in Layout.PARTS[index].touching do
            local neighbor = fallen[other]
            if other > index and neighbor and fragment:isValid() and neighbor:isValid() then
                Physics.weld(fragment, neighbor)
            end
        end
    end
end

local function loosen(fragment: ServerEntity)
    if not fragment:isValid() then
        return
    end
    fragment.frozen = false
    fragment.usable = false
    Timers.after(LOOSE_SECONDS, function()
        if fragment:isValid() then
            fragment:fadeOut(FADE_SECONDS)
        end
    end)
end

-- Fragment `lost` is gone: whatever no longer has a path to a hinge
-- falls. Gives back the ids of the ones that fell, whether any of the
-- door is still hanging, and whether the lock went with them.
function Fragments.lose(hanging: Hanging, lost: number): ({ number }, boolean, boolean)
    hanging[lost] = nil
    local lostLock = Layout.PARTS[lost].lock
    local held: { [number]: boolean } = {}
    local queue: { number } = {}
    for index in hanging do
        if Layout.PARTS[index].hinge then
            held[index] = true
            table.insert(queue, index)
        end
    end
    while #queue > 0 do
        local index = table.remove(queue) :: number
        for _, other in Layout.PARTS[index].touching do
            if hanging[other] and not held[other] then
                held[other] = true
                table.insert(queue, other)
            end
        end
    end
    local fell = {}
    local fallen: { [number]: ServerEntity } = {}
    for index, fragment in hanging do
        if not held[index] then
            lostLock = lostLock or Layout.PARTS[index].lock
            table.insert(fell, fragment.id)
            fallen[index] = fragment
            hanging[index] = nil
            loosen(fragment)
        end
    end
    holdTogether(fallen)
    return fell, next(hanging) ~= nil, lostLock
end

-- The number of a hanging fragment, or nil.
function Fragments.numberOf(hanging: Hanging, id: number): number?
    for index, fragment in hanging do
        if fragment.id == id then
            return index
        end
    end
    return nil
end

-- The door came down some other way: everything falls.
function Fragments.drop(hanging: Hanging)
    local fallen: { [number]: ServerEntity } = {}
    for index, fragment in hanging do
        hanging[index] = nil
        fallen[index] = fragment
        loosen(fragment)
    end
    holdTogether(fallen)
end

function Fragments.remove(hanging: Hanging)
    for index, fragment in hanging do
        hanging[index] = nil
        if fragment:isValid() then
            fragment:destroy()
        end
    end
end

return table.freeze(Fragments)
