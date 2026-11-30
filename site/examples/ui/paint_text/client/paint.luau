--!strict

UI.canvas({
    anchor = "center",
    width = 520,
    height = 200,
    draw = function(paint, width, height)
        paint:text({ text = "ROUND 3", x = 0, y = 20, textSize = 72, bold = true, width = width, align = "center", outline = 6, outlineColor = Color.fromHex("#1b1f24") })
        paint:text({ text = "Hold the yard for 60 seconds", x = 0, y = 120, textSize = 28, width = width, align = "center", color = Color.fromHex("#b8c2cc") })
    end,
})
