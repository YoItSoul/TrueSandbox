--!strict

-- ============================================================
-- The tool gun: how it works
-- ============================================================
--   R            -> switch to the next tool (or the picked tool's own
--                   R, for a tool another mod defined and took R for)
--   E            -> the tool menu (client/tool_menu.luau)
--   Left click   -> use the tool on what you look at
--   Right click  -> let go of a half-finished lasso, or for whips
--                   that have one, their opposite (Soft body: solid)
--
-- Lasso tools (Weld, Rope, Winch, Hinge, Hydraulic) take two clicks:
-- the first object, then the one to join it to. Pulley takes three:
-- a load, the wheel, then the other load. They're defined tools
-- (section 5d). Whip tools (Paint, Remove) take one.
-- Precision picks an object up and keeps it while you place it
-- (server/modules/precision.luau), Pose picks a ragdoll's bone and
-- keeps it while you pose it (server/modules/posing.luau), and
-- Camera places a film camera or picks one to set it up
-- (server/modules/cameras.luau).
-- Tools defined with Tools.define, the tool gun's own joining and
-- placing tools and other mods', sit among these by their order. The
-- tool gun catches for them, as a whip or a lasso, and Tools.use runs
-- them (section 5b).
--
-- Everything here uses the public modding API. Please don't edit
-- it here; see README.md for how to make your own version.
-- ============================================================

local Shared = require("../shared/tools")
local Contraptions = require("./modules/contraptions")
local Winches = require("./modules/winches")
local Hydraulics = require("./modules/hydraulics")
local Dynamite = require("./modules/dynamite")
local Motors = require("./modules/motors")
local TextSigns = require("./modules/text_signs")
local Hoverballs = require("./modules/hoverballs")
local Precision = require("./modules/precision")
local PutBack = require("./modules/put_back")
local Rejoining = require("./modules/rejoining")
local Posing = require("./modules/posing")
local Cameras = require("./modules/cameras")
local CameraPaths = require("./modules/camera_paths")
local Timelines = require("./modules/timelines")
local Fingers = require("./modules/fingers")
local Faces = require("./modules/faces")
local _Sharing = require("./modules/sharing")
local _FadingDoors = require("./modules/fading_doors")
local Softness = require("./modules/softness")
local Floating = require("./modules/floating")
local Strengths = require("./modules/strengths")
local Sticking = require("./modules/sticking")
local _PermanentProps = require("./modules/permanent_props")
local PlayerSettings = require("./modules/player_settings")
local SettingFit = require("../shared/setting_fit")
local Whose = require("./modules/whose")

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
-- Each player's game reads the reach too, to draw a tool's ghost
-- only as far as the tool gun catches (client/tools.luau).
local function shareReach(player: ServerPlayer)
    player:setValue("toolReach", settings.reach, { visibleTo = "owner" })
end

Messages.takeSettings("tools:setup", settings, {
    ranges = {
        reach = { min = 1, max = 200 },
        waitSeconds = { min = 0, max = 10 },
    },
    changed = function(names)
        if table.find(names, "waitSeconds") then
            waits = Timers.cooldown(settings.waitSeconds)
        end
        if table.find(names, "reach") then
            for _, player in Players.all() do
                shareReach(player)
            end
        end
    end,
})

-- ============================================================
-- 2. Remembering each player's tool
-- ============================================================
-- Each player has a chosen tool (by its place in the list), a
-- half-finished lasso (`marks`, what they've caught so far, which can
-- be the world for some tools), and their paint color (by its place
-- in Shared.PAINT_COLORS). The tool and the lasso also go into player
-- values only they can see, so their own game can show them.

type ToolState = {
    tool: number,
    marks: { ToolCatch },
    paintColor: number,
}

local states: { [string]: ToolState } = {}

local function stateOf(player: ServerPlayer): ToolState
    local state = states[player.matchId]
    if state then
        return state
    end
    local fresh: ToolState = {
        tool = 1,
        marks = {},
        paintColor = 1,
    }
    states[player.matchId] = fresh
    return fresh
end

