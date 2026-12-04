--!strict

-- The player's own HUD: coins in the top right corner, a "+10" under them that fades when they
-- go up, and a health bar in the bottom left corner that follows health by itself.
local Coins = require("../shared/coins")

local corner = UI.panel({ anchor = "top_right", offset = { x = -32, y = 32 }, gap = 4 })
local coinsLabel = UI.label({ parent = corner, text = "", role = "heading" })
local gainLabel = UI.label({ parent = corner, text = "", visible = false })

UI.bar({
    anchor = "bottom_left",
    offset = { x = 32, y = -32 },
    value = LocalPlayer.bind.health,
    max = LocalPlayer.bind.maxHealth,
})

local function showCoins(coins: number)
    coinsLabel.text = `{coins} coins`
end

-- The gain shows for 2 seconds. A later gain starts the count again.
local gainShownUntil = 0
local function showGain(gain: number)
    gainLabel.text = `+{gain}`
    gainLabel.visible = true
    gainShownUntil = Timers.now() + 2
    Timers.after(2, function()
        if Timers.now() >= gainShownUntil then
            gainLabel.visible = false
        end
    end)
end

local function startHud()
    showCoins(LocalPlayer:getValue(Coins.KEY, 0))
    LocalPlayer.valueChanged:connect(function(key, value, old)
        if key ~= Coins.KEY or typeof(value) ~= "number" then
            return
        end
        showCoins(value)
        if typeof(old) == "number" and value > old then
            showGain(value - old)
        end
    end)
end

-- LocalPlayer is there once you've joined: a mod that loads before that waits for it.
if LocalPlayer:isValid() then
    startHud()
else
    Events.LocalPlayerSpawned:once(startHud)
end
