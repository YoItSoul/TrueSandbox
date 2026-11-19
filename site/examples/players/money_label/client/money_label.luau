--!strict

-- Your money in the top right corner, changed whenever the server changes it.
local moneyLabel = UI.label({ anchor = "top_right", offset = { x = -32, y = 32 }, text = "", role = "heading" })

local function showMoney()
    moneyLabel.text = `${LocalPlayer:getValue("money") or 0}`
    LocalPlayer.valueChanged:connect(function(key, value)
        if key == "money" then
            moneyLabel.text = `${value or 0}`
        end
    end)
end

-- LocalPlayer is there once you've joined: a mod loaded before that waits for it.
if LocalPlayer:isValid() then
    showMoney()
else
    Events.LocalPlayerSpawned:once(showMoney)
end
