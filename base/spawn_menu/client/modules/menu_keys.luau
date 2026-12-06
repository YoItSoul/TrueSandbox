--!strict

-- ============================================================
-- The spawn menu: its keys
-- ============================================================
-- F (X on a controller) favorites the tile you point at, "/" puts
-- the keyboard in the search, and LB and RB (on a controller) go to
-- the previous and next tab. They're
-- named actions (Input.action), so players can change them in the
-- game's settings window. The menu decides what they do, and they
-- only do anything while it's open.
-- ============================================================

local CATEGORY = "Spawn menu"

local favorite = Input.action("spawn_favorite", {
    keys = { "F" },
    buttons = { "X" },
    title = "Favorite what you point at",
    category = CATEGORY,
})
local searchKey = Input.action("spawn_search", {
    keys = { "Slash" },
    title = "Search the spawn menu",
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

export type KeyActions = {
    favorite: () -> (),
    previousTab: () -> (),
    nextTab: () -> (),
    search: () -> (),
}

local function bind(actions: KeyActions)
    favorite.pressed:connect(actions.favorite)
    previousTab.pressed:connect(actions.previousTab)
    nextTab.pressed:connect(actions.nextTab)
    searchKey.pressed:connect(actions.search)
end

return table.freeze({ bind = bind })
