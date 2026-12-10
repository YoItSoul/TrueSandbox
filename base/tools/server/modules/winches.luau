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

local KeyBinds = require("./key_binds")

-- ============================================================
-- 1. Numbers you can tune
-- ============================================================

local SHORTEST = 0.3 -- A winch never reels in shorter than this, in meters.
local LONGEST = 60 -- or out longer than this.

-- ============================================================
-- 2. The settings
-- ============================================================
-- They come from the Winch's card in the tool menu (the list is in
-- shared/tools.luau), fitted to it by Tools.use.

-- firstPoint and secondPoint are where the rope is tied on each end:
-- where the player lassoed them.
export type WinchSettings = { reelIn: string, reelOut: string, speed: number, firstPoint: vector, secondPoint: vector }

-- ============================================================
-- 3. Making a winch
-- ============================================================
-- Each winch remembers its rope, its speed, and which way it's
-- reeling right now: -1 in, 1 out, 0 still. Holding both keys
-- cancels out.

type Winch = { rope: ServerJoint, speed: number, reelingIn: boolean, reelingOut: boolean }

local winches: { Winch } = {}
-- Only while there's a winch does it run each tick (section 4).
local followWinches: () -> ()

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
local function fitWinch(
    owner: ServerPlayer,
    first: Entity | EntityBone,
    second: Entity | EntityBone,
    strength: number | false,
    settings: WinchSettings
): ServerJoint
    local rope = Physics.rope(first, second, {
        strength = strength,
        firstPoint = settings.firstPoint,
        secondPoint = settings.secondPoint,
    })
    local winch: Winch = { rope = rope, speed = settings.speed, reelingIn = false, reelingOut = false }
    table.insert(winches, winch)
    followWinches()
    bindKey(owner, winch, settings.reelIn, true)
    bindKey(owner, winch, settings.reelOut, false)
    return rope
end

-- ============================================================
-- 4. Reeling, every physics step
-- ============================================================

local tickListener: Connection? = nil

local function everyTick(deltaSeconds: number)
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
    if #winches == 0 and tickListener then
        tickListener:disconnect()
        tickListener = nil
    end
end

function followWinches()
    if not tickListener then
        tickListener = Events.FixedUpdate:connect(everyTick)
    end
end

return table.freeze({ fitWinch = fitWinch })
