-- VeltroxUI / Elements / Toggle (also Checkbox via opts.Type = "Checkbox")

local Util = require("Core/Util")
local Sounds = require("Core/Sounds")
local Theme = require("Core/Theme")
local Base = require("Elements/Base")

return function(container, opts)
	opts = opts or {}
	local isCheckbox = opts.Type == "Checkbox"
	local self = Base.new(container, {
		Title = opts.Title or (isCheckbox and "Checkbox" or "Toggle"),
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = isCheckbox and 26 or 46,
		RightHeight = 26,
		Clickable = true,
	}, isCheckbox and "Checkbox" or "Toggle")
	self.Type = "Toggle"
	self.Value = opts.Default == true or opts.Value == true
	self.Callback = opts.Callback

	local track, knob, check
	if isCheckbox then
		track = Util.New("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(26, 26), Parent = self.Right,
		})
		Util.Corner(8, track)
		Util.Stroke(track, "Stroke", 0.9)
		check = Util.New("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "✓",
			FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold),
			TextSize = 16, Parent = track,
		})
		local s = Util.New("UIScale", { Parent = check })
		check:SetAttribute("_scale", true)
		self._checkScale = s
	else
		track = Util.New("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(46, 26), Parent = self.Right,
		})
		Util.Round(track)
		knob = Util.New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0),
			Size = UDim2.fromOffset(18, 18), Parent = track,
		})
		Util.Round(knob)
		Theme.Bind(knob, { BackgroundColor3 = "Knob" })
	end
	self.Track = track

	local function render(instant)
		local t = instant and 0 or 0.22
		local on = self.Value
		if isCheckbox then
			Util.Tween(track, t, { BackgroundColor3 = on and Theme.Get("Accent") or Theme.Get("Toggle") })
			check.TextColor3 = Theme.Get("AccentText")
			Util.Tween(check, t, { TextTransparency = on and 0 or 1 })
			Util.Tween(self._checkScale, t, { Scale = on and 1 or 0.4 }, Enum.EasingStyle.Back)
		else
			Util.Tween(track, t, { BackgroundColor3 = on and Theme.Get("Accent") or Theme.Get("Toggle") })
			Util.Tween(knob, t, { Position = on and UDim2.new(1, -22, 0.5, 0) or UDim2.new(0, 4, 0.5, 0) }, Enum.EasingStyle.Back)
		end
	end
	render(true)
	self:OnTheme(function() render(false) end)

	function self:Set(value, silent)
		value = value and true or false
		self.Value = value
		render(false)
		if not silent then Util.SafeCall(self.Callback, value) end
	end
	function self:Get() return self.Value end
	function self:Toggle() self:Set(not self.Value) end
	function self:SetCallback(fn) self.Callback = fn end

	table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
		if self.Locked then return end
		if opts.Sound ~= nil then Sounds.Play(opts.Sound, opts.SoundVolume) else Sounds.PlayUI("Toggle") end
		self:Set(not self.Value)
	end))

	self:_flag(opts)
	if self.Value and opts.FireOnStart ~= false then Util.SafeCall(self.Callback, true) end
	return self
end
