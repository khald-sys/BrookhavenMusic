-- BrookhavenMusic client UI. Install as a LocalScript in StarterPlayer > StarterPlayerScripts.
-- Audio is created and controlled by the server, parented to the seated vehicle so nearby players can hear it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("BrookhavenMusicRemotes")
local requestRemote = remotes:WaitForChild("Request")
local stateRemote = remotes:WaitForChild("State")
local playerGui = player:WaitForChild("PlayerGui")

local RED = Color3.fromRGB(205, 31, 48)
local DARK_RED = Color3.fromRGB(133, 18, 31)
local PANEL = Color3.fromRGB(17, 17, 20)
local SURFACE = Color3.fromRGB(34, 34, 39)
local WHITE = Color3.fromRGB(248, 246, 246)
local mutedText = Color3.fromRGB(193, 190, 193)

local existing = playerGui:FindFirstChild("BrookhavenMusicGui")
if existing then existing:Destroy() end

local screen = Instance.new("ScreenGui")
screen.Name = "BrookhavenMusicGui"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui

local function corner(instance, radius)
    local value = Instance.new("UICorner")
    value.CornerRadius = UDim.new(0, radius)
    value.Parent = instance
end
local function label(parent, text, size, position, fontSize)
    local item = Instance.new("TextLabel")
    item.BackgroundTransparency = 1
    item.Text = text
    item.TextColor3 = WHITE
    item.TextSize = fontSize or 14
    item.Font = Enum.Font.Gotham
    item.TextXAlignment = Enum.TextXAlignment.Left
    item.TextYAlignment = Enum.TextYAlignment.Center
    item.Size = size
    item.Position = position
    item.Parent = parent
    return item
end
local function makeButton(parent, name, text, size, position, color)
    local button = Instance.new("TextButton")
    button.Name = name
    button.Size = size
    button.Position = position
    button.BackgroundColor3 = color or DARK_RED
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Text = text
    button.TextColor3 = WHITE
    button.TextSize = 16
    button.Font = Enum.Font.GothamBold
    button.Parent = parent
    corner(button, 8)
    button.MouseEnter:Connect(function()
        TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = RED }):Play()
    end)
    button.MouseLeave:Connect(function()
        TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = color or DARK_RED }):Play()
    end)
    return button
end

local floating = makeButton(screen, "MusicToggle", "♫", UDim2.fromOffset(56, 56), UDim2.fromOffset(20, 200), RED)
floating.TextSize = 29
corner(floating, 28)
floating.ZIndex = 5

local window = Instance.new("Frame")
window.Name = "MusicWindow"
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Size = UDim2.fromOffset(430, 520)
window.Position = UDim2.fromScale(0.5, 0.5)
window.BackgroundColor3 = PANEL
window.BorderSizePixel = 0
window.Visible = false
window.ClipsDescendants = true
window.Parent = screen
corner(window, 14)
local outline = Instance.new("UIStroke")
outline.Color = RED
outline.Thickness = 2
outline.Parent = window
local sizeConstraint = Instance.new("UISizeConstraint")
sizeConstraint.MinSize = Vector2.new(260, 310)
sizeConstraint.MaxSize = Vector2.new(700, 800)
sizeConstraint.Parent = window

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 48)
header.BackgroundColor3 = DARK_RED
header.BorderSizePixel = 0
header.Parent = window
local title = label(header, "BROOKHAVEN  •  MUSIC", UDim2.new(1, -115, 1, 0), UDim2.fromOffset(14, 0), 15)
title.Font = Enum.Font.GothamBold
local minimize = makeButton(header, "Minimize", "—", UDim2.fromOffset(38, 34), UDim2.new(1, -82, 0, 7), Color3.fromRGB(105, 18, 29))
local close = makeButton(header, "Close", "×", UDim2.fromOffset(38, 34), UDim2.new(1, -42, 0, 7), Color3.fromRGB(105, 18, 29))
close.TextSize = 22

local nowPlaying = label(window, "Checking Game Pass access…", UDim2.new(1, -28, 0, 24), UDim2.fromOffset(14, 56), 13)
nowPlaying.TextTruncate = Enum.TextTruncate.AtEnd
local statusLabel = label(window, "STATUS: CONNECTING", UDim2.new(1, -28, 0, 18), UDim2.fromOffset(14, 77), 10)
statusLabel.TextColor3 = mutedText

