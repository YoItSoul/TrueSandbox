--!strict

-- ============================================================
-- The tool gun: the weapon and its tools
-- ============================================================
-- This file describes the weapon and lists the tools. What they
-- do lives in server/tools.luau, and how they look lives in
-- client/tools.luau.
--
-- Tools come in two kinds:
--
--   "lasso" tools join two objects. You lasso the first one, then
--   lasso the one to connect it to.
--
--   "whip" tools change one object. You whip it, and it's done.
--   Some whips do the opposite on a right click (`rightClick`),
--   like Soft body (right click makes the object solid again).
--
--   "pick" tools pick up one object and keep it while you work
--   on it. Precision is one: it places things exactly. Pose
--   poses ragdolls bone by bone, and Camera places and sets up
--   film cameras.
--
-- Press E with the tool gun out for the tool menu: pick a tool
-- directly, and change the settings of tools that have them (a
-- list in client/modules/setting_lists.luau). `category` groups
-- tools in menus.
--
-- To add a tool, add it to TOOLS and teach server/tools.luau what
-- it does. Other mods add theirs with Tools.define, and the tool
-- gun lists them after these (see "Tools other mods define" below).
-- ============================================================

-- Like the hand, the tool gun never fires on its own
-- (`kind = "tool"`), and it uses the arms pack's "hand" hold, so
-- you see your own hand instead of a gun.
local Weapon = Weapons.define({
    name = "tool_gun",
    title = "Tool gun",
    slot = "tool",
    kind = "tool",
    hold = "hand",
    magazineSize = 0,
    aimZoom = 1,
    drawSeconds = 0.2,
    holsterSeconds = 0.2,
    effects = { impact = "" },
})

-- A tool another mod defined also has `defined = true`, its full
-- name ("magnet_tool:magnet") as `name` and what the menu shows as
-- `title`, what it aims at, and its settings.
export type ToolKind = "lasso" | "whip" | "pick"
export type Tool = {
    name: string,
    kind: ToolKind,
    hint: string,
    category: string,
    catches: number?,
    rightClick: boolean?,
    title: string?,
    defined: boolean?,
    aims: ("entities" | "anything")?,
    settings: { ToolSetting }?,
}

local TOOLS: { Tool } = {
    { name = "Weld", category = "Joining", kind = "lasso", hint = "Click two objects to lock them together" },
    { name = "Rope", category = "Joining", kind = "lasso", hint = "Click two objects to tie them with a rope" },
    { name = "Pulley", category = "Joining", kind = "lasso", hint = "Click a load, then a wheel to hang it over, then the other load (uses your Rope settings)", catches = 3 },
    { name = "Winch", category = "Joining", kind = "lasso", hint = "Click two objects; your keys reel the rope in and out" },
    { name = "Hinge", category = "Joining", kind = "lasso", hint = "Click two objects to let them swing" },
    { name = "Hydraulic", category = "Joining", kind = "lasso", hint = "Click two objects; your key slides the arm between them out and back" },
    { name = "Paint", category = "Looks", kind = "whip", hint = "Click an object to paint it" },
    { name = "Balloon", category = "Building", kind = "whip", hint = "Click an object to tie a balloon to it" },
    { name = "Hoverball", category = "Building", kind = "whip", hint = "Click an object to hold it up at its height" },
    { name = "Thruster", category = "Building", kind = "whip", hint = "Click a side of an object to push it the other way" },
    { name = "Soft body", category = "Physics", kind = "whip", hint = "Click an object to make it soft. {aim} makes it solid again", rightClick = true },
    { name = "Pressure", category = "Physics", kind = "whip", hint = "Click a soft object to pump air in. {aim} lets air out", rightClick = true },
    { name = "Buoyancy", category = "Physics", kind = "whip", hint = "Click an object to set how well it floats. {aim} puts it back to normal", rightClick = true },
    { name = "Unjoin", category = "Joining", kind = "whip", hint = "Click an object to cut its welds, ropes, and hinges" },
    { name = "Remove", category = "Building", kind = "whip", hint = "Click an object to make it disappear" },
    { name = "Precision", category = "Building", kind = "pick", hint = "Pick an object, then place it exactly with {precision_moves}" },
    { name = "Pose", category = "Filmmaking", kind = "pick", hint = "Pick a ragdoll's bone, then turn it with {pose_turns}, or hold {pose_drag} and move the mouse" },
    { name = "Camera", category = "Filmmaking", kind = "pick", hint = "Click to place a camera looking where you look, or click a camera to set it up" },
}

