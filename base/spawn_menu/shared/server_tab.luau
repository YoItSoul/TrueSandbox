--!strict

-- Options → Server's messages (server/server_tab.luau answers them).
-- The player's game only asks: the server checks who's asking every
-- time, so a changed game can't choose for the server.

export type ServerState = {
    may: boolean,
    names: { string },
    who: { string },
    locked: { string },
}

-- "What does Options → Server show me?", sent as the menu opens.
local AskServer: EventDescriptor<{}> = Net.define("spawn_menu_ask_server", {})

-- The answer: whether you may change the server's settings, and if
-- you may, each freedom, who may use it now, and a game mode's
-- reason while it locks one ("" when it doesn't).
local ServerState: EventDescriptor<ServerState> = Net.define("spawn_menu_server", {
    may = "boolean",
    names = "{string}",
    who = "{string}",
    locked = "{string}",
})

-- A switch was flipped: who is "everyone" or "nobody".
local SetFreedom: EventDescriptor<{ name: string, who: string }> =
    Net.define("spawn_menu_set_freedom", { name = "string", who = "string" })

return table.freeze({
    AskServer = AskServer,
    ServerState = ServerState,
    SetFreedom = SetFreedom,
})
