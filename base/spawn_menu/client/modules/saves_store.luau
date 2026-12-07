--!strict

-- ============================================================
-- The spawn menu: saves on your own computer
-- ============================================================
-- Each save is two Storage values: a short card in the list SAVES
-- (its name, map, when it was made, how many things and joints it
-- holds, the mods those come from, and the model its picture shows),
-- and the save itself, as the JSON the server sent, under
-- "save_" and its id. The menu reads the list to show every card at
-- once, and a save's JSON only when it's loaded.
--
-- The spawn menu asks for `file_storage`, so its Storage holds 64 MB:
-- hundreds of builds. A copy a server sent you (one you haven't
-- installed) gets 1 MB, and a save that doesn't fit says so instead
-- of being kept.
-- ============================================================

local SAVES = "saves"
local PREFIX = "save_"

export type Card = {
    id: string,
    name: string,
    map: string,
    mapName: string,
    made: number,
    things: number,
    joints: number,
    needs: { string },
    picture: string,
}

local function isCard(value: any): boolean
    return type(value) == "table" and type(value.id) == "string" and type(value.name) == "string"
        and type(value.map) == "string" and type(value.made) == "number"
end

-- Every card, newest first. Anything in the list that isn't a card
-- (an older or broken value) is left out.
local function all(): { Card }
    local cards: { Card } = {}
    for _, value in Storage.get(SAVES, {} :: { any }) do
        if isCard(value) then
            local card = value :: Card
            card.mapName = if type(card.mapName) == "string" then card.mapName else card.map
            card.things = tonumber(card.things) or 0
            card.joints = tonumber(card.joints) or 0
            card.needs = if type(card.needs) == "table" then card.needs else {}
            card.picture = if type(card.picture) == "string" then card.picture else ""
            table.insert(cards, card)
        end
    end
    table.sort(cards, function(a: Card, b: Card): boolean
        return a.made > b.made
    end)
    return cards
end

local function newId(cards: { Card }, made: number): string
    local taken: { [string]: boolean } = {}
    for _, card in cards do
        taken[card.id] = true
    end
    local number = 1
    while taken[`{made}_{number}`] do
        number += 1
    end
    return `{made}_{number}`
end

-- Storage.set stops with an error when the mod's own room is full,
-- and gives back a problem when a server's room is: either way the
-- player hears why.
local function set(key: string, value: JsonValue?): string?
    local ok, result = pcall(Storage.set, key, value)
    if not ok then
        return "There's no room left for saves. Delete some first."
    end
    return result.problem
end

-- Keeps a new save; gives back its card, or why it couldn't.
local function put(card: Card, text: string): (Card?, string?)
    local cards = all()
    card.id = newId(cards, card.made)
    local problem = set(PREFIX .. card.id, text)
    if problem then
        return nil, problem
    end
    table.insert(cards, 1, card)
    problem = set(SAVES, cards :: any)
    if problem then
        Storage.remove(PREFIX .. card.id)
        return nil, problem
    end
    return card, nil
end

local function remove(id: string)
    local kept = {}
    for _, card in all() do
        if card.id ~= id then
            table.insert(kept, card)
        end
    end
    set(SAVES, kept :: any)
    Storage.remove(PREFIX .. id)
end

-- A save's JSON, or nil when it's gone.
local function textOf(id: string): string?
    local text = Storage.get(PREFIX .. id)
    return if type(text) == "string" then text else nil
end

return table.freeze({ all = all, put = put, remove = remove, textOf = textOf })
