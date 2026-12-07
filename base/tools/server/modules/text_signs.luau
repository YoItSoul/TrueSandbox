--!strict

-- ============================================================
-- The tool gun: words on things
-- ============================================================
-- The Text tool writes up to three lines on the side you click: of a
-- thing, or, on the world, of a plain sign board it puts there (the
-- tool_sign model, held still). Its card sets the lines, how tall the
-- letters are, and their color. A right click takes the words off a
-- thing.
--
-- The words are a value on the thing, "tools_text", that every
-- player's game sees: the lines (run through the game's word filter,
-- Text.censor, like chat), the size, the color, and the spot and side
-- in the thing's own space. So they move with it, and a save or a
-- paste keeps them. client/modules/text_view.luau draws them. Each
-- change is a step on the undo list, and undo puts back the words
-- that were there.
-- ============================================================

local Shared = require("../../shared/tools")
local PutBack = require("./put_back")

local VALUE = "tools_text"
local TAG = "tools_text"
local LINES = { "line1", "line2", "line3" }
local UP = vector.create(0, 1, 0)
-- A side that faces this much up is a floor: a sign stands on it.
local FLOOR = 0.7
-- How far up from the floor a standing sign's middle is, and how far
-- off a wall a hanging one's is (its own half thickness, 2 cm).
local STANDING_HEIGHT = 0.3
local OFF_THE_WALL = 0.02
-- Where the words go on a sign: the middle of its face.
local SIGN_FACE = vector.create(0, 0, 0.022)
local SIGN_FRONT = vector.create(0, 0, 1)

type Chosen = { read [string]: number | boolean | string }

-- The lines, each through the word filter, without empty ones at the
-- end, one under the other.
local function wordsOf(chosen: Chosen): string
    local lines: { string } = {}
    for _, id in LINES do
        local line = chosen[id]
        table.insert(lines, if type(line) == "string" then Text.censor(line) else "")
    end
    while #lines > 0 and lines[#lines] == "" do
        table.remove(lines)
    end
    return table.concat(lines, "\n")
end

local function shown(object: ServerEntity)
    local words = object:getValue(VALUE)
    if words ~= nil then
        object:setValue(VALUE, words, { visibleTo = "everyone" })
    end
end

-- What writing changes, so undo puts back exactly that. A value put
-- back is the server's only until `after` shows it to everyone again.
local TOUCHES: PutBack.Touches = { values = { VALUE }, tags = { TAG }, after = shown }

local function write(object: ServerEntity, spot: vector, side: vector, chosen: Chosen)
    object:setValue(VALUE, {
        text = wordsOf(chosen),
        size = chosen.size :: number,
        color = chosen.color :: number,
        spot = { x = spot.x, y = spot.y, z = spot.z },
        side = { x = side.x, y = side.y, z = side.z },
    }, { visibleTo = "everyone" })
    object:addTag(TAG)
end

-- A sign stands on a floor facing whoever placed it, or hangs flat on
-- a wall or a ceiling.
local function placeSign(player: ServerPlayer, catch: ToolCatch): ServerEntity
    local normal = catch.normal
    if normal.y >= FLOOR then
        local look = player.lookDirection
        local yaw = math.deg(math.atan2(-look.x, -look.z))
        return Entities.spawn("tools:tool_sign", catch.point + UP * STANDING_HEIGHT, {
            owner = player,
            frozen = true,
            rotation = vector.create(0, yaw, 0),
        })
    end
    return Entities.spawn("tools:tool_sign", catch.point + normal * OFF_THE_WALL, {
        owner = player,
        frozen = true,
        rotation = Shared.facingFront(normal),
    })
end

local function useText(player: ServerPlayer, catches: { ToolCatch }, chosen: Chosen)
    local catch = catches[1]
    local object = catch.entity :: ServerEntity?
    if object then
        local spot = object:toLocal(catch.point)
        local side = object:toLocalDirection(catch.normal)
        PutBack.change(player, "Text", object, TOUCHES, function()
            write(object, spot, side, chosen)
        end)
        return
    end
    local sign = placeSign(player, catch)
    write(sign, SIGN_FACE, SIGN_FRONT, chosen)
    Undo.add(player, {
        text = "Text",
        entities = { sign },
        undo = function()
            if sign:isValid() then
                sign:destroy()
            end
        end,
    })
end

local function clearText(player: ServerPlayer, catch: ToolCatch)
    local object = catch.entity :: ServerEntity?
    if object and object:hasTag(TAG) then
        PutBack.change(player, "Text: taken off", object, TOUCHES, function()
            object:removeValue(VALUE)
            object:removeTag(TAG)
        end)
    end
end

local function start()
    Tools.onUse("text", useText)
    Tools.onRightUse("text", clearText)
end

return table.freeze({ start = start })
