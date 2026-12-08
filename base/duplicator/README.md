# Duplicator

One tool gun tool, **Duplicator**, under Building, for copying builds. Copy a build and everything joined to it, paste it as often as you like, and keep copies in files on your own computer.

- **Copy:** right click (LT on a controller) any part of a build. You get it and everything welded, roped, hinged, or attached to it, outlined for a moment, and a toast says what was copied. That's how you choose what's in a copy: by joining it. **Duplicate** in the context menu (C) and the interaction menu (G) copies too, and picks the Duplicator for you.
- **Paste:** a see-through ghost of the copy stands where you aim, and a left click (RT) puts a copy there, as yours, as often as you like. The mouse wheel or Page Up and Page Down raise it. To turn it, hold the middle mouse button and move the mouse (Shift snaps to 45°), or use Comma and Period. On a controller, hold LB and use the d-pad.
- A paste goes down a few things each tick, with a bar ("Pasting 40%"), so even a big build doesn't stall the server. Its things stay frozen until it's all down, then the joints go on, then **Frozen after** applies. The whole paste is one step on your undo list. If something goes wrong part way, everything it made is taken away.
- Only what you may change is copied: anything of someone else's joined on is left out, and the toast says so. People and characters are never copied.
- Each pasted thing goes through the server's spawn rules, like Sandbox's prop limit. The toast says how many were left out. Things from mods the server doesn't have are skipped.
- **Save** at the top of the Duplicator's panel (in the spawn menu's tools column) keeps what you copied, named after the map and the time. Click a file and **Open** to put it in the duplicator. Right click a file (Y) for **Preview**, **Rename**, **Move** (to a folder), and **Delete**.
- **Paste options:** **Where it was** pastes it exactly where it was copied. **Frozen after** is As copied, Frozen, or Unfrozen. **Ghost** sets how strongly the ghost shows. **Turn** and **Height** are what the keys change.
- **Contraption spawner:** with something copied, **Reload** (R) makes a spawner where you aim: a steel block holding your copy. Its key spawns a fresh copy on its glowing pad, turned the way the spawner is, as yours, and a Button wired to that key works it too. Set the key, a **Spawn delay** (how long after the key the copy appears) and an **Undo delay** (how long each copy stays, 0 for good) under SPAWNER in the panel before you make it. A spawner spawns one copy at a time. You can have 5, each holding up to 50 things. Undo or Remove takes a spawner away.
- **Public folder:** a server can keep a folder of files anyone on it may open. It's off unless the server turns it on. Then right click one of your files and **Share to Public**, and everyone's panel shows it under **Public**, with who shared it. Opening a public file puts it straight in your duplicator. Whoever shared a file may delete it, and so may admins (the `duplicator:public_files` permission). Each player may share 10, and the folder holds 100.
- Sandbox turns it on with `includes = ["duplicator"]`.

## Server settings

The first time it runs, the game writes `duplicator.toml` in the server's folder with every line commented out:

| Setting | Default | |
| --- | --- | --- |
| `mostThings` | 500 | The most things one copy or file may have. |
| `pasteSpeed` | 20 | Things a paste puts down each tick, shared by everyone pasting. |
| `biggestFileMB` | 8 | The biggest file a player may open. |
| `fileSeconds` | 2 | Seconds a player waits between saving or opening files. |
| `mostSpawners` | 5 | Contraption spawners each player may have. |
| `spawnerThings` | 50 | The most things a contraption spawner's copy may have. |
| `publicFolder` | `false` | A public folder of files anyone here may open. |
| `publicFiles` | 100 | The most files in the public folder. |
| `publicEach` | 10 | The most files each player may share to it. |

A game mode can change any of them with the same names: `Messages.post("duplicator:setup", { publicFolder = true, mostSpawners = 2 })`. What it doesn't name keeps its value.

## For modders

- Files are kept on each player's computer, in this mod's Storage (`file_storage`, 64 MB), never on the server. The server writes a file as JSON and sends it in pieces of 12 KB. Opening one sends it back a piece at a time, and the server checks it again.
- A file could be made up by anyone, so a paste from a file brings back only the tool gun's values (`tools_...` and `tools:...`). A server mod whose values are safe to paste from a file says so: `Messages.post("duplicator:safe_values", { prefix = "my_mod_" })`. A copy made in the game keeps every value.
- On a player's game, `Messages.post("duplicator:save")` saves their copy, and `Messages.post("duplicator:open", { name = "Tower" })` opens their newest file with that name (or, with no name, their newest file). `"duplicator:share"` shares one to Public and `"duplicator:delete"` deletes one, by name the same way. `public = true` makes open and delete work on the public folder.
- The public folder is kept in this mod's Storage on the server (`public`, and `file:<id>` for each file). A shared file is checked like any opened file, and a paste from it filters values like any file's.
- It uses the tool gun's messages: `"tools:give"` on the server, which Duplicate uses to hand you the tool; `"tools:own_card"` on your game, so the panel in the spawn menu is this mod's own; `"tools:own_reload"` and `"tools:reloaded"`, so R makes a spawner; and `"tools:bind_key"` and `"tools:key_changed"`, so a spawner's key works like a thruster's.
- A spawner keeps its copy and settings in values (`duplicator_dupe`, `duplicator_key`, `duplicator_delay`, `duplicator_undo`), so it comes back from a map save or an in-game copy. A paste from a file leaves them out, so a spawner from a file holds nothing.
- Don't edit the files in this folder (they're replaced when the game updates). To make your own, make a mod with its own id, and a game mode that includes it instead of this one.

## Files

- `shared/duplicator.luau`: the tool (`Tools.define`) and its network messages.
- `server/duplicator.luau`: copying on a right click or Duplicate, pasting on a left click, saving and opening, and the server's settings.
- `server/modules/copying.luau`: what a copy takes, and where its origin is.
- `server/modules/pasting.luau`: the paste queue, joints, attachments, and the undo step.
- `server/modules/files.luau`: files in pieces, both ways, and checking a file that's opened.
- `server/modules/spawners.luau`: contraption spawners, a kind of entity (`Entities.define`), and their keys.
- `server/modules/public_files.luau`: the public folder: sharing, opening, deleting, and each player's list.
- `assets/models/spawner.glb`: made by `source/make_spawner.py`.
- `client/duplicator.luau`: the keys that turn and raise a paste, and the progress bar.
- `client/modules/tool.luau`: talking to the tool gun (`tools:list`, `tools:set`, `tools:pick`).
- `client/modules/ghost.luau`: the ghost, and the outline of what you copied.
- `client/modules/files.luau`: your files in Storage.
- `client/modules/panel.luau`: the panel in the spawn menu.
