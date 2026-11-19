--!strict

-- ============================================================
-- Traitor: gear
-- ============================================================
-- What traitors and the inspector can spend their marks on, and the
-- messages for buying and using it. Each item's name is also the
-- name of the weapon or tool it puts with your weapons
-- (shared/gear_weapons.luau). The server decides everything: the
-- client only asks.

export type Item = {
    name: string,
    title: string,
    role: string,
    cost: number,
    about: string,
    howToUse: string,
}

local ITEMS: { Item } = {
    {
        name = "quiet_pistol",
        title = "Quiet pistol",
        role = "traitor",
        cost = 1,
        about = "A pistol whose shots are only heard up close.",
        howToUse = "It goes with your pistols. Take it out when you want it.",
    },
    {
        name = "wall_charge",
        title = "Wall charge",
        role = "traitor",
        cost = 2,
        about = "Stick it on a wall or the floor. It beeps faintly for 20 seconds, then goes off.",
        howToUse = "Take it out, then click a wall or the floor close by to stick it there.",
    },
    {
        name = "decoy",
        title = "Decoy",
        role = "traitor",
        cost = 1,
        about = "A box that fires make-believe gunshots for half a minute.",
        howToUse = "Take it out, then click to set it down where you look.",
    },
    {
        name = "med_kit",
        title = "Med kit",
        role = "inspector",
        cost = 1,
        about = "Set it down; anyone who uses it heals a little at a time.",
        howToUse = "Take it out, then click to set it down where you look.",
    },
    {
        name = "tracker_dart",
        title = "Tracker dart",
        role = "inspector",
        cost = 1,
        about = "A dart gun with two darts. See where the player you hit is for 60 seconds.",
        howToUse = "Take it out and shoot a player with it.",
    },
}

-- From a player: buy one item by name.
local Buy: EventDescriptor<{ item: string }> = Net.define("traitor_buy", { item = "string" })
-- To the inspector: where the player their dart marked is now.
local Tracked: EventDescriptor<{ matchId: string, name: string, position: vector, seconds: number }> =
    Net.define(
        "traitor_tracked",
        { matchId = "string", name = "string", position = "vector", seconds = "number" }
    )
-- To a buyer: which item they asked for, whether they got it, and how
-- it went, in a few words.
local Bought: EventDescriptor<{ item: string, isBought: boolean, text: string }> =
    Net.define("traitor_bought", { item = "string", isBought = "boolean", text = "string" })
-- To a player using gear: why it didn't work, in a few words. The gear
-- is kept.
local CantUse: EventDescriptor<{ text: string }> = Net.define("traitor_cant_use", { text = "string" })

local function find(name: string): Item?
    for _, item in ITEMS do
        if item.name == name then
            return item
        end
    end
    return nil
end

return table.freeze({
    ITEMS = ITEMS,
    find = find,
    Buy = Buy,
    Tracked = Tracked,
    Bought = Bought,
    CantUse = CantUse,
    -- How many marks traitors and the inspector start a round with.
    STARTING_MARKS = 2,
})
