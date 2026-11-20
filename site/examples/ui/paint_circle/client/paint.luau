--!strict

UI.canvas({
    anchor = "center",
    width = 420,
    height = 200,
    draw = function(paint, width, height)
        paint:circle({ x = 100, y = height / 2, radius = 90, color = Color.fromHex("#e05555") })
        paint:circle({ x = 320, y = height / 2, radius = 90, color = Color.fromHex("#f5d547"), outline = 8 })
    end,
})
