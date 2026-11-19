--!strict

-- Two things to do with any prop, for the menu in client/own_menu.luau to show.
Interactions.add("freeze", {
    text = "Freeze",
    canRun = function(player, target)
        return not target.frozen
    end,
    run = function(player, target)
        target.frozen = true
    end,
})

Interactions.add("paint_blue", {
    text = "Paint blue",
    run = function(player, target)
        target.color = Color.new(0.25, 0.45, 0.9)
    end,
})
