-- BrookhavenMusic: place this LocalScript in StarterPlayer > StarterPlayerScripts.
-- The server validates every request and only returns approved tracks to Game Pass owners.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("BrookhavenMusicRemotes")
local requestRemote = remotes:WaitForChild("Request")
local stateRemote = remotes:WaitForChild("State")

local music = Instance.new("Sound")
music.Name = "BrookhavenMusicPlayer"
music.Looped = false
music.Volume = 0.5
music.Parent = SoundService -- Not attached to the character, so it remains audible on a scooter/vehicle.

local screen = Instance.new("ScreenGui")
screen.Name = "BrookhavenMusicGui"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = false
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = player:WaitForChild("PlayerGui")

local function rounded(instance, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius or 8)
    corner.Parent = instance
end

local function makeLabel(parent, text, size, position, fontSize)
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Color3.fromRGB(245, 245, 245)
    label.TextSize = fontSize or 14
    label.Font = Enum.Font.Gotham
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Size = size
    label.Position = position
    label.Parent = parent
    return label
end

local toggle = Instance.new("TextButton")
toggle.Name = "MusicToggle"
toggle.Size = UDim2.fromOffset(54, 54)
toggle.Position = UDim2.new(0, 24, 0.5, -27)
toggle.BackgroundColor3 = Color3.fromRGB(190, 25, 38)
toggle.Text = "♫"
toggle.TextColor3 = Color3.new(1, 1, 1)
toggle.TextSize = 30
toggle.Font = Enum.Font.GothamBold
toggle.AutoButtonColor = true
toggle.Parent = screen
rounded(toggle, 27)

local window = Instance.new("Frame")
window.Name = "MusicWindow"
window.Size = UDim2.fromOffset(390, 470)
window.Position = UDim2.new(0.5, -195, 0.5, -235)
window.BackgroundColor3 = Color3.fromRGB(17, 17, 20)
window.BorderSizePixel = 0
window.Visible = false
window.ClipsDescendants = true
window.Parent = screen
rounded(window, 12)
local outline = Instance.new("UIStroke")
outline.Color = Color3.fromRGB(200, 30, 45)
outline.Thickness = 2
outline.Parent = window

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 48)
header.BackgroundColor3 = Color3.fromRGB(145, 18, 31)
header.BorderSizePixel = 0
header.Parent = window
rounded(header, 12)
local title = makeLabel(header, "BROOKHAVEN  •  MUSIC", UDim2.new(1, -92, 1, 0), UDim2.fromOffset(15, 0), 16)
title.Font = Enum.Font.GothamBold
local close = Instance.new("TextButton")
close.Name = "Close"
close.Size = UDim2.fromOffset(42, 38)
close.Position = UDim2.new(1, -47, 0, 5)
close.BackgroundTransparency = 1
close.Text = "×"
close.TextColor3 = Color3.new(1, 1, 1)
close.TextSize = 30
close.Font = Enum.Font.Gotham
close.Parent = header

local nowPlaying = makeLabel(window, "Checking Game Pass access…", UDim2.new(1, -28, 0, 24), UDim2.fromOffset(14, 58), 13)
nowPlaying.TextTruncate = Enum.TextTruncate.AtEnd

local list = Instance.new("ScrollingFrame")
list.Name = "SongList"
list.Size = UDim2.new(1, -28, 1, -190)
list.Position = UDim2.fromOffset(14, 88)
list.BackgroundColor3 = Color3.fromRGB(27, 27, 31)
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.ScrollBarImageColor3 = Color3.fromRGB(195, 35, 48)
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.Parent = window
rounded(list, 8)
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 5)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = list
local listPadding = Instance.new("UIPadding")
listPadding.PaddingTop = UDim.new(0, 7)
listPadding.PaddingBottom = UDim.new(0, 7)
listPadding.PaddingLeft = UDim.new(0, 7)
listPadding.PaddingRight = UDim.new(0, 7)
listPadding.Parent = list