-- A lasso caught on the world has no object to draw the line to,
-- so its point goes in "toolLassoedPoint".
local function share(player: ServerPlayer, state: ToolState)
    player:setValue("tool", state.tool, { visibleTo = "owner" })
    local mark = state.marks[#state.marks]
    local object = if mark then mark.entity else nil
    local point = if mark and not mark.entity then { x = mark.point.x, y = mark.point.y, z = mark.point.z } else nil
    player:setValue("toolLassoed", object, { visibleTo = "owner" })
    player:setValue("toolLassoedPoint", point, { visibleTo = "owner" })
end

local function dropCaught(state: ToolState)
    state.marks = {}
end

-- The tool by its place in the list. The list only changes when
-- mods define tools, and section 9 keeps every place up to date.
local function toolOf(state: ToolState): Shared.Tool
    return Shared.allTools()[state.tool] or Shared.allTools()[1]
end

-- ============================================================
-- 3. Finding what the player is looking at
-- ============================================================
-- The same idea as the hand: a ray from the eye, skipping the
-- player, and keeping only what entity:allows says they may
-- change, which leaves out people, pieces of the map, and other
-- players' things they don't share. Besides the object, we keep the way the
-- surface we hit faces (its normal), and on a ragdoll the bone it hit
-- (hit.bone), which the joining tools hold: weld a ragdoll's hand to
-- a wall and it hangs by the hand.

type Catch = { object: ServerEntity, point: vector, normal: vector }

local function catchInSight(player: ServerPlayer): Catch?
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, {
        range = settings.reach,
        ignore = { player },
    })
    if not hit or not hit.entity then
        return nil
    end
    local object = hit.entity
    local refused = Whose.whyNot(player, object)
    if refused then
        -- A click on something you may not change says why, in chat.
        Messages.post("chat:tell", { matchId = player.matchId, text = refused })
        return nil
    end
    return { object = object, point = hit.point, normal = hit.normal }
end

-- A tool another mod defined catches the same way, and one that
-- aims at "anything" also catches the world: the map, or a thing
-- the player may not change, which it treats as the world, with no
-- object.
local function markInSight(player: ServerPlayer, tool: Shared.Tool): ToolCatch?
    local hit = Physics.raycast(player.eyePosition, player.lookDirection, {
        range = settings.reach,
        ignore = { player },
    })
    if not hit then
        return nil
    end
    local object = hit.entity
    if object and object:allows(player) then
        return { entity = object, point = hit.point, normal = hit.normal, bone = hit.bone }
    end
    return if tool.aims == "anything" then { point = hit.point, normal = hit.normal } else nil
end

-- ============================================================
-- 4. What each tool does
-- ============================================================
-- Whip tools get the one object. The joining tools are in section 5d.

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

-- These three are defined with Tools.define (shared/tools.luau), so
-- Tools.use runs them: it has checked the player may change what they
-- whipped, and fitted their settings to the tool's list. Each aims
-- only at things, so every catch has one.
Tools.onUse("balloon", function(player, catches)
    local object = catches[1].entity
    if object then
        local floating = Contraptions.tieBalloon(player, object)
        paint(player, floating)
        undoableThing(player, "Balloon", floating)
    end
end)

Tools.onUse("hoverball", function(player, catches, chosen)
    local catch = catches[1]
    if catch.entity then
        undoableThing(player, "Hoverball", Hoverballs.fitHoverball(player, catch.entity, catch.point, catch.normal, chosen))
    end
end)

Tools.onUse("thruster", function(player, catches, chosen)
    local catch = catches[1]
    if catch.entity then
        undoableThing(player, "Thruster", Contraptions.fitThruster(player, catch.entity, catch.point, catch.normal, chosen))
    end
end)

-- Color tints a thing the color picked, see-through below full alpha;
-- a right click takes the tint off. Undo puts back the color that was
-- there.
local COLOR_TOUCHES: PutBack.Touches = { fields = { "color" } }

Tools.onUse("color", function(player, catches, chosen)
    local object = catches[1].entity :: ServerEntity?
    local ok, tint = pcall(Color.fromHex, chosen.color :: string)
    if object and ok then
        PutBack.change(player, "Color", object, COLOR_TOUCHES, function()
            object.color = tint
        end)
    end
end)

