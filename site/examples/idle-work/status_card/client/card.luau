--!strict

-- Your health and speed in the top right corner, without running each frame. Health shows again
-- when it changes. Speed changes all the time, so it's looked at four times a second, which is
-- as often as anyone can read it.

local card = UI.panel({ anchor = "top_right", offset = { x = -32, y = 32 }, gap = 4 })
local healthLabel = UI.label({ parent = card, text = "", role = "heading" })
local speedLabel = UI.label({ parent = card, text = "" })

local function showHealth()
    healthLabel.text = `Health {math.ceil(LocalPlayer.health)}`
end

-- Your player only exists once you spawn, and stays the same player after, so we listen once.
-- Showing the health right away picks up what changed before we listened.
local isListening = false
local function listenToHealth()
    if not LocalPlayer:isValid() then
        return
    end
    if not isListening then
        isListening = true
        LocalPlayer.healthChanged:connect(showHealth)
    end
    showHealth()
end

Events.LocalPlayerSpawned:connect(listenToHealth)
listenToHealth()

Timers.every(0.25, function()
    if LocalPlayer:isValid() then
        speedLabel.text = `Speed {math.round(vector.magnitude(LocalPlayer.velocity))} m/s`
    end
end)
