--!strict

-- Every Sandbox player starts with the hand and the tool gun, if
-- those mods are installed.
Events.PlayerJoined:connect(function(player)
    for _, name in { "hand", "tool_gun" } do
        local tool = Weapons.get(name)
        if tool then
            player:giveWeapon(tool)
        end
    end
end)
