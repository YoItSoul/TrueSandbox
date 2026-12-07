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
-- gun lists them with these, by `order` (see "Tools other mods
-- define" below). The joining tools (Weld, Rope, Pulley, Winch,
-- Hinge, Hydraulic, No collide, Ball joint, Slider, Elastic, Easy
-- weld, Motor) and the tools that place something (Balloon,
-- Hoverball, Thruster) are defined that way too, as worked examples
-- (see "The tool gun's own defined tools" below).
-- ============================================================

-- Like the hand, the tool gun never fires on its own
-- (`kind = "tool"`). You hold "the caliper" (source/make_tool_gun.py
-- makes it) in the pistol hold, the way Base's pistol is held. Its
-- beams start at the teal lens between its prongs: LENS, in the
-- model's own space, which the client turns into a point in the
-- world with Weapons.viewModelPoint.
local LENS = vector.create(0, 0.02, -0.135)

local Weapon = Weapons.define({
    name = "tool_gun",
    title = "Tool gun",
    slot = "tool",
    kind = "tool",
    model = "tool_gun",
    viewModel = "tool_gun",
    hold = "pistol",
    positions = {
        holdOffset = { position = vector.create(0, -0.01, 0), rotation = vector.create(0, 180, 0) },
        aimPoint = vector.create(0, 0.06, 0.2),
        muzzlePoint = LENS,
    },
    magazineSize = 0,
    aimZoom = 1,
    drawSeconds = 0.2,
    holsterSeconds = 0.2,
    effects = { impact = "" },
})

-- A defined tool also has `defined = true`, its full name
-- ("magnet_tool:magnet") as `name` and what the menu shows as
-- `title`, what it aims at, its settings, and its card's note.
-- `order` places every tool in the list, lowest first.
export type ToolKind = "lasso" | "whip" | "pick"
export type Tool = {
    name: string,
    kind: ToolKind,
    hint: string,
    category: string,
    order: number,
    catches: number?,
    rightClick: boolean?,
    title: string?,
    defined: boolean?,
    aims: ("entities" | "anything")?,
    settings: { ToolSetting }?,
    note: string?,
    permission: string?,
}

local TOOLS: { Tool } = {
    { name = "Paint", order = 7, category = "Looks", kind = "whip", hint = "Click an object to paint it" },
    { name = "Soft body", order = 8, category = "Physics", kind = "whip", hint = "Click an object to make it soft. {aim} makes it solid again", rightClick = true },
    { name = "Pressure", order = 9, category = "Physics", kind = "whip", hint = "Click a soft object to pump air in. {aim} lets air out", rightClick = true },
    { name = "Buoyancy", order = 10, category = "Physics", kind = "whip", hint = "Click an object to set how well it floats. {aim} puts it back to normal", rightClick = true },
    { name = "Unjoin", order = 11, category = "Joining", kind = "whip", hint = "Click an object to cut everything joining it, no-collides too" },
    { name = "Remove", order = 12, category = "Building", kind = "whip", hint = "Click an object to make it disappear" },
    { name = "Precision", order = 13, category = "Building", kind = "pick", hint = "Pick an object, then place it exactly with {precision_moves}" },
    { name = "Pose", order = 14, category = "Filmmaking", kind = "pick", hint = "Click a ragdoll's arm, leg, or head to pick that bone, then turn it with {pose_turns}, or hold {pose_drag} and move the mouse" },
    { name = "Camera", order = 15, category = "Filmmaking", kind = "pick", hint = "Click to place a camera looking where you look. Click a camera to hold it and set it up" },
    { name = "Camera path", order = 16, category = "Filmmaking", kind = "pick", hint = "Click to add a point where you stand, looking where you look. {aim} flies a camera along the points", rightClick = true },
    -- Last in the list, so adding it moved no other tool's number.
    { name = "Finger", order = 36, category = "Filmmaking", kind = "pick", hint = "Click near a ragdoll's hand. {finger_curls} curl a finger, {finger_spreads} spread it, {finger_picks} pick another finger, {finger_preset} tries hand shapes. {aim} copies the hand to the other one", rightClick = true },
    { name = "Face", order = 37, category = "Filmmaking", kind = "pick", hint = "Click a ragdoll's face. {face_adjusts} open the mouth, {face_rows} pick something else to change, {face_preset} tries expressions. {aim} makes the eyes look where you aim, {face_ahead} looks ahead again", rightClick = true },
    { name = "Timeline", order = 35, category = "Filmmaking", kind = "pick", hint = "Click a thing to remember how it is now. Move it, go ahead in time with {timeline_forward}, and click it again. {aim} plays it", rightClick = true },
}

-- ============================================================
-- The tool gun's own defined tools
-- ============================================================
-- These are defined with Tools.define, like any mod's tool, so
-- they're named "tools:weld" and so on, and their settings cards
-- come from the lists here. `order` keeps them where they've always
-- been in the list: the joining tools first (Weld is tool 1, the one
-- you start with), then the tools above, then the placing tools.
-- The server says what each does with Tools.onUse
-- (server/tools.luau).

-- ============================================================
-- Joining tools
-- ============================================================
-- Each joins two things you lasso (Pulley three). On a ragdoll the
-- catch names the bone it hit, and the joint holds that bone.
--
-- Every joining tool has a Strength: how many times the weight of
-- the heavier of the two objects its joints can take before they
-- snap (server/modules/strengths.luau turns it into kilograms). The
-- top of the slider is Unbreakable.

