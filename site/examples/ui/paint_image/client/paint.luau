--!strict

UI.canvas({
    anchor = "center",
    width = 420,
    height = 200,
    draw = function(paint, width, height)
        for index = 0, 1 do
            paint:image({ file = "assets/icons/heart.png", x = index * 140, y = 30, width = 128, height = 128 })
        end
        paint:image({ file = "assets/icons/heart.png", x = 280, y = 30, width = 128, height = 128, tint = Color.fromHex("#606060") })
    end,
})
