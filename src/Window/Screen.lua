-- VeltroxUI / Window / Screen
-- Small things that stay on the screen while the window is closed, and that players drag anywhere
-- (the spot is saved like the open button's):
--   Window:ScreenButton({ Title, Icon, Callback, Toggle, Id })  a button to tap; with Toggle it flips
--       that toggle and lights up while it is on (phones have no keys for toggle keys)
--   Window:ScreenLabel({ Text, Icon, Interval, Id })  a small label; Text may be a function, or hold
--       {fps} {ping} {time} {players} which fill in live

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Locale = require("Core/Locale")
local Sounds = require("Core/Sounds")

local RunService = Util.Services.RunService
local Players = Util.Services.Players

local Screen = {}

local GAP = 50 -- room for each new item in the default column at the right edge

-- where the next new item goes when it has no saved spot
local function nextSpot(window)
	window._screenCount = (window._screenCount or 0) + 1
	local i = window._screenCount - 1
	return UDim2.new(1, -16, 0.5, -60 + (i % 8) * GAP)
end

local function card(window, name, id, height)
	local gui = window.Library.ScreenGui
	local frame = Util.New("TextButton", {
		Name = name, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0),
		Position = nextSpot(window), Size = UDim2.fromOffset(0, height), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0.06, ZIndex = 140, ThemeTag = { BackgroundColor3 = "Background" }, Parent = gui,
	})
	Util.Corner(12, frame)
	local stroke = Util.Stroke(frame, "Stroke", 0.85, 1.2)
	Util.Padding(frame, 0, 14, 0, 12)
	Util.List(frame, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	return frame, stroke
end

-- dragging moves it (and saves the spot); a tap without moving calls onTap
local function draggable(window, frame, key, onTap)
	local moved, downAt = false, nil
	local conns = Util.MakeDraggable(frame, frame, function(pos)
		moved = true
		window:_savePosition(key, pos)
	end)
	table.insert(conns, frame.InputBegan:Connect(function(input)
		if Util.IsClick(input) then moved, downAt = false, input.Position end
	end))
	table.insert(conns, frame.InputChanged:Connect(function(input)
		if downAt and Util.IsMove(input) and (input.Position - downAt).Magnitude > 6 then moved = true end
	end))
	if onTap then
		table.insert(conns, frame.MouseButton1Click:Connect(function()
			if not moved then onTap() end
		end))
	end
	window:_restorePosition(key, frame)
	return conns
end

function Screen.Button(window, opts)
	opts = opts or {}
	local id = tostring(opts.Id or opts.Flag or opts.Title or "Button")
	local key = "Screen:" .. id
	local frame, stroke = card(window, "VeltroxScreenButton", id, 40)
	local toggle = opts.Toggle
	local scale = Util.New("UIScale", { Parent = frame })

	local dot
	if toggle then
		dot = Util.New("Frame", { Size = UDim2.fromOffset(8, 8), LayoutOrder = 0, ZIndex = 141, ThemeTag = { BackgroundColor3 = "SubText" }, Parent = frame })
		Util.Round(dot)
	end
	if opts.Icon then
		Icons.Create(opts.Icon, { Size = 17, Color = "Accent", LayoutOrder = 1, ZIndex = 141, Parent = frame })
	end
	local label = Util.Label({
		Text = Locale.U(tostring(opts.Title or "Button")), TextSize = 14, Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 141, Parent = frame,
	})

	local btn = { Frame = frame, Id = id, On = false }
	local function render()
		local on = btn.On
		if dot then Util.Tween(dot, 0.2, { BackgroundColor3 = Theme.Get(on and "Accent" or "SubText") }) end
		Util.Tween(stroke, 0.2, { Color = Theme.Get(on and "Accent" or "Stroke"), Transparency = on and 0.25 or 0.85 })
	end
	local themeConn = Theme.OnChanged(render)

	local conns = draggable(window, frame, key, function()
		Util.Tween(scale, 0.08, { Scale = 0.94 })
		task.delay(0.09, function() Util.Tween(scale, 0.15, { Scale = 1 }, Enum.EasingStyle.Back) end)
		if toggle then
			if not toggle.Locked then
				Sounds.PlayUI("Toggle")
				toggle:Set(not toggle.Value)
			end
		else
			Sounds.PlayUI("Click")
			Util.SafeCall(opts.Callback)
		end
	end)

	function btn:SetOn(v)
		self.On = v and true or false
		render()
	end
	function btn:SetText(t) label.Text = tostring(t) end
	function btn:SetVisible(v) frame.Visible = v and true or false end
	function btn:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		Util.Disconnect(conns)
		themeConn.Disconnect()
		frame:Destroy()
		window._screenItems[self] = nil
	end
	if toggle then btn.On = toggle.Value and true or false end
	render()
	window._screenItems = window._screenItems or {}
	window._screenItems[btn] = true
	return btn
end

-- shared frame counter for {fps}
local fps, frames, last, fpsConn, fpsUsers = 0, 0, os.clock(), nil, 0
local function useFps(on)
	fpsUsers = fpsUsers + (on and 1 or -1)
	if fpsUsers > 0 and not fpsConn then
		frames, last = 0, os.clock()
		fpsConn = RunService.Heartbeat:Connect(function()
			frames = frames + 1
			local now = os.clock()
			if now - last >= 0.5 then
				fps = math.floor(frames / (now - last) + 0.5)
				frames, last = 0, now
			end
		end)
	elseif fpsUsers <= 0 and fpsConn then
		fpsConn:Disconnect()
		fpsConn, fpsUsers = nil, 0
	end
end

local TOKENS = {
	fps = function() return tostring(fps) end,
	ping = function()
		local ok, p = pcall(function() return Players.LocalPlayer:GetNetworkPing() end)
		return tostring(ok and math.floor(p * 1000 + 0.5) or 0)
	end,
	time = function() return os.date("%H:%M") end,
	players = function() return tostring(#Players:GetPlayers()) end,
}
Screen.Tokens = TOKENS

local function fill(text)
	return (tostring(text):gsub("{(%w+)}", function(k)
		local fn = TOKENS[k:lower()]
		return fn and fn() or nil
	end))
end

function Screen.Label(window, opts)
	if type(opts) == "string" then opts = { Text = opts } end
	opts = opts or {}
	local source = opts.Text or ""
	local id = tostring(opts.Id or (type(source) == "string" and source) or "Label")
	local frame = card(window, "VeltroxScreenLabel", id, 32)
	frame.AutoButtonColor = false
	local accent = Util.New("Frame", { Size = UDim2.fromOffset(3, 14), LayoutOrder = 0, ZIndex = 141, ThemeTag = { BackgroundColor3 = "Accent" }, Parent = frame })
	Util.Round(accent)
	if opts.Icon then Icons.Create(opts.Icon, { Size = 15, Color = "Accent", LayoutOrder = 1, ZIndex = 141, Parent = frame }) end
	local label = Util.Label({
		Text = "", TextSize = 13, Weight = Enum.FontWeight.Medium, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 141, Parent = frame,
	})

	local lbl = { Frame = frame, Id = id }
	local live = type(source) == "function" or (type(source) == "string" and source:find("{%w+}") ~= nil)
	local usesFps = type(source) == "function" or (type(source) == "string" and source:lower():find("{fps}", 1, true) ~= nil)
	local function render()
		if type(source) == "function" then
			local ok, t = pcall(source)
			label.Text = ok and tostring(t) or ""
		else
			label.Text = fill(Locale.U(source))
		end
	end
	render()
	local conns = draggable(window, frame, "Label:" .. id)
	local loop = nil
	local function startLoop()
		if loop or not live then return end
		if usesFps then useFps(true) end
		local interval = math.max(tonumber(opts.Interval) or 0.5, 0.1)
		local alive = true
		task.spawn(function()
			while alive and frame.Parent do
				render()
				task.wait(interval)
			end
		end)
		loop = function()
			alive = false
			if usesFps then useFps(false) end
		end
	end
	startLoop()

	function lbl:SetText(t)
		source = t
		if loop then loop() loop = nil end
		live = type(t) == "function" or (type(t) == "string" and t:find("{%w+}") ~= nil)
		usesFps = type(t) == "function" or (type(t) == "string" and t:lower():find("{fps}", 1, true) ~= nil)
		render()
		startLoop()
	end
	function lbl:SetVisible(v) frame.Visible = v and true or false end
	function lbl:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		if loop then loop() loop = nil end
		Util.Disconnect(conns)
		frame:Destroy()
		window._screenItems[self] = nil
	end
	window._screenItems = window._screenItems or {}
	window._screenItems[lbl] = true
	return lbl
end

return Screen
