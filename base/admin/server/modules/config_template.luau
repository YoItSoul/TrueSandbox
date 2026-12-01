--!strict

-- ============================================================
-- Admin: the admin.toml a new server starts with
-- ============================================================
-- Config.load writes this into the server folder the first time,
-- so a host opens a file that already explains itself. Everything
-- in it is a comment except the empty [people] table, so a host
-- who never touches it gets the standard ranks and nobody ranked.
--
-- Top-level settings (welcome, announce_actions,
-- decide_permissions) come before
-- [people]: in TOML, every line after a [table] header belongs to
-- that table.
-- ============================================================

return [[
# Who runs this server, and what they can do.
#
# The game reads this file when the server starts and again whenever someone
# joins, so you can change it while the server runs. Type `admin_reload` in the
# server window to read it straight away.

# Shown in chat to everyone who joins. Leave it "" to show nothing.
welcome = ""

# true: everyone sees who kicked, banned, muted, or froze whom.
# false: only admins see it. Everything goes in the admin log either way.
# (The same setting is in [accountability] below, with the others like it.)
announce_actions = true

# true: these ranks decide every mod's permissions on this server, like a
# building mod's "props:build_big" (see powers below).
# false: another permissions mod decides, and the admin menu and commands follow
# its answers. Ranks, titles, and who outranks whom stay this file's.
decide_permissions = true

# Give someone a rank: one line each under [people], their id and the rank.
# To find an id, type `players` in the server window, or open the admin
# menu in the game (F3, or type admin in the console). Ids look like
# "key:3f9a2c71d0e5b48a19c2".
#
#   "key:3f9a2c71d0e5b48a19c2" = "superadmin"  # Sam
#   "key:81d0c4e2b7a95f3360de" = "moderator"   # Bea
#
# A line can give roles too (see [roles] below), with a rank or without:
#
#   "key:81d0c4e2b7a95f3360de" = { rank = "moderator", roles = ["vip"] }
#   "key:5c1e9a07b3d2f4e86a10" = { roles = ["vip"] }
#
# The ranks, from most power to least:
#   superadmin  everything, including giving and taking ranks
#   admin       kick, warn, ban, unban, mute, spectate, teleport, noclip, god,
#               slay, freeze, clean up, change the map, announce, give roles,
#               and read the admin log
#   moderator   kick, warn, bans of one day at most, mute, spectate, teleport,
#               noclip, freeze, clean up, and read the admin log
# Everyone else is a player. People here can only be changed here; ranks given
# in the game (the admin menu, Ranks, or rank bea moderator 30d) are kept by
# the game, for good or until their time is up.

[people]

# Change a rank, or make your own, with a [ranks.<name>] table. Leave this out
# to use the ranks above. The powers are: kick, warn, ban, unban, mute,
# spectate, teleport, noclip, god, slay, freeze, cleanup, map, announce, ranks,
# roles, see_log, and silent (acting without a line in chat; see
# [accountability] below).
# Other mods' permissions go in the same list by their full name, like
# "props:build_big". A rank also has every other mod's permission that mod
# says is for its level or lower ("moderator", "admin", or "superadmin").
#
# [ranks.helper]
# title = "Helper"          # shown after their name on the scoreboard; "" for nothing
# level = 10                # they can only act on people with a lower level
# powers = ["kick", "mute"]
# longest_ban_hours = 24    # with the ban power: the longest ban they can give
# limits = { "sandbox:props" = 400, kicks_per_hour = 10 }
#                           # numbers mods ask about, like Sandbox's props per
#                           # player (150 for everyone else); this mod's own are
#                           # kicks_per_hour, bans_per_hour, slays_per_hour

# Roles say what someone is (VIP, donator, builder) beside their rank. Anyone
# can have any number of them, and a role never changes who outranks whom, so
# a VIP can never act on staff. Give them under [people] above, or in the game
# with role bea +vip 30d (and role bea -vip to take one away). Other mods can
# check them, and give their own (a store, a job system).
#
# [roles.vip]
# title = "VIP"
# color = "#ffcc00"
# badge = "VIP"                    # shown after their name on the scoreboard
# public = true                    # true: everyone sees it; false: only they do
# permissions = ["chat:color"]     # what it gives: powers, or other mods' permissions
# deny = []                        # what it takes away, even from a rank: deny wins
# limits = { "sandbox:props" = 300 }  # a player gets the most their rank or any role gives
#
# A role can take powers away too. Staff on probation keep their rank, but
# can't ban or slay, kick at most 3 people an hour, and can't build big:
#
# [roles.probation]
# title = "On probation"
# public = false
# deny = ["ban", "slay", "props:build_big"]
# limits = { kicks_per_hour = 3 }

# Tracks are ladders of ranks, lowest first, for promote and demote:
# promote bea staff makes a helper a moderator (and someone with no rank a
# helper), and demote bea staff goes back down, taking the rank away from a
# helper. With only one track, promote bea is enough. Each step follows the
# same rules as rank bea moderator.
#
# [tracks.staff]
# ranks = ["helper", "moderator", "admin"]

# How open this server is about its staff. Everything starts open: every
# player can read the whole admin log (on the scoreboard, or /adminlog), sees
# staff noclip and god, and hears about kicks and bans. Players read on the
# admin log's page which of these you've turned off. To change one, take the #
# off [accountability] and off that line.
#
# [accountability]
# public_log = "everyone"       # who reads the admin log: "everyone", "staff", or "owner"
# staff_powers_shown = true      # false: players don't see staff noclip and god
# announce_actions = true       # false: kicks, bans, and mutes aren't said in chat
# duty_required = true          # false: noclip, god, teleports, and slay work without duty
# powers_while_playing = false  # true: staff alive in a round can use those powers on it
# silent_ranks = []             # ranks that may act silently, like ["admin"]; still logged
# webhook = false               # true: post the log to [admin] webhook in mod-secrets.toml

# Warnings (warn <player> <reason>). Players always see theirs. Kicking or
# banning after enough of them is off until you set a number. To change one,
# take the # off [warnings] and off that line.
#
# [warnings]
# kick_at = 0              # kick after this many warnings (3 is common); 0 = never
# ban_at = 0               # ban after this many (5 is common); 0 = never
# ban_hours = 24           # how long that ban lasts
# forget_after_days = 7    # older ones stop counting, but stay in the history; 0 = never

# Votes, for when no admin is on: votekick <player> <reason>, votemap <map>,
# then everyone presses F1 (yes) or F2 (no). Votes are secret; the admin log
# keeps who voted which way. Nobody with a rank can be voted out.
#
# [votes]
# kick = true                  # players can vote to kick someone
# map = true                   # players can vote to change the map
# only_without_admins = true   # false: votes run while an admin is on too
# min_players = 4              # fewest players on the server for a vote kick
# kick_share = 0.6             # share of everyone who could vote that must say yes (and at least 3)
# map_share = 0.5              # the same for map votes (and at least 2)
# kick_ban_minutes = 20        # how long a vote kick keeps them out
# vote_seconds = 30            # how long a vote runs
# cooldown_minutes = 5         # wait before starting another, or voting on the same person again
# voter_minutes = 2            # time on the server before a player can vote or start one
# map_after_minutes = 10       # map votes open this long into a match
]]
