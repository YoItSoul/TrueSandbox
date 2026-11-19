--!strict

-- Burning, which only the player it's on is told about. What it does is up to your mod: this
-- one just lasts 8 seconds. Everyone here catches fire as the mod loads, to show the icon.
local BURNING = Status.define("burning", { duration = 8, visibleTo = "owner" })

for _, player in Players.all() do
    Status.apply(player, BURNING)
end
