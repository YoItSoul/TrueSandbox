--!strict

-- ============================================================
-- The tool gun: every tool's settings, written as lists
-- ============================================================
-- Each tool with settings has a list here. A setting says what it
-- is, not how to draw it, so any menu can show it: the tool menu
-- (E), the spawn menu's tools column, or a menu your own mod makes
-- (they get these lists through Messages, see tool_menu.luau).
--
--   number  a slider and a box to type in: min, max, step, unit, and
--           maxText to show a word at the top instead of the number
--           (the joining tools' Strength says "Unbreakable" there)
--   switch  on or off
--   choice  one of a few options
--   key     a key on your keyboard ("" for none)
--
-- `help` says what the setting does, in a sentence. `send` turns
-- the values into what the server needs and sends them. Settings
-- only change things you make afterwards, so a thruster or winch
-- keeps what it was made with.
--
-- A tool another mod defined (Tools.define) brings its own list,
-- its `settings`, and listOf makes one from it the first time it's
-- asked for. Its `send` sends the values by the tool's full name.
-- ============================================================

local Shared = require("../../shared/tools")
local SettingFit = require("../../shared/setting_fit")

export type SettingKind = "number" | "switch" | "choice" | "key"
export type Setting = {
    id: string,
    label: string,
    kind: SettingKind,
    default: any,
    min: number?,
    max: number?,
    step: number?,
    unit: string?,
    maxText: string?,
    options: { string }?,
    help: string?,
}
export type ToolSettings = {
    settings: { Setting },
    note: string?,
    send: (values: { [string]: any }) -> (),
}

local GRIDS = { 0.05, 0.1, 0.25, 0.5, 1 } -- meters
local ANGLES = { 5, 15, 45, 90 } -- degrees

local function sendAs<T>(descriptor: NetDescriptor<T>): (values: { [string]: any }) -> ()
    return function(values)
        Net.send(descriptor, values :: any)
    end
end

local function paintNames(): { string }
    local names = {}
    for _, color in Shared.PAINT_COLORS do
        table.insert(names, color.name)
    end
    return names
end

local LISTS: { [string]: ToolSettings } = {
    Paint = {
        settings = {
            { id = "color", label = "Color", kind = "choice", default = 1, options = paintNames(), help = "The color the next object you whip turns." },
        },
        send = function(values)
            Net.send(Shared.PaintPicked, { color = values.color })
        end,
    },
    Precision = {
        settings = {
            { id = "grid", label = "Grid step", kind = "choice", default = 3, options = { "5 cm", "10 cm", "25 cm", "50 cm", "1 m" }, help = "How far one press of an arrow key moves the object." },
            { id = "angle", label = "Angle step", kind = "choice", default = 2, options = { "5 degrees", "15 degrees", "45 degrees", "90 degrees" }, help = "How far one turn goes." },
            { id = "leaveFrozen", label = "Stays frozen when you let go", kind = "switch", default = true, help = "Off: it falls when you let go." },
        },
        note = "Hold an object, then: {precision_moves} and {precision_heights} move it, {precision_turn} turns it, {precision_square} squares it up.",
        send = function(values)
            Net.send(Shared.PrecisionSettings, { grid = GRIDS[values.grid], angle = ANGLES[values.angle], leaveFrozen = values.leaveFrozen })
        end,
    },
    Pose = {
        settings = {
            { id = "angle", label = "Angle step", kind = "choice", default = 2, options = { "5 degrees", "15 degrees", "45 degrees", "90 degrees" }, help = "How far one press of an arrow key turns the bone." },
            { id = "grid", label = "Move step", kind = "choice", default = 3, options = { "5 cm", "10 cm", "25 cm", "50 cm", "1 m" }, help = "How far Shift and an arrow key move the whole body." },
        },
        note = "Click a bone, then: {pose_turns} and {pose_rolls} turn it, or hold {pose_drag} and move the mouse. {pose_library} opens ready-made poses and your own. {pose_freeze} freezes or frees the bone, {pose_mirror} copies the pose to the other side, and {pose_reset} puts the body back. Hold {pose_move} to move the whole body, or {pose_reach} to move a hand or foot (its arm or leg bends to follow); {pose_reach} with {pose_reset} or {pose_freeze} draws the bone bigger or smaller.",
        send = function(values)
            Net.send(Shared.PoseSettings, { angle = ANGLES[values.angle], grid = GRIDS[values.grid] })
        end,
    },
    Camera = {
        settings = {
            { id = "fieldOfView", label = "Field of view", kind = "number", default = 70, min = 10, max = 150, step = 5, unit = "degrees", help = "How wide new cameras see. Page Up and Page Down change a camera you hold." },
            { id = "shake", label = "Shake", kind = "number", default = 0, min = 0, max = 1, step = 0.05, help = "A handheld sway while you look through a camera, from still to shaky. It sets new cameras, and the one you hold." },
            { id = "exposure", label = "Exposure", kind = "number", default = 0, min = -2, max = 2, step = 0.1, unit = "stops", help = "Lighter or darker, seen through the camera." },
            { id = "contrast", label = "Contrast", kind = "number", default = 1, min = 0.5, max = 1.5, step = 0.05, help = "Flatter or punchier, seen through the camera." },
            { id = "saturation", label = "Color", kind = "number", default = 1, min = 0, max = 2, step = 0.05, help = "From black and white to vivid, seen through the camera." },
            { id = "warmth", label = "Warmth", kind = "number", default = 0, min = -1, max = 1, step = 0.05, help = "Cooler blue or warmer orange, seen through the camera." },
            { id = "vignette", label = "Vignette", kind = "number", default = 0, min = 0, max = 1, step = 0.05, help = "How dark the corners get, seen through the camera." },
            { id = "grain", label = "Grain", kind = "number", default = 0, min = 0, max = 1, step = 0.05, help = "Film grain, seen through the camera." },
            { id = "bloom", label = "Bloom", kind = "number", default = 0, min = 0, max = 1, step = 0.05, help = "How much bright light glows, seen through the camera, with screen effects on." },
            { id = "bars", label = "Black bars", kind = "choice", default = 1, options = { "None", "1.85 wide", "2.39 wide" }, help = "Bars above and below for a wider picture, seen through the camera." },
            { id = "glide", label = "Switching", kind = "choice", default = 1, options = { "Cut", "Glide 1 second", "Glide 2 seconds", "Glide 3 seconds", "Glide 5 seconds" }, help = "What the next and previous camera keys do while you look through a camera: cut straight there, or glide there." },
        },
        note = "Click to place a camera looking where you look. Hold one, then: {camera_zooms} zoom, {camera_aim} aims it from your view, {camera_focus} focuses on what it sees, and {camera_look} looks through it. Looking through, {camera_next} and {camera_previous} switch cameras.",
        send = function(values)
            Net.send(Shared.CameraSettings, {
                fieldOfView = values.fieldOfView,
                shake = values.shake,
                exposure = values.exposure,
                contrast = values.contrast,
                saturation = values.saturation,
                warmth = values.warmth,
                vignette = values.vignette,
                grain = values.grain,
                bloom = values.bloom,
                bars = values.bars,
            })
        end,
    },
    ["Camera path"] = {
        settings = {
            { id = "speed", label = "Speed", kind = "number", default = 3, min = 0.25, max = 30, step = 0.25, unit = "m/s", help = "How fast the camera flies along the path." },
            { id = "looks", label = "Looks", kind = "choice", default = 1, options = { "Along the path", "At what you aim at", "As each point looked" }, help = "Where the camera looks as it flies. With \"At what you aim at\", it looks at what's under your crosshair when you play the path." },
        },
        note = "Click to add a point where you are, looking where you look, and undo to take the last one back. {aim} plays the path, or stops it. Saving a preset keeps the path too.",
        send = function() end,
    },
    ["Soft body"] = {
        settings = {
            { id = "pressure", label = "Air pressure", kind = "number", default = 12, min = 0, max = 500, step = 2, unit = "kPa", help = "How hard the air inside pushes out." },
            { id = "stiffness", label = "Skin stiffness", kind = "number", default = 1, min = 0, max = 1, step = 0.05, help = "How much the skin keeps its shape." },
            { id = "damping", label = "Damping", kind = "number", default = 0, min = 0, max = 100, step = 0.1, help = "How quickly wobbling dies down." },
            { id = "shrinking", label = "Skin shrinking", kind = "number", default = 0.1, min = 0, max = 0.9, step = 0.05, help = "Makes the skin smaller at rest, so the air blows it up to size." },
            { id = "passes", label = "Solver passes", kind = "number", default = 20, min = 1, max = 100, step = 1, help = "More hold high pressure steady but cost more." },
            { id = "mass", label = "Mass", kind = "number", default = 0, min = 0, max = 1000, step = 0.5, unit = "kg", help = "0 keeps the object's own mass." },
        },
        send = sendAs(Shared.SoftSettings),
    },
    Pressure = {
        settings = {
            { id = "pump", label = "Each pump", kind = "number", default = 5, min = 1, max = 50, step = 1, unit = "kPa", help = "How much air one click adds or lets out." },
        },
        note = "{fire} pumps air in, {aim} lets it out.",
        send = sendAs(Shared.PressureSettings),
    },
    Buoyancy = {
        settings = {
            { id = "buoyancy", label = "Floats", kind = "number", default = 1, min = 0, max = 10, step = 0.25, unit = "x", help = "0 sinks like a stone, 1 is what the object's own mass and size give it." },
        },
        note = "{aim} puts an object back to real.",
        send = sendAs(Shared.BuoyancySettings),
    },
}

-- ============================================================
-- Tools other mods define
-- ============================================================

local function settingFrom(setting: ToolSetting): Setting
    return {
        id = setting.id,
        label = setting.title,
        kind = setting.kind or "number",
        default = SettingFit.defaultOf(setting),
        min = setting.min,
        max = setting.max,
        step = setting.step,
        unit = setting.unit,
        options = setting.options,
        help = setting.help,
        maxText = setting.maxTitle,
    }
end

-- Each value goes as a number, text, or on and off, by its kind.
local function definedValue(setting: Setting, value: any): Shared.DefinedValue
    if setting.kind == "switch" then
        return { id = setting.id, isOn = value == true }
    elseif setting.kind == "key" then
        return { id = setting.id, text = if type(value) == "string" then value else "" }
    end
    return { id = setting.id, number = if type(value) == "number" then value else 0 }
end

local function definedList(tool: Shared.Tool, toolSettings: { ToolSetting }): ToolSettings
    local settings = {}
    for _, setting in toolSettings do
        table.insert(settings, settingFrom(setting))
    end
    return {
        settings = settings,
        note = tool.note,
        send = function(values)
            local sent = {}
            for _, setting in settings do
                table.insert(sent, definedValue(setting, values[setting.id]))
            end
            Net.send(Shared.DefinedSettings, { tool = tool.name, values = sent })
        end,
    }
end

-- A mod that reloads can change its tools, so the lists made from
-- them are made again.
local definedLists: { [string]: ToolSettings } = {}
Shared.onToolsChanged(function()
    table.clear(definedLists)
end)

-- A tool's list, by its name: one of the lists above, or one made
-- from a defined tool's settings. Nil for a tool with none.
local function listOf(name: string): ToolSettings?
    local list = LISTS[name] or definedLists[name]
    if list then
        return list
    end
    local tool = Shared.toolNamed(name)
    local toolSettings = if tool and tool.defined then tool.settings else nil
    if not (tool and toolSettings and #toolSettings > 0) then
        return nil
    end
    local made = definedList(tool, toolSettings)
    definedLists[name] = made
    return made
end

return table.freeze({ LISTS = LISTS, listOf = listOf })
