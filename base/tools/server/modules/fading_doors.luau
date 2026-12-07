--!strict

-- ============================================================
-- The tool gun: fading doors
-- ============================================================
-- Fading door makes any object a door your key opens. Open, it turns
-- see-through and lets everything through (entity.ghost): people,
-- props, and shots. Shut, it's solid again, and looks as it did. The
-- key holds it open, or with Key toggles a press opens it and the
-- next shuts it. A right click makes it a plain object again.
--
-- Like a button (server/gadgets.luau), a fading door is an object of
-- any kind, marked with a tag, its settings in a value. Tags and
-- values come back with a save or a paste, so the copy is a door
-- too, key and all. Every second we look at what's tagged and bind
-- the key of any door we haven't bound yet (key_binds.luau, like
-- motors and thrusters). A door's key is its owner's, so a copy you
-- paste answers your key; a thing nobody owns answers its maker's.
-- A door that comes back open, from a save made while it was open,
-- shuts until its key opens it again.
--
-- A ghost that isn't frozen falls through the floor, so a loose door
-- that nothing holds is held still while it's open. A door joined to
-- something (a car's) stays on it and moves with it.
--
-- Doors are tagged "passable" too, so routes (Navigation) go through
-- a frozen one, as through any door.
-- ============================================================

local KeyBinds = require("./key_binds")

local DOOR = "tools_fading_door"
local PASSABLE = "passable"
local OPEN_ALPHA = 0.3
local LOOK_EVERY_SECONDS = 1
local NEEDS_KEY = "Pick a key for Fading door in the tool menu first."

type Chosen = { read [string]: number | boolean | string }

-- What a door keeps in its value. While it's open, `shutColor` is
-- the color it had shut (none if it had none), and `heldStill` says
-- we froze it so it wouldn't fall.
type Door = {
    key: string,
    toggles: boolean,
    maker: string,
    hadPassable: boolean,
    open: boolean?,
    shutColor: { number }?,
    heldStill: boolean?,
}

local function readDoor(object: ServerEntity): Door?
    local door = object:getValue(DOOR, nil :: any)
    if type(door) ~= "table" or type(door.key) ~= "string" then
        return nil
    end
    return door :: Door
end

-- ============================================================
-- 1. Opening and shutting
-- ============================================================

local function isLoose(object: ServerEntity): boolean
    return not object.frozen and #Physics.jointsOf(object) == 0
end

local function open(object: ServerEntity, door: Door)
    object.ghost = true
    local color = object.color
    door.shutColor = if color then { color.r, color.g, color.b, color.a or 1 } else nil
    local alpha = math.min(if color then color.a or 1 else 1, OPEN_ALPHA)
    object.color = if color then Color.new(color.r, color.g, color.b, alpha) else Color.new(1, 1, 1, alpha)
    door.heldStill = isLoose(object)
    if door.heldStill then
        object.frozen = true
    end
end

local function shut(object: ServerEntity, door: Door)
    object.ghost = false
    local color = door.shutColor
    object.color = if color then Color.new(color[1], color[2], color[3], color[4]) else nil
    if door.heldStill then
        object.frozen = false
    end
    door.shutColor = nil
    door.heldStill = nil
end

local function setOpen(object: ServerEntity, door: Door, isOpen: boolean)
    if (door.open == true) == isOpen then
        return
    end
    if isOpen then
        open(object, door)
    else
        shut(object, door)
    end
    door.open = isOpen
    object:setValue(DOOR, door :: any)
end

-- ============================================================
-- 2. Binding each door's key
-- ============================================================
-- `bound` says whose key each door answers. A door whose key, way of
-- working, or key holder changed is bound again, and the binding
-- before stops answering.

type Bound = { key: string, toggles: boolean, holder: string }
local bound: { [number]: Bound } = {}

local function keyHolder(object: ServerEntity, door: Door): ServerPlayer?
    return object.owner or Players.get(door.maker)
end

local function bindDoor(object: ServerEntity)
    local door = readDoor(object)
    local holder = if door then keyHolder(object, door) else nil
    if not door or not holder then
        return
    end
    local before = bound[object.id]
    if before and before.key == door.key and before.toggles == door.toggles and before.holder == holder.matchId then
        return
    end
    if not before then
        setOpen(object, door, false)
    end
    local binding: Bound = { key = door.key, toggles = door.toggles, holder = holder.matchId }
    bound[object.id] = binding
    KeyBinds.bind(holder, door.key, door.toggles, function()
        return object:isValid() and bound[object.id] == binding
    end, function(isOpen)
        local now = readDoor(object)
        if now then
            setOpen(object, now, isOpen)
        end
    end)
end

Timers.every(LOOK_EVERY_SECONDS, function()
    for _, object in Entities.withTag(DOOR) do
        bindDoor(object)
    end
end)

Events.EntityRemoved:connect(function(object)
    bound[object.id] = nil
end)

-- ============================================================
-- 3. Making a door, and making it plain again
-- ============================================================

local function unmakeDoor(object: ServerEntity)
    local door = readDoor(object)
    if not door then
        return
    end
    setOpen(object, door, false)
    object:removeValue(DOOR)
    object:removeTag(DOOR)
    if not door.hadPassable then
        object:removeTag(PASSABLE)
    end
    bound[object.id] = nil
end

local function putDoor(object: ServerEntity, door: Door)
    object:setValue(DOOR, door :: any)
    object:addTag(DOOR)
    object:addTag(PASSABLE)
    bindDoor(object)
end

local function makeDoor(player: ServerPlayer, object: ServerEntity, chosen: Chosen)
    local before = readDoor(object)
    unmakeDoor(object)
    putDoor(object, {
        key = chosen.key :: string,
        toggles = chosen.toggles == true,
        maker = player.matchId,
        hadPassable = if before then before.hadPassable else object:hasTag(PASSABLE),
    })
end

-- A change goes on the undo list, which puts back the door that was
-- there before, shut, or no door at all.
local function change(player: ServerPlayer, text: string, object: ServerEntity, make: () -> ())
    local before = readDoor(object)
    if before then
        setOpen(object, before, false)
        before = readDoor(object)
    end
    make()
    Undo.add(player, {
        text = text,
        entities = { object },
        undo = function()
            if not object:isValid() then
                return
            end
            unmakeDoor(object)
            if before then
                putDoor(object, before)
            end
        end,
    })
end

Tools.onUse("fading_door", function(player, catches, chosen)
    local object = catches[1].entity
    if not object then
        return
    end
    if chosen.key == "" then
        Toasts.show(NEEDS_KEY, { to = player })
        return
    end
    change(player, "Fading door", object, function()
        makeDoor(player, object, chosen)
    end)
end)

Tools.onRightUse("fading_door", function(player, catch)
    local object = catch.entity
    if object and object:hasTag(DOOR) then
        change(player, "Fading door: put back", object, function()
            unmakeDoor(object)
        end)
    end
end)

return table.freeze({})
