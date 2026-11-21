--!strict

-- ============================================================
-- The spawn menu: its keys, and what to call them
-- ============================================================
-- F (X on a controller) favorites the tile you point at, and on a
-- controller LB and RB go to the previous and next tab. They're
-- named actions (Input.action), so players can change them in the
-- game's settings window. The menu decides what they do, and they
-- only do anything while it's open.
--
-- `words` names the keys for the tip line and the hover card, for
-- what the player last played with: "Click", "F", "Right-click" on
-- a keyboard and mouse; the controller's own buttons ("A", "X",
-- "Y", "LB/RB") on a controller. Each comes from the action's
-- keyText, so a key the player moved is named where it is now, and
-- one with no key there is left out.
-- ============================================================

local CATEGORY = "Spawn menu"

local favorite = Input.action("spawn_favorite", {
    keys = { "F" },
    buttons = { "X" },
    label = "Favorite what you point at",
    category = CATEGORY,
})
local previousTab = Input.action("spawn_previous_tab", {
    buttons = { "LeftShoulder" },
    label = "Previous tab",
    category = CATEGORY,
})
local nextTab = Input.action("spawn_next_tab", {
    buttons = { "RightShoulder" },
    label = "Next tab",
    category = CATEGORY,
})
-- The menus' own keys: A picks what has the focus, Y is the second
-- action on it (like right-click).
local pick = Input.action("ui_accept")
local more = Input.action("menu_secondary")

export type KeyActions = {
    favorite: () -> (),
    previousTab: () -> (),
    nextTab: () -> (),
}

-- What to call each key, nil for one that has no key there.
export type KeyWords = {
    pick: string?,
    favorite: string?,
    more: string?,
    tabs: string?,
}

local function bind(actions: KeyActions)
    favorite.pressed:connect(actions.favorite)
    previousTab.pressed:connect(actions.previousTab)
    nextTab.pressed:connect(actions.nextTab)
end

local function words(): KeyWords
    if Input.lastDevice() ~= "controller" then
        return { pick = "Click", favorite = favorite.keyText, more = "Right-click", tabs = nil }
    end
    local previous, following = previousTab.keyText, nextTab.keyText
    return {
        pick = pick.keyText,
        favorite = favorite.keyText,
        more = more.keyText,
        tabs = if previous and following then `{previous}/{following}` else nil,
    }
end

-- The tip line under the tiles: each key and what it does, on one
-- line ("Click to spawn · F to favorite · Right-click for more").
local function helpLine(): string
    local said = words()
    local parts = {}
    local function add(key: string?, does: string)
        if key then
            table.insert(parts, `{key} {does}`)
        end
    end
    add(said.pick, "to spawn")
    add(said.favorite, "to favorite")
    add(said.more, "for more")
    add(said.tabs, "to change tabs")
    return table.concat(parts, " · ")
end

return table.freeze({ bind = bind, words = words, helpLine = helpLine })