-- ============================================================
-- Tools other mods define
-- ============================================================
-- Any mod can add a tool with Tools.define, in its shared/ files.
-- The tool gun lists them after its own, sorted by their full
-- names, so the server and every player's game number the tools
-- the same way (a tool is picked by its place in the list). One
-- that catches one thing works like a whip, one that catches more
-- like a lasso. One with no category goes under "Other".
--
-- Mods can load after this one, or reload, so the list is read
-- again every second. onToolsChanged hears when the names in it
-- changed, with the list as it was before.

local READ_EVERY_SECONDS = 1

local function fromInfo(info: ToolDescriptor): Tool
    return {
        name = info.name,
        title = info.title,
        kind = if info.catches > 1 then "lasso" else "whip",
        hint = info.hint,
        category = if info.category ~= "" then info.category else "Other",
        catches = info.catches,
        rightClick = info.hasRightClick,
        aims = info.aims,
        settings = info.settings,
        defined = true,
    }
end

local allTools: { Tool } = TOOLS
local definedNames = ""
local changeHooks: { (before: { Tool }) -> () } = {}

local function readDefinedTools()
    local infos = table.clone(Tools.all())
    table.sort(infos, function(a: ToolDescriptor, b: ToolDescriptor): boolean
        return a.name < b.name
    end)
    local names = {}
    for _, info in infos do
        table.insert(names, info.name)
    end
    local joined = table.concat(names, "\n")
    if joined == definedNames then
        return
    end
    definedNames = joined
    local before = allTools
    local tools = table.clone(TOOLS)
    for _, info in infos do
        table.insert(tools, fromInfo(info))
    end
    allTools = tools
    for _, hook in changeHooks do
        hook(before)
    end
end

readDefinedTools()
Timers.every(READ_EVERY_SECONDS, readDefinedTools)

-- Every tool: the tool gun's own, then the ones mods defined.
local function getAllTools(): { Tool }
    return allTools
end

local function toolNamed(name: string): Tool?
    for _, tool in allTools do
        if tool.name == name then
            return tool
        end
    end
    return nil
end

-- What the menus call a tool.
local function titleOf(tool: Tool): string
    return tool.title or tool.name
end

local function onToolsChanged(hook: (before: { Tool }) -> ())
    table.insert(changeHooks, hook)
end

-- The colors Paint can use, picked in the tool menu. Both sides
-- need the list: your game shows the names, the server paints.
export type PaintColor = { name: string, color: vector }

local PAINT_COLORS: { PaintColor } = {
    { name = "Red", color = vector.create(0.9, 0.2, 0.15) },
    { name = "Orange", color = vector.create(0.95, 0.5, 0.1) },
    { name = "Yellow", color = vector.create(0.95, 0.8, 0.2) },
    { name = "Green", color = vector.create(0.25, 0.8, 0.3) },
    { name = "Blue", color = vector.create(0.2, 0.55, 0.95) },
    { name = "Purple", color = vector.create(0.6, 0.3, 0.85) },
    { name = "White", color = vector.create(1, 1, 1) },
    { name = "Black", color = vector.create(0.08, 0.08, 0.08) },
}

-- The server tells clients about things only clients can show.
-- A whip crack is only drawn for the player who cracked it.

local Whipped: EventDescriptor<{ entity: Entity? }> = Net.define("tool_whipped", {
    entity = "entity",
})

-- A defined tool can catch the world too: then the crack goes to
-- the point it caught.
local WhippedAt: EventDescriptor<{ point: vector }> = Net.define("tool_whipped_at", {
    point = "vector",
})

-- A thruster is drawn by every client, so everyone hears where it
-- sits and which way it pushes, both in the object's own space
-- (see `entity:toLocal`), so the flame follows the object around.
-- Each thruster has an id, so a later message can switch it on or
-- off.
local Thrusted: EventDescriptor<{ id: number, entity: number, point: vector, push: vector, running: boolean }> =
    Net.define("tool_thrusted", {
        id = "number",
        entity = "number",
        point = "vector",
        push = "vector",
        running = "boolean",
    })