Tools.onRightUse("color", function(player, catch)
    local object = catch.entity :: ServerEntity?
    if object and object.color then
        PutBack.change(player, "Color: taken off", object, COLOR_TOUCHES, function()
            object.color = nil
        end)
    end
end)

-- Text writes on a side of a thing, or puts up a sign on the world
-- (server/modules/text_signs.luau).
TextSigns.start()

-- Dynamite lies flat on whatever you click, a thing or the world
-- (server/modules/dynamite.luau). Undo takes it away unlit.
Tools.onUse("dynamite", function(player, catches, chosen)
    undoableThing(player, "Dynamite", Dynamite.placeDynamite(player, catches[1], chosen))
end)

-- Unjoin cuts every joint holding the object, no-collides too, but
-- leaves the object itself. Cut a balloon's rope and it floats off.
-- Remove makes the object disappear. Thrusters, balloons, and
-- hoverballs are objects too, so whip one to take just it off. Undo
-- puts back either one exactly, joints and all
-- (modules/rejoining.luau).
local function unjoin(player: ServerPlayer, object: ServerEntity)
    Rejoining.unjoin(player, object)
end

local function remove(player: ServerPlayer, object: ServerEntity)
    Rejoining.remove(player, object, "Remove")
end

local WHIPS: { [string]: (ServerPlayer, ServerEntity, Catch) -> () } = {
    Paint = paint,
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
-- What the whips that change an object touch, so each whip, and each
-- right click, is one step on the undo list that puts exactly that
-- back (modules/put_back.luau). Unjoin and Remove keep their own.
local WHIP_TOUCHES: { [string]: PutBack.Touches } = {
    Paint = { fields = { "color" } },
    ["Soft body"] = { fields = { "soft", "mass" } },
    Pressure = { fields = { "soft", "mass" } },
    Buoyancy = { fields = { "buoyancy" } },
}

local function whip(player: ServerPlayer, tool: Shared.Tool, catch: Catch)
    Net.sendTo(Shared.Whipped, player, { entity = catch.object })
    local touches = WHIP_TOUCHES[tool.name]
    if not touches then
        WHIPS[tool.name](player, catch.object, catch)
        return
    end
    PutBack.change(player, tool.name, catch.object, touches, function()
        WHIPS[tool.name](player, catch.object, catch)
    end)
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
    ["Camera path"] = CameraPaths,
    Timeline = Timelines,
    Finger = Fingers,
    Face = Faces,
}

local function letGoOfPicks(player: ServerPlayer)
    for _, pick in PICKS do
        pick.letGo(player)
    end
end

-- Another server mod can hand a player one of the tools, picked and
-- with the tool gun out, like the duplicator's Duplicate in the menus:
--
--   Messages.post("tools:give", { player = player.matchId, tool = "duplicator:duplicator" })
--
-- `tool` is a tool's full name. A player without the tool gun only
-- gets the tool picked for when they take it out.
local function give(player: ServerPlayer, name: string)
    Shared.readDefinedTools()
    local tool = Shared.toolNamed(name)
    local index = if tool then table.find(Shared.allTools(), tool) else nil
    if not index then
        return
    end
    if player:hasWeapon(Shared.Weapon) then
        player:equip(Shared.Weapon)
    end
    local state = stateOf(player)
    state.tool = index
    dropCaught(state)
    letGoOfPicks(player)
    share(player, state)
end

Messages.listen("tools:give", function(data: JsonValue?, _from: string)
    local asked = if type(data) == "table" then data :: any else nil
    local player = if asked and type(asked.player) == "string" then Players.get(asked.player) else nil
    if player and type(asked.tool) == "string" then
        give(player, asked.tool)
    end
end)

-- ============================================================
-- 5b. Tools other mods define
-- ============================================================
-- Each player's settings for each defined tool, by its full name,
-- as their game sent them (section 7), filled in with the defaults.
-- They're fitted again at each use, since a mod that reloads can
-- change its settings, and Tools.use refuses a value that doesn't fit.