local STRENGTH = table.freeze({ least = 1, default = 10, unbreakable = 50 })

local function strengthSetting(): ToolSetting
    return {
        id = "strength",
        title = "Strength",
        kind = "number",
        default = STRENGTH.default,
        min = STRENGTH.least,
        max = STRENGTH.unbreakable,
        step = 1,
        unit = "x",
        maxTitle = "Unbreakable",
        help = "How hard it can be pulled before it snaps, in times the weight of the heavier of the two. A crash or a blast pulls far harder than weight.",
    }
end

Tools.define("weld", {
    title = "Weld",
    category = "Joining",
    hint = "Click two objects to lock them together",
    catches = 2,
    aims = "entities",
    order = 1,
    settings = { strengthSetting() },
})

Tools.define("rope", {
    title = "Rope",
    category = "Joining",
    hint = "Click two objects to tie them with a rope",
    catches = 2,
    aims = "entities",
    order = 2,
    settings = {
        { id = "tension", title = "Tension", kind = "number", default = 1, min = 0.1, max = 1, step = 0.1, help = "How hard the rope pulls back once it's tight. Low is stretchy." },
        { id = "collide", title = "Bumps into things", kind = "switch", default = true, help = "Off lets the rope pass through objects, which is much cheaper." },
        strengthSetting(),
    },
    note = "Pulleys use these too.",
})

-- A pulley's rope takes the Rope's settings, so it has none of its own.
Tools.define("pulley", {
    title = "Pulley",
    category = "Joining",
    hint = "Click a load, then a wheel to hang it over, then the other load (uses your Rope settings)",
    catches = 3,
    aims = "entities",
    order = 3,
    note = "A pulley uses your Rope settings.",
})

Tools.define("winch", {
    title = "Winch",
    category = "Joining",
    hint = "Click two objects; your keys reel the rope in and out",
    catches = 2,
    aims = "entities",
    order = 4,
    settings = {
        { id = "speed", title = "Speed", kind = "number", default = 1, min = 0.5, max = 5, step = 0.5, unit = "m/s", help = "How fast the rope reels." },
        { id = "reelIn", title = "Reel in", kind = "key", default = "", help = "Hold it to pull the rope in." },
        { id = "reelOut", title = "Reel out", kind = "key", default = "", help = "Hold it to let the rope out." },
        strengthSetting(),
    },
})

Tools.define("hinge", {
    title = "Hinge",
    category = "Joining",
    hint = "Click two objects to let them swing",
    catches = 2,
    aims = "entities",
    order = 5,
    settings = { strengthSetting() },
})

Tools.define("hydraulic", {
    title = "Hydraulic",
    category = "Joining",
    hint = "Click two objects; your key slides the arm between them out and back",
    catches = 2,
    aims = "entities",
    order = 6,
    settings = {
        { id = "reach", title = "Reach", kind = "number", default = 1, min = 0.25, max = 5, step = 0.25, unit = "m", help = "How far the arm slides out." },
        { id = "speed", title = "Speed", kind = "number", default = 1, min = 0.25, max = 10, step = 0.25, unit = "m/s", help = "How fast it slides." },
        { id = "key", title = "Key", kind = "key", default = "", help = "The key that slides it out and back." },
        { id = "toggles", title = "Key toggles", kind = "switch", default = true, help = "On: a press sends it out or back. Off: it stays out while you hold the key." },
        strengthSetting(),
    },
    note = "The arm starts at the gap between the two objects.",
})

-- No collide lets two objects pass through each other, while both
-- still bump into everything else. It can't break, so it has no
-- Strength. It comes last in the list, so every other tool keeps
-- its number, and the menu shows it with the joining tools.
Tools.define("no_collide", {
    title = "No collide",
    category = "Joining",
    hint = "Click two objects to let them pass through each other",
    catches = 2,
    aims = "entities",
    order = 19,
})

-- The joining tools added after No collide come after it, in the
-- order they were added, so nobody's numbers move.
--
-- Ball joint holds the two together at the spot you lassoed on the
-- second, and lets them turn any way about it, like a shoulder or a
-- trailer hitch. Lean and Twist limit how far, and their top is Free.
local FREE_TURN = 180

Tools.define("ball", {
    title = "Ball joint",
    category = "Joining",
    hint = "Click two objects; they turn any way about the spot on the second",
    catches = 2,
    aims = "entities",
    order = 20,
    settings = {
        { id = "lean", title = "Lean", kind = "number", default = FREE_TURN, min = 5, max = FREE_TURN, step = 5, unit = "degrees", maxTitle = "Free", help = "How far it may lean off the way it was joined." },
        { id = "twist", title = "Twist", kind = "number", default = FREE_TURN, min = 5, max = FREE_TURN, step = 5, unit = "degrees", maxTitle = "Free", help = "How far it may turn about itself." },
        strengthSetting(),
    },
})