local ThrusterSwitched: EventDescriptor<{ id: number, running: boolean }> = Net.define("tool_thruster_switched", {
    id = "number",
    running = "boolean",
})

-- These two travel the other way, from the tool menu on your game
-- to the server: which tool you picked (its place in TOOLS, and
-- whether to take the tool gun out, for picks from the spawn menu), and
-- how tight new ropes should be and whether they bump into things.
-- Tension goes from 0.1 (stretchy) to 1 (stiff).
local ToolPicked: EventDescriptor<{ tool: number, equip: boolean }> = Net.define("tool_picked", {
    tool = "number",
    equip = "boolean",
})

local PaintPicked: EventDescriptor<{ color: number }> = Net.define("tool_paint_picked", {
    color = "number",
})

-- Thruster settings: how hard it pushes, the key that works it
-- ("" for none, so it's always on), and whether that key holds or
-- toggles.
local ThrusterSettings: EventDescriptor<{ force: number, key: string, toggles: boolean }> =
    Net.define("tool_thruster_settings", {
        force = "number",
        key = "string",
        toggles = "boolean",
    })

-- Winch settings: the keys that reel in and out ("" for none) and
-- how fast, in meters per second.
local WinchSettings: EventDescriptor<{ reelIn: string, reelOut: string, speed: number }> =
    Net.define("tool_winch_settings", {
        reelIn = "string",
        reelOut = "string",
        speed = "number",
    })

-- Hydraulic settings: the key ("" for none), whether it holds or
-- toggles, how far the arm reaches out, and how fast it slides.
local HydraulicSettings: EventDescriptor<{ key: string, toggles: boolean, reach: number, speed: number }> =
    Net.define("tool_hydraulic_settings", {
        key = "string",
        toggles = "boolean",
        reach = "number",
        speed = "number",
    })

-- Hoverball settings: up, down, and on/off keys ("" for none),
-- and how fast, how slowed, and how strong.
local HoverballSettings: EventDescriptor<{ up: string, down: string, toggle: string, speed: number, resistance: number, strength: number }> =
    Net.define("tool_hoverball_settings", {
        up = "string",
        down = "string",
        toggle = "string",
        speed = "number",
        resistance = "number",
        strength = "number",
    })

-- A key you've bound to something went down or came up.
local KeyChanged: EventDescriptor<{ key: string, isDown: boolean }> = Net.define("tool_key_changed", {
    key = "string",
    isDown = "boolean",
})

-- Precision: your game turns key presses into "move", "turn", or
-- "square" along one world axis, and sends your grid and angle
-- steps when you change them in the tool menu.
local PrecisionAct: EventDescriptor<{ action: string, direction: vector }> = Net.define("tool_precision_act", {
    action = "string",
    direction = "vector",
})

local PrecisionSettings: EventDescriptor<{ grid: number, angle: number, leaveFrozen: boolean }> =
    Net.define("tool_precision_settings", {
        grid = "number",
        angle = "number",
        leaveFrozen = "boolean",
    })

-- Pose: your game turns keys and the mouse into "turn" (one angle
-- step around an axis), "drag" (a few degrees at a time, from the
-- mouse), "dragEnd", "move" (one grid step along a world axis),
-- "freeze" (the bone), "freezeBody", "mirror", and "reset". It sends
-- whole poses too, a built-in one or one you saved, as the bones'
-- names and their turns (see shared/pose_presets.luau), and your
-- angle and grid steps when you change them in the tool menu.
local PoseAct: EventDescriptor<{ action: string, axis: vector, degrees: number }> = Net.define("tool_pose_act", {
    action = "string",
    axis = "vector",
    degrees = "number",
})

local PoseApply: EventDescriptor<{ name: string, bones: { string }, turns: { vector }, tipsBack: number }> =
    Net.define("tool_pose_apply", {
        name = "string",
        bones = "{string}",
        turns = "{vector}",
        tipsBack = "number",
    })

local PoseSettings: EventDescriptor<{ angle: number, grid: number }> = Net.define("tool_pose_settings", {
    angle = "number",
    grid = "number",
})

-- Camera: your game turns keys into "aim", "zoom" (steps of 1 or
-- -1: narrower or wider), "focus", and "unfocus" for the camera
-- you picked, and sends the field of view new cameras start with.
local CameraAct: EventDescriptor<{ action: string, steps: number }> = Net.define("tool_camera_act", {
    action = "string",
    steps = "number",
})

local CameraSettings: EventDescriptor<{ fieldOfView: number }> = Net.define("tool_camera_settings", {
    fieldOfView = "number",
})

-- Soft body settings: everything Jolt uses to run a soft object
-- (see entity.soft in the docs), and a mass in kilograms (0 keeps
-- the object's own). Pressure settings: how much each pump adds or
-- lets out, in kilopascals.
local SoftSettings: EventDescriptor<{
    pressure: number,
    stiffness: number,
    damping: number,
    shrinking: number,
    passes: number,
    mass: number,
}> = Net.define("tool_soft_settings", {
    pressure = "number",
    stiffness = "number",
    damping = "number",
    shrinking = "number",
    passes = "number",
    mass = "number",
})

local PressureSettings: EventDescriptor<{ pump: number }> = Net.define("tool_pressure_settings", {
    pump = "number",
})

-- Buoyancy settings: how well whipped objects float (1 is real).
local BuoyancySettings: EventDescriptor<{ buoyancy: number }> = Net.define("tool_buoyancy_settings", {
    buoyancy = "number",
})

local RopeSettings: EventDescriptor<{ tension: number, collide: boolean }> = Net.define("tool_rope_settings", {
    tension = "number",
    collide = "boolean",
})

-- Every joining tool has a Strength: how many times the weight of the
-- heavier of the two objects its joints can take before they snap. Both
-- sides need the numbers: the tool menu shows them, the server turns
-- them into kilograms (server/modules/strengths.luau). The top of the
-- slider never snaps.
local STRENGTH = table.freeze({ least = 1, default = 10, unbreakable = 50 })

-- Strength settings: which tool, and its strength.
local StrengthSettings: EventDescriptor<{ tool: string, strength: number }> = Net.define("tool_strength_settings", {
    tool = "string",
    strength = "number",
})

-- The settings of a tool another mod defined, by its full name:
-- each setting's id, and its value as a number (numbers and
-- choices), text (keys), or on and off (switches).
export type DefinedValue = { id: string, number: number?, text: string?, isOn: boolean? }
local DefinedSettings: EventDescriptor<{ tool: string, values: { DefinedValue } }> =
    Net.define("tool_defined_settings", {
        tool = "string",
        values = { { id = "string", number = "number?", text = "string?", isOn = "boolean?" } },
    })

Spawnlist.add({ id = "tool_gun", category = "Tools", name = "Tool gun", gives = Weapon, picture = "tool_gun_picture" })

return table.freeze({
    Weapon = Weapon,
    TOOLS = TOOLS,
    allTools = getAllTools,
    toolNamed = toolNamed,
    titleOf = titleOf,
    onToolsChanged = onToolsChanged,
    PAINT_COLORS = PAINT_COLORS,
    Whipped = Whipped,
    WhippedAt = WhippedAt,
    Thrusted = Thrusted,
    ThrusterSwitched = ThrusterSwitched,
    ThrusterSettings = ThrusterSettings,
    KeyChanged = KeyChanged,
    WinchSettings = WinchSettings,
    HydraulicSettings = HydraulicSettings,
    HoverballSettings = HoverballSettings,
    RopeSettings = RopeSettings,
    STRENGTH = STRENGTH,
    StrengthSettings = StrengthSettings,
    SoftSettings = SoftSettings,
    PressureSettings = PressureSettings,
    BuoyancySettings = BuoyancySettings,
    PrecisionAct = PrecisionAct,
    PrecisionSettings = PrecisionSettings,
    PoseAct = PoseAct,
    PoseApply = PoseApply,
    PoseSettings = PoseSettings,
    CameraAct = CameraAct,
    CameraSettings = CameraSettings,
    ToolPicked = ToolPicked,
    PaintPicked = PaintPicked,
    DefinedSettings = DefinedSettings,
})
