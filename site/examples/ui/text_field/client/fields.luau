--!strict

local form = UI.panel({ anchor = "center", gap = 10, width = 480 })
UI.label({ parent = form, text = "Your name", role = "caption" })
UI.textField({ parent = form, text = "Alex", keepTyping = false })
UI.label({ parent = form, text = "Chat", role = "caption" })
local chat = UI.textField({ parent = form, placeholder = "Say something" })
chat.submitted:connect(function(text)
    Log.info(`said {text}`)
    chat.text = ""
end)
