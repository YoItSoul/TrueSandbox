--!strict

-- ============================================================
-- Admin: who a typed command means
-- ============================================================
-- Commands name people the way admins type them:
--
--   bea          a name, or the start of one ("be" finds Bea if
--                nobody else's name starts that way)
--   "Bea Smith"  a name with spaces, in quotes
--   key:3f9a...  an account id, exact
--   ^            yourself
--   @            whoever you're looking at
--   *            everyone (only for commands that allow it)
--
-- When a name fits more than one person, nothing happens and the
-- admin is told who it fits, so a typo never hits the wrong person.
--
-- People who left recently are remembered (name and account id) so
-- "ban bea 1d griefing" still works on someone who griefed and ran.
-- That ban is by account only: mods never see anyone's address.
-- ============================================================

export type Leaver = { name: string, accountId: string }
export type Found = { players: { ServerPlayer }, problem: string? }

local MOST_LEAVERS = 30
local LOOK_RANGE = 200

local leavers: { Leaver } = {}

local function lowered(text: string): string
    return string.lower(text)
end

local function byName(text: string): Found
    local wanted = lowered(text)
    local exact, starting, inside = {}, {}, {}
    for _, player in Players.all() do
        local name = lowered(player.name)
        if name == wanted then
            table.insert(exact, player)
        elseif string.sub(name, 1, #wanted) == wanted then
            table.insert(starting, player)
        elseif string.find(name, wanted, 1, true) then
            table.insert(inside, player)
        end
    end
    local best = if #exact > 0 then exact elseif #starting > 0 then starting else inside
    if #best == 0 then
        return { players = {}, problem = `Nobody here is called "{text}".` }
    elseif #best > 1 then
        local names = {}
        for _, player in best do
            table.insert(names, player.name)
        end
        return { players = {}, problem = `"{text}" fits {#best} people: {table.concat(names, ", ")}. Type more of the name.` }
    end
    return { players = best }
end

local function lookedAt(caller: ServerPlayer?): Found
    if not caller then
        return { players = {}, problem = "@ means who you're looking at, so it only works in the game." }
    end
    local options: RaycastOptions = { range = LOOK_RANGE, ignore = { caller } }
    local hit = Physics.raycast(caller.eyePosition, caller.lookDirection, options)
    local player = if hit and hit.entity then Players.fromEntity(hit.entity) else nil
    if not player then
        return { players = {}, problem = "You're not looking at anyone." }
    end
    return { players = { player } }
end

-- Everyone a piece of typed text means. allowsEveryone lets "*"
-- through, for commands where that's safe (bring, freeze, mute).
local function find(text: string, caller: ServerPlayer?, allowsEveryone: boolean): Found
    if text == "" then
        return { players = {}, problem = "Say who: a name, ^ for yourself, or @ for who you're looking at." }
    elseif text == "^" then
        if not caller then
            return { players = {}, problem = "^ means yourself, so it only works in the game." }
        end
        return { players = { caller } }
    elseif text == "@" then
        return lookedAt(caller)
    elseif text == "*" then
        if not allowsEveryone then
            return { players = {}, problem = "* (everyone) isn't allowed for this command." }
        end
        return { players = Players.all() }
    elseif string.sub(text, 1, 4) == "key:" then
        for _, player in Players.all() do
            if player.accountId == text then
                return { players = { player } }
            end
        end
        return { players = {}, problem = `Nobody here has the id {text}.` }
    end
    return byName(text)
end

-- Someone who left lately, by name or account id, for bans after
-- they've gone.
local function recentLeaver(text: string): Leaver?
    local wanted = lowered(text)
    for index = #leavers, 1, -1 do
        local leaver = leavers[index]
        if leaver.accountId == text or lowered(leaver.name) == wanted then
            return leaver
        end
    end
    return nil
end

local function remember(player: ServerPlayer)
    local accountId = player.accountId
    if not accountId then
        return
    end
    table.insert(leavers, { name = player.name, accountId = accountId })
    if #leavers > MOST_LEAVERS then
        table.remove(leavers, 1)
    end
end

-- Splits typed text into words, keeping "quoted names" together.
local function words(text: string): { string }
    local found = {}
    local rest = text
    while rest ~= "" do
        rest = string.match(rest, "^%s*(.-)$") or ""
        if string.sub(rest, 1, 1) == '"' then
            local quoted, after = string.match(rest, '^"([^"]*)"?(.*)$')
            table.insert(found, quoted or "")
            rest = after or ""
        elseif rest ~= "" then
            local word, after = string.match(rest, "^(%S+)(.*)$")
            table.insert(found, word or "")
            rest = after or ""
        end
    end
    return found
end

return table.freeze({
    find = find,
    recentLeaver = recentLeaver,
    remember = remember,
    words = words,
})
