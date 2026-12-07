--!strict

-- ============================================================
-- The Saves tab: saving the whole map, and loading it back
-- ============================================================
-- A save is the map as it is: every thing in the world but the map's
-- layout (which it tags "map"), from everyone, with its joints,
-- colors, text, values, and frozen or moving. That includes the
-- props the map put out, as they are now: moved, knocked over, or
-- gone. Whose each thing is goes beside it (section 3).
-- It's a situation to come back to, not one build: copying a build
-- is the duplicator's job. People and characters can't be saved yet,
-- so players come back where the map puts them.
--
-- Saves live in this mod's Storage on the server: a list of cards
-- (SAVES) and each save under "map_save_" and its id. The spawn menu
-- asks for `file_storage`, so that's 64 MB. A save knows whose each
-- thing is, by account id, so it never goes to a player's game: the
-- tab only sees the cards.
--
-- Owners can't simply be restored with the save: the new game starts
-- before anyone is in it, and a host playing alone may have no
-- account. So the save keeps a list beside it: for each thing, its
-- owner's account id, "host" for the host, or "" for nobody, found
-- again by the thing's model and place. As each owner joins, their
-- things become theirs again.
--
-- Loading starts the save's map again for everyone (Session.next),
-- with the game mode it was saved in, and keeps the save's id in
-- PENDING. When the new game has started (Events.SessionStarted),
-- before anyone plays, the props the fresh map put out are cleared,
-- and everything in the save comes back where it was, each thing its
-- owner's again (Entities.restore with `owners`). Things
-- whose mods this server doesn't have are left out, and a toast says
-- how many.
--
-- Only those who may change the server (modules/who_may.luau) save,
-- load, or delete, and see the list. The server checks every time.
-- ============================================================

local Shared = require("../shared/saves")
local WhoMay = require("./modules/who_may")

local SAVES = "map_saves"
local HOST = "host"
local PREFIX = "map_save_"
local PENDING = "map_save_pending"
local NAME_LETTERS = 40
local MOST_SAVES = 200
-- The least time between two saves, loads, or deletes from one player.
local WAIT_SECONDS = 1

type Card = {
    id: string,
    name: string,
    map: string,
    mapName: string,
    gameMode: string,
    made: number,
    things: number,
    joints: number,
    picture: string,
    needs: string,
}

local lastAsked: { [string]: number } = {}

-- ============================================================
-- 1. The cards
-- ============================================================

local function isCard(value: any): boolean
    return type(value) == "table" and type(value.id) == "string" and type(value.name) == "string"
        and type(value.map) == "string" and type(value.gameMode) == "string" and type(value.made) == "number"
end

local function cards(): { Card }
    local list: { Card } = {}
    for _, value in Storage.get(SAVES, {} :: { any }) do
        if isCard(value) then
            table.insert(list, value :: Card)
        end
    end
    table.sort(list, function(a: Card, b: Card): boolean
        return a.made > b.made
    end)
    return list
end

local function cardNamed(id: string): Card?
    for _, card in cards() do
        if card.id == id then
            return card
        end
    end
    return nil
end

local function tell(player: ServerPlayer, text: string)
    Net.sendTo(Shared.SavesNote, player, { text = text })
end

local function sendList(player: ServerPlayer)
    local list: Shared.SavesList = {
        ids = {},
        names = {},
        maps = {},
        mapNames = {},
        made = {},
        things = {},
        joints = {},
        pictures = {},
        needs = {},
    }
    for _, card in cards() do
        table.insert(list.ids, card.id)
        table.insert(list.names, card.name)
        table.insert(list.maps, card.map)
        table.insert(list.mapNames, if type(card.mapName) == "string" then card.mapName else card.map)
        table.insert(list.made, card.made)
        table.insert(list.things, tonumber(card.things) or 0)
        table.insert(list.joints, tonumber(card.joints) or 0)
        table.insert(list.pictures, if type(card.picture) == "string" then card.picture else "")
        table.insert(list.needs, if type(card.needs) == "string" then card.needs else "")
    end
    Net.sendTo(Shared.SavesList, player, list)
end

