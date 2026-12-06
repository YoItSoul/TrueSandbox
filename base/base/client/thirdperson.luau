--!strict

-- ============================================================
-- thirdperson
-- ============================================================
-- Type `thirdperson` in the console to watch yourself from behind and
-- above, looking where you look, and again to go back to your eyes.
-- It's a cheat, so it works only while the server has `sv_cheats 1`
-- (server/cheats.luau); when that goes back to 0, you're back in first
-- person.
-- ============================================================

local rig: CameraRig? = nil

local function cheatsOn(): boolean
    return LocalPlayer:isValid() and LocalPlayer:getValue("sv_cheats") == true
end

local function backToFirstPerson()
    if rig then
        rig:destroy()
        rig = nil
    end
end

Console.command("thirdperson", { help = "thirdperson: watch yourself from behind, or go back to your eyes (needs sv_cheats 1)" }, function(_text)
    if rig then
        backToFirstPerson()
        Log.info("Back to first person.")
    elseif not cheatsOn() then
        Log.info("thirdperson is a cheat: it needs sv_cheats 1 on this server, which the host or an admin can set.")
    else
        rig = Cameras.rig({ turnWith = "look", distance = 3, offset = vector.create(0, 0.6, 0), collide = true })
        Log.info("Third person. Type thirdperson again to go back.")
    end
end)

Events.Update:connect(function()
    if rig and not cheatsOn() then
        backToFirstPerson()
        Log.info("sv_cheats went back to 0, so you're in first person again.")
    end
end)
