--!strict

-- ============================================================
-- The tool gun: how it works
-- ============================================================
--   R            -> switch to the next tool
--   E            -> the tool menu (client/tool_menu.luau)
--   Left click   -> use the tool on what you look at
--   Right click  -> let go of a half-finished lasso, or for whips
--                   that have one, their opposite (Soft body: solid)
--
-- Lasso tools (Weld, Rope, Winch, Hinge, Hydraulic) take two clicks:
-- the first object, then the one to join it to. Pulley takes three:
-- a load, the wheel, then the other load. Whip tools (Paint, Remove)
-- take one.
-- Precision picks an object up and keeps it while you place it
-- (server/modules/precision.luau), Pose picks a ragdoll's bone and
-- keeps it while you pose it (server/modules/posing.luau), and
-- Camera places a film camera or picks one to set it up
-- (server/modules/cameras.luau).
--
-- Everything here uses the public modding API. Please don't edit
-- it here; see README.md for how to make your own version.
-- ============================================================

local Shared = require("../shared/tools")
local Contraptions = require("./modules/contraptions")
local Winches = require("./modules/winches")
local Hydraulics = require("./modules/hydraulics")
local Hoverballs = require("./modules/hoverballs")
local Precision = require("./modules/precision")
local Posing = require("./modules/posing")
local Cameras = require("./modules/cameras")
local Softness = require("./modules/softness")
local Floating = require("./modules/floating")
local Strengths = require("./modules/strengths")

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================
-- A game mode, or any other server mod, changes these without
-- touching this file:
--
--   Messages.post("tools:setup", { reach = 15, waitSeconds = 1 })
--
-- Any you leave out stay as they were. A number outside its range
-- is left as it was, and one line in the log says so.

local settings = {
    reach = 40, -- How far the tool gun reaches, in meters (1 to 200).
    -- How long, in seconds, it waits after each use before it works
    -- again (0 to 10). 0 never waits.
    waitSeconds = 0,
}

-- A use too soon after the last one does nothing (section 5). The
-- wait is a cooldown on the game's clock, one for each player, so
-- it's as long at any frame rate.
local waits = Timers.cooldown(settings.waitSeconds)

-- Messages.takeSettings keeps the settings above up to date from
-- "tools:setup". Each number is taken only if it's a number in its
-- range. Those that aren't are named in one line of the log, so
-- whoever made the game mode can see why nothing changed. A new wait
-- starts a new cooldown.
Messages.takeSettings("tools:setup", settings, {
    ranges = {
        reach = { min = 1, max = 200 },
        waitSeconds = { min = 0, max = 10 },
    },
    changed = function(names)
        if table.find(names, "waitSeconds") then
            waits = Timers.cooldown(settings.waitSeconds)
        end
    end,
})

