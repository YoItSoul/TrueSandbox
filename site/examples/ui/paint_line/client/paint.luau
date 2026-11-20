--!strict

UI.canvas({
    anchor = "center",
    width = 420,
    height = 200,
    draw = function(paint, width, height)
        paint:line({ from = { x = 0, y = height }, to = { x = 140, y = 0 }, color = Color.fromHex("#4fa3ff"), width = 6 })
        paint:line({ from = { x = 140, y = 0 }, to = { x = 280, y = height }, color = Color.fromHex("#4fa3ff"), width = 6 })
        paint:line({ from = { x = 280, y = height }, to = { x = width, y = 0 }, color = Color.fromHex("#f0f0f0"), width = 2 })
    end,
})
