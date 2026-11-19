--!strict

-- Looks through the camera tagged "shot" once it's here: its place, its turn, its lens and its
-- focus. Only this player's view changes; their body stays where it is. Destroying the rig would
-- bring their own eyes back.
local view: CameraRig? = nil

Events.Update:connect(function()
    local shot = Entities.withTag("shot")[1]
    if shot and not view then
        view = Cameras.rig({ layer = "scene", through = shot })
    end
end)
