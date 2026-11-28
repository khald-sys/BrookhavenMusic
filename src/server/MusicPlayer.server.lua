-- BrookhavenMusic: place this Script in ServerScriptService.
-- This server owns the track allowlist, validates Game Pass ownership, and rate-limits requests.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")

-- SETUP: Replace 0 with your published Game Pass ID. Access is denied until configured.
local GAME_PASS_ID = 9066988
local REQUEST_COOLDOWN = 0.20
local OWNERSHIP_CACHE_SECONDS = 60

-- SETUP: Replace soundId = 0 with real Roblox audio asset IDs you own or are permitted to use.
-- Replace the example titles with your playlist. Rows with IDs <= 0 are omitted, so configure at least one track.
local TRACKS = {
    { key = "track1", title = "Add your first song in the server script", soundId = 0 },
    { key = "track2", title = "Add another song in the server script", soundId = 0 },
}

local function getConfiguredTracks()
    local result, seen = {}, {}
    for _, track in ipairs(TRACKS) do
        if typeof(track.key) == "string" and #track.key > 0 and #track.key <= 40
            and typeof(track.title) == "string" and #track.title > 0 and #track.title <= 80
            and typeof(track.soundId) == "number" and track.soundId > 0 and track.soundId % 1 == 0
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

local folder = ReplicatedStorage:FindFirstChild("BrookhavenMusicRemotes")
if folder and not folder:IsA("Folder") then
    error("BrookhavenMusicRemotes exists but is not a Folder; rename/remove it before starting the server.")
end
if not folder then
    folder = Instance.new("Folder")
    folder.Name = "BrookhavenMusicRemotes"
    folder.Parent = ReplicatedStorage
end
local function getRemote(name)
    local remote = folder:FindFirstChild(name)
    if remote and not remote:IsA("RemoteEvent") then
        error("BrookhavenMusicRemotes." .. name .. " must be a RemoteEvent.")
    end
    if not remote then
        remote = Instance.new("RemoteEvent")
        remote.Name = name
        remote.Parent = folder
    end
    return remote
end
local requestRemote = getRemote("Request")
local stateRemote = getRemote("State")

local states = {}
local lastRequest = {}
local passCache = {}

local function ownsPass(player)
    if typeof(GAME_PASS_ID) ~= "number" or GAME_PASS_ID <= 0 or GAME_PASS_ID % 1 ~= 0 then
        return false, "Game Pass is not configured by the experience owner."
    end
    local cached = passCache[player.UserId]
    if cached and os.clock() - cached.checkedAt < OWNERSHIP_CACHE_SECONDS then
        return cached.owns, cached.owns and nil or "A Game Pass is required to use the music player."
    end
    local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, GAME_PASS_ID)
    if not ok then
        warn("BrookhavenMusic: Game Pass ownership check failed for " .. player.Name .. ": " .. tostring(owns))
        return false, "Could not verify Game Pass ownership. Please try again."
    end
    passCache[player.UserId] = { owns = owns == true, checkedAt = os.clock() }
    return owns == true, owns and nil or "A Game Pass is required to use the music player."
end

local function trackForState(state)
    if state.currentKey then return tracksByKey[state.currentKey] end
    return nil
end
local function sendState(player)
    local state = states[player.UserId]
    if not state then return end
    stateRemote:FireClient(player, "State", {
        playing = state.playing,
        paused = state.paused,
        volume = state.volume,
        track = trackForState(state),
    }, catalogue)
end
local function denied(player, reason)
    stateRemote:FireClient(player, "Denied", reason)
end
local function getState(player)
    local state = states[player.UserId]
    if not state then
        state = { playing = false, paused = false, currentKey = nil, volume = 0.5 }
        states[player.UserId] = state
    end
    return state
end
local function changeTrack(state, direction)
    if #catalogue == 0 then return false end
    local currentIndex = 0
    for index, track in ipairs(catalogue) do
        if track.key == state.currentKey then currentIndex = index break end
    end
    local nextIndex = currentIndex + direction
    if nextIndex < 1 then nextIndex = #catalogue end
    if nextIndex > #catalogue then nextIndex = 1 end
    state.currentKey = catalogue[nextIndex].key
    state.playing = true
    state.paused = false
    return true
end

requestRemote.OnServerEvent:Connect(function(player, action, value)
    if typeof(action) ~= "string" or #action > 20 then return end
    local now = os.clock()
    if lastRequest[player.UserId] and now - lastRequest[player.UserId] < REQUEST_COOLDOWN then return end
    lastRequest[player.UserId] = now

    local owns, message = ownsPass(player)
    if not owns then denied(player, message) return end
    local state = getState(player)

    if action == "Init" then
        sendState(player)
    elseif action == "Play" then
        if typeof(value) ~= "string" or #value > 40 or not tracksByKey[value] then return end
        state.currentKey = value
        state.playing = true
        state.paused = false
        sendState(player)
    elseif action == "PlayPause" then
        if state.playing then
            state.playing = false
            state.paused = true
        elseif state.paused and state.currentKey and tracksByKey[state.currentKey] then
            state.playing = true
            state.paused = false
        elseif not state.currentKey then
            if #catalogue == 0 then denied(player, "No tracks are configured by the experience owner.") return end
            state.currentKey = catalogue[1].key
            state.playing = true
            state.paused = false
        else
            state.playing = true
            state.paused = false
        end
        sendState(player)
    elseif action == "Pause" then
        state.playing = false
        state.paused = state.currentKey ~= nil
        sendState(player)
    elseif action == "Stop" then
        state.playing = false
        state.paused = false
        sendState(player)
    elseif action == "Next" then
        if changeTrack(state, 1) then sendState(player) end
    elseif action == "Previous" then
        if changeTrack(state, -1) then sendState(player) end
    elseif action == "SetVolume" then
        if typeof(value) ~= "number" or value ~= value then return end -- reject NaN/non-number payloads
        state.volume = math.clamp(value, 0, 1)
        sendState(player)
    end
end)

Players.PlayerRemoving:Connect(function(player)
    states[player.UserId] = nil
    lastRequest[player.UserId] = nil
    passCache[player.UserId] = nil
end)

print(string.format("BrookhavenMusic server ready (%d configured tracks).", #catalogue))
