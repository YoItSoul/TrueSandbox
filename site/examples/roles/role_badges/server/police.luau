--!strict

-- A police role that can arrest, given to everyone here for an hour.
-- It's public, so every player's game sees who holds it.
Permissions.define("arrest", { description = "Arrest people", default = "admin" })
Roles.define("police", {
    title = "Police",
    color = Color.fromHex("#3060ff"),
    permissions = { "arrest" },
    public = true,
})

Players.each(function(player)
    Roles.grant(player, "police", { duration = 3600 })
end)
