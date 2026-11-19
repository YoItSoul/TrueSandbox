--!strict

-- A 3 m block only players ranked admin or moderator may spawn. Everyone else sees it locked.
Spawnlist.add({
    id = "admin_block",
    category = "Building",
    name = "Admin block",
    spawns = "cube_3m",
    restricted = {
        values = { rank = { "admin", "moderator" } },
    },
})

return {}