local controls = Instance.new("Frame")
controls.Name = "PlaybackControls"
controls.BackgroundTransparency = 1
controls.Size = UDim2.new(1, -28, 0, 42)
controls.Position = UDim2.new(0, 14, 1, -91)
controls.Parent = window
local controlButtons = {}
local buttonSpecs = {
    { name = "Previous", text = "|◀", x = 0, action = "Previous" },
    { name = "PlayPause", text = "▶", x = 0.25, action = "PlayPause" },
    { name = "Stop", text = "■", x = 0.5, action = "Stop" },
    { name = "Next", text = "▶|", x = 0.75, action = "Next" },
}
for _, spec in ipairs(buttonSpecs) do
    local button = Instance.new("TextButton")
    button.Name = spec.name
    button.Size = UDim2.new(0.23, 0, 1, 0)
    button.Position = UDim2.new(spec.x, 0, 0, 0)
    button.BackgroundColor3 = Color3.fromRGB(160, 24, 38)
    button.Text = spec.text
    button.TextColor3 = Color3.new(1, 1, 1)
    button.TextSize = 17
    button.Font = Enum.Font.GothamBold
    button.Parent = controls
    rounded(button, 7)
    controlButtons[spec.action] = button
end

local volumeLabel = makeLabel(window, "Volume", UDim2.fromOffset(55, 24), UDim2.new(0, 14, 1, -42), 12)
local volumeBar = Instance.new("Frame")
volumeBar.Name = "VolumeBar"
volumeBar.Size = UDim2.new(1, -92, 0, 10)
volumeBar.Position = UDim2.new(0, 72, 1, -35)
volumeBar.BackgroundColor3 = Color3.fromRGB(65, 65, 70)
volumeBar.BorderSizePixel = 0
volumeBar.Parent = window
rounded(volumeBar, 5)
local volumeFill = Instance.new("Frame")
volumeFill.Size = UDim2.new(music.Volume, 0, 1, 0)
volumeFill.BackgroundColor3 = Color3.fromRGB(220, 35, 50)
volumeFill.BorderSizePixel = 0
volumeFill.Parent = volumeBar
rounded(volumeFill, 5)
local volumeKnob = Instance.new("TextButton")
volumeKnob.Name = "VolumeSlider"
volumeKnob.Size = UDim2.fromOffset(20, 20)
volumeKnob.AnchorPoint = Vector2.new(0.5, 0.5)
volumeKnob.Position = UDim2.new(music.Volume, 0, 0.5, 0)
volumeKnob.BackgroundColor3 = Color3.new(1, 1, 1)
volumeKnob.Text = ""
volumeKnob.Parent = volumeBar
rounded(volumeKnob, 10)

local resizeGrip = Instance.new("TextButton")
resizeGrip.Name = "ResizeGrip"
resizeGrip.Size = UDim2.fromOffset(25, 25)
resizeGrip.Position = UDim2.new(1, -25, 1, -25)
resizeGrip.BackgroundColor3 = Color3.fromRGB(145, 18, 31)
resizeGrip.Text = "◢"
resizeGrip.TextColor3 = Color3.new(1, 1, 1)
resizeGrip.TextSize = 15
resizeGrip.Parent = window

local tracks = {}
local selectedKey = nil
local isDraggingSlider = false
local function setVolume(value, notifyServer)
    value = math.clamp(value, 0, 1)
    music.Volume = value
    volumeFill.Size = UDim2.new(value, 0, 1, 0)
    volumeKnob.Position = UDim2.new(value, 0, 0.5, 0)
    if notifyServer then requestRemote:FireServer("SetVolume", value) end
end
local function volumeFromInput(input)
    local x = math.clamp((input.Position.X - volumeBar.AbsolutePosition.X) / volumeBar.AbsoluteSize.X, 0, 1)
    setVolume(x, true)
end
volumeKnob.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        isDraggingSlider = true
        volumeFromInput(input)
    end
end)
volumeBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        isDraggingSlider = true
        volumeFromInput(input)
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if isDraggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        volumeFromInput(input)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        isDraggingSlider = false
    end
end)

