--!strict

local SpawnCrateRequest: NetDescriptor<{ model: string }> = Net.define("spawn_crate", {
    model = "string",
})

return table.freeze({
    SpawnCrateRequest = SpawnCrateRequest,
})
