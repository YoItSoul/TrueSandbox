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
-- you why with a toast. The horn key asks the server
-- to sound the horn while it's held, and the server plays it from the
-- vehicle, so everyone near hears it. The server also tells your game
-- whether to show the driver's speed readout.
-- ============================================================

local ChangeSeat: NetDescriptor<{ seat: number }> = Net.define("vehicles_change_seat", {
    seat = "number",
})

local Horn: NetDescriptor<{ down: boolean }> = Net.define("vehicles_horn", {
    down = "boolean",
})

-- The cruise key: the server turns cruise control on at the speed the
-- driver is going, or off.
local Cruise: NetDescriptor<{}> = Net.define("vehicles_cruise", {})

-- Whether drivers see the speed readout: a game mode can turn it off
-- on the server, and the server tells every player's game.
local Readout: NetDescriptor<{ shown: boolean }> = Net.define("vehicles_readout", {
    shown = "boolean",
})

return table.freeze({
    ChangeSeat = ChangeSeat,
    Horn = Horn,
    Cruise = Cruise,
    Readout = Readout,
})
