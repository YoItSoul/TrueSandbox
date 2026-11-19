--!strict

-- Three things to do with a prop, in two groups. Hold G on one to see them in the menu.
Interactions.add("freeze", {
    text = "Freeze",
    group = "Physics",
    canRun = function(player, target)
        return not target.frozen
    end,
    run = function(player, target)
        target.frozen = true
    end,
})

Interactions.add("launch", {
    text = "Launch",
    group = "Physics",
    canRun = function(player, target)
        return not target.frozen
    end,
    run = function(player, target)
        target:applyImpulse(vector.create(0, 6 * target.mass, 0))
    end,
})

Interactions.add("paint_red", {
    text = "Paint red",
    group = "Looks",
    run = function(player, target)
        target.color = Color.new(0.85, 0.2, 0.2)
    end,
})
