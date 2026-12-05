--!strict

-- ============================================================
-- The tool gun: naming your keys
-- ============================================================
-- Players can move any action to another key in the game's
-- settings, so the tool gun's hints name the keys from there
-- instead of assuming the ones we suggested. An action's keyText
-- is what to call its key: "R", "Left click", or "RB" when the
-- player plays on a controller. Hints read them when they're made,
-- never every frame. `rich` writes a hint for a rich label instead,
-- with each key drawn as the player sees it (<key=aim>).
-- ============================================================

local Pad = require("./pad")

export type Words = { [string]: string }

-- What to call each of these actions' keys, by action name. An
-- action with no key is left out, so a hint can leave out what has
-- no key. Input.getAction only looks one up, so asking about an
-- action that isn't there never makes it.
local function current(actionNames: { string }): Words
    local words: Words = {}
    for _, actionName in actionNames do
        local action = Input.getAction(actionName)
        words[actionName] = if action then action.keyText else nil
    end
    return words
end

-- Several actions' keys, like "Up/Down/Left/Right", or nil if one
-- of them has no key.
local function joined(words: Words, actionNames: { string }): string?
    local keys = {}
    for _, actionName in actionNames do
        local key = words[actionName]
        if not key then
            return nil
        end
        table.insert(keys, key)
    end
    return table.concat(keys, "/")
end

local GROUPS: { [string]: { string } } = {
    precision_moves = { "precision_forward", "precision_left", "precision_back", "precision_right" },
    precision_heights = { "precision_up", "precision_down" },
    pose_turns = { "pose_forward", "pose_left", "pose_back", "pose_right" },
    pose_rolls = { "pose_up", "pose_down" },
    camera_zooms = { "camera_zoom_in", "camera_zoom_out" },
    finger_curls = { "finger_curl_in", "finger_curl_out" },
    finger_spreads = { "finger_spread_out", "finger_spread_in" },
    finger_picks = { "finger_previous", "finger_next" },
    face_rows = { "face_previous", "face_next" },
    face_adjusts = { "face_raise", "face_lower" },
}
local GROUP_WORDS: { [string]: string } = {
    ["Up/Left/Down/Right"] = "the arrow keys",
    ["PageUp/PageDown"] = "Page Up/Down",
}
local NO_KEY = "(no key)"

local function said(text: string): string
    local filled = string.gsub(text, "{([%w_]+)}", function(name: string): string
        local group = GROUPS[name]
        if not group then
            local action = Input.getAction(name)
            return if action and action.keyText then action.keyText else NO_KEY
        end
        local keys = joined(current(group), group)
        return if keys then GROUP_WORDS[keys] or keys else NO_KEY
    end)
    return filled
end

-- One {name} for a rich label: the key drawn, like "<key=aim>", a
-- group's keys side by side, or the group's words when it has them,
-- like "the arrow keys". A key on the controller's second D-pad set
-- (modules/pad.luau) is drawn as LB and the D-pad button too; on a
-- keyboard those take no room, and on a controller the key cap doesn't.
local function markedKey(name: string): string
    local group = GROUPS[name]
    if not group then
        local action = Input.getAction(name)
        local pad = Pad.iconsFor(name)
        if action and action.keyText then
            return `<key={name}>{pad}`
        end
        return if pad ~= "" then pad else NO_KEY
    end
    local icons, padIcons = {}, {}
    for _, actionName in group do
        table.insert(icons, `<key={actionName}>{Pad.iconsFor(actionName)}`)
        table.insert(padIcons, Pad.iconsFor(actionName))
    end
    local keys = joined(current(group), group)
    if not keys then
        return if not table.find(padIcons, "") then table.concat(padIcons, " ") else NO_KEY
    end
    return GROUP_WORDS[keys] or table.concat(icons, " ")
end

-- The same as `said`, for a rich label (UI.label's rich = true):
-- "<key=aim> makes it solid again". The words around the keys are
-- escaped, since a mod's own tool brings its own hint.
local function rich(text: string): string
    local filled = string.gsub(UI.escape(text), "{([%w_]+)}", markedKey)
    return filled
end

return table.freeze({ current = current, joined = joined, said = said, rich = rich })
