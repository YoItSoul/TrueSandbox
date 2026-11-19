--!strict

-- No spawning while the round is on. Here the round is always on.
local roundIsRunning = true

Events.SpawnRequested:connect(function(request)
    if roundIsRunning then
        request.allowed = false
        request.reason = "No spawning while the round is on."
    end
end)