local function clearTracks()
    for _, child in ipairs(list:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
end
local function selectTrack(track)
    if not track then return end
    selectedKey = track.key
    requestRemote:FireServer("Play", track.key)
end
local function renderTracks()
    clearTracks()
    for index, track in ipairs(tracks) do
        local row = Instance.new("TextButton")
        row.Name = "Track_" .. track.key
        row.Size = UDim2.new(1, -2, 0, 38)
        row.BackgroundColor3 = Color3.fromRGB(42, 42, 47)
        row.Text = string.format("  %02d   %s", index, track.title)
        row.TextColor3 = Color3.fromRGB(245, 245, 245)
        row.TextSize = 13
        row.TextXAlignment = Enum.TextXAlignment.Left
        row.Font = Enum.Font.Gotham
        row.LayoutOrder = index
        row.Parent = list
        rounded(row, 6)
        row.Activated:Connect(function() selectTrack(track) end)
    end
    if #tracks == 0 then
        nowPlaying.Text = "No tracks configured. See README.md to add approved audio IDs."
    end
end

for action, button in pairs(controlButtons) do
    button.Activated:Connect(function()
        if action == "PlayPause" and not selectedKey then
            if tracks[1] then selectTrack(tracks[1]) end
        else
            requestRemote:FireServer(action)
        end
    end)
end

local function applyState(state, serverTracks)
    if typeof(serverTracks) == "table" then
        tracks = serverTracks
        renderTracks()
    end
    if typeof(state) ~= "table" then return end
    if typeof(state.volume) == "number" then setVolume(state.volume, false) end
    if state.playing and state.track and typeof(state.track.soundId) == "number" then
        selectedKey = state.track.key
        if music.SoundId ~= "rbxassetid://" .. tostring(state.track.soundId) then
            music:Stop()
            music.SoundId = "rbxassetid://" .. tostring(state.track.soundId)
        end
        if not music.IsPlaying then music:Play() end
        nowPlaying.Text = "Now playing: " .. state.track.title
        controlButtons.PlayPause.Text = "Ⅱ"
    elseif state.paused and state.track and typeof(state.track.soundId) == "number" then
        selectedKey = state.track.key
        if music.SoundId ~= "rbxassetid://" .. tostring(state.track.soundId) then
            music.SoundId = "rbxassetid://" .. tostring(state.track.soundId)
        end
        music:Pause()
        nowPlaying.Text = "Paused: " .. state.track.title
        controlButtons.PlayPause.Text = "▶"
    else
        music:Stop()
        if state.track then
            selectedKey = state.track.key
            music.SoundId = "rbxassetid://" .. tostring(state.track.soundId)
            nowPlaying.Text = "Stopped: " .. state.track.title
        else
            nowPlaying.Text = "Choose a song to start listening"
        end
        controlButtons.PlayPause.Text = "▶"
    end
end
stateRemote.OnClientEvent:Connect(function(message, state, serverTracks)
    if message == "Denied" then
        nowPlaying.Text = typeof(state) == "string" and state or "Game Pass access is required."
    elseif message == "State" then
        applyState(state, serverTracks)
    end
end)
requestRemote:FireServer("Init")

-- Keep playback controls synchronized when a song ends.
music.Ended:Connect(function()
    requestRemote:FireServer("Next")
end)

toggle.Activated:Connect(function() window.Visible = not window.Visible end)
close.Activated:Connect(function() window.Visible = false end)

-- Drag either the floating button or the window header.
local function makeDraggable(handle, target)
    local dragging, dragStart, startPosition
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPosition = target.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
        end
    end)
end
makeDraggable(toggle, toggle)
makeDraggable(header, window)

local resizing, resizeStart, initialSize
resizeGrip.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        resizing = true
        resizeStart = input.Position
        initialSize = window.Size
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - resizeStart
        window.Size = UDim2.fromOffset(math.clamp(initialSize.X.Offset + delta.X, 310, 700), math.clamp(initialSize.Y.Offset + delta.Y, 350, 800))
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then resizing = false end
end)