local list = Instance.new("ScrollingFrame")
list.Name = "SongList"
list.Size = UDim2.new(1, -28, 1, -202)
list.Position = UDim2.fromOffset(14, 101)
list.BackgroundColor3 = Color3.fromRGB(25, 25, 29)
list.BorderSizePixel = 0
list.ScrollBarThickness = 5
list.ScrollBarImageColor3 = RED
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.Parent = window
corner(list, 8)
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 5)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = list
local padding = Instance.new("UIPadding")
padding.PaddingTop = UDim.new(0, 7)
padding.PaddingBottom = UDim.new(0, 7)
padding.PaddingLeft = UDim.new(0, 7)
padding.PaddingRight = UDim.new(0, 7)
padding.Parent = list

local controls = Instance.new("Frame")
controls.Name = "PlaybackControls"
controls.BackgroundTransparency = 1
controls.Size = UDim2.new(1, -28, 0, 40)
controls.Position = UDim2.new(0, 14, 1, -91)
controls.Parent = window
local controlSpecs = {
    { name = "Previous", text = "|◀", action = "Previous" },
    { name = "PlayPause", text = "▶", action = "PlayPause" },
    { name = "Stop", text = "■", action = "Stop" },
    { name = "Next", text = "▶|", action = "Next" },
}
local buttons = {}
for index, spec in ipairs(controlSpecs) do
    local button = makeButton(controls, spec.name, spec.text, UDim2.new(0.235, 0, 1, 0), UDim2.new((index - 1) * 0.255, 0, 0, 0), DARK_RED)
    buttons[spec.action] = button
end

local volumeCaption = label(window, "VOLUME", UDim2.fromOffset(58, 24), UDim2.new(0, 14, 1, -46), 10)
volumeCaption.TextColor3 = mutedText
local volumeBar = Instance.new("Frame")
volumeBar.Name = "VolumeBar"
volumeBar.Size = UDim2.new(1, -147, 0, 9)
volumeBar.Position = UDim2.new(0, 72, 1, -38)
volumeBar.BackgroundColor3 = Color3.fromRGB(68, 67, 72)
volumeBar.BorderSizePixel = 0
volumeBar.Active = true
volumeBar.Parent = window
corner(volumeBar, 5)
local volumeFill = Instance.new("Frame")
volumeFill.Size = UDim2.new(0.5, 0, 1, 0)
volumeFill.BackgroundColor3 = RED
volumeFill.BorderSizePixel = 0
volumeFill.Parent = volumeBar
corner(volumeFill, 5)
local volumeKnob = Instance.new("Frame")
volumeKnob.Name = "SliderKnob"
volumeKnob.AnchorPoint = Vector2.new(0.5, 0.5)
volumeKnob.Size = UDim2.fromOffset(18, 18)
volumeKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
volumeKnob.BackgroundColor3 = WHITE
volumeKnob.BorderSizePixel = 0
volumeKnob.Parent = volumeBar
corner(volumeKnob, 9)
local muteButton = makeButton(window, "Mute", "♫", UDim2.fromOffset(36, 30), UDim2.new(1, -50, 1, -49), DARK_RED)
muteButton.TextSize = 15

local resizeGrip = makeButton(window, "ResizeGrip", "◢", UDim2.fromOffset(26, 26), UDim2.new(1, -26, 1, -26), DARK_RED)
resizeGrip.TextSize = 13
resizeGrip.ZIndex = 4

local tracks, selectedKey = {}, nil
local volume = 0.5
local isMuted = false
local layoutReady = false
local lastLayoutSent = 0
local sliderDragging = false
local resizing, resizeStart, initialSize
local dragState = {}

local function viewport()
    return workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(800, 600)
end
local function clampWindowToScreen()
    local size = viewport()
    local width = math.clamp(window.AbsoluteSize.X, 230, math.max(230, size.X - 16))
    local height = math.clamp(window.AbsoluteSize.Y, 290, math.max(290, size.Y - 16))
    sizeConstraint.MinSize = Vector2.new(math.min(260, math.max(220, size.X - 16)), math.min(310, math.max(280, size.Y - 16)))
    sizeConstraint.MaxSize = Vector2.new(math.max(sizeConstraint.MinSize.X, math.min(700, size.X - 16)), math.max(sizeConstraint.MinSize.Y, math.min(800, size.Y - 16)))
    window.Size = UDim2.fromOffset(width, height)
    local halfX, halfY = width / (2 * size.X), height / (2 * size.Y)
    local x = math.clamp(window.Position.X.Scale, halfX + 8 / size.X, 1 - halfX - 8 / size.X)
    local y = math.clamp(window.Position.Y.Scale, halfY + 8 / size.Y, 1 - halfY - 8 / size.Y)
    window.Position = UDim2.fromScale(x, y)
