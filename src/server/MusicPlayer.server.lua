-- BrookhavenMusic server script. Install as a Script in ServerScriptService.
-- The server owns Game Pass verification, track allowlisting, playback, persistence and request validation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local TweenService = game:GetService("TweenService")

-- Configure this only after confirming the pass belongs to THIS experience.
-- 0 deliberately denies access; 9066988 was explicitly reported as not belonging to this experience.
local GAME_PASS_ID = 0
local REQUEST_COOLDOWN = 0.08
local VOLUME_COOLDOWN = 0.06
local OWNERSHIP_CACHE_SECONDS = 45
local LOAD_TIMEOUT_SECONDS = 20
local MAX_AUDIBLE_DISTANCE = 70
local PROFILE_STORE_NAME = "BrookhavenMusic_v2"

-- User-provided Roblox audio asset IDs. Availability and experience permissions
-- are confirmed only when Roblox loads the asset in a published session.
local TRACKS = {
    { key = "track1", title = "Track 1", soundId = 88930144644456 },
    { key = "track2", title = "Track 2", soundId = 139626774800903 },
    { key = "track3", title = "Track 3", soundId = 131017458771974 },
    { key = "track4", title = "Track 4", soundId = 72440232513341 },
    { key = "track5", title = "Track 5", soundId = 130467285446008 },
    { key = "track6", title = "Track 6", soundId = 137169522509090 },
    { key = "track7", title = "Track 7", soundId = 7418656788792750615 },
    { key = "track8", title = "Track 8", soundId = 131158884297647 },
    { key = "track9", title = "Track 9", soundId = 128048502331483 },
}

local profileStore = DataStoreService:GetDataStore(PROFILE_STORE_NAME)
local profiles, states, passCache, lastRequest = {}, {}, {}, {}

