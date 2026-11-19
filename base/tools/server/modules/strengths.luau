--!strict

-- ============================================================
-- The tool gun: how strong new joints are
-- ============================================================
-- Every joining tool (Weld, Rope and Pulley, Winch, Hinge, Hydraulic)
-- has a Strength in the tool menu: how many times the weight of the
-- heavier of the two objects the joint can take before it snaps. A weld
-- between a 5 kg and a 20 kg crate at 10 holds 200 kg hanging off it,
-- and a car's wheels at 10 hold up ten times the car. A crash or a
-- blast pulls far harder than weight, so that's what usually breaks a
-- build. The top of the slider is Unbreakable.
--
-- The engine takes a strength in kilograms
-- (Physics.weld(a, b, { strength = 100 })), or false for a joint that
-- never snaps, and tells every mod when one does (Events.JointBroken).
-- Base's breakables mod plays the snap.
-- ============================================================

local Shared = require("../../shared/tools")
local PlayerSettings = require("./player_settings")

local JOINING_TOOLS = table.freeze({ Weld = true, Rope = true, Winch = true, Hinge = true, Hydraulic = true } :: { [string]: boolean })

-- Each player's Strength for each joining tool, by the tool's name.
local strengthsByTool = PlayerSettings.new(function(): { [string]: number }
    return {}
end)

-- Never trust a message blindly: the tool must be a joining tool, and
-- the strength within the slider's range. (Numbers from players always
-- arrive as real numbers, never NaN or infinity.)
Net.listen(Shared.StrengthSettings, function(player, wanted)
    if not JOINING_TOOLS[wanted.tool] then
        return
    end
    local strength = math.clamp(wanted.strength, Shared.STRENGTH.least, Shared.STRENGTH.unbreakable)
    strengthsByTool.of(player)[wanted.tool] = strength
end)

-- The heavier of the two, counting only the loose one when the other is
-- frozen: a frozen beam holds anything, so it's what hangs off it that
-- counts. The heavier, not the lighter, so a heavy car on light wheels
-- doesn't fall off them.
local function heavierMass(first: ServerEntity, second: ServerEntity): number
    if first.frozen ~= second.frozen then
        return if first.frozen then second.mass else first.mass
    end
    return math.max(first.mass, second.mass)
end

-- What a joining tool gives Physics.weld, rope, hinge, or piston:
-- kilograms, or false for a joint that never snaps. `tool` is the name
-- of the tool whose Strength counts (a pulley uses the Rope's).
local function strengthFor(player: ServerPlayer, tool: string, first: ServerEntity, second: ServerEntity): number | false
    local times = strengthsByTool.of(player)[tool] or Shared.STRENGTH.default
    if times >= Shared.STRENGTH.unbreakable then
        return false
    end
    return times * heavierMass(first, second)
end

return table.freeze({ strengthFor = strengthFor })
