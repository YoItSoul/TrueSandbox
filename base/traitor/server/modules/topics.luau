--!strict

-- ============================================================
-- Traitor: what other mods tell the round
-- ============================================================
-- Every base map posts where players start, "map:spawns". Maps built
-- from scripts also post where weapons and ammo lie,
-- "map:pickup_spots" (see modules/pickup_spots.luau). Any mod can end
-- the round with "traitor:end_round". Their shapes check what arrives:
-- a message that doesn't fit is left out, and one line in the log
-- names the mod that sent it, instead of a mistake breaking the round.

export type SpawnPoint = { x: number, y: number, z: number, facing: number?, team: string? }
export type MapSpawns = { points: { SpawnPoint } }

local MapSpawns: MessageDescriptor<MapSpawns> = Messages.define("map:spawns", {
    points = { { x = "number", y = "number", z = "number", facing = "number?", team = "string?" } },
})

export type PickupSpot = {
    x: number,
    y: number,
    z: number,
    kind: string,
    facing: number?,
    weapon: string?,
    chance: number?,
}
export type MapPickupSpots = { spots: { PickupSpot } }

local MapPickupSpots: MessageDescriptor<MapPickupSpots> = Messages.define("map:pickup_spots", {
    spots = {
        {
            x = "number",
            y = "number",
            z = "number",
            kind = "string",
            facing = "number?",
            weapon = "string?",
            chance = "number?",
        },
    },
})

-- why is said to everyone; winner, "crew" or "traitor", is for the
-- story (the round's own win checks give it).
export type EndRound = { why: string?, winner: string? }

local EndRound: MessageDescriptor<EndRound> = Messages.define("traitor:end_round", {
    why = "string?",
    winner = "string?",
})

return table.freeze({
    MapSpawns = MapSpawns,
    MapPickupSpots = MapPickupSpots,
    EndRound = EndRound,
})