local function finiteNumber(value)
    return typeof(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function getConfiguredTracks()
    local result, seen = {}, {}
    for _, track in ipairs(TRACKS) do
        if typeof(track.key) == "string" and #track.key > 0 and #track.key <= 40
            and typeof(track.title) == "string" and #track.title > 0 and #track.title <= 80
            and finiteNumber(track.soundId) and track.soundId > 0 and track.soundId % 1 == 0
            and not seen[track.key] then
            seen[track.key] = true
            table.insert(result, { key = track.key, title = track.title, soundId = track.soundId })
        end
    end
    return result
end

local catalogue = getConfiguredTracks()
local tracksByKey = {}
for _, track in ipairs(catalogue) do tracksByKey[track.key] = track end

local remotes = ReplicatedStorage:FindFirstChild("BrookhavenMusicRemotes")
if remotes and not remotes:IsA("Folder") then
    error("BrookhavenMusicRemotes exists but is not a Folder; rename/remove it before starting the server.")
end
if not remotes then
    remotes = Instance.new("Folder")
    remotes.Name = "BrookhavenMusicRemotes"
    remotes.Parent = ReplicatedStorage
end
local function getRemote(name)
    local remote = remotes:FindFirstChild(name)
    if remote and not remote:IsA("RemoteEvent") then
        error("BrookhavenMusicRemotes." .. name .. " must be a RemoteEvent.")
    end
    if not remote then
        remote = Instance.new("RemoteEvent")
        remote.Name = name
        remote.Parent = remotes
    end
    return remote
end
local requestRemote = getRemote("Request")
local stateRemote = getRemote("State")

local function sanitizeLayout(value)
    if typeof(value) ~= "table" then return nil end
    local x, y, width, height = value.x, value.y, value.width, value.height
    if not (finiteNumber(x) and finiteNumber(y) and finiteNumber(width) and finiteNumber(height)) then return nil end
    if x < 0 or x > 1 or y < 0 or y > 1 or width < 0.3 or width > 0.98 or height < 0.3 or height > 0.98 then return nil end
    return { x = x, y = y, width = width, height = height }
end

local function profileFor(player)
    local profile = profiles[player.UserId]
    if not profile then
        profile = { ready = false, dirty = false, saving = false, lastTrackKey = nil, layout = nil, saveQueued = false }
        profiles[player.UserId] = profile
    end
    return profile
end

local function persistProfile(player)
    local profile = profiles[player.UserId]
    if not profile or not profile.ready or not profile.dirty or profile.saving then return end
    profile.saving = true
    local payload = { lastTrackKey = profile.lastTrackKey, layout = profile.layout }
    local ok, err = pcall(function()
        profileStore:SetAsync("u_" .. player.UserId, payload)
    end)
    profile.saving = false
    if ok then
        profile.dirty = false
    else
        warn("BrookhavenMusic: unable to save profile for " .. player.Name .. ": " .. tostring(err))
    end
end

local function queueSave(player, immediate)
    local profile = profiles[player.UserId]
    if not profile then return end
    profile.dirty = true
    if immediate then
        task.spawn(persistProfile, player)
    elseif not profile.saveQueued then
        profile.saveQueued = true
        task.delay(3, function()
            local current = profiles[player.UserId]
            if current then current.saveQueued = false end
            if player.Parent == Players then persistProfile(player) end
        end)
    end
end

local function loadProfile(player)
    local profile = profileFor(player)
    local ok, saved = pcall(function()
        return profileStore:GetAsync("u_" .. player.UserId)
    end)
    if ok and typeof(saved) == "table" then
        if typeof(saved.lastTrackKey) == "string" and tracksByKey[saved.lastTrackKey] then
            profile.lastTrackKey = saved.lastTrackKey
        end
        profile.layout = sanitizeLayout(saved.layout)
    elseif not ok then
        warn("BrookhavenMusic: profile load failed for " .. player.Name .. "; using session defaults.")
    end
    profile.ready = true
    local state = states[player.UserId]
    if state and not state.currentKey then state.currentKey = profile.lastTrackKey end
end

local function getState(player)
    local state = states[player.UserId]
    if not state then
        local profile = profileFor(player)
        state = {
            currentKey = profile.lastTrackKey,
            playing = false,
            paused = false,
            status = "stopped",
            volume = 0.5,
            muted = false,
            sound = nil,
            seat = nil,
            playbackToken = 0,
            fadeTween = nil,
            loadedConnection = nil,
        }
        states[player.UserId] = state
    end
    return state
end

local function trackForState(state)
    return state.currentKey and tracksByKey[state.currentKey] or nil
end
local function sendState(player)
    if player.Parent ~= Players then return end
    local state = getState(player)
    local profile = profileFor(player)
    stateRemote:FireClient(player, "State", {
        playing = state.playing,
        paused = state.paused,
        status = state.status,
        volume = state.volume,
        muted = state.muted,
        track = trackForState(state),
    }, catalogue, profile.layout)
end
local function deny(player, message)
    if player.Parent == Players then stateRemote:FireClient(player, "Denied", message) end
end

local function ownsPass(player)
    if not finiteNumber(GAME_PASS_ID) or GAME_PASS_ID <= 0 or GAME_PASS_ID % 1 ~= 0 then
        return false, "Game Pass access is not configured for this experience."
    end
    local cached = passCache[player.UserId]
    if cached and os.clock() - cached.checkedAt < OWNERSHIP_CACHE_SECONDS then
        if cached.owns then return true end
        return false, "You need this experience's Game Pass to use the music player."
    end
    local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, GAME_PASS_ID)
    if not ok then
        warn("BrookhavenMusic: ownership verification failed for " .. player.Name .. ": " .. tostring(owns))
        return false, "Game Pass ownership could not be verified. Please try again."
    end
    passCache[player.UserId] = { owns = owns == true, checkedAt = os.clock() }
    if owns == true then return true end
    return false, "You do not own the Game Pass required by this experience."
end

local function findVehicleSeat(player)
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local seat = humanoid and humanoid.SeatPart
    if seat and (seat:IsA("VehicleSeat") or seat:IsA("Seat")) and seat:IsDescendantOf(workspace) then
        return seat
    end
    return nil
end

local function disconnectLoaded(state)
    if state.loadedConnection then
        state.loadedConnection:Disconnect()
        state.loadedConnection = nil
    end
end
local function cancelFade(state)
    if state.fadeTween then
        state.fadeTween:Cancel()
        state.fadeTween = nil
    end
end
local function effectiveVolume(state)
    return state.muted and 0 or state.volume
end
local function fadeSound(state, target, duration, onComplete)
    local sound = state.sound
    if not sound then if onComplete then onComplete() end return end
    cancelFade(state)
    local tween = TweenService:Create(sound, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = target })
    state.fadeTween = tween
    tween.Completed:Once(function()
        if state.fadeTween == tween then state.fadeTween = nil end
        if onComplete then onComplete() end
    end)
    tween:Play()
end

local function destroyPlayback(player, status)
    local state = states[player.UserId]
    if not state then return end
    state.playbackToken += 1
    disconnectLoaded(state)
    cancelFade(state)
    if state.sound then
        state.sound:Stop()
        state.sound:Destroy()
        state.sound = nil
    end
    state.seat = nil
    state.playing = false
    state.paused = false
    state.status = status or "vehicle"
    sendState(player)
end

