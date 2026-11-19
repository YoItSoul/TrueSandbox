--!strict

-- ============================================================
-- The scoreboard: the right-click menu
-- ============================================================
-- Right-click someone else's row: mute or unmute their chat, copy
-- their name, or report them to True Sandbox (the game's own report
-- window, which goes to the True Sandbox safety team). It says
-- "to True Sandbox" so it isn't mixed up with an addon's report to
-- the server's own admins.
--
-- Other addons can add to the menu:
--   Messages.post("scoreboard:add_action", { id = "admin_kick", label = "Kick" })
-- with labels = { [matchId] = "..." } for players it should read
-- differently for, and "scoreboard:remove_action" with the id to
-- take it away again. When one is picked, the scoreboard posts
-- "scoreboard:action" with the id and the player's matchId.
--
-- Who you muted is the chat mod's to keep, saved on your computer;
-- this asks it who that is ("chat:mutes") and asks it to change
-- ("chat:mute").
-- ============================================================

local MUTE_SETTLE_SECONDS = 0.1

type Action = { id: string, label: string, labels: { [string]: string } }

local menu: UIMenu? = nil
local menuFor: Player? = nil
local actions: { Action } = {}
local BUILT_IN_ITEMS = 3
local afterMuting: () -> () = function() end

-- Everyone here whose chat you muted, asked once for a whole refresh.
local function mutedMatchIds(): { [string]: boolean }
    local muted: { [string]: boolean } = {}
    local answer = Messages.ask("chat:mutes", { matchIds = {} })
    local matchIds = if answer then answer.matchIds else nil
    if type(matchIds) ~= "table" then
        return muted
    end
    for _, matchId in matchIds :: { any } do
        if type(matchId) == "string" then
            muted[matchId] = true
        end
    end
    return muted
end

local function isMuted(player: Player): boolean
    return mutedMatchIds()[player.matchId] == true
end

local function openFor(player: Player)
    if not menu then
        return
    end
    menuFor = player
    local items = { if isMuted(player) then "Unmute chat" else "Mute chat", "Copy name", "Report to True Sandbox..." }
    for _, action in actions do
        table.insert(items, action.labels[player.matchId] or action.label)
    end
    menu.items = items
    menu:open()
end

local function choose(item: number)
    local player = menuFor
    if not player then
        return
    end
    if item == 1 then
        Messages.post("chat:mute", { matchId = player.matchId, muted = not isMuted(player) })
        Timers.after(MUTE_SETTLE_SECONDS, afterMuting)
    elseif item == 2 then
        UI.copy(player.name)
    elseif item == 3 then
        UI.report(player)
    elseif actions[item - BUILT_IN_ITEMS] then
        Messages.post("scoreboard:action", { id = actions[item - BUILT_IN_ITEMS].id, matchId = player.matchId })
    end
end

local function actionIndex(id: string): number?
    for index, action in actions do
        if action.id == id then
            return index
        end
    end
    return nil
end

local function labelsFrom(given: any): { [string]: string }
    local labels: { [string]: string } = {}
    if type(given) ~= "table" then
        return labels
    end
    for matchId, label in given do
        if type(matchId) == "string" and type(label) == "string" then
            labels[matchId] = label
        end
    end
    return labels
end

local function addAction(data: any)
    if type(data) ~= "table" or type(data.id) ~= "string" or type(data.label) ~= "string" then
        return
    end
    local action = { id = data.id, label = data.label, labels = labelsFrom(data.labels) }
    local index = actionIndex(data.id)
    if index then
        actions[index] = action
    else
        table.insert(actions, action)
    end
end

local function removeAction(data: any)
    local index = if type(data) == "table" and type(data.id) == "string" then actionIndex(data.id) else nil
    if index then
        table.remove(actions, index)
    end
end

-- Starts listening; onMuted runs once a mute has gone through.
local function listen(onMuted: () -> ())
    afterMuting = onMuted
    local made = UI.menu({ items = {} })
    made.chosen:connect(choose)
    menu = made
    Messages.listen("scoreboard:add_action", addAction)
    Messages.listen("scoreboard:remove_action", removeAction)
end

return table.freeze({
    listen = listen,
    openFor = openFor,
    mutedMatchIds = mutedMatchIds,
})
