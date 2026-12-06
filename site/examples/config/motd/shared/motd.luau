--!strict

-- The message, from the server to each player's game.
local Motd: NetDescriptor<{ title: string, text: string }> = Net.define("motd", {
    title = "string",
    text = "string",
})

return table.freeze({ Motd = Motd })
