--!strict

-- A window in the middle of the screen, with the world behind it blurred and a little darker.
-- Looks.setBackdrop(false) takes the blur away again when the window closes.
local window = UI.panel({ anchor = "center", box = "window", width = 520, gap = 12 })
UI.label({ parent = window, text = "Paused", role = "heading" })
UI.label({ parent = window, text = "The world goes on behind this window.", role = "small", width = 460 })
Looks.setBackdrop({ blur = 1, shade = 0.35 })
