--!strict

-- ============================================================
-- The tool gun: winches
-- ============================================================
-- A winch is a rope you can reel in and let out with keys. Lasso
-- two objects with the Winch tool and they're tied with a rope as
-- long as the gap between them. Hold your "reel in" key and the
-- rope gets shorter, pulling them together; hold "reel out" and it
-- gets longer. Lift a crate with a winch tied to a frozen beam,
-- drag a cart up a ramp, and so on.
--
-- The keys come from the tool menu (client/tool_menu.luau) and are
-- bound with key_binds.luau, so each winch keeps the keys it was
-- made with. This module also keeps each player's winch settings.
-- ============================================================

local Shared = require("../../shared/tools")
local KeyBinds = require("./key_binds")
local PlayerSettings = require("./player_settings")

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================

local SHORTEST = 0.3 -- A winch never reels in shorter than this, in meters.
local LONGEST = 60 -- or out longer than this.
local SLOWEST = 0.5 -- Reeling speed limits, in meters per second.
local FASTEST = 5

-- ============================================================
-- 2. Each player's settings
-- ============================================================

export type WinchSettings = { reelIn: string, reelOut: string, speed: number }

local playerSettings = PlayerSettings.new(function(): WinchSettings
    return { reelIn = "", reelOut = "", speed = 1 }
end)

Net.listen(Shared.WinchSettings, function(player, wanted)
    playerSettings.set(player, {
        reelIn = string.sub(wanted.reelIn, 1, 24),
        reelOut = string.sub(wanted.reelOut, 1, 24),
        speed = math.clamp(wanted.speed, SLOWEST, FASTEST),
    })
end)

-- ============================================================
-- 3. Making a winch
-- ============================================================
-- Each winch remembers its rope, its speed, and which way it's
-- reeling right now: -1 in, 1 out, 0 still. Holding both keys
-- cancels out.

type Winch = { rope: ServerJoint, speed: number, reelingIn: boolean, reelingOut: boolean }

local winches: { Winch } = {}

local function bindKey(owner: ServerPlayer, winch: Winch, key: string, isReelIn: boolean)
    if key == "" then
        return
    end
    KeyBinds.bind(owner, key, false, function()
        return winch.rope:isValid()
    end, function(active)
        if isReelIn then
            winch.reelingIn = active
        else
            winch.reelingOut = active
        end
    end)
end

-- `strength` is the Winch tool's Strength, in kilograms (false: it never
-- snaps), from server/modules/strengths.luau.
local function fitWinch(owner: ServerPlayer, first: ServerEntity, second: ServerEntity, strength: number | false): ServerJoint
    local settings = playerSettings.of(owner)
    local rope = Physics.rope(first, second, { strength = strength })
    local winch: Winch = { rope = rope, speed = settings.speed, reelingIn = false, reelingOut = false }
    table.insert(winches, winch)
    bindKey(owner, winch, settings.reelIn, true)
    bindKey(owner, winch, settings.reelOut, false)
    return rope
end

-- ============================================================
-- 4. Reeling, every physics step
-- ============================================================

Events.FixedUpdate:connect(function(deltaSeconds)
    for index = #winches, 1, -1 do
        local winch = winches[index]
        if not winch.rope:isValid() then
            table.remove(winches, index)
        else
            local direction = (if winch.reelingOut then 1 else 0) - (if winch.reelingIn then 1 else 0)
            if direction ~= 0 then
                local length = (winch.rope.length or SHORTEST) + direction * winch.speed * deltaSeconds
                winch.rope.length = math.clamp(length, SHORTEST, LONGEST)
            end
        end
    end
end)

return table.freeze({ fitWinch = fitWinch })