local function ensurePlayback(player, state)
    local seat = findVehicleSeat(player)
    if not seat then return nil, "Sit on your scooter or a vehicle seat to play music." end
    if state.sound and state.seat == seat and state.sound.Parent == seat then return state.sound end
    if state.sound then
        state.playbackToken += 1
        disconnectLoaded(state)
        cancelFade(state)
        state.sound:Stop()
        state.sound:Destroy()
    end
    local sound = Instance.new("Sound")
    sound.Name = "BrookhavenMusicPlayer_" .. player.UserId
    sound.Looped = false
    sound.Volume = 0
    sound.RollOffMode = Enum.RollOffMode.InverseTapered
    sound.RollOffMinDistance = 8
    sound.RollOffMaxDistance = MAX_AUDIBLE_DISTANCE
    sound.EmitterSize = 5
    sound.Parent = seat
    state.sound = sound
    state.seat = seat
    sound.Ended:Connect(function()
        if states[player.UserId] == state and state.sound == sound and state.playing then
            local current = findVehicleSeat(player)
            if current then
                local index = 0
                for i, track in ipairs(catalogue) do if track.key == state.currentKey then index = i break end end
                if #catalogue > 0 then
                    local nextTrack = catalogue[(index % #catalogue) + 1]
                    state.currentKey = nextTrack.key
                    profileFor(player).lastTrackKey = nextTrack.key
                    queueSave(player)
                    if selectTrack then selectTrack(player, state, nextTrack.key) end
                end
            end
        end
    end)
    return sound
end

local selectTrack

local function requireProfile(player)
    local profile = profileFor(player)
    if not profile.ready then
        stateRemote:FireClient(player, "LoadingProfile")
        return false
    end
    return true
end

selectTrack = function(player, state, key)
    local track = tracksByKey[key]
    if not track then return deny(player, "That track is not in the server-approved playlist.") end
    local sound, reason = ensurePlayback(player, state)
    if not sound then
        state.playing = false
        state.paused = false
        state.status = "vehicle"
        sendState(player)
        return deny(player, reason)
    end
    state.playbackToken += 1
    local token = state.playbackToken
    disconnectLoaded(state)
    state.currentKey = key
    state.playing = true
    state.paused = false
    state.status = "loading"
    profileFor(player).lastTrackKey = key
    queueSave(player)
    sendState(player)

    local function reportLoadError()
        if state.playbackToken ~= token or state.sound ~= sound then return end
        disconnectLoaded(state)
        sound:Stop()
        state.playing = false
        state.paused = false
        state.status = "error"
        sendState(player)
        stateRemote:FireClient(player, "AudioError", "Track " .. track.title .. " could not be played. The asset may be unavailable or not permitted for this experience.")
    end

    local function loadAndFadeIn()
        if state.playbackToken ~= token or state.sound ~= sound or not sound.Parent then return end
        if not sound.IsLoaded then return end
        disconnectLoaded(state)
        state.status = "playing"
        sendState(player)
        fadeSound(state, effectiveVolume(state), 0.35)
    end

    local function beginLoad()
        if state.playbackToken ~= token or state.sound ~= sound then return end
        sound.SoundId = "rbxassetid://" .. tostring(track.soundId)
        sound.TimePosition = 0
        state.loadedConnection = sound.Loaded:Connect(loadAndFadeIn)
        sound:Play()
        if sound.IsLoaded then task.defer(loadAndFadeIn) end
        task.delay(LOAD_TIMEOUT_SECONDS, function()
            if state.playbackToken == token and state.sound == sound and state.status == "loading" then
                reportLoadError()
            end
        end)
    end

    if sound.IsPlaying or sound.Volume > 0 then
        fadeSound(state, 0, 0.2, beginLoad)
    else
        beginLoad()
    end
end

local function pauseOrResume(player, state)
    if state.playing and state.sound then
        state.playbackToken += 1
        disconnectLoaded(state)
        state.sound:Pause()
        state.playing = false
        state.paused = true
        state.status = "paused"
        sendState(player)
    elseif state.paused and state.sound then
        state.playing = true
        state.paused = false
        state.status = "playing"
        state.sound:Resume()
        fadeSound(state, effectiveVolume(state), 0.25)
        sendState(player)
    else
        local key = state.currentKey or (#catalogue > 0 and catalogue[1].key)
        if key then selectTrack(player, state, key) else deny(player, "No approved tracks are configured by the experience owner.") end
    end
end

local function stopPlayback(player, state)
    state.playbackToken += 1
    disconnectLoaded(state)
    state.playing = false
    state.paused = false
    state.status = "stopped"
    sendState(player)
    if state.sound then
        fadeSound(state, 0, 0.18, function()
            if state.sound then
                state.sound:Stop()
                state.sound.Volume = effectiveVolume(state)
            end
        end)
    end
end

local function changeTrack(player, state, direction)
    if #catalogue == 0 then return deny(player, "No approved tracks are configured by the experience owner.") end
    local current = 0
    for i, track in ipairs(catalogue) do if track.key == state.currentKey then current = i break end end
    local index
    if current == 0 then
        index = direction > 0 and 1 or #catalogue
    else
        index = ((current - 1 + direction) % #catalogue) + 1
    end
    selectTrack(player, state, catalogue[index].key)
end

local function setVolume(player, state, value)
    if not finiteNumber(value) then return end
    state.volume = math.clamp(value, 0, 1)
    if state.sound and state.playing then fadeSound(state, effectiveVolume(state), 0.12) end
    sendState(player)
end

local function toggleMute(player, state)
    state.muted = not state.muted
    if state.sound and state.playing then fadeSound(state, effectiveVolume(state), 0.15) end
    sendState(player)
end

local function validAction(action)
    return action == "Init" or action == "Play" or action == "PlayPause" or action == "Stop"
        or action == "Next" or action == "Previous" or action == "SetVolume" or action == "Mute"
        or action == "SaveLayout"
end

requestRemote.OnServerEvent:Connect(function(player, action, value)
    if typeof(action) ~= "string" or #action > 20 or not validAction(action) then return end
    local now = os.clock()
    local previous = lastRequest[player.UserId]
    local cooldown = action == "SetVolume" and VOLUME_COOLDOWN or REQUEST_COOLDOWN
    if previous and now - previous < cooldown then return end
    lastRequest[player.UserId] = now

    local owns, message = ownsPass(player)
    if not owns then deny(player, message) return end
    if not requireProfile(player) then return end
    local state = getState(player)

    if action == "Init" then
        if not state.currentKey then state.currentKey = profileFor(player).lastTrackKey end
        sendState(player)
    elseif action == "Play" then
        if typeof(value) ~= "string" or #value > 40 or not tracksByKey[value] then return end
        selectTrack(player, state, value)
    elseif action == "PlayPause" then
        pauseOrResume(player, state)
    elseif action == "Stop" then
        stopPlayback(player, state)
    elseif action == "Next" then
        changeTrack(player, state, 1)
    elseif action == "Previous" then
        changeTrack(player, state, -1)
    elseif action == "SetVolume" then
        setVolume(player, state, value)
    elseif action == "Mute" then
        toggleMute(player, state)
    elseif action == "SaveLayout" then
        local layout = sanitizeLayout(value)
        if not layout then return end
        profileFor(player).layout = layout
        queueSave(player)
    end
end)

local function connectCharacter(player, character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    if not humanoid then return end
    humanoid.Seated:Connect(function(active)
        if not active then
            local state = states[player.UserId]
            if state and state.sound then destroyPlayback(player, "vehicle") end
        end
    end)
end

Players.PlayerAdded:Connect(function(player)
    profileFor(player)
    task.spawn(loadProfile, player)
    player.CharacterAdded:Connect(function(character) connectCharacter(player, character) end)
    if player.Character then task.spawn(connectCharacter, player, player.Character) end
end)
for _, player in ipairs(Players:GetPlayers()) do
    profileFor(player)
    task.spawn(loadProfile, player)
    if player.Character then task.spawn(connectCharacter, player, player.Character) end
end

Players.PlayerRemoving:Connect(function(player)
    local state = states[player.UserId]
    if state then
        state.playbackToken += 1
        disconnectLoaded(state)
        cancelFade(state)
        if state.sound then state.sound:Stop(); state.sound:Destroy() end
    end
    local profile = profiles[player.UserId]
    if profile and profile.dirty then
        local payload = { lastTrackKey = profile.lastTrackKey, layout = profile.layout }
        task.spawn(function()
            local ok, err = pcall(function() profileStore:SetAsync("u_" .. player.UserId, payload) end)
            if not ok then warn("BrookhavenMusic: final profile save failed for " .. player.Name .. ": " .. tostring(err)) end
        end)
    end
    states[player.UserId] = nil
    profiles[player.UserId] = nil
    passCache[player.UserId] = nil
    lastRequest[player.UserId] = nil
end)

game:BindToClose(function()
    for _, player in ipairs(Players:GetPlayers()) do
        local profile = profiles[player.UserId]
        if profile and profile.dirty then
            local payload = { lastTrackKey = profile.lastTrackKey, layout = profile.layout }
            pcall(function() profileStore:SetAsync("u_" .. player.UserId, payload) end)
        end
    end
end)

print(string.format("BrookhavenMusic server ready (%d configured tracks; Game Pass ID %s).", #catalogue, tostring(GAME_PASS_ID)))
