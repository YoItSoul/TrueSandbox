--!strict

-- ============================================================
-- The main menu: the Play page
-- ============================================================
-- Pick a game mode on the left, a map on the right, choose
-- whether others can join, and press Play (the one highlighted
-- button: look = "primary"). Session.start does the rest. If the
-- game can't start that way, the reason shows in red under Play.
-- ============================================================

local HostingCard = require("./hosting_card")
local Layout = require("./layout")
local MapList = require("./map_list")
local ModeList = require("./mode_list")

export type PlayPage = {
    page: UIPanel,
    play: UIButton,
    chosenMap: () -> string?,
}

local function buildModesColumn(page: UIPanel): UIScroll
    local column = UI.panel({ parent = page, gap = Layout.SMALL_GAP, width = Layout.MODES_WIDTH })
    UI.label({ parent = column, text = "Game mode", role = "caption" })
    return UI.scroll({
        parent = column,
        height = Layout.MODES_HEIGHT,
        width = Layout.MODES_WIDTH,
        gap = Layout.GAP,
    })
end

-- The title other people see on the server list: "Alex's game".
local function gameTitle(playerName: string): string?
    return if playerName ~= "" then `{playerName}'s game` else nil
end

type Right = {
    maps: MapList.MapList,
    hosting: HostingCard.Hosting,
    play: UIButton,
    problem: UILabel,
}

local function buildRightColumn(page: UIPanel): Right
    local right = UI.panel({ parent = page, gap = Layout.COLUMN_GAP, width = Layout.RIGHT_WIDTH })
    local maps = MapList.build(UI.panel({ parent = right, gap = Layout.SMALL_GAP }))
    local hosting = HostingCard.build(right)
    local play = UI.button({
        parent = right,
        text = "Play",
        look = "primary",
        align = "center",
        enabled = false,
    })
    local problem = UI.label({
        parent = right,
        text = "",
        role = "small",
        color = UI.getTheme().colors.red,
        width = Layout.RIGHT_WIDTH,
        visible = false,
    })
    maps.onChosen(function(mapId)
        play.enabled = mapId ~= nil
        problem.visible = false
    end)
    return { maps = maps, hosting = hosting, play = play, problem = problem }
end

local function build(parent: UIParent, playerName: () -> string): PlayPage
    local page = UI.panel({ parent = parent, layout = "row", gap = Layout.COLUMN_GAP })
    local modeList = buildModesColumn(page)
    local right = buildRightColumn(page)
    local maps, hosting = right.maps, right.hosting
    local chosenMode: GameModeDescriptor? = nil
    local modes = ModeList.build(modeList, function(gameMode)
        chosenMode = gameMode
        maps.fill(gameMode)
    end)

    right.play.pressed:connect(function()
        local mode, map = chosenMode, maps.chosen()
        if mode and map then
            local ok, problem = pcall(Session.start, {
                gameMode = mode.id,
                map = map,
                hosted = hosting.isHosted(),
                listed = hosting.isListed(),
                password = hosting.password(),
                voiceQuality = hosting.voiceQuality(),
                rating = hosting.rating(),
                title = gameTitle(playerName()),
                name = playerName(),
            })
            right.problem.text = if ok then "" else tostring(problem)
            right.problem.visible = not ok
        end
    end)

    local first = modes.modes[1]
    if first then
        chosenMode = first
        modes.highlight(first.id)
        maps.fill(first)
    else
        UI.label({ parent = modeList, text = "No game modes are installed.", role = "small" })
    end
    return { page = page, play = right.play, chosenMap = maps.chosen }
end

return table.freeze({ build = build })
