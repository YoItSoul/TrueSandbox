--!strict

-- ============================================================
-- Click to walk, click Pip to talk
-- ============================================================
-- Cameras.pick finds what's under the mouse pointer. A click on the
-- ground asks the server to walk you there (it walks you along the
-- navigation path; a movement key stops it). A click on Pip from
-- close by asks the server what you can do with what you're looking
-- at, which is Pip, since you face the pointer, and runs "Talk".
-- The dot where you clicked goes once you've stopped walking, the
-- only thing here that's checked every frame.
-- ============================================================

local Iso = require("../shared/iso")

local TALK = "iso_camera_test:talk"
local TALK_REACH_METERS = 3.5
local MARKER_LIFT = vector.create(0, 0.3, 0)

local pip: Entity? = nil
local marker: UIWorldLabel? = nil

Net.listen(Iso.PipIs, function(data)
    pip = data.pip
end)

local function talk()
    Interactions.ask(function(offer)
        for _, interaction in offer.interactions do
            if interaction.name == TALK then
                Interactions.run(TALK)
            end
        end
    end)
end

-- A small dot where you clicked, gone once you get there.
local function markSpot(position: vector)
    if marker then
        marker:destroy()
    end
    marker = UI.worldLabel({ text = "●", position = position + MARKER_LIFT, textSize = 18, color = Color.fromHex("#7fd4ff") })
end

local function walkTo(position: vector)
    Net.send(Iso.WalkTo, { position = position })
    markSpot(position)
end

Input.action("iso_walk", { keys = { "MouseLeft" }, label = "Walk or talk", category = "Iso Camera Test" }).pressed:connect(function()
    local hit = Cameras.pick()
    if not hit or not LocalPlayer:isValid() then
        return
    end
    local onPip = pip ~= nil and hit.entity == pip
    if not onPip then
        walkTo(hit.point)
    elseif vector.magnitude((pip :: Entity).position - LocalPlayer.position) <= TALK_REACH_METERS then
        talk()
    else
        walkTo((pip :: Entity).position)
    end
end)

-- On a controller there's no pointer: aim at Pip with the right
-- stick and press Y. The server finds Pip from where you face.
Input.action("iso_talk", { buttons = { "Y" }, label = "Talk to who you face", category = "Iso Camera Test" }).pressed:connect(talk)

Events.Update:connect(function()
    if marker and not LocalPlayer.isWalking then
        marker:destroy()
        marker = nil
    end
end)
