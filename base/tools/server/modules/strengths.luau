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

-- The heavier of the two, counting only the loose one when the other is
-- frozen: a frozen beam holds anything, so it's what hangs off it that
-- counts. The heavier, not the lighter, so a heavy car on light wheels
-- doesn't fall off them.
local function heavierMass(first: Entity, second: Entity): number
    if first.frozen ~= second.frozen then
        return if first.frozen then second.mass else first.mass
    end
    return math.max(first.mass, second.mass)
end

-- What a joining tool gives Physics.weld, rope, hinge, or piston:
-- kilograms, or false for a joint that never snaps. `times` is the
-- tool's Strength setting (a pulley uses the Rope's), already fitted
-- to its slider by Tools.use.
local function strengthFor(times: number, first: Entity, second: Entity): number | false
    if times >= Shared.STRENGTH.unbreakable then
        return false
    end
    return times * heavierMass(first, second)
end

return table.freeze({ strengthFor = strengthFor })
