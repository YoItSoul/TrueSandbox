--!strict

-- ============================================================
-- The spawn menu's soldiers
-- ============================================================
-- Each soldier in the spawn menu's NPCs tab is a kind of entity
-- (Entities.define), named by its tactic: "soldiers:friendly",
-- "soldiers:assault", and so on. The menu spawns one where you aim,
-- as a rifle lying there; the server takes it away at once and puts
-- a soldier in its place (server/soldiers.luau). Both sides define
-- the kinds, by the same name, so every player's menu can list them.

export type Tactic = "friendly" | "assault" | "flanker" | "sneaker" | "rifleman"

local TACTICS: { Tactic } = { "friendly", "assault", "flanker", "sneaker", "rifleman" }

local MENU_NAMES: { [Tactic]: string } = {
    friendly = "Soldier: friendly",
    assault = "Soldier: assault",
    flanker = "Soldier: flanker",
    sneaker = "Soldier: sneaker",
    rifleman = "Soldier: rifleman",
}

-- What lies where you aimed for the moment before the soldier stands
-- there. The basic rifle is small and always loaded with this mod.
local STAND_IN = "basic_weapons:rifle_basic"

local function isTactic(name: string?): boolean
    return name ~= nil and MENU_NAMES[name :: any] ~= nil
end

-- The menu's tile shows the body a soldier wears: Soldier 03, or the open
-- mannequin without that mod, rather than the rifle
-- that stands in while one arrives.
local PICTURES = { "soldier_03:soldier", "bodies:open_mannequin" }

local function picture(): string?
    for _, model in PICTURES do
        local mod = string.match(model, "^([%w_]+):")
        if mod and Mod.isLoaded(mod) then
            return model
        end
    end
    return nil
end

local function listInSpawnMenu()
    local previewModel = picture()
    for _, tactic in TACTICS do
        Spawnlist.add({ id = tactic, category = "NPCs", name = MENU_NAMES[tactic], spawns = tactic, previewModel = previewModel })
    end
end

return table.freeze({
    TACTICS = TACTICS,
    STAND_IN = STAND_IN,
    isTactic = isTactic,
    listInSpawnMenu = listInSpawnMenu,
})