type SettingValue = number | boolean | string

local definedSettings = PlayerSettings.new(function(): { [string]: { [string]: SettingValue } }
    return {}
end)

local function settingsFor(player: ServerPlayer, tool: Shared.Tool): { [string]: SettingValue }
    local chosen = definedSettings.of(player)[tool.name] or {}
    local values: { [string]: SettingValue } = {}
    for _, setting in tool.settings or {} do
        local value = SettingFit.fitted(setting, chosen[setting.id])
        values[setting.id] = if value == nil then SettingFit.defaultOf(setting) else value
    end
    return values
end

-- Tools.use checks the player may change everything caught, asks
-- the game mode (Tools.onCheck), and runs the defining mod's hook.
-- When it won't, the player hears why, in the chat.
local function runDefined(player: ServerPlayer, tool: Shared.Tool, marks: { ToolCatch }, isRight: boolean)
    local options = if isRight then { right = true } else nil
    local ok, reason = Tools.use(player, tool.name, marks, settingsFor(player, tool), options)
    if not ok and reason then
        Messages.post("chat:tell", { matchId = player.matchId, text = reason })
    end
end

-- The whip's crack, to the object or to the point on the world.
local function crack(player: ServerPlayer, mark: ToolCatch)
    if mark.entity then
        Net.sendTo(Shared.Whipped, player, { entity = mark.entity })
    else
        Net.sendTo(Shared.WhippedAt, player, { point = mark.point })
    end
end

-- Like a lasso (section 5): an object caught twice does nothing,
-- and if one caught earlier is gone we start over. The world can be
-- caught as often as you like.
local function isCaughtAgain(state: ToolState, mark: ToolCatch): boolean
    local object = mark.entity
    for _, earlier in state.marks do
        local caught = earlier.entity
        if caught and not caught:isValid() then
            table.clear(state.marks)
            return false
        end
        if caught and object and caught.id == object.id then
            return true
        end
    end
    return false
end

local function lassoDefined(player: ServerPlayer, tool: Shared.Tool, mark: ToolCatch)
    local state = stateOf(player)
    if isCaughtAgain(state, mark) then
        return
    end
    table.insert(state.marks, mark)
    if #state.marks >= (tool.catches or 2) then
        local marks = state.marks
        state.marks = {}
        share(player, state)
        runDefined(player, tool, marks, false)
        return
    end
    share(player, state)
end

local function useDefined(player: ServerPlayer, tool: Shared.Tool)
    local mark = markInSight(player, tool)
    if not mark then
        return
    end
    waits:take(player)
    if (tool.catches or 1) > 1 then
        lassoDefined(player, tool, mark)
    else
        crack(player, mark)
        runDefined(player, tool, { mark }, false)
    end
end

-- A right click on a defined tool with rightClick: one catch.
local function useDefinedRight(player: ServerPlayer, tool: Shared.Tool)
    if isWaiting(player) then
        return
    end
    local mark = markInSight(player, tool)
    if mark then
        waits:take(player)
        crack(player, mark)
        runDefined(player, tool, { mark }, true)
    end
end

-- ============================================================
-- 5d. The joining tools
-- ============================================================
-- Weld, Rope, Pulley, Winch, Hinge, Hydraulic, No collide, Ball
-- joint, Slider, Elastic, Easy weld, and Motor are defined with
-- Tools.define (shared/tools.luau), so Tools.use runs them with the
-- player's settings for each, fitted to its list. Each aims only at
-- things, so every catch has one. Each joint takes the tool's
-- Strength, so it snaps when it's pulled too hard
-- (server/modules/strengths.luau), and goes on the undo list.

type Chosen = { read [string]: number | boolean | string }

-- What a joint holds for a catch: the bone, when it was a ragdoll's
-- (the catch names it), or else the whole thing.
local function holdOf(catch: ToolCatch): Entity | EntityBone
    local entity = catch.entity :: ServerEntity
    local bone = if catch.bone then entity:getBone(catch.bone) else nil
    return bone or entity
end

local function strengthOf(chosen: Chosen, first: ToolCatch, second: ToolCatch): number | false
    return Strengths.strengthFor(chosen.strength :: number, first.entity :: ServerEntity, second.entity :: ServerEntity)
