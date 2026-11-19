# Kept Things

Look at something, type `keep` in the console, and it's still there the next time this map plays: when the session ends (a map change, or the server stopping) the mod saves everything kept, and when the next session on the map starts, it brings them back where they were, joints, paint, and values included.

It shows the three pieces a persistence mod is made of:

- `Entities.save` turns things in the world into a plain table.
- `Database` keeps that table on the server, one record per map.
- `Events.SessionEnding` and `Events.SessionStarted` are the moments to save and to bring back.

It's an example, not a finished feature: a real one would also save every few minutes, in case the server is stopped without warning, and let players un-keep things. See the Saving and Database pages on the modding site.
