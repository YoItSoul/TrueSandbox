# Voice

Hold V to talk, or with toggle talk on in the game's settings, press V to start and again to stop. The game shows its own microphone in the top-right corner whenever yours is open; no mod can hide it.

## For modders

- See the [Voice](https://truedocs.studioblack.dev/api/voice/) page for the API.
- V is a talk key (`pushToTalk = true`): the game opens the microphone only while a talk key is held, or right after a click on a mod's own button, and the Keys page in Settings says which keys open it.
- **Who hears you** is the server's call, set by the game mode with [`Voice.setReach`](https://truedocs.studioblack.dev/api/voice/set-reach/): everyone (Sandbox), your team, or the people near you. Nearby voices come from the speaker's mouth, through the game's sound engine: walls muffle them, distance thins them, rooms echo them, and headphones place them around you. Everyone and team voices play like a radio.
- **How good voices sound** is up to whoever runs the server: low, standard, high, or studio (stereo, for people with good microphones).
- **Who's talking** shows on the right side of the screen (as "Player 3" in streamer mode).
- **Mute anyone's voice** by right-clicking their name on the scoreboard (it adds the `voice_mute` action with `scoreboard:add_action` and listens for `scoreboard:action`). Mutes are saved on your computer by each player's `serverId`, which a server gives someone for good and every other server gives them differently, so a mute stays on that person on that server: through name changes, new matches, and leaving and joining again, and it never lands on anyone else. Mutes that older copies saved by `matchId` (new every match) are dropped.
- Voice chat starts off for players under 16. They can turn it on in the settings.

## Files

- `client/voice.luau`: the talk key, who's talking, and muting.
