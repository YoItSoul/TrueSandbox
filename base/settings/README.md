# Settings

Opens the game's own settings window: graphics and the screen, how the view turns, sound, and every key in the game. A player's settings belong to them, so that window is part of the game and no mod can change what's in it. Mods can read the choices (`Graphics.current`, `Input.look`, `Sounds.mix`, `Sounds.output`, `Input.actions`), and a game mode can still pick the default keys for its own actions (`Input.setDefaultKeys`); the player's own choice always wins.

## Opening it

Call `UI.openSettings()` from your own button, like a pause menu's Settings button. It only works right after the player clicks that button (or presses Enter or a controller's confirm button on it), and a click on one mod's button never counts for another, so it's always the mod whose button was pressed that opens the window. Players can also type `settings` in the game's console, a command of the game's own that no mod can take.

The window says when it opens and closes with `settings:opened` and `settings:closed` (and `Events.SettingsOpened` and `Events.SettingsClosed`), so a pause menu can step aside while it's open (see `base/base/client/pause_menu.luau`).

`settings:open` used to open it for whoever posted it. It can't any more, since the press belongs to the mod that posted it, not to this one: this mod now says so once in the log, naming the mod that posted it.
