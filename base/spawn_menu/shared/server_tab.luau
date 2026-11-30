--!strict

-- The Server tab's messages (server/server_tab.luau answers them).
-- The player's game only asks: the server checks who's asking every
-- time, so a changed game can't choose for the server.

export type ServerState = {
    may: boolean,
    isHost: boolean,
    names: { string },
    who: { string },
    locked: { string },
}

-- "What does the Server tab show me?", sent as the menu opens.
local AskServer: NetDescriptor<{}> = Net.define("spawn_menu_ask_server", {})

-- The answer: whether you may change the server's settings, whether
-- you're the host (whose choices your game keeps for the next game),
-- and if you may, each freedom, who may use it now, and a game mode's
-- reason while it locks one ("" when it doesn't).
local ServerState: NetDescriptor<ServerState> = Net.define("spawn_menu_server", {
    may = "boolean",
    isHost = "boolean",
    names = "{string}",
    who = "{string}",
    locked = "{string}",
})

-- A switch was flipped: who is "everyone" or "nobody".
local SetFreedom: NetDescriptor<{ name: string, who: string }> =
    Net.define("spawn_menu_set_freedom", { name = "string", who = "string" })

return table.freeze({
    AskServer = AskServer,
    ServerState = ServerState,
    SetFreedom = SetFreedom,
})
