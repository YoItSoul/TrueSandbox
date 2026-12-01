--!strict

-- The spawn list is the same on both sides: see shared/bodies.luau.
require("../shared/bodies")

-- With no body picked by a mod that loaded first, everyone wears the
-- mannequin. A mod that loads after this one can pick another.
if Players.getBodyModel() == "" then
    Players.setBodyModel("bodies:open_mannequin")
end
