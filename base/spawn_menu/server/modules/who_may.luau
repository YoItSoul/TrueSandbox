--!strict

-- ============================================================
-- Who may change the server
-- ============================================================
-- The Server and Saves tabs are for those who may change the
-- server: with Base's admin mod, whoever has its map power
-- ("admin:map", the same people its freedom and map commands let);
-- without it, the host.
-- ============================================================

local function mayChange(player: ServerPlayer): boolean
    if Mod.isLoaded("admin") then
        local known, has = pcall(Permissions.has, player, "admin:map", nil)
        return known and has
    end
    return player.isHost
end

return table.freeze({ mayChange = mayChange })
