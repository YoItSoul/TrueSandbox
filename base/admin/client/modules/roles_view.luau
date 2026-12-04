--!strict

-- ============================================================
-- Admin: the Ranks page's Roles view
-- ============================================================
-- Every role on the server and what it gives, who here holds
-- which, and one row to give or take a role:
--
--   For Bea (picked on the Players page)
--   [VIP]  for [30 days]   Give   Take away
--
-- The person is whoever is picked on the Players page, so there's
-- one way to pick someone in the whole menu. The server checks
-- every rule again (the roles power, never on a higher rank, only
-- roles whose permissions you have).
-- ============================================================

local Shared = require("../../shared/admin")

local PICK_WIDTH = 240
local BUTTON_WIDTH = 160

export type Facts = { lines: { string }, names: { string }, held: { string }, picked: string }
export type Change = (role: string, seconds: number, giving: boolean) -> ()

export type View = { show: (facts: Facts) -> () }

local function build(parent: UIPanel, width: number, height: number, change: Change): View
    local sizes = UI.getTheme().sizes
    local who = UI.label({ parent = parent, text = "", role = "small", width = width })
    local row = UI.panel({ parent = parent, layout = "row", gap = sizes.gapSmall })
    local rolePick =
        UI.dropdown({ parent = row, options = { Translations.text("(no roles you can give)") }, width = PICK_WIDTH })
    UI.label({ parent = row, text = Translations.text("for"), verticalAlign = "center" })
    local lengths: { string } = {}
    for _, length in Shared.BAN_LENGTHS do
        table.insert(lengths, Translations.text(length.label))
    end
    local lengthPick = UI.dropdown({ parent = row, options = lengths, width = PICK_WIDTH })
    lengthPick.selected = #lengths
    local give = UI.button({ parent = row, text = Translations.text("Give"), width = BUTTON_WIDTH })
    local take = UI.button({ parent = row, text = Translations.text("Take away"), width = BUTTON_WIDTH })
    local list = UI.scroll({
        parent = parent,
        width = width,
        height = height - 2 * sizes.control - 3 * sizes.gapMedium,
        gap = sizes.gapSmall,
    })
    local about = UI.label({ parent = list, text = "", width = width - sizes.gapLarge })
    local names: { string } = {}
    local hasPicked = false

    local function picked(): string?
        return if hasPicked then names[rolePick.selected] else nil
    end
    give.pressed:connect(function()
        local role = picked()
        local length = Shared.BAN_LENGTHS[lengthPick.selected]
        if role and length then
            change(role, length.seconds or 0, true)
        end
    end)
    take.pressed:connect(function()
        local role = picked()
        if role then
            change(role, 0, false)
        end
    end)

    local function show(facts: Facts)
        names = facts.names
        hasPicked = facts.picked ~= ""
        rolePick.options = if #names > 0 then names else { Translations.text("(no roles you can give)") }
        rolePick.selected = math.clamp(rolePick.selected, 1, math.max(1, #names))
        who.text = if hasPicked
            then Translations.text("For {name} (picked on the Players page)", { name = Players.shownText(facts.picked) })
            else Translations.text("Pick someone on the Players page to give or take a role.")
        give.enabled = hasPicked and #names > 0
        take.enabled = give.enabled
        local roles = if #facts.lines > 0
            then table.concat(facts.lines, "\n")
            else Translations.text("No roles yet. Add one to admin.toml, like [roles.vip], or a mod defines its own.")
        local held = if #facts.held > 0
            then table.concat(facts.held, "\n")
            else Translations.text("Nobody here has a role.")
        about.text = Players.shownText(Translations.text("{roles}\n\nHere now:\n{held}", { roles = roles, held = held }))
    end

    return { show = show }
end

return table.freeze({ build = build })
