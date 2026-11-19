--!strict

-- A player asks to switch their light; the server decides and stores
-- it as the player's "weapon_light" value, which every player sees.
local Switch: EventDescriptor<{}> = Net.define("weapon_light_switch", {})

return table.freeze({ Switch = Switch, VALUE = "weapon_light" })
