--!strict

-- ============================================================
-- The tool gun: what the card says about keys
-- ============================================================
-- The card at the bottom of the screen (client/tools.luau) names
-- the tool and, under it, its keys: the keys the player picked in
-- the settings window (client/modules/key_words.luau), so someone
-- who moved reload to G reads "G: next tool". This file writes
-- those lines: one for a tool you hold nothing with, and one for
-- each pick tool while it holds something (Precision, Pose, and
-- Camera). `HINT_ACTIONS` is every action the lines can name.
-- ============================================================

local Shared = require("../../shared/tools")
local KeyWords = require("./key_words")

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

-- One line of "key does this" parts, leaving out any part whose
-- action has no key.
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
-- how people say them.
local function nudgeKeys(words: KeyWords.Words, flat: { string }, upDown: { string }): string?
    local moves = KeyWords.joined(words, flat)
    local heights = KeyWords.joined(words, upDown)
    if not (moves and heights) then
        return nil
    end
    local movesSaid = if moves == ARROW_KEYS then "Arrows" else moves
    local heightsSaid = if heights == PAGE_KEYS then "Page Up/Down" else heights
    return `{movesSaid} and {heightsSaid}`
end

local function precisionKeys(words: KeyWords.Words): string
    local placing = line({
        { key = nudgeKeys(words, PRECISION_MOVES, PRECISION_HEIGHTS), what = "move it" },
        { key = words.precision_turn, what = "turns" },
        { key = words.precision_square, what = "squares up" },
    }, " ")
    local finishing = line({
        { key = words.fire, what = "on a surface sets it there" },
        { key = words.aim, what = "lets go" },
    }, " ")
    return lines({ placing, finishing })
end

local function poseKeys(words: KeyWords.Words): string
    local turning = line({
        { key = nudgeKeys(words, POSE_TURN_KEYS, POSE_ROLL_KEYS), what = "turn the bone" },
        { key = words.pose_drag, what = "turns it with the mouse" },
        { key = words.pose_move, what = "moves the body" },
    }, " ")
    local others = line({
        { key = words.pose_freeze, what = "freezes" },
        { key = words.pose_mirror, what = "mirrors" },
        { key = words.pose_reset, what = "resets" },
        { key = words.pose_library, what = "poses" },
        { key = words.aim, what = "lets go" },
    }, " ")
    return lines({ turning, others })
end

local function cameraKeys(words: KeyWords.Words): string
    local zooms = KeyWords.joined(words, { "camera_zoom_in", "camera_zoom_out" })
    local setting = line({
        { key = if zooms == PAGE_KEYS then "Page Up/Down" else zooms, what = "zoom" },
        { key = words.camera_aim, what = "aims it from your view" },
        { key = words.camera_focus, what = "focuses" },
    }, " ")
    local others = line({
        { key = words.camera_look, what = "looks through it" },
        { key = words.aim, what = "lets go" },
    }, " ")
    return lines({ setting, others })
end

local HOLDING_KEYS: { [string]: (KeyWords.Words) -> string } = {
    Pose = poseKeys,
    Camera = cameraKeys,
}

local function toolKeys(tool: Shared.Tool, words: KeyWords.Words): string
    local keys = line({
        { key = words.reload, what = "picks the next tool" },
        { key = words.use, what = "opens the tool menu" },
    }, " ")
    return lines({ KeyWords.said(tool.hint), keys })
end

-- What the card says under a pick tool while it holds something.
local function holdingKeys(toolName: string, words: KeyWords.Words): string
    return (HOLDING_KEYS[toolName] or precisionKeys)(words)
end

return table.freeze({ HINT_ACTIONS = HINT_ACTIONS, toolKeys = toolKeys, holdingKeys = holdingKeys })
