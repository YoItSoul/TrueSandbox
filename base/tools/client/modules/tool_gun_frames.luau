--!strict

-- ============================================================
-- Frames that matter only while the tool gun is out
-- ============================================================
-- Most of the tool gun's views look at something each frame, but
-- only while the gun is out. Each one hands `whileOut` a function
-- that connects its own frame listener, so the profiler still names
-- the view's own file. Drawing the tool gun connects them all, and
-- putting it away (or having it taken) drops them, so
-- holding anything else costs nothing here.
--
-- After the gun goes away they run one more frame, so each view sees
-- it's gone and tidies up: hides its strip, closes its window, or
-- stops a drag.
-- ============================================================

local Shared = require("../../shared/tools")

type Connect = () -> Connection

local connectors: { Connect } = {}
local running: { Connection } = {}
local watcher: Connection? = nil
local isClosing = false

-- Before you've spawned there's no local player to ask.
local function isHoldingToolGun(): boolean
    if not LocalPlayer:isValid() then
        return false
    end
    local weapon = LocalPlayer.activeWeapon
    return weapon ~= nil and weapon.name == Shared.Weapon.name
end

local function stopAll()
    for _, connection in running do
        connection:disconnect()
    end
    table.clear(running)
    if watcher then
        watcher:disconnect()
        watcher = nil
    end
end

-- The first frame without the gun lets the views tidy up; the next
-- one stops them.
local function watch()
    if isHoldingToolGun() then
        isClosing = false
    elseif isClosing then
        stopAll()
    else
        isClosing = true
    end
end

local function follow()
    if isHoldingToolGun() and not watcher then
        isClosing = false
        for _, connect in connectors do
            table.insert(running, connect())
        end
        watcher = Events.Update:connect(watch)
    end
end

local function whileOut(connect: Connect)
    table.insert(connectors, connect)
    if watcher then
        table.insert(running, connect())
    end
    follow()
end

Events.ActiveWeaponChanged:connect(function(player)
    if LocalPlayer:isValid() and player.matchId == LocalPlayer.matchId then
        follow()
    end
end)
Events.LocalPlayerSpawned:connect(follow)

return table.freeze({ whileOut = whileOut })
