--!strict

local Constants = {
    POISON_ZONE_CENTER = vector.create(0, 1, -6),
    POISON_ZONE_RADIUS = 4,
    POISON_DAMAGE = 5,
    POISON_INTERVAL_SECONDS = 1,
    LOW_HEALTH_FRACTION = 0.25,
}

return table.freeze(Constants)
