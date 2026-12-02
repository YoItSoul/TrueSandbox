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
-- `hints` is the keys line under the tiles (key_hints.luau): each
-- key drawn as the player sees it (UI.keyIcon), or words for what
-- has no key of its own, like "Click". `marked` writes the keys for
-- rich text, for the hover card and the tile menu: "Click",
-- "<key=spawn_favorite>", "Right-click" on a keyboard and mouse;
-- the controller's own buttons on a controller. Both follow what
-- the player last played with and the keys they chose, and leave
-- out a key with nothing there.
-- ============================================================

local CATEGORY = "Spawn menu"

local favorite = Input.action("spawn_favorite", {
    keys = { "F" },
    buttons = { "X" },
    title = "Favorite what you point at",
    category = CATEGORY,
})
local previousTab = Input.action("spawn_previous_tab", {
    buttons = { "LeftShoulder" },
    title = "Previous tab",
    category = CATEGORY,
})
local nextTab = Input.action("spawn_next_tab", {
    buttons = { "RightShoulder" },
    title = "Next tab",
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

-- Each key in rich text, nil for one that has no key there.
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

-- An action's key drawn in rich text, or nil with no key there.
local function drawnKey(action: InputAction): string?
    return if action.keyText then `<key={action.name}>` else nil
end

local function marked(): KeyWords
    if Input.lastDevice() ~= "controller" then
        return { pick = "Click", favorite = drawnKey(favorite), more = "Right-click", tabs = nil }
    end
    local previous, following = drawnKey(previousTab), drawnKey(nextTab)
    return {
        pick = drawnKey(pick),
        favorite = drawnKey(favorite),
        more = drawnKey(more),
        tabs = if previous and following then `{previous} {following}` else nil,
    }
end

-- One hint on the keys line: words first, like "Click", then the
-- actions whose keys are drawn as icons, then what it does.
export type Hint = { words: string?, actions: { string }, does: string }

-- A hint whose keys are drawn, left out when one has no key here.
local function addDrawn(hints: { Hint }, actions: { InputAction }, does: string)
    local names = {}
    for _, action in actions do
        if not action.keyText then
            return
        end
        table.insert(names, action.name)
    end
    table.insert(hints, { actions = names, does = does })
end

-- The keys line under the tiles: "Click to spawn  [F] to favorite
-- Right-click for more" on a keyboard and mouse, and the
-- controller's own buttons on a controller.
local function hints(): { Hint }
    local shown: { Hint } = {}
    if Input.lastDevice() ~= "controller" then
        table.insert(shown, { words = "Click", actions = {}, does = "to spawn" })
        addDrawn(shown, { favorite }, "to favorite")
        table.insert(shown, { words = "Right-click", actions = {}, does = "for more" })
        return shown
    end
    addDrawn(shown, { pick }, "to spawn")
    addDrawn(shown, { favorite }, "to favorite")
    addDrawn(shown, { more }, "for more")
    addDrawn(shown, { previousTab, nextTab }, "to change tabs")
    return shown
end

return table.freeze({ bind = bind, marked = marked, hints = hints })
