--!strict

-- Your own left hand comes up into view while you hold Base's hand,
-- with a bolt of lightning from the palm out where you look.
--
-- Arms.pose turns bones of your first-person arms on top of what
-- they're doing: here the left upper arm swings forward and in (its
-- own y and z), bringing the hand up left of the middle of the view.
-- The bolt is a beam: its foot is tied to the hand with tieToArms,
-- so the game keeps it there however the arms move, and each frame
-- its tip is put out ahead, where you look, from where
-- Arms.bonePosition says the hand is.
local RAISED = { upperarm_l = vector.create(0, -50, 20) }
local BOLT: BeamOptions = {
    style = "lightning",
    width = 0.04,
    duration = 3600,
    brightness = 3,
    color = Color.new(0.55, 0.75, 1),
}
local BOLT_REACH = 6

Arms.pose("palm_bolt", RAISED, { blendSeconds = 0.3 })

local bolt: BeamHandle? = nil

Events.Update:connect(function()
    local at = Arms.bonePosition("hand_l")
    if not at then
        return
    end
    local tip = at + LocalPlayer.lookDirection * BOLT_REACH
    if bolt and bolt:isValid() then
        bolt.to = tip
    else
        local made = Effects.beam(at, tip, BOLT)
        made:tieToArms("from", "hand_l")
        bolt = made
    end
end)
