--!strict

-- A card with a badge for each role you hold, in the role's color,
-- and how long it has left. Events.RolesChanged redraws it when a
-- role is given, taken away, or runs out.
local sizes = UI.getTheme().sizes
local card = UI.panel({ anchor = "top_left", offset = { x = 24, y = 24 }, box = "window", gap = sizes.gapSmall })
UI.label({ parent = card, text = "Your roles", role = "heading" })
local list = UI.panel({ parent = card, gap = sizes.gapSmall, box = "none" })

local function timeLeft(expiresAt: number?): string
    if not expiresAt then
        return "for good"
    end
    local minutes = math.max(0, math.ceil((expiresAt - os.time()) / 60))
    return `{minutes} min left`
end

local function show()
    list:destroyChildren()
    for _, grant in LocalPlayer.roles do
        local row = UI.panel({ parent = list, layout = "row", gap = sizes.gapSmall, box = "none" })
        UI.label({ parent = row, text = grant.title, color = grant.color })
        UI.label({ parent = row, text = timeLeft(grant.expiresAt), role = "small", verticalAlign = "center" })
    end
end

Events.RolesChanged:connect(function(player)
    if player == LocalPlayer then
        show()
    end
end)
show()
