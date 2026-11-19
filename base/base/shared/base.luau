--!strict

-- What both sides of Base agree on.

-- A player asks to wear a body from the spawn list, by the item's
-- full id, like "bodies:robot". server/bodies.luau checks it.
local Wear: EventDescriptor<{ item: string }> = Net.define("base_wear", { item = "string" })

-- The server's answer: whether they wear it now, and why not.
local Wore: EventDescriptor<{ item: string, worn: boolean, reason: string }> =
    Net.define("base_wore", { item = "string", worn = "boolean", reason = "string" })

return table.freeze({
    RESPAWN_SECONDS = 4, -- How long you stay dead before you come back.
    Wear = Wear,
    Wore = Wore,
})