end
local function clampFloating()
    local size = viewport()
    local x = math.clamp(floating.Position.X.Offset, 4, math.max(4, size.X - floating.AbsoluteSize.X - 4))
    local y = math.clamp(floating.Position.Y.Offset, 4, math.max(4, size.Y - floating.AbsoluteSize.Y - 4))
    floating.Position = UDim2.fromOffset(x, y)
end
local function saveLayout()
    if not layoutReady then return end
    local size = viewport()
    if size.X <= 0 or size.Y <= 0 then return end
    local now = os.clock()
    if now - lastLayoutSent < 0.25 then return end
    lastLayoutSent = now
    requestRemote:FireServer("SaveLayout", {
        x = math.clamp(window.Position.X.Scale, 0, 1),
        y = math.clamp(window.Position.Y.Scale, 0, 1),
        width = math.clamp(window.AbsoluteSize.X / size.X, 0.3, 0.98),
        height = math.clamp(window.AbsoluteSize.Y / size.Y, 0.3, 0.98),
    })
end
local function applySavedLayout(layout)
    if typeof(layout) == "table" and typeof(layout.x) == "number" and typeof(layout.y) == "number"
        and typeof(layout.width) == "number" and typeof(layout.height) == "number" then
        local size = viewport()
        window.Position = UDim2.fromScale(math.clamp(layout.x, 0.05, 0.95), math.clamp(layout.y, 0.05, 0.95))
        window.Size = UDim2.fromOffset(math.clamp(layout.width * size.X, 260, math.min(700, size.X - 16)), math.clamp(layout.height * size.Y, 310, math.min(800, size.Y - 16)))
    end
    clampWindowToScreen()
    layoutReady = true
end

local function animateVolume(value)
    local goal = math.clamp(value, 0, 1)
    TweenService:Create(volumeFill, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Size = UDim2.new(goal, 0, 1, 0) }):Play()
    TweenService:Create(volumeKnob, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Position = UDim2.new(goal, 0, 0.5, 0) }):Play()
end
local function setVolume(value, notify)
    volume = math.clamp(value, 0, 1)
    animateVolume(volume)
    if notify then requestRemote:FireServer("SetVolume", volume) end
end
local function updateMuteButton()
    muteButton.Text = isMuted and "×♫" or "♫"
    muteButton.BackgroundColor3 = isMuted and RED or DARK_RED
end
local function updateStatus(text, isError)
    statusLabel.Text = "STATUS: " .. string.upper(text)
    statusLabel.TextColor3 = isError and Color3.fromRGB(255, 113, 120) or mutedText
end

local function clearTracks()
    for _, child in ipairs(list:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
end
local function renderTracks()
    clearTracks()
    for index, track in ipairs(tracks) do
        if typeof(track) == "table" and typeof(track.key) == "string" and typeof(track.title) == "string" then
            local row = makeButton(list, "Track_" .. track.key, string.format("%02d   %s", index, track.title), UDim2.new(1, -2, 0, 38), UDim2.new(), SURFACE)
            row.TextXAlignment = Enum.TextXAlignment.Left
            row.TextSize = 13
            row.Font = Enum.Font.Gotham
            row.LayoutOrder = index
            row.Activated:Connect(function() requestRemote:FireServer("Play", track.key) end)
        end
    end
    if #tracks == 0 then
        nowPlaying.Text = "No music is configured yet."
        updateStatus("Ask the experience owner to add approved audio", true)
    end
end

local function applyState(state, serverTracks, savedLayout)
    if typeof(serverTracks) == "table" then
        tracks = serverTracks
        renderTracks()
    end
    if savedLayout ~= nil then applySavedLayout(savedLayout) end
    if typeof(state) ~= "table" then return end
    if typeof(state.volume) == "number" then setVolume(state.volume, false) end
    isMuted = state.muted == true
    updateMuteButton()
    selectedKey = typeof(state.track) == "table" and state.track.key or selectedKey
    if typeof(state.track) == "table" and typeof(state.track.title) == "string" then
        nowPlaying.Text = state.track.title
    elseif #tracks > 0 then
        nowPlaying.Text = "Choose a song"
    end
    local status = state.status or (state.playing and "playing" or state.paused and "paused" or "stopped")
    if status == "loading" then
        updateStatus("Loading song…", false)
    elseif status == "playing" then
        updateStatus("Playing", false)
    elseif status == "paused" then
        updateStatus("Paused", false)
    elseif status == "vehicle" then
        updateStatus("Stopped — leave/enter a vehicle to resume", false)
    elseif status == "error" then
        updateStatus("Audio failed to load; check ID and permissions", true)
    elseif status == "stopped" then
        updateStatus(state.track and "Stopped" or "Ready", false)
    end
    buttons.PlayPause.Text = state.playing and "Ⅱ" or "▶"
end

for action, button in pairs(buttons) do
    button.Activated:Connect(function() requestRemote:FireServer(action) end)
end
muteButton.Activated:Connect(function() requestRemote:FireServer("Mute") end)
close.Activated:Connect(function() window.Visible = false end)
minimize.Activated:Connect(function() window.Visible = false end)

local function setSliderFromX(x, notify)
    if volumeBar.AbsoluteSize.X <= 0 then return end
    setVolume((x - volumeBar.AbsolutePosition.X) / volumeBar.AbsoluteSize.X, notify)
end
volumeBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = true
        setSliderFromX(input.Position.X, true)
    end
end)
volumeBar.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then dragState.sliderInput = input end
end)
UserInputService.InputChanged:Connect(function(input)
    if sliderDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragState.sliderInput) then
        setSliderFromX(input.Position.X, true)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        sliderDragging = false
        dragState.sliderInput = nil
        if resizing then resizing = false; saveLayout() end
        if dragState.target == window then dragState.target = nil; saveLayout() end
        if dragState.target == floating then dragState.target = nil; clampFloating() end
    end
