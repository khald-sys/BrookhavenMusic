# Brookhaven-inspired Roblox Music System

A standalone Roblox music player with a red-and-black responsive UI, server-verified Game Pass access, a server-approved playlist, and 3D scooter/vehicle playback that nearby players can hear. It does not include Brookhaven proprietary assets or claim affiliation with that experience.

## Files and placement

- `src/server/MusicPlayer.server.lua` — **Script** in `ServerScriptService`.
- `src/client/MusicPlayer.client.lua` — **LocalScript** in `StarterPlayer > StarterPlayerScripts`.
- The server creates `ReplicatedStorage/BrookhavenMusicRemotes/Request` and `State` automatically. Do not create a second set of remotes.

## Required configuration

1. **Verify and configure your own Game Pass.** In the server script, set `GAME_PASS_ID` to the numeric pass ID created for this same Roblox experience. It is intentionally `0` and denies access by default. ID `9066988` was supplied, then clarified as not being for this experience; it is not used. Do not use a pass unless you have verified its experience association in Creator Dashboard.
2. **Configure authorized music.** Replace the placeholder `TRACKS` entries with real, numeric Roblox audio asset IDs that your experience is permitted to use, e.g. `{ key = "song_a", title = "Song title", soundId = 1234567890 }`. Do not use invented IDs. Keys must be unique; at least one valid track is needed. Invalid or zero IDs are ignored.
3. **Publish the experience.** Pass ownership checks and audio permissions must be tested in the published Roblox experience using eligible accounts. Audio privacy/asset permissions can prevent playback even if the ID is valid.
4. **Enable DataStore access for Studio testing** if you want saved selections and window geometry to persist while testing in Studio: publish the experience and enable **Game Settings > Security > Enable Studio Access to API Services**. In live servers the experience must be allowed to use DataStores. If storage is unavailable, the player remains usable for the session and the script warns in Output.
5. The built-in vehicle detection accepts a seated Roblox `Seat` or `VehicleSeat`. If your scooter uses a custom seat implementation, adapt `findVehicleSeat` in the server script to match it. To restrict music to a particular vehicle model, add an ancestry/name or attribute check there.

## How it works

- The server verifies Game Pass ownership with `MarketplaceService:UserOwnsGamePassAsync` before accepting **every** client request. A missing/unverifiable pass fails closed, and the UI displays a clear denial message.
- Only server-configured track keys are accepted. Clients cannot submit arbitrary asset IDs. Volume and saved window layout inputs are type-checked, range-limited, and requests are rate-limited.
- The server creates one `Sound` per player, parents it to their occupied vehicle seat, and controls playback. Other players can hear it nearby (default maximum distance: 70 studs), subject to Roblox audio permissions. Leaving the seat stops and destroys that playback instance; player departure also cleans it up.
- Music starts only while seated. A saved selection is restored as the selected song but does not automatically start playing. Next/previous wrap around; playback fades between tracks; loading and failed-load status are reported.
- Player selection and normalized music-window position/size are saved in a DataStore. UI state and playback state are communicated through the server-created remotes.

## Controls and responsive UI

- The floating music-note button opens/minimizes the player and can be dragged; it is clamped to the screen.
- The window header is draggable. Use the bottom-right grip to resize. Window position and size adapt to viewport changes and are saved for the next session.
- Playlist rows select songs; Previous, Play/Pause, Stop, Next, volume slider, and Mute/Unmute are touch-friendly.
- The current song and playback status are shown at the top. Closing/minimizing the window does not stop playback.

## Installation and testing checklist

1. Add the Script and LocalScript to the placements above.
2. Configure a pass belonging to this experience and at least one permitted audio asset. Keep the pass ID at `0` until the association is confirmed.
3. Publish and enable DataStore API access as appropriate.
4. Test with an account that owns the configured pass. Verify non-owners see the denial, owners can play while seated, vehicle exit stops sound, and nearby players hear it.
5. Test on a phone/tablet and desktop: drag the floating button and window, resize the window, use each control, and relaunch to verify saved selection/layout.
6. Check Studio **View > Output** for DataStore/API, pass verification, or audio load errors. This repository environment does not include Roblox Studio, so in-engine behavior cannot be executed here.

## Manual configuration still required

- The correct Game Pass ID for this experience. `9066988` is intentionally excluded because it was identified as belonging to another experience.
- At least one real Roblox audio asset ID with experience permission, plus desired titles/keys.
- Studio DataStore API access for persistent-setting testing, and a published experience/eligible test accounts for end-to-end pass and audio checks.
- If the scooter's seat is not a Roblox `Seat`/`VehicleSeat`, custom seat detection in `findVehicleSeat`.
