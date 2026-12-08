# Duplicator

One tool gun tool, **Duplicator**, under Building, for copying builds. Copy a build and everything joined to it, paste it as often as you like, and keep copies in files on your own computer.

- **Copy:** right click (LT on a controller) any part of a build. You get it and everything welded, roped, hinged, or attached to it, outlined for a moment, and a toast says what was copied. That's how you choose what's in a copy: by joining it. **Duplicate** in the context menu (C) and the interaction menu (G) copies too, and picks the Duplicator for you.
- **Paste:** a see-through ghost of the copy stands where you aim, and a left click (RT) puts a copy there, as yours, as often as you like. The mouse wheel or Page Up and Page Down raise it. To turn it, hold the middle mouse button and move the mouse (Shift snaps to 45°), or use Comma and Period. On a controller, hold LB and use the d-pad.
- A paste goes down a few things each tick, with a bar ("Pasting 40%"), so even a big build doesn't stall the server. Its things stay frozen until it's all down, then the joints go on, then **Frozen after** applies. The whole paste is one step on your undo list. If something goes wrong part way, everything it made is taken away.
- Only what you may change is copied: anything of someone else's joined on is left out, and the toast says so. People and characters are never copied.
- Each pasted thing goes through the server's spawn rules, like Sandbox's prop limit. The toast says how many were left out. Things from mods the server doesn't have are skipped.
- **Save** at the top of the Duplicator's panel (in the spawn menu's tools column) keeps what you copied, named after the map and the time. Click a file and **Open** to put it in the duplicator. Right click a file (Y) for **Preview**, **Rename**, **Move** (to a folder), and **Delete**.
- **Paste options:** **Where it was** pastes it exactly where it was copied. **Frozen after** is As copied, Frozen, or Unfrozen. **Ghost** sets how strongly the ghost shows. **Turn** and **Height** are what the keys change.
- Sandbox turns it on with `includes = ["duplicator"]`.

## Server settings

The first time it runs, the game writes `duplicator.toml` in the server's folder with every line commented out:

| Setting | Default | |
| --- | --- | --- |
| `mostThings` | 500 | The most things one copy or file may have. |
| `pasteSpeed` | 20 | Things a paste puts down each tick, shared by everyone pasting. |
| `biggestFileMB` | 8 | The biggest file a player may open. |
| `fileSeconds` | 2 | Seconds a player waits between saving or opening files. |

## For modders

- Files are kept on each player's computer, in this mod's Storage (`file_storage`, 64 MB), never on the server. The server writes a file as JSON and sends it in pieces of 12 KB. Opening one sends it back a piece at a time, and the server checks it again.
- A file could be made up by anyone, so a paste from a file brings back only the tool gun's values (`tools_...` and `tools:...`). A server mod whose values are safe to paste from a file says so: `Messages.post("duplicator:safe_values", { prefix = "my_mod_" })`. A copy made in the game keeps every value.
- On a player's game, `Messages.post("duplicator:save")` saves their copy, and `Messages.post("duplicator:open", { name = "Tower" })` opens their newest file with that name (or, with no name, their newest file).
- It uses two of the tool gun's messages: `"tools:give"` on the server, which Duplicate uses to hand you the tool, and `"tools:own_card"` on your game, so the panel in the spawn menu is this mod's own.
- Don't edit the files in this folder (they're replaced when the game updates). To make your own, make a mod with its own id, and a game mode that includes it instead of this one.

## Files

- `shared/duplicator.luau`: the tool (`Tools.define`) and its network messages.
- `server/duplicator.luau`: copying on a right click or Duplicate, pasting on a left click, saving and opening, and the server's settings.
- `server/modules/copying.luau`: what a copy takes, and where its origin is.
- `server/modules/pasting.luau`: the paste queue, joints, attachments, and the undo step.
- `server/modules/files.luau`: files in pieces, both ways, and checking a file that's opened.
- `client/duplicator.luau`: the keys that turn and raise a paste, and the progress bar.
- `client/modules/tool.luau`: talking to the tool gun (`tools:list`, `tools:set`, `tools:pick`).
- `client/modules/ghost.luau`: the ghost, and the outline of what you copied.
- `client/modules/files.luau`: your files in Storage.
- `client/modules/panel.luau`: the panel in the spawn menu.
