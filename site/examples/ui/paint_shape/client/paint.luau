--!strict

UI.canvas({
    anchor = "center",
    width = 420,
    height = 200,
    draw = function(paint, width, height)
        paint:shape({
            points = {
                { x = 0, y = 70 },
                { x = 260, y = 70 },
                { x = 260, y = 10 },
                { x = width, y = height / 2 },
                { x = 260, y = 190 },
                { x = 260, y = 130 },
                { x = 0, y = 130 },
            },
            color = Color.fromHex("#5cc96b"),
        })
    end,
})