-- ============================================================
-- 2. Remembering each player's tool
-- ============================================================
-- Each player has a chosen tool (by its place in the list), a
-- half-finished lasso (the objects they've caught so far), their paint
-- color (by its place in Shared.PAINT_COLORS), and their rope
-- settings. (Thruster
-- and winch settings live with them, in server/modules.) The tool and
-- the lasso also go into player values only they can see, so their
-- own game can show them.

type ToolState = {
    tool: number,
    caught: { Catch },
    paintColor: number,
    ropeTension: number,
    ropeCollides: boolean,
}

local states: { [string]: ToolState } = {}

local function stateOf(player: ServerPlayer): ToolState
    local state = states[player.matchId]
    if state then
        return state
    end
    local fresh: ToolState = {
        tool = 1,
        caught = {},
        paintColor = 1,
        ropeTension = 1,
        ropeCollides = true,
    }
    states[player.matchId] = fresh
    return fresh
end

local function share(player: ServerPlayer, state: ToolState)
    player:setValue("tool", state.tool, { visibleTo = "owner" })
    local last = state.caught[#state.caught]
    player:setValue("toolLassoed", if last then last.object else nil, { visibleTo = "owner" })
end

-- ============================================================
-- 3. Finding what the player is looking at
-- ============================================================
-- The same idea as the hand: a ray from the eye, skipping the
-- player, and keeping only what entity:allows says they may
-- change, which leaves out people, pieces of the map, and other
-- players' things they don't share. Besides the object, we keep the way the
-- surface we hit faces (its normal). The Hinge tool uses it as the
-- axis to swing around. On a ragdoll the ray also names the bone it
-- hit (hit.bone), and the joining tools hold that bone: weld a
-- ragdoll's hand to a wall and it hangs by the hand.

type Catch = { object: ServerEntity, bone: ServerEntityBone?, point: vector, normal: vector }

local function catchInSight(player: ServerPlayer): Catch?
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, {
        range = settings.reach,
        ignore = { player },
    })
    if not hit or not hit.entity then
        return nil
    end
    local object = hit.entity
    if not object or not object:allows(player) then
        return nil
    end
    local bone = if hit.bone then object:getBone(hit.bone) else nil
    return { object = object, bone = bone, point = hit.point, normal = hit.normal }
end

-- What a joint holds for a catch: the bone, when it was a ragdoll's,
-- or else the whole object.
local function endOf(catch: Catch): ServerEntity | ServerEntityBone
    return catch.bone or catch.object
end

-- ============================================================
-- 4. What each tool does
-- ============================================================
-- Lasso tools get the objects caught before, and the last catch
-- (for its normal). Whip tools get the one object.

-- Every joint goes on the player's undo list, so Z (the spawn
-- menu's key) takes the newest one back. Once the joint has snapped
-- or been cut, the game skips it.
local function undoable(player: ServerPlayer, text: string, joint: ServerJoint)
    Undo.add(player, {
        text = text,
        joints = { joint },
        undo = function()
            if joint:isValid() then
                joint:destroy()
            end
        end,
    })
end

-- Joining tools take the player's Strength for that tool, so the joint
-- snaps when it's pulled too hard (server/modules/strengths.luau).
local function weld(player: ServerPlayer, caught: { Catch }, second: Catch)
    undoable(player, "Weld", Physics.weld(endOf(caught[1]), endOf(second), {
        strength = Strengths.strengthFor(player, "Weld", caught[1].object, second.object),
    }))
end

-- The two objects swing around the way the second surface faces.
-- Lasso a wheel, then the side of a cart, and the wheel spins
-- like it's on an axle.
local function hinge(player: ServerPlayer, caught: { Catch }, second: Catch)
    undoable(player, "Hinge", Physics.hinge(endOf(caught[1]), endOf(second), {
        axis = second.normal,
        strength = Strengths.strengthFor(player, "Hinge", caught[1].object, second.object),
    }))
end

-- A rope as long as the gap between the two objects right now,
-- using the player's rope settings.
local function rope(player: ServerPlayer, caught: { Catch }, second: Catch)
    local state = stateOf(player)
    undoable(player, "Rope", Physics.rope(endOf(caught[1]), endOf(second), {
        tension = state.ropeTension,
        collide = state.ropeCollides,
        strength = Strengths.strengthFor(player, "Rope", caught[1].object, second.object),
    }))
end

-- A pulley is a rope from the first load, up over the wheel (the
-- second catch), and down to the other load. Pull one down and the
-- other goes up.
local function pulley(player: ServerPlayer, caught: { Catch }, second: Catch)
    local state = stateOf(player)
    undoable(player, "Pulley", Physics.rope(endOf(caught[1]), endOf(second), {
        over = caught[2].object,
        tension = state.ropeTension,
        collide = state.ropeCollides,
        strength = Strengths.strengthFor(player, "Rope", caught[1].object, second.object),
    }))
end

-- Setting an object's color on the server paints it for every
-- player, including anyone who joins later.
local function paint(player: ServerPlayer, object: ServerEntity)
    local color = Shared.PAINT_COLORS[stateOf(player).paintColor].color
    object.color = Color.new(color.x, color.y, color.z)
end

-- Balloons and thrusters keep working after you whip, so they
-- live in their own file: server/modules/contraptions.luau.
-- Balloons take your paint color.
-- Balloons, hoverballs, and thrusters go on the undo list too, and
-- the game skips one once it's gone.
local function undoableThing(player: ServerPlayer, text: string, thing: ServerEntity)
    Undo.add(player, {
        text = text,
        entities = { thing },
        undo = function()
            if thing:isValid() then
                thing:destroy()
            end
        end,
    })
end

local function balloon(player: ServerPlayer, object: ServerEntity)
    local floating = Contraptions.tieBalloon(player, object)
    paint(player, floating)
    undoableThing(player, "Balloon", floating)
end

local function hoverball(player: ServerPlayer, object: ServerEntity, catch: Catch)
    undoableThing(player, "Hoverball", Hoverballs.fitHoverball(player, object, catch.point, catch.normal))
end

local function thruster(player: ServerPlayer, object: ServerEntity, catch: Catch)
    undoableThing(player, "Thruster", Contraptions.fitThruster(player, object, catch.point, catch.normal))
end

-- Unjoin cuts every weld, rope, and hinge holding the object, but
-- leaves the object itself. Cut a balloon's rope and it floats off.
local function unjoin(_player: ServerPlayer, object: ServerEntity)
    for _, joint in Physics.jointsOf(object) do
        joint:destroy()
    end
end

-- Remove makes the object disappear. Thrusters, balloons, and
-- hoverballs are objects too, so whip one to take just it off.
local function remove(_player: ServerPlayer, object: ServerEntity)
    object:destroy()
end

-- A winch is a rope that keys reel in and out. It lives in its own
-- file, server/modules/winches.luau, with its settings.
local function winch(player: ServerPlayer, caught: { Catch }, second: Catch)
    local strength = Strengths.strengthFor(player, "Winch", caught[1].object, second.object)
    undoable(player, "Winch", Winches.fitWinch(player, caught[1].object, second.object, strength))
end

-- A hydraulic is a stiff arm that a key slides out and back. It
-- lives in server/modules/hydraulics.luau, with its settings.
local function hydraulic(player: ServerPlayer, caught: { Catch }, second: Catch)
    local strength = Strengths.strengthFor(player, "Hydraulic", caught[1].object, second.object)
    undoable(player, "Hydraulic", Hydraulics.fitHydraulic(player, caught[1].object, second.object, strength))
end

local LASSOS: { [string]: (ServerPlayer, { Catch }, Catch) -> () } = {
    Weld = weld,
    Rope = rope,
    Pulley = pulley,
    Winch = winch,
    Hinge = hinge,
    Hydraulic = hydraulic,
}

local WHIPS: { [string]: (ServerPlayer, ServerEntity, Catch) -> () } = {
    Paint = paint,
    Balloon = balloon,
    Hoverball = hoverball,
    Thruster = thruster,
    ["Soft body"] = Softness.soften,
    Pressure = Softness.pumpIn,
    Buoyancy = Floating.setBuoyancy,
    Unjoin = unjoin,
    Remove = remove,
}

-- What a right click does with the whips that have one.
local RIGHT_WHIPS: { [string]: (ServerPlayer, ServerEntity) -> () } = {
    ["Soft body"] = Softness.harden,
    Pressure = Softness.letOut,
    Buoyancy = Floating.makeReal,
}

-- ============================================================
-- 5. Using the tool
-- ============================================================

-- A whip hits right away. We tell the player's game first, so it
-- can draw the crack before the object maybe disappears.
local function whip(player: ServerPlayer, tool: Shared.Tool, catch: Catch)
    Net.sendTo(Shared.Whipped, player, { entity = catch.object })
    WHIPS[tool.name](player, catch.object, catch)
end

-- A lasso needs two catches (or as many as the tool says). Each one
-- is remembered until the last, which finishes the job and starts
-- over. Catching an object twice does nothing, since an object
-- can't be joined to itself, and if something caught earlier is
-- gone we start over.
local function lasso(player: ServerPlayer, tool: Shared.Tool, catch: Catch)
    local state = stateOf(player)
    for _, earlier in state.caught do
        if not earlier.object:isValid() then
            table.clear(state.caught)
            break
        end
        if earlier.object.id == catch.object.id then
            return
        end
    end
    if #state.caught + 1 < (tool.catches or 2) then
        table.insert(state.caught, catch)
    else
        LASSOS[tool.name](player, state.caught, catch)
        state.caught = {}
    end
    share(player, state)
end

-- With waitSeconds set (section 1), a use too soon after the last
-- one does nothing. Only a use that does something starts the wait
-- (waits:take), so a click at the sky never makes you wait.
local function isWaiting(player: ServerPlayer): boolean
    return waits:secondsLeft(player) > 0
end

-- Each pick tool, by name. Every one picks with a left click and
-- lets go when you change tools.
local PICKS: { [string]: { read use: (ServerPlayer, number) -> boolean, read letGo: (ServerPlayer) -> () } } = {
    Precision = Precision,
    Pose = Posing,
    Camera = Cameras,
}

local function letGoOfPicks(player: ServerPlayer)
    for _, pick in PICKS do
        pick.letGo(player)
    end
end

local function use(player: ServerPlayer)
    local state = stateOf(player)
    if isWaiting(player) then
        return
    end
    local tool = Shared.TOOLS[state.tool]
    if tool.kind == "pick" then
        if PICKS[tool.name].use(player, settings.reach) then
            waits:take(player)
        end
        return
    end
    local catch = catchInSight(player)
    if not catch then
        return
    end
    waits:take(player)
    if tool.kind == "whip" then
        whip(player, tool, catch)
    else
        lasso(player, tool, catch)
    end
end

-- R moves to the next tool, wrapping back to the first, and drops
-- any half-finished lasso.
local function nextTool(player: ServerPlayer)
    local state = stateOf(player)
    state.tool = state.tool % #Shared.TOOLS + 1
    state.caught = {}
    letGoOfPicks(player)
    share(player, state)
end

local function letGoOfLasso(player: ServerPlayer)
    local state = stateOf(player)
    state.caught = {}
    letGoOfPicks(player)
    share(player, state)
end

-- A right click: a whip's opposite if it has one, otherwise letting
-- go of a half-finished lasso. Letting go never waits; an opposite
-- is a use like any other.
local function useOpposite(player: ServerPlayer)
    local state = stateOf(player)
    local tool = Shared.TOOLS[state.tool]
    local opposite = RIGHT_WHIPS[tool.name]
    if not opposite then
        letGoOfLasso(player)
        return
    end
    if isWaiting(player) then
        return
    end
    local catch = catchInSight(player)
    if catch then
        waits:take(player)
        Net.sendTo(Shared.Whipped, player, { entity = catch.object })
        opposite(player, catch.object)
    end
end

-- ============================================================
-- 6. Connecting buttons to actions
-- ============================================================
-- Weapons.onAction calls us when someone holding the tool gun
-- presses or lets go of a button. We only care about players'
-- presses: the tools work on what a player looks at.

local ON_PRESS: { [string]: (ServerPlayer) -> () } = {
    fire = use,
    aim = useOpposite,
    reload = nextTool,
}

Weapons.onAction(Shared.Weapon, function(person, action, isDown)
    local doThis = ON_PRESS[action]
    if isDown and doThis and typeof(person) ~= "Character" then
        doThis(person :: ServerPlayer)
    end
end)

-- ============================================================
-- 7. The tool menu
-- ============================================================
-- Your game sends these when you use the tool menu. We never trust
-- a message blindly: the tool and the color must be on their
-- lists, and numbers are kept within their limits.

local LOOSEST = 0.1

Net.listen(Shared.ToolPicked, function(player, picked)
    if Shared.TOOLS[picked.tool] == nil then
        return
    end
    if picked.equip and player:hasWeapon(Shared.Weapon) then
        player:equip(Shared.Weapon)
    end
    local state = stateOf(player)
    state.tool = picked.tool
    state.caught = {}
    letGoOfPicks(player)
    share(player, state)
end)

Net.listen(Shared.PaintPicked, function(player, picked)
    if Shared.PAINT_COLORS[picked.color] ~= nil then
        stateOf(player).paintColor = picked.color
    end
end)

Net.listen(Shared.RopeSettings, function(player, settings)
    local state = stateOf(player)
    state.ropeTension = math.clamp(settings.tension, LOOSEST, 1)
    state.ropeCollides = settings.collide
end)

-- ============================================================
-- 8. Catching up players who join later
-- ============================================================
-- Someone joining now missed every thruster message so far. Nothing
-- needs resending: paint is the object's own color (section 4), and
-- thrusters live in values on their objects
-- (server/modules/contraptions.luau), which the client reads when it
-- starts.

Events.PlayerJoined:connect(function(player)
    share(player, stateOf(player))
end)

Events.PlayerLeft:connect(function(player)
    states[player.matchId] = nil
end)
