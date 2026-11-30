--!strict

-- ============================================================
-- Admin: rank titles and role badges on the scoreboard
-- ============================================================
-- Each player's public "admin:title" value becomes a tag after
-- their name, so it's always clear who the admins are. The titles
-- are public player values, so this needs no rank of its own.
--
-- Staff off duty get "off duty" after their title (the public
-- "admin:on_duty" value is false for them), so everyone knows who's
-- playing and who's working.
--
-- Public roles reach every player's game too (player.roles), so a
-- VIP gets a second tag, in the role's color: its badge, or its
-- title when it has none. Private roles never reach other players'
-- games, so they never show here.
-- ============================================================

local TAG_SET = "admin"
local ROLE_TAG_SET = "admin_roles"
local TITLE_VALUE = "admin:title"
local ON_DUTY_VALUE = "admin:on_duty"

local shownTags = ""
local shownRoleTags = ""

local function showRoleTags()
    local tags = {}
    local parts = {}
    for _, player in Players.all() do
        local badges: { string } = {}
        local color: Color? = nil
        for _, grant in player.roles do
            if grant.isPublic then
                table.insert(badges, grant.badge or grant.title)
                color = color or grant.color
            end
        end
        if #badges > 0 then
            local text = table.concat(badges, " ")
            tags[player.matchId] = { text = text, color = color or "accent" }
            table.insert(parts, `{player.matchId}={text}`)
        end
    end
    local summary = table.concat(parts, ",")
    if summary ~= shownRoleTags then
        shownRoleTags = summary
        Messages.post("scoreboard:tags", { id = ROLE_TAG_SET, tags = tags })
    end
end

local function showRankTags()
    local tags = {}
    local parts = {}
    for _, player in Players.all() do
        local rankTitle = player:getValue(TITLE_VALUE, "")
        local isOff = player:getValue(ON_DUTY_VALUE) == false
        local playerTitle = if rankTitle ~= "" and isOff then `{rankTitle}, off duty` else rankTitle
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
        if key == TITLE_VALUE or key == ON_DUTY_VALUE then
            showRankTags()
        end
    end)
    showRankTags()
end

local function start()
    Players.each(watch)
    Events.PlayerLeft:connect(function()
        showRankTags()
        showRoleTags()
    end)
    Events.RolesChanged:connect(showRoleTags)
    showRoleTags()
end

return table.freeze({ start = start })
