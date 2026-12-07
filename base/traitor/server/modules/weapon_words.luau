--!strict

-- ============================================================
-- Traitor: a weapon's name in a sentence
-- ============================================================
-- "a basic pistol", "an AK-74": the weapon's own title, lowered
-- except for words written in capitals, with "a" or "an" in front.
-- The inspector's clue and the bot inspector's lines both say it.
-- ============================================================

local WeaponWords = {}

local function lowered(title: string): string
    return (string.gsub(title, "%a+", function(word: string): string
        return if string.find(word, "%u", 2) then word else string.lower(word)
    end))
end

-- The weapon named `name` with "a" or "an", or nil when there's no
-- such weapon in this game.
function WeaponWords.aWeapon(name: string): string?
    local weapon = if name ~= "" then Weapons.get(name) else nil
    if not weapon then
        return nil
    end
    local title = lowered(weapon.title)
    local article = if string.find(title, "^[AEIOUaeiou]") then "an" else "a"
    return `{article} {title}`
end

return WeaponWords
