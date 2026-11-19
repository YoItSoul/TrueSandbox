--!strict

local CrateModels = require("../shared/crate_models")
local RemoteEvents = require("../shared/remote_events")

local SPAWN_OFFSET = vector.create(0, 1, 2)
local SPAWN_OPTIONS = table.freeze({ tags = table.freeze({ "crate" }) } :: EntitySpawnOptions)

Net.listen(RemoteEvents.SpawnCrateRequest, function(sender, payload)
    if not sender.isAlive or sender.isSpectating then
        return
    end
    if not CrateModels.isAllowed(payload.model) then
        Log.warn(`{sender.name} requested a model that is not allowed: {payload.model}`)
        return
    end

    Entities.spawn(payload.model, sender.position + SPAWN_OFFSET, SPAWN_OPTIONS)
end)
