--!strict

local SpawnCrateRequest: EventDescriptor<{ model: string }> = Net.define("spawn_crate", {
    model = "string",
})

return table.freeze({
    SpawnCrateRequest = SpawnCrateRequest,
})
