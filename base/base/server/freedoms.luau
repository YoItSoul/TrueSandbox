--!strict

-- ============================================================
-- Freedoms: what players may do to themselves
-- ============================================================
-- A freedom is something a player switches on for themselves,
-- like flying through walls (noclip) or turning off damage (god).
-- The engine keeps them: who may use each is a permission
-- ("freedom:noclip"), the host switches them on the spawn menu's
-- Server tab or writes them in server.toml's [freedoms], and a game mode says
-- what it wants when the host hasn't (Sandbox lets everyone; most
-- round modes let nobody). Using one is a player's own choice, so
-- it isn't an admin action: nothing goes in the admin log, and
-- nobody needs to be on duty.
--
-- This file is how players use them, on every game mode built on
-- Base, with or without Base's admin mod:
--   * a key on their game (client/freedoms.luau) sends
--     SwitchFreedom, and we turn it on or off here
--   * /noclip and /god in chat do the same. With the admin mod
--     on, its own noclip and god commands take these, because
--     staff also use them on other people (admin.toml decides).
--   * when the host switches one off, or a game mode locks it for
--     a round, the engine turns it off; we say so, and why.
--
-- A mod adds a freedom of its own with Freedoms.define and turns
-- it on with player:useFreedom: this file switches any of them.
-- ============================================================

local Shared = require("../shared/base")

local function tell(player: ServerPlayer, text: string)
    Messages.post("chat:tell", { matchId = player.matchId, text = text })
end

-- "Noclip on." or why not, like "Noclip isn't allowed here."
local function titleOf(name: string): string
    return string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2)
end

local function switch(player: ServerPlayer, name: string): string
    if player:usesFreedom(name) then
        player:stopUsingFreedom(name)
        return `{titleOf(name)} off.`
    end
    local switched, reason = player:useFreedom(name)
    if not switched then
        return reason or `{titleOf(name)} isn't allowed here.`
    end
    return `{titleOf(name)} on.`
end

local function isFreedom(name: string): boolean
    for _, freedom in Freedoms.all() do
        if freedom.name == name then
            return true
        end
    end
    return false
end

Net.listen(Shared.SwitchFreedom, function(player, payload)
    if isFreedom(payload.name) then
        tell(player, switch(player, payload.name))
    end
end)

-- The engine turned one off for a reason the player didn't choose:
-- "Noclip off. Not during a round."
Events.FreedomChanged:connect(function(change)
    if not change.isOn and change.reason then
        tell(change.player, `{titleOf(change.freedom)} off. {change.reason}`)
    end
end)

-- Without Base's admin mod, /noclip and /god are ours. A game
-- mode's own admin mod may have them already, and keeps them.
local function isTaken(name: string): boolean
    for _, command in Console.commands() do
        if command.name == name then
            return true
        end
    end
    return Mod.isLoaded("admin")
end

local function addCommand(name: string)
    Console.command(
        name,
        { help = `{name}: switch {name} on or off` },
        function(caller)
            if caller then
                tell(caller, switch(caller, name))
            end
        end
    )
end

for _, name in { "noclip", "god" } do
    if not isTaken(name) then
        addCommand(name)
    end
end
