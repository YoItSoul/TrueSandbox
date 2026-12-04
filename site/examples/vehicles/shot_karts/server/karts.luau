--!strict

-- What vehicle damage looks like, beside the open kart example's kart.
-- On the left, a kart that lost its nose to gunfire, the piece lying in
-- front of it, and its front left wheel shot flat. On the right, a kart
-- that ran out of health: its parts blown off, its wheels flat, burnt.
Messages.post("vehicle_damage:define", { model = "open_kart:kart", parts = { nose = 30, engine = 60 }, wheels = 25 })

local shot = Entities.spawn("open_kart:kart", vector.create(-2.2, 0.05, -3.2), { rotation = vector.create(0, 20, 0) })
Timers.after(0.5, function()
    shot:setPart("nose", "none")
    shot:setWheelFlat(1, true)
end)
Entities.spawn("open_kart:kart_nose", vector.create(-1.6, 0.1, -1.9), { rotation = vector.create(0, 70, 90) })

local wreck = Entities.spawn("open_kart:kart", vector.create(2.2, 0.05, -3.2), { rotation = vector.create(0, -20, 0) })
Damage.deal(wreck, 1000)