end)

local function clampFloating()
    local size = viewport()
    local x = math.clamp(floating.Position.X.Offset, 4, math.max(4, size.X - floating.AbsoluteSize.X - 4))
    local y = math.clamp(floating.Position.Y.Offset, 4, math.max(4, size.Y - floating.AbsoluteSize.Y - 4))
    floating.Position = UDim2.fromOffset(x, y)
end

local function startDrag(handle, target)
    handle.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        dragState.target = target
        dragState.start = input.Position
        dragState.startPosition = target.Position
        dragState.input = input.UserInputType == Enum.UserInputType.Touch and input or nil
        dragState.moved = false
    end)
    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement then dragState.mouseInput = input end
    end)
end
startDrag(floating, floating)
startDrag(header, window)
UserInputService.InputChanged:Connect(function(input)
    local target = dragState.target
    if not target then return end
    local isMove = input.UserInputType == Enum.UserInputType.MouseMovement or input == dragState.input
    if not isMove then return end
    local delta = input.Position - dragState.start
    if math.abs(delta.X) + math.abs(delta.Y) > 5 then dragState.moved = true end
    if target == floating then
        target.Position = UDim2.fromOffset(dragState.startPosition.X.Offset + delta.X, dragState.startPosition.Y.Offset + delta.Y)
        clampFloating()
    else
        local size = viewport()
        target.Position = UDim2.fromScale(dragState.startPosition.X.Scale + delta.X / size.X, dragState.startPosition.Y.Scale + delta.Y / size.Y)
        clampWindowToScreen()
    end
end)

resizeGrip.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        resizing = true
        resizeStart = input.Position
        initialSize = window.AbsoluteSize
        dragState.resizeInput = input.UserInputType == Enum.UserInputType.Touch and input or nil
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragState.resizeInput) then
        local delta = input.Position - resizeStart
        local size = viewport()
        local minWidth, minHeight = math.min(260, size.X - 16), math.min(310, size.Y - 16)
        window.Size = UDim2.fromOffset(
            math.clamp(initialSize.X + delta.X, minWidth, math.min(700, size.X - 16)),
            math.clamp(initialSize.Y + delta.Y, minHeight, math.min(800, size.Y - 16))
        )
        clampWindowToScreen()
    end
end)

floating.Activated:Connect(function()
    if dragState.moved then dragState.moved = false; return end
    window.Visible = not window.Visible
end)

local camera = workspace.CurrentCamera
if camera then
    camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
        clampWindowToScreen()
        clampFloating()
    end)
end

stateRemote.OnClientEvent:Connect(function(message, state, serverTracks, savedLayout)
    if message == "Denied" then
        nowPlaying.Text = "Access required"
        updateStatus(typeof(state) == "string" and state or "Game Pass verification failed", true)
    elseif message == "LoadingProfile" then
        updateStatus("Loading saved settings…", false)
        task.delay(0.75, function() requestRemote:FireServer("Init") end)
    elseif message == "State" then
        applyState(state, serverTracks, savedLayout)
    end
end)

requestRemote:FireServer("Init")
