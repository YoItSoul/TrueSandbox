--!strict

-- ============================================================
-- Why you can't change something
-- ============================================================
-- entity:allows is the game's rule for who may change what (see
-- base/base/server/protection.luau). When it says no, the tool gun
-- and the menus say why in a few words, so a player who clicks
-- someone's car or a wall of the map knows it wasn't a missed click.
--
-- The tool gun has the same file (base/tools/server/modules): mods
-- can't require each other's files, so each keeps its own copy.
-- ============================================================

-- Why `player` may not change `thing`, or nil when they may.
local function whyNot(player: ServerPlayer, thing: ServerEntity): string?
    if thing:allows(player) then
        return nil
    elseif thing:hasTag("map") then
        return "The map can't be changed."
    elseif Players.fromEntity(thing) then
        return "That's a person, not a thing."
    end
    local owner = thing.owner
    if owner and owner ~= player then
        return `That's {owner.name}'s.`
    end
    return "That isn't yours to change."
end

return table.freeze({ whyNot = whyNot })
