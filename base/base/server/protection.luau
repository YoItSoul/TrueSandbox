--!strict

-- ============================================================
-- Whose things are whose
-- ============================================================
-- The game's own rule, entity:allows, keeps everyone's things
-- theirs: a player may grab, tool, or remove their own things,
-- things someone shares with them, and things nobody owns, and
-- the host may change anything. Nobody may grab people or the map.
-- The hand, carry, the tool gun, and the interaction menu all ask
-- entity:allows, so this one rule covers them all.
--
-- A game mode that wants everything open to everyone posts, on
-- the server:
--
--   Messages.post("base:protection", { on = false })
--
-- and { on = true } closes it again. While it's off, Base decides
-- who may change what (Entities.onAllows) and says yes to
-- everything the game asks about. People and the map are never
-- asked about: nobody grabs them either way. While it's on, Base
-- steps aside, so a protection mod of your own can decide instead.
-- ============================================================

local opened: Connection? = nil

local function setProtected(isProtected: boolean)
    if isProtected and opened then
        opened:disconnect()
        opened = nil
    elseif not isProtected and not opened then
        opened = Entities.onAllows(function()
            return true
        end)
    end
end

local protection = { on = true }

Messages.takeSettings("base:protection", protection, {
    changed = function()
        setProtected(protection.on)
    end,
})