-- Slider lets the second slide along the way the second surface you
-- caught faces, and nothing else: a drawer, a lift, a sliding door.
Tools.define("slider", {
    title = "Slider",
    category = "Joining",
    hint = "Click two objects; the second slides along the way its surface faces",
    catches = 2,
    aims = "entities",
    order = 21,
    settings = {
        { id = "travel", title = "Travel", kind = "number", default = 1, min = 0.25, max = 10, step = 0.25, unit = "m", help = "How far it slides each way from where it starts." },
        strengthSetting(),
    },
})

-- Elastic pulls the two back to the gap they had when you joined
-- them, like a bungee cord or a car's springs.
Tools.define("elastic", {
    title = "Elastic",
    category = "Joining",
    hint = "Click two objects to tie them with a spring",
    catches = 2,
    aims = "entities",
    order = 22,
    settings = {
        { id = "stiffness", title = "Stiffness", kind = "number", default = 500, min = 50, max = 5000, step = 50, unit = "N/m", help = "How hard it pulls back for each meter it's stretched." },
        { id = "damping", title = "Damping", kind = "number", default = 50, min = 0, max = 500, step = 10, help = "How quickly it stops bouncing. 0 bounces on and on." },
        strengthSetting(),
    },
    note = "It rests at the gap between the two when you join them.",
})

-- Easy weld moves the first object so the side you caught sits flat
-- on the spot you catch on the second, then welds them.
Tools.define("easy_weld", {
    title = "Easy weld",
    category = "Joining",
    hint = "Click a side of an object, then a spot on another: it moves flat onto that spot and welds there",
    catches = 2,
    aims = "entities",
    order = 23,
    settings = { strengthSetting() },
})

-- Motor is a hinge that turns by itself: the second object spins
-- about the way the second surface faces, at Speed, pushing with up
-- to Torque. Forward and Back spin it either way while held (or flip
-- it on and off, with Key toggles); with neither key it always runs.
-- Back and forth makes it a muscle: it swings out by Swing and back,
-- over and over, while it runs. Off, it swings free like a hinge.
Tools.define("motor", {
    title = "Motor",
    category = "Joining",
    hint = "Click two objects; the second turns by itself about the way its surface faces",
    catches = 2,
    aims = "entities",
    order = 39,
    settings = {
        { id = "speed", title = "Speed", kind = "number", default = 90, min = 10, max = 720, step = 10, unit = "degrees/s", help = "How fast it turns." },
        { id = "torque", title = "Torque", kind = "number", default = 300, min = 100, max = 20000, step = 100, unit = "N m", help = "How hard it can push. A heavy load needs more." },
        { id = "forward", title = "Forward", kind = "key", default = "", help = "Turns it one way. With no keys at all it always turns." },
        { id = "back", title = "Back", kind = "key", default = "", help = "Turns it the other way." },
        { id = "toggles", title = "Key toggles", kind = "switch", default = false, help = "On: a press switches it on or off. Off: it turns while you hold the key." },
        { id = "backAndForth", title = "Back and forth", kind = "switch", default = false, help = "On: it swings out by Swing and back again, over and over, like a muscle." },
        { id = "swing", title = "Swing", kind = "number", default = 90, min = 10, max = 180, step = 10, unit = "degrees", help = "How far it swings out, when it goes back and forth." },
        strengthSetting(),
    },
    note = "It turns about the way the second surface you click faces.",
})

-- ============================================================
-- Tools that place things
-- ============================================================
-- Balloon, Hoverball, and Thruster each leave something on what you
-- whip. Your game asks each one what it will place to draw its ghost
-- (Tools.onPreview, in client/tools.luau). The ghost and the real
-- thing are worked out from the same numbers below, so they land in
-- the same place.

local BALLOON_STRING = 1.5 -- How long a balloon's string is, in meters.
local HOVERBALL_GAP = 0.16 -- How far off the surface a hoverball sits.

-- The rotation, in degrees, that turns a model's up (+Y) to face
-- `normal`: a thruster's nozzle points out of the surface.
local function facing(normal: vector): vector
    local pitch = math.deg(math.acos(math.clamp(normal.y, -1, 1)))
    local sideways = math.sqrt(normal.x * normal.x + normal.z * normal.z)
    local yaw = if sideways > 0.001 then math.deg(math.atan2(normal.x, normal.z)) else 0
    return vector.create(pitch, yaw, 0)
end

Tools.define("balloon", {
    title = "Balloon",
    category = "Building",
    hint = "Click an object to tie a balloon to it, in your paint color",
    aims = "entities",
    order = 16,
})

Tools.define("hoverball", {
    title = "Hoverball",
    category = "Building",
    hint = "Click an object to hold it up at its height",
    aims = "entities",
    order = 17,
    settings = {
        { id = "up", title = "Up", kind = "key", default = "", help = "Hold it to rise." },
        { id = "down", title = "Down", kind = "key", default = "", help = "Hold it to sink." },
        { id = "toggle", title = "On and off", kind = "key", default = "", help = "Switches the hoverball on and off." },
        { id = "speed", title = "Speed", kind = "number", default = 1, min = 0, max = 20, step = 0.5, unit = "m/s", help = "How fast it rises and sinks." },
        { id = "resistance", title = "Resistance", kind = "number", default = 1, min = 0, max = 10, step = 0.5, help = "How much it slows drifting." },
        { id = "strength", title = "Strength", kind = "number", default = 1, min = 0.5, max = 10, step = 0.5, help = "How much it can hold up: 1 holds about 100 kg." },
    },
})