end

Tools.onUse("weld", function(player, catches, chosen)
    local first, second = catches[1], catches[2]
    undoable(player, "Weld", Physics.weld(holdOf(first), holdOf(second), { strength = strengthOf(chosen, first, second) }))
end)

-- The two objects swing around the way the second surface faces.
-- Lasso a wheel, then the side of a cart, and the wheel spins like
-- it's on an axle.
Tools.onUse("hinge", function(player, catches, chosen)
    local first, second = catches[1], catches[2]
    undoable(player, "Hinge", Physics.hinge(holdOf(first), holdOf(second), {
        axis = second.normal,
        strength = strengthOf(chosen, first, second),
    }))
end)

-- A rope tied where each object was lassoed, as long as the gap
-- between those two points right now.
Tools.onUse("rope", function(player, catches, chosen)
    local first, second = catches[1], catches[2]
    undoable(player, "Rope", Physics.rope(holdOf(first), holdOf(second), {
        firstPoint = first.point,
        secondPoint = second.point,
        tension = chosen.tension :: number,
        collide = chosen.collide :: boolean,
        strength = strengthOf(chosen, first, second),
    }))
end)

-- A pulley is a rope from the first load, up over the wheel (the
-- second catch), and down to the other load. Pull one down and the
-- other goes up. It takes the player's Rope settings.
Tools.onUse("pulley", function(player, catches)
    local load, wheel, other = catches[1], catches[2], catches[3]
    local ropeTool = Shared.toolNamed("tools:rope")
    local chosen: Chosen = if ropeTool then settingsFor(player, ropeTool) else {}
    undoable(player, "Pulley", Physics.rope(holdOf(load), holdOf(other), {
        firstPoint = load.point,
        secondPoint = other.point,
        over = wheel.entity,
        tension = chosen.tension :: number?,
        collide = chosen.collide :: boolean?,
        strength = if chosen.strength then strengthOf(chosen, load, other) else nil,
    }))
end)

-- A winch is a rope that keys reel in and out, and a hydraulic a stiff
-- arm a key slides out and back. Each lives in its own file in
-- server/modules.
Tools.onUse("winch", function(player, catches, chosen)
    local first, second = catches[1], catches[2]
    undoable(player, "Winch", Winches.fitWinch(player, holdOf(first), holdOf(second), strengthOf(chosen, first, second), {
        speed = chosen.speed :: number,
        reelIn = chosen.reelIn :: string,
        reelOut = chosen.reelOut :: string,
        firstPoint = first.point,
        secondPoint = second.point,
    }))
end)

-- The two pass through each other until Unjoin cuts it.
Tools.onUse("no_collide", function(player, catches)
    local first, second = catches[1], catches[2]
    undoable(player, "No collide", Physics.noCollide(holdOf(first), holdOf(second)))
end)

-- A ball joint turns about the spot lassoed on the second. Lean and
-- Twist at their top are free, which the engine takes as 0.
local function turnLimit(degrees: number): number
    return if degrees >= Shared.FREE_TURN then 0 else degrees
end

Tools.onUse("ball", function(player, catches, chosen)
    local first, second = catches[1], catches[2]
    undoable(player, "Ball joint", Physics.ball(holdOf(first), holdOf(second), {
        pivot = second.point,
        swing = turnLimit(chosen.lean :: number),
        twist = turnLimit(chosen.twist :: number),
        strength = strengthOf(chosen, first, second),
    }))
end)

-- A slider runs the way the second surface faces, like a hinge's
-- axis, Travel each way from where it starts.
Tools.onUse("slider", function(player, catches, chosen)
    local first, second = catches[1], catches[2]
    local travel = chosen.travel :: number
    undoable(player, "Slider", Physics.slider(holdOf(first), holdOf(second), {
        axis = second.normal,
        min = -travel,
        max = travel,
        strength = strengthOf(chosen, first, second),
    }))
end)

