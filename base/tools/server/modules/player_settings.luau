--!strict

-- ============================================================
-- Each player's own settings for a tool
-- ============================================================
-- What a player picked in the tool menu, kept while they play and
-- forgotten just after they leave, so no tool has to remember to forget
-- players itself. Just after: every part of the tools hears that they
-- left first, so letting go of what they held still reads their
-- settings.
--
--   local settings = PlayerSettings.new(function()
--       return { speed = 1 }
--   end)
--   settings.set(player, { speed = 2 })
--   settings.of(player).speed -- 2, or 1 for someone who never picked
--
-- of gives the player's settings, made from the defaults the first
-- time they're asked for, so a tool can change them in place.

export type PlayerSettings<T> = {
    of: (player: Player) -> T,
    set: (player: Player, settings: T) -> (),
}

local PlayerSettings = {}

function PlayerSettings.new<T>(defaults: () -> T): PlayerSettings<T>
    local byPlayer: { [string]: T } = {}
    Events.PlayerLeft:connect(function(player)
        local matchId = player.matchId
        Timers.after(0, function()
            byPlayer[matchId] = nil
        end)
    end)
    local function of(player: Player): T
        local settings = byPlayer[player.matchId]
        if settings == nil then
            settings = defaults()
            byPlayer[player.matchId] = settings
        end
        return settings
    end
    local function set(player: Player, settings: T)
        byPlayer[player.matchId] = settings
    end
    return { of = of, set = set }
end

return table.freeze(PlayerSettings)
