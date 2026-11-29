--!strict

-- ============================================================
-- The tool gun: naming your keys
-- ============================================================
-- Players can move any action to another key in the game's
-- settings, so the tool gun's hints name the keys from there
-- instead of assuming the ones we suggested. An action's keyText
-- is what to call its key: "R", "Left click", or "RB" when the
-- player plays on a controller. Hints read them when they're made,
-- never every frame.
-- ============================================================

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
}
local GROUP_WORDS = {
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

return table.freeze({ current = current, joined = joined, said = said })
