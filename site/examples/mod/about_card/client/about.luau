--!strict

-- What this mod is, what it runs on, and which mods it can use when a
-- server has them. A mod it only uses when it's there (an optional
-- dependency) is checked with Mod.isLoaded before it's used, and named
-- with Mod.nameOf, which gives nil for a mod that isn't loaded.
-- Each by its id, with a name to show while it isn't here.
local WORKS_WITH = { { id = "impacts", name = "Impacts" }, { id = "explosions", name = "Explosions" } }

local sizes = UI.getTheme().sizes
local card = UI.panel({ anchor = "top_left", offset = { x = 24, y = 24 }, box = "window", gap = sizes.gapSmall })
UI.label({ parent = card, text = `{Mod.nameOf(Mod.id) or Mod.id} {Mod.version}`, role = "heading" })
UI.label({ parent = card, text = `Made for API {Mod.apiVersion}, running on the game's {Game.version} (API {Game.apiVersion})`, role = "small" })
for _, other in WORKS_WITH do
    local isHere = Mod.isLoaded(other.id)
    local name = Mod.nameOf(other.id) or other.name
    UI.label({ parent = card, text = if isHere then `{name}: here, so it's used` else `{name}: not on this server` })
end
