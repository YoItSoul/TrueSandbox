--!strict

UI.canvas({
    anchor = "center",
    width = 420,
    height = 200,
    draw = function(paint, width, height)
        paint:rect({ x = 0, y = 0, width = 200, height = height, color = Color.fromHex("#2a7f62"), corners = 16 })
        paint:rect({ x = 220, y = 0, width = 200, height = height, color = Color.fromHex("#f0a040"), corners = 16, outline = 6 })
    end,
})