Tools.define("thruster", {
    title = "Thruster",
    category = "Building",
    hint = "Click a side of an object to push it the other way",
    aims = "entities",
    order = 18,
    settings = {
        { id = "force", title = "Push", kind = "number", default = 150, min = 50, max = 500, step = 50, unit = "N", help = "How hard the thruster pushes." },
        { id = "key", title = "Key", kind = "key", default = "", help = "The key that runs it. With no key it's always on." },
        { id = "toggles", title = "Key toggles", kind = "switch", default = false, help = "On: a press switches it on or off. Off: it runs while you hold the key." },
    },
})

-- Dynamite places a bundle of sticks on what you click, lying flat on
-- its surface: welded to a thing, or held still on the world. Its key
-- lights the fuse, and it goes off when the fuse has burned. With no
-- key, it's lit the moment you place it.
Tools.define("dynamite", {
    title = "Dynamite",
    category = "Building",
    hint = "Click to place dynamite; its key lights the fuse",
    aims = "anything",
    order = 40,
    settings = {
        { id = "damage", title = "Power", kind = "number", default = 80, min = 10, max = 300, step = 10, help = "How much it hurts at its middle; less farther out." },
        { id = "radius", title = "Reach", kind = "number", default = 5, min = 1, max = 12, step = 0.5, unit = "m", help = "How far the blast reaches." },
        { id = "fuse", title = "Fuse", kind = "number", default = 2, min = 0, max = 10, step = 0.5, unit = "s", help = "How long it burns once lit. 0 goes off at once." },
        { id = "key", title = "Key", kind = "key", default = "", help = "The key that lights it. With no key it's lit when you place it." },
    },
})

-- Where the fuse comes out of the bundle, in its own space
-- (source/make_dynamite.py), for the sparks, and how far its middle
-- sits off the surface it lies on.
local FUSE_TIP = vector.create(0, 0.018, 0.155)
local DYNAMITE_GAP = 0.026

-- ============================================================
-- Tools other mods define
-- ============================================================
-- Any mod can add a tool with Tools.define, in its shared/ files.
-- The tool gun lists every tool, its own and the defined ones, by
-- `order` (1000 for a tool that gives none, so other mods' tools
-- come after these), and tools with the same order as Tools.all()
-- gives them. So the server and every player's game number the
-- tools the same way (a tool is picked by its place in the list). One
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
        note = info.note,
        order = info.order,
        permission = info.permission,
        defined = true,
    }
end

local allTools: { Tool } = TOOLS
local definedNames = ""
local changeHooks: { (before: { Tool }) -> () } = {}

-- Every tool by order. Tools with the same order keep the order
-- they came in: the tool gun's own first, then Tools.all()'s.
local function inOrder(tools: { Tool }): { Tool }
    local places: { [Tool]: number } = {}
    for place, tool in tools do
        places[tool] = place
    end
    table.sort(tools, function(a: Tool, b: Tool): boolean
        if a.order ~= b.order then
            return a.order < b.order
        end
        return places[a] < places[b]
    end)
    return tools
end

local function readDefinedTools()
    local infos = Tools.all()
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
    allTools = inOrder(tools)
    for _, hook in changeHooks do
        hook(before)
    end
end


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

-- The colors Paint can use (shared/modules/paint_colors.luau). Light, Lamp,
-- and Trails use them too.
local PaintColors = require("./modules/paint_colors")
local ToolEffects = require("./modules/tool_effects")
export type PaintColor = PaintColors.PaintColor
local PAINT_COLORS = PaintColors

-- ============================================================
-- Tools that change one thing about an object
-- ============================================================
-- Each whips one object and sets something about it from your
-- settings. A right click puts it back the way it was
-- (server/properties.luau remembers how that was).

-- What Material's choices set (entity.material, a Look preset).
local LOOKS = table.freeze({
    { title = "Glass", preset = "glass" :: MaterialPreset },
    { title = "Glow", preset = "emissive" :: MaterialPreset },
    { title = "Water", preset = "water" :: MaterialPreset },
    { title = "Swaying", preset = "wind_foliage" :: MaterialPreset },
})

local function lookTitles(): { string }
    local titles = {}
    for _, look in LOOKS do
        table.insert(titles, look.title)
    end
    return titles
end

Tools.define("material", {
    title = "Material",
    category = "Looks",
    hint = "Click an object to change what it's made of. {aim} puts it back",
    aims = "entities",
    rightClick = true,
    order = 24,
    settings = {
        { id = "look", title = "Look", kind = "choice", default = 1, options = lookTitles(), help = "Glass you see through, glowing, moving water, or swaying like a plant." },
    },
})

Tools.define("weight", {
    title = "Weight",
    category = "Physics",
    hint = "Click an object to set how heavy it is. {aim} puts it back",
    aims = "entities",
    rightClick = true,
    order = 25,
    settings = {
        { id = "mass", title = "Mass", kind = "number", default = 50, min = 0.5, max = 1000, step = 0.5, unit = "kg", help = "How heavy it is. Heavy things are harder to push and pull harder on joints." },
    },
})

