--!strict

-- ============================================================
-- Admin: rank titles on the scoreboard, for everyone
-- ============================================================
-- Each player's public "admin:title" value becomes a tag after
-- their name, so it's always clear who the admins are. The titles
-- are public player values, so this needs no rank of its own.
-- ============================================================

local TAG_SET = "admin"
local TITLE_VALUE = "admin:title"

local shownTags = ""

local function showRankTags()
    local tags = {}
    local parts = {}
    for _, player in Players.all() do
        local playerTitle = player:getValue(TITLE_VALUE, "")
        if playerTitle ~= "" then
            tags[player.matchId] = { text = playerTitle, color = "accent" }
            table.insert(parts, `{player.matchId}={playerTitle}`)
        end
    end
    local summary = table.concat(parts, ",")
    if summary ~= shownTags then
        shownTags = summary
        Messages.post("scoreboard:tags", { id = TAG_SET, tags = tags })
    end
end

local function watch(player: Player)
    player.valueChanged:connect(function(key)
        if key == TITLE_VALUE then
            showRankTags()
        end
    end)
    showRankTags()
end

local function start()
    Players.each(watch)
    Events.PlayerLeft:connect(showRankTags)
end

return table.freeze({ start = start })
