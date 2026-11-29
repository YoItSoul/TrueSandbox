# Admin

Gives a server its admins: ranks, roles beside them (VIP, builder), an admin menu, commands, watching players unseen, warnings, votes for when no admin is on, reports and appeals to admins, ranks you can change in the game, and a log of everything admins do. How to use it as a host is on the docs site: [Admins and Bans](https://truedocs.studioblack.dev/host/admins/).

- **Ranks** come from `admin.toml` in the server folder (made the first time, with notes), or are given in the game. The top rank is **superadmin**, with every power. The host playing on their own game is always one. On a dedicated server, make the first one from its window: type `players` to see everyone's id, then `rank <name> superadmin`, or put the id in `admin.toml`. The old name `owner` still means superadmin.
- **Roles** say what someone is (VIP, donator, builder, a mod's police), beside their one rank: `[roles.vip]` in `admin.toml`, `{ rank = "moderator", roles = ["vip"] }` in `[people]`, `role bea +vip 30d` in the game, or any mod's `Roles.grant`. A role gives and takes away permissions (deny wins) but never changes who outranks whom, so a VIP can never act on staff. Roles from the game and from mods are kept by account across joins and restarts, end on time, and the player is told. Ranks given in the game can end too: `rank bea moderator 30d`.
- **F3**, or `admin` in the console (the key under **Escape**), opens the admin menu for anyone with a rank (change the key in Settings, Keys): Players, Bans, Ranks, Reports, Server, Log. The Players, Bans, and Ranks lists each have a search box and come a page at a time (10 players, 6 bans, or 8 ranked people), so they stay quick with 500 players or 1,000 bans.
- **Commands** work in chat with a `/` and in the server window without: `kick`, `warn`, `warnings`, `unwarn`, `ban`, `unban`, `bans`, `mute`, `unmute`, `spectate`, `unspectate`, `bring`, `goto`, `return`, `freeze`, `unfreeze`, `cleanup`, `map`, `maps`, `restart`, `say`, `rank`, `ranks`, `rankedit`, `role`, `roles`, `players`, `admins`, `report`, `reports`, `votekick`, `votemap`, `vote`, `admin_reload`. `/help` lists them.
- **Everyone** gets Report to admins... and Vote to kick... on the scoreboard, the vote card (F1 yes, F2 no), and the card for a warning.
- **The admin log** is `logs/admin-<month>.txt` in the server folder.
- **Every mod's permissions** are decided by the ranks: other mods register theirs with `Permissions.define`, and a rank has one when its level reaches the permission's default, or when `admin.toml` lists it in the rank's `powers` by full name (`"props:build_big"`). This mod's own powers are permissions too (`admin:kick`, ...). `decide_permissions = false` in `admin.toml` leaves the deciding to another permissions mod; the menu and commands then follow it.

Nothing here trusts a player's game: the menu and `/commands` only ask, and the server checks the asker's rank, and the target's, every time. Nor can a game make the server work harder on a big server by asking more: each admin's menu is answered at most twice a second (asks in between are folded into the next answer), only someone who can lift bans has the ban list looked through, the vote card goes out at most twice a second while a vote runs, and a player can change their vote once a second.

## Don't edit this folder

It's replaced when the game updates. To add to it, make a mod of your own with its own id: press **Make a new mod** at the bottom of the game's **Mods** window (Escape, then **Mods**). It plays from the next game you start, next to this one, and works with it through what this mod shares:

- **New commands:** add them with `Console.command`. They work in chat and the server window, like this mod's own, and `/help` lists them. Check who typed it yourself, every time.
- **Who may do what:** `player:can("admin:kick")` (the same as `Permissions.has(player, "admin:kick")`) on the server, or your mod's own permissions from `Permissions.define`; this mod's ranks answer both. `player:getValue("admin:powers")` still lists a player's powers, like `{ "kick", "mute" }`. `admin:title` is the title after their name on the scoreboard, for everyone; `admin:rank` is the rank's name, on the server. See [How the base mods talk](https://truedocs.studioblack.dev/start/base-mod-contracts/).

To ship a whole different admin mod, give it its own id. It reads `<its id>.toml` in the server folder, not `admin.toml`. A game mode built on Base then leaves this one out with `excludes = ["admin"]` and puts yours in its `includes`.

## Learning from it

It's a teaching mod: each file explains what it does and why, in plain words.

- `shared/admin.luau`: the powers, ban reasons and lengths, and the messages between the menu and the server. `shared/spectating.luau`, `warnings.luau`, `votes.luau`, `reports.luau`: the same for each of those.
- `server/admin.luau`: wires the parts together, and what happens when people join and leave. A join reads `admin.toml` again, once for everyone joining in the same moment, and only tells everyone their rank again when the file changed someone's.
- `server/modules/permission_answers.luau`: this mod's powers as permissions, and how its ranks answer every mod's permissions (`Permissions.onCheck`).
- `server/modules/ranks.luau`: who has which rank: the host, `admin.toml` (read with `Config.load`), and ranks given in the game (kept with `Storage`). `rank_file.luau` checks what's in `admin.toml`, turns each mistake into a sentence, and keeps the old rank name `owner` working; `rules_file.luau` does the same for `[warnings]` and `[votes]`.
- `server/modules/role_file.luau`: `[roles]` in `admin.toml` and the roles `[people]` lines give, made into engine roles (`Roles.define`). `held_roles.luau`: keeping roles from the game and from mods by account (`Storage`), giving them back on joining, and saying when one has ended (`Events.RolesChanged`). `role_actions.luau`: `role bea +vip 30d` and the Roles view, with their rules.
- `server/modules/rank_editor.luau`: changing ranks in the game, with its rules (nobody makes a rank stronger than their own, and superadmin never changes) and undo. `rank_edits.luau` saves the changes to `ranks.toml` in this mod's data folder with `Files`, and reads it back with `Config.parse`.
- `server/modules/actions.luau`: kick, ban, unban, mute. `moving.luau`: bring, goto, return, freeze, clean-up. `server_actions.luau`: map, restart, say, giving ranks (and the "Are you sure?" for big ones).
- `server/modules/spectating.luau`: watching players unseen with `player:spectate`, and why players aren't told.
- `server/modules/warnings.luau`: warnings, kept by account, and kicking or banning after enough.
- `server/modules/votes.luau`, `vote_rules.luau`, `vote_outcomes.luau`: votes, the rules that stop them being abused, and what a passed vote does.
- `server/modules/reports.luau`: reports from players to this server's admins, kept apart from the game's own report window (Report to True Sandbox on the scoreboard, or `report` in the console), and appeals from banned players (`Events.BanAppealed`).
- `server/modules/commands.luau`, `player_commands.luau`, `server_commands.luau`, `vote_commands.luau`, `command_words.luau`, `targets.luau`: the typed commands (`Console.command`) and who a typed name means.
- `server/modules/menu_requests.luau`: answering the menu, at most twice a second for each admin. `menu_lists.luau`: the Players, Bans, and Ranks lists, a page of what fits the search at a time.
- `server/modules/admin_log.luau`: the admin log (`Log.record`). `telling.luau`: telling players, and the `admin:rank`, `admin:powers`, `admin:title` values other mods read.
- `server/modules/config_template.luau`: the `admin.toml` a new server starts with.
- `client/admin.luau` and `client/modules/`: the menu and its pages (`roles_view.luau` is the Ranks page's Roles view), the scoreboard items, and rank tags and public role badges on the scoreboard. `pager.luau` is the search box and Previous and Next over a list.
- `client/spectating.luau`: the card and keys while you watch, and the view from behind (a `Cameras.rig` that follows them).
- `client/warnings.luau`, `client/votes.luau`, `client/reports.luau`: what every player sees: the warning card, the vote card, and Report to admins.