Tools.define("physical", {
    title = "Physical properties",
    category = "Physics",
    hint = "Click an object to set how it grips, bounces, and falls. {aim} puts it back",
    aims = "entities",
    rightClick = true,
    order = 26,
    settings = {
        { id = "friction", title = "Grip", kind = "number", default = 0.5, min = 0, max = 10, step = 0.1, help = "How well it grips what it rests on. 0 slides like ice." },
        { id = "bounce", title = "Bounce", kind = "number", default = 0, min = 0, max = 1, step = 0.05, help = "How much it bounces. 1 bounces back as high as it fell." },
        { id = "gravity", title = "Gravity", kind = "number", default = 1, min = -2, max = 2, step = 0.1, unit = "x", help = "How hard gravity pulls it. 0 floats, below 0 falls up." },
        { id = "drag", title = "Air drag", kind = "number", default = 0, min = 0, max = 10, step = 0.1, help = "How fast it slows down on its own, and stops spinning." },
    },
})

Tools.define("keep_upright", {
    title = "Keep upright",
    category = "Physics",
    hint = "Click an object to make it stand itself back up. {aim} lets it fall over",
    aims = "entities",
    rightClick = true,
    order = 27,
    settings = {
        { id = "strength", title = "Strength", kind = "number", default = 20, min = 1, max = 100, step = 1, help = "How hard it rights itself. Low wobbles like a punching bag." },
    },
})

-- Light and Lamp both set the object's one light, so each replaces
-- the other. Their colors are the paint colors, by name.
local function colorTitles(): { string }
    local titles = {}
    for _, paint in PAINT_COLORS do
        table.insert(titles, paint.name)
    end
    return titles
end

local WHITE = 7

Tools.define("light", {
    title = "Light",
    category = "Looks",
    hint = "Click an object to make it glow all around. {aim} puts it out",
    aims = "entities",
    rightClick = true,
    order = 28,
    settings = {
        { id = "color", title = "Color", kind = "choice", default = WHITE, options = colorTitles() },
        { id = "brightness", title = "Brightness", kind = "number", default = 2, min = 0.5, max = 10, step = 0.5 },
        { id = "range", title = "Range", kind = "number", default = 8, min = 1, max = 30, step = 1, unit = "m", help = "How far the light reaches." },
        { id = "shadows", title = "Shadows", kind = "switch", default = false, help = "On casts shadows, which costs more to draw." },
    },
    note = "An object has one light, so Light replaces a Lamp on it.",
})

Tools.define("lamp", {
    title = "Lamp",
    category = "Looks",
    hint = "Click a side of an object to shine a beam out of it. {aim} puts it out",
    aims = "entities",
    rightClick = true,
    order = 29,
    settings = {
        { id = "color", title = "Color", kind = "choice", default = WHITE, options = colorTitles() },
        { id = "brightness", title = "Brightness", kind = "number", default = 4, min = 0.5, max = 10, step = 0.5 },
        { id = "range", title = "Range", kind = "number", default = 15, min = 1, max = 50, step = 1, unit = "m", help = "How far the beam reaches." },
        { id = "angle", title = "Beam width", kind = "number", default = 35, min = 5, max = 80, step = 5, unit = "degrees", help = "How wide the beam spreads." },
        { id = "shadows", title = "Shadows", kind = "switch", default = true, help = "On casts shadows, which costs more to draw." },
    },
    note = "An object has one light, so a Lamp replaces Light on it.",
})

-- Color tints a thing any color you pick, and with alpha below full
-- the thing shows see-through. A right click takes the tint off. Paint
-- stays the quick way to the eight paint colors.
Tools.define("color", {
    title = "Color",
    category = "Looks",
    hint = "Click a thing to tint it the color you picked. {aim} takes the tint off",
    aims = "entities",
    order = 42,
    rightClick = true,
    settings = {
        { id = "color", title = "Color", kind = "color", alpha = true, default = "#4fa3e0ff", help = "The tint, and how see-through: lower alpha shows more through it." },
    },
})

-- Text writes up to three lines on the side you click: of a thing, or,
-- on the world, of a plain sign it puts there. Each line is at most
-- TEXT_LETTERS letters; the server runs them through the word filter.
local TEXT_LETTERS = 40

Tools.define("text", {
    title = "Text",
    category = "Looks",
    hint = "Click a side of a thing to write on it, or the world to put up a sign. {aim} takes the words off",
    aims = "anything",
    order = 41,
    rightClick = true,
    settings = {
        { id = "line1", title = "Line 1", kind = "text", default = "Hello", max = TEXT_LETTERS, help = "The top line." },
        { id = "line2", title = "Line 2", kind = "text", default = "", max = TEXT_LETTERS, help = "The second line, if any." },
        { id = "line3", title = "Line 3", kind = "text", default = "", max = TEXT_LETTERS, help = "The third line, if any." },
        { id = "size", title = "Size", kind = "number", default = 10, min = 2, max = 60, step = 1, unit = "cm", help = "How tall the letters are." },
        { id = "color", title = "Color", kind = "choice", default = WHITE, options = colorTitles() },
    },
    note = "Everyone sees the words, through the game's word filter.",
})

-- ============================================================
-- Tools that add something that works on its own
-- ============================================================
-- Wheel puts a wheel on, Button makes an object a button that works
-- your keys, Trails leaves a glowing line behind an object, and
-- Emitter makes it give off sparks, water, and so on. What they do
-- is in server/gadgets.luau.

