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

return table.freeze({ current = current, joined = joined })
