--!strict

-- Any client mod can show a note in the top right corner by posting
-- "toasts:show" with the text, and how long it stays if not 4 seconds:
--
--   Messages.post("toasts:show", { text = "Saved your build", seconds = 3 })
--
-- The topic's shape checks what arrives, so a mod that sends the wrong
-- thing never reaches the handler. fromMod says who sent it.
type Toast = { text: string, seconds: number? }

local Show: MessageDescriptor<Toast> = Messages.define("toasts:show", { text = "string", seconds = "number?" })

local sizes = UI.getTheme().sizes
local column = UI.panel({ anchor = "top_right", offset = { x = -24, y = 24 }, gap = sizes.gapSmall, box = "none" })

Messages.listen(Show, function(toast: Toast, fromMod: string)
    local card = UI.panel({ parent = column, box = "window", gap = 2 })
    UI.label({ parent = card, text = toast.text })
    UI.label({ parent = card, text = fromMod, role = "small" })
    Timers.after(math.clamp(toast.seconds or 4, 1, 30), function()
        card:destroy()
    end)
end)

-- Two notes, as other mods would post them.
Messages.post("toasts:show", { text = "Saved your build", seconds = 20 })
Messages.post("toasts:show", { text = "A new player joined", seconds = 20 })