local WHEEL_GAP = 0.0925 -- Half a wheel's thickness, and a centimeter.

-- The rotation, in degrees, that turns a model's front (+Z) to face
-- `normal`: a wheel's axle points out of the surface.
local function facingFront(normal: vector): vector
    local pitch = -math.deg(math.asin(math.clamp(normal.y, -1, 1)))
    local yaw = math.deg(math.atan2(normal.x, normal.z))
    return vector.create(pitch, yaw, 0)
end

Tools.define("wheel", {
    title = "Wheel",
    category = "Building",
    hint = "Click a side of an object to put a wheel on it; your keys drive it",
    aims = "entities",
    order = 30,
    settings = {
        { id = "forward", title = "Forward", kind = "key", default = "", help = "Hold it to turn the wheel forward." },
        { id = "back", title = "Back", kind = "key", default = "", help = "Hold it to turn the wheel backward." },
        { id = "torque", title = "Power", kind = "number", default = 150, min = 10, max = 2000, step = 10, unit = "Nm", help = "How hard the wheel turns." },
    },
    note = "The wheel turns about the way the side you click faces.",
})

Tools.define("button", {
    title = "Button",
    category = "Building",
    hint = "Click an object to make it a button anyone can press. {aim} makes it a plain object again",
    aims = "entities",
    rightClick = true,
    order = 31,
    settings = {
        { id = "key", title = "Key", kind = "key", default = "", help = "The key a press works, for the thrusters, winches, and wheels you made on it." },
        { id = "toggles", title = "Key toggles", kind = "switch", default = false, help = "On: a press switches them on or off. Off: a press holds the key for a moment." },
        { id = "seconds", title = "Held for", kind = "number", default = 0.5, min = 0.1, max = 10, step = 0.1, unit = "s", help = "How long a press holds the key down, when it doesn't toggle." },
    },
    note = "A button works your keys, whoever presses it.",
})

-- Fading door makes an object a door your key opens: open, it's
-- see-through and everything passes through it
-- (server/modules/fading_doors.luau). Last in the list, so adding it
-- moved no other tool's number.
Tools.define("fading_door", {
    title = "Fading door",
    category = "Building",
    hint = "Click an object to make it a door your key fades open. {aim} makes it a plain object again",
    aims = "entities",
    rightClick = true,
    order = 43,
    settings = {
        { id = "key", title = "Key", kind = "key", default = "", help = "The key that opens it." },
        { id = "toggles", title = "Key toggles", kind = "switch", default = false, help = "On: a press opens it and the next shuts it. Off: it's open while you hold the key." },
    },
    note = "Open, it's see-through and everything passes through it.",
})

Tools.define("trail", {
    title = "Trails",
    category = "Looks",
    hint = "Click an object to leave a glowing line behind it. {aim} takes the line off",
    aims = "entities",
    rightClick = true,
    order = 32,
    settings = {
        { id = "color", title = "Color", kind = "choice", default = 5, options = colorTitles() },
        { id = "length", title = "Length", kind = "choice", default = 2, options = ToolEffects.lengthTitles, help = "How long the line stays behind it." },
        { id = "width", title = "Width", kind = "number", default = 0.15, min = 0.05, max = 1, step = 0.05, unit = "m" },
    },
})

Tools.define("emitter", {
    title = "Emitter",
    category = "Looks",
    hint = "Click a side of an object to make sparks, water, or bubbles come out of it. {aim} stops it",
    aims = "entities",
    rightClick = true,
    order = 33,
    settings = {
        { id = "burst", title = "Gives off", kind = "choice", default = 1, options = ToolEffects.burstTitles },
        { id = "every", title = "Every", kind = "number", default = 0.5, min = 0.1, max = 10, step = 0.1, unit = "s", help = "How often it gives off another burst." },
    },
})

-- Paste puts down a copy of what you picked and chose Duplicate for
-- in the context menu (C) or the interaction menu (G). Duplicate
-- picks this tool for you; its ghost follows where you aim
-- (client/modules/paste_view.luau, server/modules/duplicating.luau).
Tools.define("paste", {
    title = "Paste",
    category = "Building",
    hint = "Click to put down a copy of what you chose Duplicate for. {aim} puts the copy away",
    aims = "anything",
    rightClick = true,
    order = 34,
})

-- Permanent keeps a prop on its map, so it comes back every time the
-- map starts (server/modules/permanent_props.luau). It aims at
-- anything, since a kept prop is part of the map and can't be caught.
-- Only players with "tools:permanent" may use it (it's defined in
-- server/modules/permanent_props.luau): the server refuses anyone
-- else, and menus leave it out for them.
Tools.define("permanent", {
    title = "Permanent",
    category = "Building",
    aims = "anything",
    rightClick = true,
    order = 38,
    permission = "permanent",
})

