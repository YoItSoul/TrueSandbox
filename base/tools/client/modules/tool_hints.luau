--!strict

-- ============================================================
-- The tool gun: what the card says about keys
-- ============================================================
-- The card at the bottom of the screen (client/tools.luau) names
-- the tool and, under it, its keys, drawn as key caps with rich
-- text's <key=action> tag. The caps show the keys the player picked
-- in the settings window, so someone who moved reload to G sees a G
-- cap before "picks the next tool". This file writes those lines:
-- one for a tool you hold nothing with, and one for each pick tool
-- while it holds something (Precision, Pose, and Camera). A part
-- whose action has no key (client/modules/key_words.luau reads
-- which do) is left out. `HINT_ACTIONS` is every action the lines
-- can name.
-- ============================================================

local Shared = require("../../shared/tools")
local KeyWords = require("./key_words")
local Pad = require("./pad")

local PRECISION_MOVES = {
    "precision_forward",
    "precision_left",
    "precision_back",
    "precision_right",
}
local PRECISION_HEIGHTS = { "precision_up", "precision_down" }
local POSE_TURN_KEYS = { "pose_forward", "pose_left", "pose_back", "pose_right" }
local POSE_ROLL_KEYS = { "pose_up", "pose_down" }
local HINT_ACTIONS = {
    "reload",
    "use",
    "fire",
    "aim",
    "precision_turn",
    "precision_square",
    "precision_forward",
    "precision_left",
    "precision_back",
    "precision_right",
    "precision_up",
    "precision_down",
    "precision_drag",
    "pose_forward",
    "pose_left",
    "pose_back",
    "pose_right",
    "pose_up",
    "pose_down",
    "pose_drag",
    "pose_move",
    "pose_freeze",
    "pose_mirror",
    "pose_reset",
    "pose_library",
    "camera_zoom_in",
    "camera_zoom_out",
    "camera_aim",
    "camera_focus",
    "camera_sharp",
    "camera_look",
}
local ARROW_KEYS = "Up/Left/Down/Right"
local PAGE_KEYS = "PageUp/PageDown"

-- An action's key cap, or nil when it has no key.
-- An action's key as the player sees it, and on a controller LB with
-- a D-pad button for a key on the D-pad's second set (modules/pad.luau),
-- or nil when the device in use has neither.
local function cap(words: KeyWords.Words, actionName: string): string?
    local own = if words[actionName] then `<key={actionName}>` else ""
    local marked = own .. Pad.iconsFor(actionName)
    return if marked ~= "" then marked else nil
end

-- Several actions' keys side by side, or nil when one has none.
local function caps(words: KeyWords.Words, actionNames: { string }): string?
    local marked = {}
    for _, actionName in actionNames do
        local key = cap(words, actionName)
        if not key then
            return nil
        end
        table.insert(marked, key)
    end
    return table.concat(marked, " ")
end

type Part = { key: string?, what: string }

local function line(parts: { Part }, between: string): string
    local named = {}
    for _, part in parts do
        if part.key then
            table.insert(named, `{part.key}{between}{part.what}`)
        end
    end
    return table.concat(named, ", ")
end

local function lines(texts: { string }): string
    local shown = {}
    for _, text in texts do
        if text ~= "" then
            table.insert(shown, text)
        end
    end
    return table.concat(shown, "\n")
end

-- "Arrows and Page Up/Down" while those are the keys, since that's
-- how people say them, and the caps otherwise.
local function nudgeKeys(words: KeyWords.Words, flat: { string }, upDown: { string }): string?
    local moves = KeyWords.joined(words, flat)
    local heights = KeyWords.joined(words, upDown)
    local movesSaid = if moves == ARROW_KEYS then "Arrows" else caps(words, flat)
    local heightsSaid = if heights == PAGE_KEYS then "Page Up/Down" else caps(words, upDown)
    if not (movesSaid and heightsSaid) then
        return nil
    end
    return `{movesSaid} and {heightsSaid}`
end

local function precisionKeys(words: KeyWords.Words): string
    local placing = line({
        { key = nudgeKeys(words, PRECISION_MOVES, PRECISION_HEIGHTS), what = "move it" },
        { key = cap(words, "precision_turn"), what = "turns" },
        { key = cap(words, "precision_square"), what = "squares up" },
    }, " ")
    local finishing = line({
        { key = cap(words, "precision_drag"), what = "on a handle moves or turns it" },
        { key = cap(words, "fire"), what = "on a surface sets it there" },
        { key = cap(words, "aim"), what = "lets go" },
    }, " ")
    return lines({ placing, finishing })
end

local function poseKeys(words: KeyWords.Words): string
    local turning = line({
        { key = nudgeKeys(words, POSE_TURN_KEYS, POSE_ROLL_KEYS), what = "turn the bone" },
        { key = cap(words, "pose_drag"), what = "turns it with the mouse" },
        { key = cap(words, "pose_move"), what = "moves the body" },
    }, " ")
    local others = line({
        { key = cap(words, "pose_freeze"), what = "freezes" },
        { key = cap(words, "pose_mirror"), what = "mirrors" },
        { key = cap(words, "pose_reset"), what = "resets" },
        { key = cap(words, "pose_library"), what = "poses" },
        { key = cap(words, "aim"), what = "lets go" },
    }, " ")
    return lines({ turning, others })
end

local function cameraKeys(words: KeyWords.Words): string
    local zoomActions = { "camera_zoom_in", "camera_zoom_out" }
    local zooms = KeyWords.joined(words, zoomActions)
    local zoomsSaid = if zooms == PAGE_KEYS then "Page Up/Down" else caps(words, zoomActions)
    local setting = line({
        { key = zoomsSaid, what = "zoom" },
        { key = cap(words, "camera_aim"), what = "aims it from your view" },
        { key = cap(words, "camera_focus"), what = "focuses" },
    }, " ")
    local others = line({
        { key = cap(words, "camera_look"), what = "looks through it" },
        { key = cap(words, "aim"), what = "lets go" },
    }, " ")
    return lines({ setting, others })
end

local HOLDING_KEYS: { [string]: (KeyWords.Words) -> string } = {
    Pose = poseKeys,
    Camera = cameraKeys,
}

local function toolKeys(tool: Shared.Tool, words: KeyWords.Words): string
    local keys = line({
        { key = cap(words, "reload"), what = "picks the next tool" },
        { key = cap(words, "use"), what = "opens the tool menu" },
    }, " ")
    return lines({ KeyWords.rich(tool.hint), keys })
end

-- What the card says under a pick tool while it holds something.
local function holdingKeys(toolName: string, words: KeyWords.Words): string
    return (HOLDING_KEYS[toolName] or precisionKeys)(words)
end

return table.freeze({ HINT_ACTIONS = HINT_ACTIONS, toolKeys = toolKeys, holdingKeys = holdingKeys })
