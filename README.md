# Brookhaven-inspired Roblox Music System

A standalone Roblox music player with a red-and-black responsive UI, server-verified Game Pass access, a nine-track server-approved playlist, and 3D scooter/vehicle playback that nearby players can hear. It does not include Brookhaven proprietary assets or claim affiliation with that experience.

## Playlist

The following exact Roblox audio asset IDs are included. Titles are intentionally neutral and may be renamed to the real song names once confirmed:

| UI key | Display name | Audio asset ID |
|---|---|---:|
| `track1` | Track 1 | `88930144644456` |
| `track2` | Track 2 | `139626774800903` |
| `track3` | Track 3 | `131017458771974` |
| `track4` | Track 4 | `72440232513341` |
| `track5` | Track 5 | `130467285446008` |
| `track6` | Track 6 | `137169522509090` |
| `track7` | Track 7 | `7418656788792750615` |
| `track8` | Track 8 | `131158884297647` |
| `track9` | Track 9 | `128048502331483` |

To change display names, edit only each `title` field in `src/server/MusicPlayer.server.lua`. Keep the IDs exactly as listed unless you intentionally replace an asset. Do not change the keys if existing saved selections should continue resolving.

## Files and placement

- `src/server/MusicPlayer.server.lua` — **Script** in `ServerScriptService`.
- `src/client/MusicPlayer.client.lua` — **LocalScript** in `StarterPlayer > StarterPlayerScripts`.
- The server creates `ReplicatedStorage/BrookhavenMusicRemotes/Request` and `State` automatically. Do not create a second set of remotes.

## Required configuration

1. **Verify and configure your own Game Pass.** In the server script, set `GAME_PASS_ID` to the numeric pass ID created for this same Roblox experience. It is intentionally `0` and denies access by default. `9066988` was previously reported as not belonging to this experience and is not used.
2. **Grant experience audio permissions.** The nine IDs are listed exactly as supplied, but their live availability and cross-experience permission status cannot be proven from GitHub. Open each asset in the Roblox Creator Hub, confirm its owner/license, and grant this specific published experience permission if the asset is private or restricted. Public assets can be used according to Roblox policy, but you must still have the rights to use them.
3. **Publish the experience.** Pass ownership checks and audio permissions must be tested in the published Roblox experience using eligible accounts. A missing, private, deleted, moderated, or unshared audio asset shows a loading/audio error instead of playing.
4. **Enable DataStore access for Studio testing** if saved selections and window geometry should persist while testing in Studio: publish the experience and enable **Game Settings > Security > Enable Studio Access to API Services**. In live servers the experience must be allowed to use DataStores.
5. The built-in vehicle detection accepts a seated Roblox `Seat` or `VehicleSeat`. Adapt `findVehicleSeat` if your scooter uses custom seating. To restrict music to a particular vehicle model, add an ancestry/name/attribute check there.

## How it works

- The server verifies Game Pass ownership with `MarketplaceService:UserOwnsGamePassAsync` before every client request. Missing or unverified access fails closed and displays a clear denial.
- Only the nine server-listed track keys and IDs are accepted. Arbitrary client asset IDs are rejected. Volume and layout inputs are range-checked and requests are rate-limited.
- The server creates one `Sound` per player, parents it to its occupied vehicle seat, and controls playback. Nearby players can hear it (70 studs by default), subject to Roblox permissions.
- Leaving the seat stops and destroys that player's `Sound`; player departure performs the same cleanup.
- Selecting, Next, Previous and Play/Pause work across all nine tracks. Next/Previous wrap around the playlist. Stop fades and stops playback.
- Loading status appears for 20 seconds before an appropriate audio error is shown. During a track change, playback volume is faded smoothly.
- Player selection and normalized window position/size are saved in a DataStore. UI state and playback state are communicated through the server remotes.

## Controls and responsive UI

- The floating music button opens/minimizes the player and is draggable and clamped onscreen.
- The window header is draggable. Use the bottom-right grip to resize. Position and size adapt to viewport changes and persist.
- Playlist rows select tracks. Previous, Play/Pause, Stop, Next, volume slider and mute are touch-friendly.
- Current song and status load/play/pause/stop/error messages are shown at the top.
- Closing/minimizing the window does not stop playback.

## Installation and testing checklist

1. Add the Script and LocalScript to the placements above.
2. Configure the correct pass belonging to this experience and confirm each audio asset belongs to or is shared with this experience.
3. Publish and enable DataStore API access as appropriate.
4. Test with a pass owner. Select every playlist item and verify Play, Pause, Stop, Next and Previous.
5. Test an asset that is private or denied: the UI should display a loading timeout/audio permission error and must not fall back to a fake ID.
6. Test vehicle exit, player departure, duplicate actions, phone/tablet and desktop layouts.
7. Check Studio **View > Output** for permission, DataStore and pass verification warnings.

## Manual configuration still required

- The correct Game Pass ID for this experience. `9066988` remains excluded.
- Verify/authorize each of the nine supplied audio IDs for this specific experience in Creator Hub. GitHub and this environment cannot verify Roblox asset privacy or cross-experience permissions.
- Publish the experience and test all nine IDs in Studio or a live server.
- Enable DataStore API access where persistent settings are needed.
- Adapt vehicle-seat detection if the scooter does not use Roblox `Seat` or `VehicleSeat`.
