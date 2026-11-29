--!strict

-- What both sides of Base agree on.

-- A player asks to wear a body from the spawn list, by the item's
-- full id, like "bodies:robot". server/bodies.luau checks it.
local Wear: EventDescriptor<{ item: string }> = Net.define("base_wear", { item = "string" })

-- The server's answer: whether they wear it now, and why not.
local Wore: EventDescriptor<{ item: string, worn: boolean, reason: string }> =
    Net.define("base_wore", { item = "string", worn = "boolean", reason = "string" })

-- The server tells a player who died what got them: who, with
-- what, and the kind of damage ("fall", "drown", ...), each "" when
-- there's nothing to say. client/death.luau puts it on the card.
local Died: EventDescriptor<{ killer: string, weapon: string, kind: string, isSelf: boolean }> =
    Net.define("base_died", { killer = "string", weapon = "string", kind = "string", isSelf = "boolean" })

-- A player pressed the key for a freedom, like noclip: the server
-- turns it on or off for them, if this server lets them use it
-- (server/freedoms.luau).
local SwitchFreedom: EventDescriptor<{ name: string }> = Net.define("base_switch_freedom", { name = "string" })

return table.freeze({
    RESPAWN_SECONDS = 4, -- How long you stay dead before you come back.
    SwitchFreedom = SwitchFreedom,
    Wear = Wear,
    Wore = Wore,
    Died = Died,
})
