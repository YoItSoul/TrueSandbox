--!strict

-- ============================================================
-- The main menu: the game modes
-- ============================================================
-- A raised card for each game mode: its name, its rating if it
-- has one, and what it's about. Game modes come from
-- Session.gameModes(), so a mod's new mode shows up here by
-- itself. Sandbox comes first.
--
-- A mode that's part of a bigger one (part_of in its mod.toml)
-- gets a one-line card right under that one, so a game with many
-- small modes still fits.
--
-- The picked card gets the highlight edge (selected = true). The
-- cards are cards, not buttons, so the pointer, the arrow keys and
-- a controller's d-pad all move onto them, and A or Enter picks.
-- ============================================================

local Layout = require("./layout")

local FIRST_MODE = "sandbox"

export type ModeList = {
    modes: { GameModeDescriptor },
    highlight: (id: string) -> (),
}

type Pick = (gameMode: GameModeDescriptor) -> ()

local function sandboxFirst(): { GameModeDescriptor }
    local modes: { GameModeDescriptor } = {}
    for _, gameMode in Session.gameModes() do
        table.insert(modes, if gameMode.id == FIRST_MODE then 1 else #modes + 1, gameMode)
    end
    return modes
end

local function addModeCard(parent: UIParent, gameMode: GameModeDescriptor): UICard
    local card = UI.card({
        parent = parent,
        box = "card",
        gap = Layout.TINY_GAP,
        width = Layout.MODE_CARD_WIDTH,
    })
    local heading = UI.panel({ parent = card, layout = "row", gap = Layout.SMALL_GAP })
    UI.label({ parent = heading, text = gameMode.name, role = "heading" })
    if gameMode.rating then
        UI.label({
            parent = heading,
            text = `Rated {gameMode.rating}`,
            role = "small",
            color = UI.getTheme().colors.accent,
            verticalAlign = "center",
        })
    end
    UI.label({
        parent = card,
        text = gameMode.description,
        role = "small",
        width = Layout.MODE_TEXT_WIDTH,
    })
    return card
end

local function addPartCard(parent: UIParent, gameMode: GameModeDescriptor, master: string): UICard
    local card = UI.card({
        parent = parent,
        box = "card",
        layout = "row",
        gap = Layout.SMALL_GAP,
        width = Layout.MODE_CARD_WIDTH,
    })
    UI.label({ parent = card, text = master, role = "small", verticalAlign = "center" })
    UI.label({ parent = card, text = gameMode.name })
    return card
end

-- ============================================================
-- Putting the cards in order
-- ============================================================
-- Each mode is followed by the modes that are part of it. A mode
-- that's part of one that isn't installed still gets a card, with
-- the missing mode's id as its heading.

local function build(parent: UIParent, pick: Pick): ModeList
    local modes = sandboxFirst()
    local cards: { [string]: UICard } = {}
    local namesById: { [string]: string } = {}
    for _, gameMode in modes do
        namesById[gameMode.id] = gameMode.name
    end

    local function highlight(id: string)
        for cardId, card in cards do
            card.selected = cardId == id
        end
    end

    local function add(card: UICard, gameMode: GameModeDescriptor)
        card.pressed:connect(function()
            highlight(gameMode.id)
            pick(gameMode)
        end)
        cards[gameMode.id] = card
    end

    local function addWithParts(master: GameModeDescriptor)
        add(addModeCard(parent, master), master)
        for _, gameMode in modes do
            if gameMode.partOf == master.id then
                add(addPartCard(parent, gameMode, master.name), gameMode)
            end
        end
    end

    for _, gameMode in modes do
        local partOf = gameMode.partOf
        if not partOf then
            addWithParts(gameMode)
        elseif not namesById[partOf] then
            add(addPartCard(parent, gameMode, partOf), gameMode)
        end
    end

    return { modes = modes, highlight = highlight }
end

return table.freeze({ build = build })
