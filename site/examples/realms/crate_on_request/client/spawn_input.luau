--!strict

local CrateModels = require("../shared/crate_models")
local RemoteEvents = require("../shared/remote_events")

local SPAWN_ACTION = "spawn_crate"
local CONFIRM_SOUND = "ui_click"

local spawnCrate = Input.action(SPAWN_ACTION)

spawnCrate.pressed:connect(function()
    Net.send(RemoteEvents.SpawnCrateRequest, { model = CrateModels.SMALL })
    Sounds.play(CONFIRM_SOUND)
end)
