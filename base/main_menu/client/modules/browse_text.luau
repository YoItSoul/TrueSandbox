--!strict

-- ============================================================
-- The main menu: what the Servers page says
-- ============================================================
-- The words on the page, worked out from what the game found
-- (Session.serverList):
--
--   messageFor    what takes the list's place when there's no
--                 row to show, or nil when there are rows (matched
--                 counts the servers you played on too)
-- ============================================================

local ListMessage = require("./list_message")

local FINDING = "Finding servers…"
local UNREACHABLE = "Couldn't reach the server list."
local NOTHING_LISTED = "There aren't any servers on the list right now."
local HOST_ONE = "Host one yourself: on Play, pick Let others join and keep Public list on."
local NOTHING_MATCHES = "No servers match your search and filters."
local NO_FAVORITES = "You haven't added any favorites yet."
local STAY = "Your favorites stay here even when they aren't on the public list."

local function hasFavorites(list: ServerList): boolean
    for _, server in list.servers do
        if server.isFavorite then
            return true
        end
    end
    return false
end

local function howToAdd(): string
    return STAY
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
    -- Rows show whenever there are any: servers you played on show
    -- even while the list is empty or can't be reached.
    if matched > 0 then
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
    return { text = NOTHING_MATCHES, canRetry = false, canClear = true }
end

return table.freeze({
    messageFor = messageFor,
})
