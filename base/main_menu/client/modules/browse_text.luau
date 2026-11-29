--!strict

-- ============================================================
-- The main menu: what the Find a server page says
-- ============================================================
-- The words on the page, worked out from what the game found
-- (Session.serverList):
--
--   messageFor    what takes the list's place when there's no
--                 row to show, or nil when there are rows
--   statusFor     the line beside the Every server and Favorites
--                 tabs: how many servers, whether the game is
--                 still asking them for their ping, and when the
--                 list can't be reached, that only your favorites
--                 are shown
--   signatureOf   a short text that changes only when the rows
--                 need putting in order again
-- ============================================================

local ListMessage = require("./list_message")
local MenuKeys = require("./menu_keys")
local ServerRows = require("./server_rows")

local FINDING = "Finding servers…"
local UNREACHABLE = "Couldn't reach the server list."
local NOTHING_LISTED = "There aren't any servers on the list right now."
local HOST_ONE = "Host one yourself: on Play, turn on Let others join and keep Show it on the "
    .. "public server list on."
local NOTHING_MATCHES = "No servers match your search and filters."
local NO_FAVORITES = "You haven't added any favorites yet."
local STAY = "Your favorites stay here even when they aren't on the public list."
local ONLY_FAVORITES = "Couldn't reach the server list, so only your favorites are shown."

local function hasFavorites(list: ServerList): boolean
    for _, server in list.servers do
        if server.isFavorite then
            return true
        end
    end
    return false
end

local function howToAdd(): string
    local how = MenuKeys.markOn("a server")
    return if how then `{how} on Every server to add it here. {STAY}` else STAY
end

local function messageFor(
    list: ServerList,
    matched: number,
    isShowingFavorites: boolean
): ListMessage.Message?
    local isEmpty = #list.servers == 0
    local isReady = list.state == "ready" or list.state == "unreachable"
    if isShowingFavorites and isReady and not hasFavorites(list) then
        return { text = NO_FAVORITES, note = howToAdd(), canRetry = false, canClear = false }
    end
    if list.state == "unreachable" and matched > 0 then
        return nil
    end
    if list.state == "unreachable" then
        return {
            text = list.problem or UNREACHABLE,
            helpPage = list.helpPage,
            canRetry = true,
            canClear = false,
        }
    end
    if isEmpty and (list.state == "finding" or list.state == "idle") then
        return { text = FINDING, canRetry = false, canClear = false }
    end
    if isEmpty then
        return { text = NOTHING_LISTED, note = HOST_ONE, canRetry = true, canClear = false }
    end
    if matched == 0 then
        return { text = NOTHING_MATCHES, canRetry = false, canClear = true }
    end
    return nil
end

-- How many rows the page shows, out of how many, and on which tab.
export type Shown = {
    matched: number,
    mostRows: number,
    isShowingFavorites: boolean,
}

local function counted(count: number, one: string, many: string): string
    return `{count} {if count == 1 then one else many}`
end

local function firstSentence(list: ServerList, shown: Shown): string
    if shown.isShowingFavorites then
        return `{counted(shown.matched, "favorite", "favorites")}.`
    end
    return `{counted(#list.servers, "server", "servers")} on the list.`
end

local function statusFor(list: ServerList, shown: Shown): string
    if list.state == "finding" then
        return FINDING
    end
    if list.state == "unreachable" and #list.servers > 0 then
        return ONLY_FAVORITES
    end
    local isEmpty = #list.servers == 0
    if list.state ~= "ready" or isEmpty or (shown.isShowingFavorites and shown.matched == 0) then
        return ""
    end
    local sentences = { firstSentence(list, shown) }
    if list.isAsking then
        table.insert(sentences, "Asking each one for its ping…")
    end
    if shown.matched > shown.mostRows then
        local first = shown.mostRows
        table.insert(sentences, `Showing the first {first}. Search or filter to find the rest.`)
    end
    return table.concat(sentences, " ")
end

-- Starring a server moves it to the top, and its tags fill the tag
-- filter, so both are part of it.
local function signatureOf(list: ServerList): string
    local parts = table.create(#list.servers + 2, "")
    parts[1] = list.state
    parts[2] = if list.isAsking then "asking" else "asked"
    for index, server in list.servers do
        local star = if server.isFavorite then "*" else ""
        parts[index + 2] = `{ServerRows.keyOf(server)}{star} {table.concat(server.tags, ",")}`
    end
    return table.concat(parts, "\n")
end

return table.freeze({
    messageFor = messageFor,
    statusFor = statusFor,
    signatureOf = signatureOf,
})