-- Whether `player` may do this now: they may change the server, and
-- it's been WAIT_SECONDS since their last save, load, or delete.
local function mayAct(player: ServerPlayer): boolean
    if not WhoMay.mayChange(player) then
        return false
    end
    local now = Timers.now()
    if now - (lastAsked[player.matchId] or -math.huge) < WAIT_SECONDS then
        tell(player, "Wait a moment, then try again.")
        return false
    end
    lastAsked[player.matchId] = now
    return true
end

Net.listen(Shared.AskSaves, function(player)
    if WhoMay.mayChange(player) then
        sendList(player)
    end
end)

-- ============================================================
-- 2. Saving
-- ============================================================

local function isSaved(entity: ServerEntity): boolean
    return entity:isValid() and not entity:hasTag("map") and Entities.personOf(entity) == nil
end

-- The mods the things come from, A to Z, with ", " between.
local function modsOf(saved: SavedEntities): string
    local seen: { [string]: boolean } = {}
    local mods = {}
    for _, thing in saved.entities do
        local mod = string.match(thing.model, "^([^:]+):")
        if mod and not seen[mod] then
            seen[mod] = true
            table.insert(mods, mod)
        end
    end
    table.sort(mods)
    return table.concat(mods, ", ")
end

-- The card's picture: the save's biggest things, at most
-- PICTURE_PARTS of them, each placed from their middle and turned as
-- it is (UI.image's `group`), as JSON, so the card shows the scene.
local PICTURE_PARTS = 48

local function rounded(number: number): number
    return math.round(number * 100) / 100
end

local function pictureOf(things: { ServerEntity }): string
    type Sized = { thing: ServerEntity, volume: number }
    local sized: { Sized } = {}
    for _, thing in things do
        local size = thing.bounds.size
        table.insert(sized, { thing = thing, volume = size.x * size.y * size.z })
    end
    table.sort(sized, function(a: Sized, b: Sized): boolean
        return a.volume > b.volume
    end)
    local least, most = vector.one * math.huge, -vector.one * math.huge
    for place = 1, math.min(#sized, PICTURE_PARTS) do
        local at = sized[place].thing.position
        least, most = vector.min(least, at), vector.max(most, at)
    end
    local middle = (least + most) / 2
    local parts = {}
    for place = 1, math.min(#sized, PICTURE_PARTS) do
        local thing = sized[place].thing
        local offset, turn = thing.position - middle, thing.rotation
        table.insert(parts, {
            m = thing.model,
            o = { rounded(offset.x), rounded(offset.y), rounded(offset.z) },
            r = { math.round(turn.x), math.round(turn.y), math.round(turn.z) },
        })
    end
    return Json.encode(parts :: any)
end

local function newId(list: { Card }, made: number): string
    local taken: { [string]: boolean } = {}
    for _, card in list do
        taken[card.id] = true
    end
    local number = 1
    while taken[`{made}_{number}`] do
        number += 1
    end
    return `{made}_{number}`
end

-- Storage.set stops with an error when the room is full.
local function keep(key: string, value: JsonValue?): string?
    local ok, result = pcall(Storage.set, key, value)
    if not ok then
        return "There's no room left for saves. Delete some first."
    end
    return result.problem
end

-- The name typed, trimmed and cut to NAME_LETTERS letters.
local function cleanName(text: string): string
    local name = string.match(text, "^%s*(.-)%s*$") or ""
    local letters = utf8.len(name)
    if letters == nil then
        return ""
    elseif letters > NAME_LETTERS then
        return string.sub(name, 1, (utf8.offset(name, NAME_LETTERS + 1) :: number) - 1)
    end
    return name
end

local function countOf(number: number, one: string, many: string): string
    return if number == 1 then `1 {one}` else `{number} {many}`
end

-- A thing found again by its model and place, to the centimeter.
local function placeKey(model: string, position: vector): string
    return string.format("%s@%.2f,%.2f,%.2f", model, position.x, position.y, position.z)
end

Net.listen(Shared.SaveMap, function(player, asked)
    if not mayAct(player) then
        return
    end
    local session = Session.current()
    if not session then
        return
    end
    local list = cards()
    if #list >= MOST_SAVES then
        tell(player, `There are {MOST_SAVES} saves already. Delete some first.`)
        return
    end
    local things = {}
    for _, entity in Entities.all() do
        if isSaved(entity) then
            table.insert(things, entity)
        end
    end
    local saved = Entities.save(things, { origin = vector.zero })
    local owners: { [string]: string } = {}
    for _, thing in things do
        local owner = thing.owner
        local who = if not owner then "" elseif owner.accountId then owner.accountId elseif owner.isHost then HOST else ""
        if who ~= "" then
            owners[placeKey(thing.model, thing.position)] = who
        end
    end
    local made = os.time()
    local name = cleanName(asked.name)
    local card: Card = {
        id = newId(list, made),
        name = if name ~= "" then name else `{session.map.name} {os.date("%H:%M", made)}`,
        map = session.map.id,
        mapName = session.map.name,
        gameMode = session.gameMode.id,
        made = made,
        things = #saved.entities,
        joints = if saved.joints then #saved.joints else 0,
        picture = pictureOf(things),
        needs = modsOf(saved),
    }
    local problem = keep(PREFIX .. card.id, { save = saved, owners = owners } :: any)
    if not problem then
        table.insert(list, 1, card)
        problem = keep(SAVES, list :: any)
        if problem then
            Storage.remove(PREFIX .. card.id)
        end
    end
    if problem then
        tell(player, problem)
        return
    end
    sendList(player)
    tell(player, `Saved {card.name}: {countOf(card.things, "thing", "things")}.`)
end)

-- ============================================================
-- 3. Loading
-- ============================================================
-- Things loaded whose owner hasn't joined yet, and who that is.

local waiting: { [ServerEntity]: string } = {}

Net.listen(Shared.LoadSave, function(player, asked)
    if not mayAct(player) then
        return
    end
    local card = cardNamed(asked.id)
    if not card or Storage.get(PREFIX .. card.id) == nil then
        tell(player, "That save is gone.")
        return
    end
    keep(PENDING, card.id)
    local started, problem = pcall(Session.next, { gameMode = card.gameMode, map = card.map })
    if not started then
        Storage.remove(PENDING)
        tell(player, `{card.name} can't be loaded here: {problem}`)
        return
    end
    Toasts.show(`Loading {card.name}. The map starts again.`)
end)

-- The new game has started, before anyone plays: put the waiting
-- save back, on the map it was made on.
Events.SessionStarted:connect(function()
    local id = Storage.get(PENDING)
    if type(id) ~= "string" then
        return
    end
    Storage.remove(PENDING)
    local card = cardNamed(id)
    local session = Session.current()
    if not card or not session or session.map.id ~= card.map then
        return
    end
    for _, entity in Entities.all() do
        if isSaved(entity) then
            entity:destroy()
        end
    end
    local record: any = Storage.get(PREFIX .. id)
    local result = Entities.restore(if type(record) == "table" then record.save else nil, { skipMissing = true })
    if result.problem then
        Log.warn(`The save {card.name} couldn't be loaded: {result.problem}`)
        return
    end
    local text = `Loaded {card.name}: {countOf(#result.entities, "thing", "things")}.`
    if result.skipped > 0 then
        text ..= ` {countOf(result.skipped, "thing was", "things were")} left out: this server doesn't have its mod.`
    end
    local owners = if type(record.owners) == "table" then record.owners else {}
    for _, thing in result.entities do
        local who = owners[placeKey(thing.model, thing.position)]
        if type(who) == "string" then
            waiting[thing] = who
        end
    end
    Log.info(text)
    Toasts.show(text)
end)

local function isTheirs(player: ServerPlayer, who: string): boolean
    return (player.accountId ~= nil and player.accountId == who) or (who == HOST and player.isHost)
end

Events.PlayerJoined:connect(function(player)
    for thing, who in waiting do
        if not thing:isValid() then
            waiting[thing] = nil
        elseif isTheirs(player, who) then
            thing.owner = player
            waiting[thing] = nil
        end
    end
end)

-- ============================================================
-- 4. Deleting
-- ============================================================

Net.listen(Shared.DeleteSave, function(player, asked)
    if not mayAct(player) then
        return
    end
    local kept = {}
    local gone: Card? = nil
    for _, card in cards() do
        if card.id == asked.id then
            gone = card
        else
            table.insert(kept, card)
        end
    end
    if not gone then
        return
    end
    keep(SAVES, kept :: any)
    Storage.remove(PREFIX .. gone.id)
    sendList(player)
    tell(player, `Deleted {gone.name}.`)
end)

Events.PlayerLeft:connect(function(player)
    lastAsked[player.matchId] = nil
end)