-- The permission a tool needs, in full ("tools:permanent"), or nil.
-- Menus leave the tool out for players without it (Permissions.has,
-- which on a player's game answers only for that player), and R
-- skips it. Each tool keeps its place in the list, so a tool's
-- number means the same to every player and to the server.
local function permissionFor(tool: Tool): string?
    return tool.permission
end

-- The server tells clients about things only clients can show.
-- A whip crack is only drawn for the player who cracked it.

local Whipped: NetDescriptor<{ entity: Entity? }> = Net.define("tool_whipped", {
    entity = "entity",
})

-- What Paste will put down, for its ghost: each thing's model, where
-- it is from the copy's origin (the middle of its bottom), and how
-- it's turned. Empty lists put the ghost away.
local PasteGhost: NetDescriptor<{ models: { string }, offsets: { vector }, rotations: { vector } }> = Net.define("tool_paste_ghost", {
    models = "{string}",
    offsets = "{vector}",
    rotations = "{vector}",
})

-- A defined tool can catch the world too: then the crack goes to
-- the point it caught.
local WhippedAt: NetDescriptor<{ point: vector }> = Net.define("tool_whipped_at", {
    point = "vector",
})

-- A share code (shared/share_codes.luau) for the player who asked to
-- copy one, or what became of one they pasted: `code` is the code to
-- copy, or empty, and `said` a line for the card, or empty.
local ShareSaid: NetDescriptor<{ code: string, said: string }> = Net.define("tool_share_said", {
    code = "string",
    said = "string",
})

-- These travel the other way, from the tool menu on your game to the
-- server: which tool you picked (its place in the list, and whether
-- to take the tool gun out, for picks from the spawn menu), and the
-- paint color.
local ToolPicked: NetDescriptor<{ tool: number, equip: boolean }> = Net.define("tool_picked", {
    tool = "number",
    equip = "boolean",
})

local PaintPicked: NetDescriptor<{ color: number }> = Net.define("tool_paint_picked", {
    color = "number",
})

-- A key you've bound to something went down or came up.
local KeyChanged: NetDescriptor<{ key: string, isDown: boolean }> = Net.define("tool_key_changed", {
    key = "string",
    isDown = "boolean",
})

-- Precision: your game turns key presses into "move", "turn", or
-- "square" along one world axis, and sends your grid and angle
-- steps when you change them in the tool menu.
local PrecisionAct: NetDescriptor<{ action: string, direction: vector }> = Net.define("tool_precision_act", {
    action = "string",
    direction = "vector",
})

-- Precision's handles: while you drag one, your game sends which
-- world axis (1 is x, 2 is y, 3 is z) and how far along it from
-- where the drag began, and `done` when you let go.
local PrecisionDrag: NetDescriptor<{ axis: number, distance: number, done: boolean }> = Net.define("tool_precision_drag", {
    axis = "number",
    distance = "number",
    done = "boolean",
})

-- And while you drag one of its rings: which world axis, and how
-- many degrees about it from where the drag began.
local PrecisionTurnDrag: NetDescriptor<{ axis: number, degrees: number, done: boolean }> = Net.define("tool_precision_turn_drag", {
    axis = "number",
    degrees = "number",
    done = "boolean",
})

local PrecisionSettings: NetDescriptor<{ grid: number, angle: number, leaveFrozen: boolean }> =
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
local PoseAct: NetDescriptor<{ action: string, axis: vector, degrees: number }> = Net.define("tool_pose_act", {
    action = "string",
    axis = "vector",
    degrees = "number",
})

local PoseApply: NetDescriptor<{ name: string, bones: { string }, turns: { vector }, tipsBack: number }> =
    Net.define("tool_pose_apply", {
        name = "string",
        bones = "{string}",
        turns = "{vector}",
        tipsBack = "number",
    })

local PoseSettings: NetDescriptor<{ angle: number, grid: number }> = Net.define("tool_pose_settings", {
    angle = "number",
    grid = "number",
})

-- Camera: your game turns keys into "aim", "zoom" (steps of 1 or
-- -1: narrower or wider), "focus", and "unfocus" for the camera
-- you picked, and sends the field of view new cameras start with.
local CameraAct: NetDescriptor<{ action: string, steps: number }> = Net.define("tool_camera_act", {
    action = "string",
    steps = "number",
})

-- Camera path: the server tells your game to play your path, or stop
-- it, with what was under your crosshair; your game sends back a path
-- from one of your presets (six numbers a point).
local CameraPathPlay: NetDescriptor<{ target: Entity? }> = Net.define("tool_camera_path_play", {
    target = "entity?",
})
local CameraPathLoad: NetDescriptor<{ points: { number } }> = Net.define("tool_camera_path_load", {
    points = "{number}",
})

-- Timeline: your game asks the server to "play", "pause", or "seek"
-- to a time in seconds (the server checks it).
local TimelineAct: NetDescriptor<{ action: string, seconds: number }> = Net.define("tool_timeline_act", {
    action = "string",
    seconds = "number",
})

-- Finger: your game asks to "curl" or "spread" the picked finger a
-- step (steps 1 or -1), to pick the "finger" before or after, or for
-- the next "preset" hand shape.
local FingerAct: NetDescriptor<{ action: string, steps: number }> = Net.define("tool_finger_act", {
    action = "string",
    steps = "number",
})

-- Face: your game asks to "adjust" the picked row a step (steps 1 or
-- -1), pick the "row" before or after, put on the next "preset", or
-- have the eyes look "ahead" again.
local FaceAct: NetDescriptor<{ action: string, steps: number }> = Net.define("tool_face_act", {
    action = "string",
    steps = "number",
})

-- Timeline: your game asks to move a curve handle (1 or 2) of the
-- keys at the playhead a step: dx and dy are each -1, 0, or 1.
-- The card's share codes: copy what the tool has picked as a code, or
-- put a pasted one on. A tool's name says which. A couple a second is
-- plenty for a person, and keeps codes from being a way to flood.
local SHARE_RATE: NetOptions = { maxPerSecond = 2 }

local ShareCopy: NetDescriptor<{ tool: string }> = Net.define("tool_share_copy", {
    tool = "string",
}, SHARE_RATE)

local SharePaste: NetDescriptor<{ tool: string, code: string }> = Net.define("tool_share_paste", {
    tool = "string",
    code = "string",
}, SHARE_RATE)

local TimelineHandle: NetDescriptor<{ handle: number, dx: number, dy: number }> = Net.define("tool_timeline_handle", {
    handle = "number",
    dx = "number",
    dy = "number",
})

-- The look fields are the Camera tool card's look sliders: exposure,
-- contrast, saturation, warmth (-1 cool to 1 warm), vignette, grain,
-- bloom, and bars (1 none, 2 for 1.85, 3 for 2.39).
local CameraSettings: NetDescriptor<{
    fieldOfView: number,
    shake: number?,
    exposure: number?,
    contrast: number?,
    saturation: number?,
    warmth: number?,
    vignette: number?,
    grain: number?,
    bloom: number?,
    bars: number?,
    key: string?,
    toggles: boolean?,
}> = Net.define("tool_camera_settings", {
    fieldOfView = "number",
    shake = "number?",
    exposure = "number?",
    contrast = "number?",
    saturation = "number?",
    warmth = "number?",
    vignette = "number?",
    grain = "number?",
    bloom = "number?",
    bars = "number?",
    key = "string?",
    toggles = "boolean?",
})

-- Soft body settings: everything Jolt uses to run a soft object
-- (see entity.soft in the docs), and a mass in kilograms (0 keeps
-- the object's own). Pressure settings: how much each pump adds or
-- lets out, in kilopascals.
local SoftSettings: NetDescriptor<{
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

local PressureSettings: NetDescriptor<{ pump: number }> = Net.define("tool_pressure_settings", {
    pump = "number",
})

-- Buoyancy settings: how well whipped objects float (1 is real).
local BuoyancySettings: NetDescriptor<{ buoyancy: number }> = Net.define("tool_buoyancy_settings", {
    buoyancy = "number",
})

-- The settings of a tool another mod defined, by its full name:
-- each setting's id, and its value as a number (numbers and
-- choices), text (keys), or on and off (switches).
export type DefinedValue = { id: string, number: number?, text: string?, isOn: boolean? }
local DefinedSettings: NetDescriptor<{ tool: string, values: { DefinedValue } }> =
    Net.define("tool_defined_settings", {
        tool = "string",
        values = { { id = "string", number = "number?", text = "string?", isOn = "boolean?" } },
    })

-- The first read comes after every Tools.define in this file, so the
-- list starts whole. A tool defined after it would only join the
-- list a second later, and that change lets go of what players hold.
readDefinedTools()
Timers.every(READ_EVERY_SECONDS, readDefinedTools)

Spawnlist.add({ id = "tool_gun", category = "Tools", name = "Tool gun", gives = Weapon, previewModel = "tool_gun_picture" })

return table.freeze({
    Weapon = Weapon,
    LENS = LENS,
    TOOLS = TOOLS,
    allTools = getAllTools,
    toolNamed = toolNamed,
    permissionFor = permissionFor,
    titleOf = titleOf,
    onToolsChanged = onToolsChanged,
    PAINT_COLORS = PAINT_COLORS,
    LOOKS = LOOKS,
    WHEEL_GAP = WHEEL_GAP,
    facingFront = facingFront,
    ToolEffects = ToolEffects,
    BALLOON_STRING = BALLOON_STRING,
    HOVERBALL_GAP = HOVERBALL_GAP,
    FUSE_TIP = FUSE_TIP,
    DYNAMITE_GAP = DYNAMITE_GAP,
    facing = facing,
    Whipped = Whipped,
    WhippedAt = WhippedAt,
    KeyChanged = KeyChanged,
    STRENGTH = STRENGTH,
    FREE_TURN = FREE_TURN,
    SoftSettings = SoftSettings,
    PressureSettings = PressureSettings,
    BuoyancySettings = BuoyancySettings,
    PrecisionAct = PrecisionAct,
    PasteGhost = PasteGhost,
    PrecisionDrag = PrecisionDrag,
    PrecisionTurnDrag = PrecisionTurnDrag,
    PrecisionSettings = PrecisionSettings,
    PoseAct = PoseAct,
    PoseApply = PoseApply,
    PoseSettings = PoseSettings,
    CameraAct = CameraAct,
    CameraSettings = CameraSettings,
    CameraPathPlay = CameraPathPlay,
    CameraPathLoad = CameraPathLoad,
    TimelineAct = TimelineAct,
    ShareSaid = ShareSaid,
    ShareCopy = ShareCopy,
    SharePaste = SharePaste,
    TimelineHandle = TimelineHandle,
    FingerAct = FingerAct,
    FaceAct = FaceAct,
    ToolPicked = ToolPicked,
    PaintPicked = PaintPicked,
    DefinedSettings = DefinedSettings,
})
