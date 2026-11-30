--!strict

-- ============================================================
-- The Server tab: who may choose, and choosing
-- ============================================================
-- The spawn menu's Server tab holds the server's freedoms (noclip,
-- god, and any a mod adds with Freedoms.define), one switch each:
-- on lets everyone, off lets nobody.
--
-- Who may change them: with Base's admin mod, whoever has its map
-- power ("admin:map"), the same people its freedom command lets;
-- without it, the host. Everyone else never sees the tab.
--
-- With the admin mod on, the choice goes through it, so it's
-- logged like any staff choice about the server: we ask
-- "spawn_menu:choose_freedom" (Messages.ask) and the admin mod sets
-- handled. Without it, we call Freedoms.set ourselves.
-- ============================================================

local Shared = require("../shared/server_tab")

-- player is the chooser's match id.
type Choosing = { player: string, name: string, who: string, handled: boolean }

local Choosing: MessageDescriptor<Choosing> = Messages.define("spawn_menu:choose_freedom", {
    player = "string",
    name = "string",
    who = "string",
    handled = "boolean",
})

local function mayChange(player: ServerPlayer): boolean
    if Mod.isLoaded("admin") then
        local known, has = pcall(Permissions.has, player, "admin:map", nil)
        return known and has
    end
    return player.isHost
end

local lastMay: { [string]: boolean } = {}

local function send(player: ServerPlayer)
    local state: Shared.ServerState = { may = mayChange(player), isHost = player.isHost, names = {}, who = {}, locked = {} }
    if state.may then
        for _, freedom in Freedoms.all() do
            table.insert(state.names, freedom.name)
            table.insert(state.who, freedom.who)
            table.insert(state.locked, freedom.lockReason or "")
        end
    end
    lastMay[player.matchId] = state.may
    Net.sendTo(Shared.ServerState, player, state)
end

Net.listen(Shared.AskServer, function(player)
    send(player)
end)

Net.listen(Shared.SetFreedom, function(player, asked)
    local isSwitch = asked.who == "everyone" or asked.who == "nobody"
    if isSwitch and mayChange(player) then
        local question: Choosing =
            { player = player.matchId, name = asked.name, who = asked.who, handled = false }
        local answer = Messages.ask(Choosing, question)
        if answer and not answer.handled then
            pcall(Freedoms.set, asked.name, asked.who)
        end
    end
    send(player)
end)

-- A rank given or taken shows or hides the tab at once.
Events.PermissionsChanged:connect(function(player)
    if lastMay[player.matchId] ~= nil and lastMay[player.matchId] ~= mayChange(player) then
        send(player)
    end
end)

Events.PlayerLeft:connect(function(player)
    lastMay[player.matchId] = nil
end)
