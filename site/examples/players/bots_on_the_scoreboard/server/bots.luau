--!strict

-- Fills the game up to four players with bots, and walks each one a few steps.
-- A bot is a player with nobody behind it: Players.all() lists it, PlayerJoined fires for it,
-- and the scoreboard shows "BOT" where its ping would be.
local WANTED = 4
local AHEAD: MoveInput = { forward = 1, right = 0, jump = false, run = false, crouch = false }
local STILL: MoveInput = { forward = 0, right = 0, jump = false, run = false, crouch = false }

Timers.after(0.5, function()
    for number = 1, WANTED - Players.count() do
        local bot = Players.addBot({ name = `Helper {number}` })
        bot:teleport(vector.create(-18 + number * 2, 1, 20))
        bot.lookDirection = vector.create(0, 0, 1)
        bot.moveInput = AHEAD
        Timers.after(1, function()
            if bot:isValid() then
                bot.moveInput = STILL
            end
        end)
    end
end)
