--!strict

-- ============================================================
-- The spawn menu: the favorite key
-- ============================================================
-- F favorites the tile you point at. It's a named action
-- (Input.action), so players can change the key in the game's
-- settings window. The menu decides what it does.
-- ============================================================

local CATEGORY = "Spawn menu"

export type KeyActions = {
    favorite: () -> (),
}

local function bind(actions: KeyActions)
    local favorite = Input.action("spawn_favorite", {
        keys = { "F" },
        label = "Favorite what you point at",
        category = CATEGORY,
    })
    favorite.pressed:connect(actions.favorite)
end

return table.freeze({ bind = bind })