-- A spring that rests at the gap the two have now.
Tools.onUse("elastic", function(player, catches, chosen)
    local first, second = catches[1], catches[2]
    undoable(player, "Elastic", Physics.spring(holdOf(first), holdOf(second), {
        stiffness = chosen.stiffness :: number,
        damping = chosen.damping :: number,
        strength = strengthOf(chosen, first, second),
    }))
end)

-- Easy weld moves the first object flat onto the second
-- (server/modules/sticking.luau), then welds them where they touch.
Tools.onUse("easy_weld", function(player, catches, chosen)
    local first, second = catches[1], catches[2]
    Sticking.stickOn(first.entity :: ServerEntity, first, second)
    undoable(player, "Easy weld", Physics.weld(holdOf(first), holdOf(second), { strength = strengthOf(chosen, first, second) }))
end)

-- A motor is a hinge that turns by itself, about the way the second
-- surface faces (server/modules/motors.luau).
Tools.onUse("motor", function(player, catches, chosen)
    local first, second = catches[1], catches[2]
    undoable(player, "Motor", Motors.fitMotor(player, holdOf(first), holdOf(second), second.normal, strengthOf(chosen, first, second), {
        speed = chosen.speed :: number,
        torque = chosen.torque :: number,
        forward = chosen.forward :: string,
        back = chosen.back :: string,
        toggles = chosen.toggles :: boolean,
        backAndForth = chosen.backAndForth :: boolean,
        swing = chosen.swing :: number,
    }))
end)

Tools.onUse("hydraulic", function(player, catches, chosen)
    local first, second = catches[1], catches[2]
    undoable(player, "Hydraulic", Hydraulics.fitHydraulic(player, holdOf(first), holdOf(second), strengthOf(chosen, first, second), {
        reach = chosen.reach :: number,
        speed = chosen.speed :: number,
        key = chosen.key :: string,
        toggles = chosen.toggles :: boolean,
    }))
end)

-- ============================================================
-- 5c. Clicks
-- ============================================================
-- A left click uses the tool, R picks the next one, and a right
-- click lets go or does the tool's opposite.

local function use(player: ServerPlayer)
    local state = stateOf(player)
    if isWaiting(player) then
        return
    end
    local tool = toolOf(state)
    if tool.defined then
        useDefined(player, tool)
        return
    end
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
    whip(player, tool, catch)
end

-- R moves to the next tool, wrapping back to the first, and drops
-- any half-finished lasso.
local function mayUse(tool: Shared.Tool, player: ServerPlayer): boolean
    local needs = Shared.permissionFor(tool)
    return needs == nil or Permissions.has(player, needs)
end

local function nextTool(player: ServerPlayer)
    local state = stateOf(player)
    local tools = Shared.allTools()
    for _ = 1, #tools do
        state.tool = state.tool % #tools + 1
        if mayUse(tools[state.tool], player) then
            break
        end
    end
    dropCaught(state)
    letGoOfPicks(player)
    share(player, state)
end

local function letGoOfLasso(player: ServerPlayer)
    local state = stateOf(player)
    dropCaught(state)
    letGoOfPicks(player)
    share(player, state)
end

-- A right click: a whip's opposite if it has one, otherwise letting
-- go of a half-finished lasso. Letting go never waits; an opposite
-- is a use like any other. A defined tool with rightClick uses it
-- (section 5b), lasso or not.
local function useOpposite(player: ServerPlayer)
    local state = stateOf(player)
    local tool = toolOf(state)
    if tool.defined and tool.rightClick then
        useDefinedRight(player, tool)
        return
    elseif tool.name == "Camera path" then
        CameraPaths.play(player)
        return
    elseif tool.name == "Timeline" then
        Timelines.play(player)
        return
    elseif tool.name == "Finger" then
        Fingers.mirror(player)
        return
    elseif tool.name == "Face" then
        Faces.lookHere(player)
        return
    end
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
        PutBack.change(player, `{tool.name}: put back`, catch.object, WHIP_TOUCHES[tool.name] or {}, function()
            opposite(player, catch.object)
        end)
    end
end

-- ============================================================
-- 6. Connecting buttons to actions
-- ============================================================
-- Weapons.onAction calls us when someone holding the tool gun
-- presses or lets go of a button. We only care about players'
-- presses: the tools work on what a player looks at.

