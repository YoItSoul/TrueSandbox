--!strict

-- ============================================================
-- Vehicles: what both sides need to know
-- ============================================================
-- You get in and out with the game's use key (Use): the server sees
-- which vehicle you look at. Your game asks for other seats with crouch
-- (Ctrl) and a seat's number, and the server decides: a game mode can
-- turn seat switching off, and any mod can keep someone out of a seat
-- and say why (the "vehicles:setup" and "vehicles:taking_seat"
-- messages, in server/vehicles.luau). When it does, the server tells
-- your game why, and your game shows it.
-- ============================================================

local ChangeSeat: NetDescriptor<{ seat: number }> = Net.define("vehicles_change_seat", {
    seat = "number",
})

local SeatRefused: NetDescriptor<{ reason: string }> = Net.define("vehicles_seat_refused", {
    reason = "string",
})

return table.freeze({
    ChangeSeat = ChangeSeat,
    SeatRefused = SeatRefused,
})
