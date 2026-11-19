--!strict

-- ============================================================
-- Settings
-- ============================================================
-- A player's settings (graphics, screen, how the view turns,
-- sound, and keys) live in the game's own settings window, which
-- no mod can change. This passes on when it opens and closes as
-- "settings:opened" and "settings:closed" (also
-- Events.SettingsOpened and Events.SettingsClosed), so a pause
-- menu can step aside. `settings` in the game's console opens it:
-- that command is the game's own, not this mod's.
--
-- Opening the window takes a click (or Enter, or a controller's
-- confirm button) on the opening mod's own button, so the mod
-- whose button it is calls UI.openSettings() itself. A press on
-- one mod's widget never counts for another, or a mod listening
-- for any message could use someone else's click. So
-- "settings:open" from another mod can't open it any more; we say
-- so once, with the fix.
-- ============================================================

local hasExplained = false

Messages.listen("settings:open", function(_data: JsonValue?, fromMod: string)
    if pcall(UI.openSettings) or hasExplained then
        return
    end
    hasExplained = true
    Log.warn(
        `{fromMod} posted "settings:open", which can't open the settings window any more: `
            .. "opening it takes a click on the opening mod's own button. Call "
            .. "UI.openSettings() from that button instead."
    )
end)

Events.SettingsOpened:connect(function()
    Messages.post("settings:opened")
end)

Events.SettingsClosed:connect(function()
    Messages.post("settings:closed")
end)