-- A mod that defines a tool can take R for it, instead of R moving
-- to the next tool, like the duplicator's contraption spawner:
--
--   Messages.post("tools:own_reload", { tool = "duplicator:duplicator" })
--
-- Then R with that tool picked posts "tools:reloaded" with the
-- player's matchId, the tool's full name, and the player's settings
-- for it, fitted like a click's.
local ownReloads: { [string]: boolean } = {}

Messages.listen("tools:own_reload", function(data: JsonValue?, _from: string)
    local tool = if type(data) == "table" then (data :: any).tool else nil
    if type(tool) == "string" then
        ownReloads[tool] = true
    end
end)

local function reload(player: ServerPlayer)
    local tool = toolOf(stateOf(player))
    if not (tool.defined and ownReloads[tool.name]) then
        nextTool(player)
        return
    end
    local settings: JsonValue = settingsFor(player, tool) :: any
    Messages.post("tools:reloaded", { player = player.matchId, tool = tool.name, settings = settings })
end

local ON_PRESS: { [string]: (ServerPlayer) -> () } = {
    fire = use,
    aim = useOpposite,
    reload = reload,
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

Net.listen(Shared.ToolPicked, function(player, picked)
    if Shared.allTools()[picked.tool] == nil then
        return
    end
    if picked.equip and player:hasWeapon(Shared.Weapon) then
        player:equip(Shared.Weapon)
    end
    local state = stateOf(player)
    state.tool = picked.tool
    dropCaught(state)
    letGoOfPicks(player)
    share(player, state)
end)

Net.listen(Shared.PaintPicked, function(player, picked)
    if Shared.PAINT_COLORS[picked.color] ~= nil then
        stateOf(player).paintColor = picked.color
    end
end)

-- A defined tool's settings: the tool must be on the list, each id
-- one of its settings, and each value must fit that setting
-- (shared/setting_fit.luau, the check your game makes). Anything
-- else is left out, so the tool uses its default there.
local function sentValue(sent: Shared.DefinedValue): any
    if sent.number ~= nil then
        return sent.number
    elseif sent.text ~= nil then
        return sent.text
    end
    return sent.isOn
end

local function fittedSettings(tool: Shared.Tool, sent: { Shared.DefinedValue }): { [string]: SettingValue }
    local kept: { [string]: SettingValue } = {}
    for _, setting in tool.settings or {} do
        for _, value in sent do
            local fits = if value.id == setting.id then SettingFit.fitted(setting, sentValue(value)) else nil
            if fits ~= nil then
                kept[setting.id] = fits
            end
        end
    end
    return kept
end

Net.listen(Shared.DefinedSettings, function(player, sent)
    local tool = Shared.toolNamed(sent.tool)
    if tool and tool.defined then
        definedSettings.of(player)[tool.name] = fittedSettings(tool, sent.values)
    end
end)

-- ============================================================
-- 8. Catching up players who join later
-- ============================================================
-- Nothing needs resending to someone joining now: paint is the
-- object's own color (section 4), and a thruster's flame follows its
-- "running" value (server/modules/contraptions.luau), which every
-- player's game gets with the thruster.

Events.PlayerJoined:connect(function(player)
    share(player, stateOf(player))
    shareReach(player)
end)

Events.PlayerLeft:connect(function(player)
    states[player.matchId] = nil
end)

-- ============================================================
-- 9. When mods define tools
-- ============================================================
-- A mod that loads or reloads can add tools to the list or take
-- them off, which moves the defined tools' places. Each player keeps
-- the tool they had, by its name (the first tool if it's gone),
-- and lets go of what they'd caught.

Shared.onToolsChanged(function(before)
    local tools = Shared.allTools()
    for _, player in Players.all() do
        local state = stateOf(player)
        local had = before[state.tool]
        local now = if had then Shared.toolNamed(had.name) else nil
        state.tool = if now then table.find(tools, now) or 1 else 1
        dropCaught(state)
        letGoOfPicks(player)
        share(player, state)
    end
end)
