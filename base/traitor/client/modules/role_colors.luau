--!strict

-- ============================================================
-- Traitor: the color of each role
-- ============================================================
-- Crew are green, traitors red, and the inspector blue. Red and green
-- are the pair colour-blind players mix up most, so when the player
-- picks a colour-blind mode in the game's settings, crew turn blue,
-- traitors orange, and the inspector a lighter blue. Every role is
-- also named in words wherever it shows, so color is never the only
-- clue.
--
-- Read each time something is drawn, so a change in the settings
-- shows straight away. Menus use forText, a lighter shade of each
-- that's easy to read as words.
-- ============================================================

local USUAL: { [string]: Color } = {
    crew = Color.fromHex("#5fc46b"),
    traitor = Color.fromHex("#e0483e"),
    inspector = Color.fromHex("#4a90e2"),
}

local COLOR_BLIND: { [string]: Color } = {
    crew = Color.new(0.0, 0.45, 0.7),
    traitor = Color.new(0.9, 0.6, 0.0),
    inspector = Color.new(0.35, 0.7, 0.9),
}

-- Crew's colour-blind blue is too dark to read as words on a dark
-- menu, so words use this lighter one.
local COLOR_BLIND_CREW_TEXT = Color.new(0.2, 0.6, 0.95)

local WHITE = Color.new(1, 1, 1)

local function isColorBlind(): boolean
    return Accessibility.current().colorBlind ~= "off"
end

local function of(role: string): Color
    local colors = if isColorBlind() then COLOR_BLIND else USUAL
    return colors[role] or WHITE
end

-- The color for a role's name written on a menu. The usual red and
-- blue are a little dark for words there, so menus use the theme's
-- lighter red, green, and blue, which are easy to read on its panels.
local function forText(role: string): Color
    if isColorBlind() then
        return if role == "crew" then COLOR_BLIND_CREW_TEXT else of(role)
    end
    local colors = UI.getTheme().colors
    local themed: { [string]: Color } = {
        crew = colors.green,
        traitor = colors.red,
        inspector = colors.blue,
    }
    return themed[role] or colors.text
end

return table.freeze({ of = of, forText = forText })
