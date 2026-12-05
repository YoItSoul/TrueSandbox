--!strict

-- ============================================================
-- Sandbox: bringing a build back (the messages)
-- ============================================================
-- The server asks the host whether to bring back what was saved on
-- this map (server/autosave.luau), and the host's game shows the
-- card (client/bring_back.luau) and sends the answer.

-- How many things were saved, and how many seconds ago, by the
-- server's clock.
local Ask: NetDescriptor<{ things: number, secondsAgo: number }> = Net.define("sandbox_bring_back_ask", {
    things = "number",
    secondsAgo = "number",
})

-- true for Bring back, false for Start fresh.
local Answer: NetDescriptor<{ bring: boolean }> = Net.define("sandbox_bring_back_answer", {
    bring = "boolean",
})

return table.freeze({
    Ask = Ask,
    Answer = Answer,
})
