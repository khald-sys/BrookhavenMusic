# Brookhaven-inspired Roblox Music System

A red-and-black, resizable music window with a draggable floating toggle, playlist, play/pause/stop/next/previous controls, and a volume slider. Playback uses a client-side `Sound` parented to `SoundService`, so it continues while the player rides a scooter or another vehicle and is not tied to character respawns. The server verifies the configured Game Pass and authorizes requests against a server-owned song allowlist.

## Files

- `src/client/MusicPlayer.client.lua` — LocalScript and generated UI.
- `src/server/MusicPlayer.server.lua` — server validation, Game Pass check, and RemoteEvent creation.

## Configure before testing

1. Publish the Roblox experience and create a Game Pass for it.
2. In `src/server/MusicPlayer.server.lua`, replace `GAME_PASS_ID = 0` with the numeric ID of your Game Pass. The system intentionally denies access while this remains `0`.
3. In the same server script, replace the `TRACKS` entries' `soundId = 0` values with numeric Roblox audio asset IDs you are authorized to use. Update each `title` and `key` as desired; keys must be unique. For example, an entry has the form `{ key = "songA", title = "Song A", soundId = 1234567890 }`. That number is an example of the required format, not a supplied playable asset. Do not leave an ID at zero: zero-ID entries are excluded from the playlist.
4. Confirm the experience has permission to use every audio asset. Roblox audio privacy/experience permissions may prevent playback even when an ID exists.

The Game Pass ID and audio IDs are intentionally not invented or bundled. Configure them with IDs belonging to your experience and permitted audio. With no valid tracks configured, the server remains safe but the client has no songs to play.

## Install in Roblox Studio

1. Open the experience in Studio and enable **View → Explorer**.
2. Create a **Script** under `ServerScriptService`; paste in `src/server/MusicPlayer.server.lua`.
3. Create a **LocalScript** under `StarterPlayer → StarterPlayerScripts`; paste in `src/client/MusicPlayer.client.lua`.
4. Configure the Game Pass and at least one permitted audio asset as described above. No RemoteEvents need to be created manually; the server script creates `ReplicatedStorage/BrookhavenMusicRemotes/Request` and `State` at runtime.
5. Press **Play** in Studio. Use an account that owns the Game Pass (or test the experience's pass configuration with an eligible account). Click the floating music-note button, choose a track, and test playback, volume, resizing, dragging, and riding a scooter.
6. Check **View → Output** for `BrookhavenMusic server ready (...)`. The client shows a denial message when the pass is missing or cannot be verified.

## Security and behavior

- The client sends action names and track keys, never an arbitrary asset ID. The server accepts only configured keys and clamps volume to `[0, 1]`.
- The server checks Game Pass ownership before processing every request, caches successful/negative checks briefly, and applies a per-player request cooldown. A failed Marketplace check fails closed.
- The client UI is not a security boundary; server configuration and validation are authoritative. Use Roblox's own asset permissions as an additional requirement.
- This is a standalone music player inspired by a general red/black aesthetic; it does not include Brookhaven's proprietary assets or claim affiliation with the Brookhaven experience.

## Validation notes

The scripts use standard Roblox Luau APIs and are organized for direct Studio placement. This environment does not provide Roblox Studio/Luau execution, so the code has not been run in Studio; complete the in-Studio test steps above and review Output for runtime or audio-permission issues.
