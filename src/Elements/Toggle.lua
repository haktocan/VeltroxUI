-- VeltroxUI / Elements / Toggle (also Checkbox via opts.Type = "Checkbox")
-- opts: Title, Desc, Icon, Default, Flag, Callback(value), FireOnStart, Sound, SoundVolume,
--       Keybind ("F" | Enum.KeyCode.F | true: no key yet, the player picks one) switches it from the
--       keyboard; KeybindMode ("Toggle" | "Hold": on only while the key is held); KeybindChanged(key).
-- The key shows in a small pill left of the switch (click it to change the key, Esc/Backspace
-- clears it); with a Flag, configs save the key as "<Flag>/Key".

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Sounds = require("Core/Sounds")
local Theme = require("Core/Theme")
local Base = require("Elements/Base")
local Watch = require("Core/Watch")

local UIS = game:GetService("UserInputService")
local KEY_ROOM = 64 -- width kept free for the key pill

local function keyOf(k)
	if typeof(k) == "EnumItem" then return k.Name end
	if type(k) == "string" and k ~= "" then return k end
	return nil
end

return function(container, opts)
	opts = opts or {}
	local isCheckbox = opts.Type == "Checkbox"
	local trackW = isCheckbox and 26 or 46
	local keyed = opts.Keybind ~= nil and opts.Keybind ~= false
	-- touch screens have no keys: no pill (a keyboard plugged in later still works with the key)
	local showKey = keyed and UIS.KeyboardEnabled
	local self = Base.new(container, {
		Title = opts.Title or (isCheckbox and "Checkbox" or "Toggle"),
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = trackW + (showKey and KEY_ROOM or 0),
		RightHeight = 26,
		Clickable = true,
	}, isCheckbox and "Checkbox" or "Toggle")
	self.Type = "Toggle"
	self.Value = opts.Default == true or opts.Value == true
	self.Callback = opts.Callback
	self.Keybind = keyed and keyOf(opts.Keybind) or nil
	self.KeybindMode = opts.KeybindMode == "Hold" and "Hold" or "Toggle"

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

	-- key pill: a child of the card above its click area, so clicking it doesn't flip the switch
	local keyPill, keyLabel
	local listening = false
	local function renderKey()
		if not keyLabel then return end
		if listening then
			keyLabel.Text = "..."
			keyLabel.TextColor3 = Theme.Get("Accent")
		else
			keyLabel.Text = self.Keybind and Util.ShortKey(self.Keybind) or Locale.T("None")
			keyLabel.TextColor3 = self.Keybind and Theme.Get("Text") or Theme.Get("Placeholder")
		end
	end
	if showKey then
		keyPill = Util.New("TextButton", {
			Name = "Key", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(14 + trackW + 8), 0.5, 0), Size = UDim2.fromOffset(0, 24),
			AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3,
			ThemeTag = { BackgroundColor3 = "Content" }, Parent = self.Frame,
		})
		Util.Corner(7, keyPill)
		Util.Stroke(keyPill, "Stroke", 0.9)
		Util.Padding(keyPill, 0, 8, 0, 8)
		Util.New("UISizeConstraint", { MinSize = Vector2.new(30, 24), Parent = keyPill })
		Util.List(keyPill, 0, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		keyLabel = Util.Label({
			Text = "", TextSize = 12, Weight = Enum.FontWeight.SemiBold, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = keyPill,
		})
		renderKey()
		table.insert(self.Connections, keyPill.MouseButton1Click:Connect(function()
			if self.Locked then return end
			Sounds.PlayUI("Click")
			listening = true
			renderKey()
		end))
		table.insert(self.Connections, keyPill.MouseEnter:Connect(function()
			Util.Tween(keyPill, 0.12, { BackgroundColor3 = Theme.Get("ElementHover") })
		end))
		table.insert(self.Connections, keyPill.MouseLeave:Connect(function()
			Util.Tween(keyPill, 0.15, { BackgroundColor3 = Theme.Get("Content") })
		end))
	end
	self:OnTheme(function() render(false) renderKey() end)

	function self:Set(value, silent)
		value = value and true or false
		local changed = value ~= self.Value
		self.Value = value
		render(false)
		if changed then self:_changed() end
		if not silent then Util.SafeCall(self.Callback, value) end
	end
	function self:Get() return self.Value end
	function self:Toggle() self:Set(not self.Value) end
	function self:SetCallback(fn) self.Callback = fn end
	function self:SetKeybind(key, silent)
		self.Keybind = keyOf(key)
		renderKey()
		self:_changed()
		if not silent then Util.SafeCall(opts.KeybindChanged, self.Keybind) end
	end
	function self:GetKeybind() return self.Keybind end

	table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
		if self.Locked then return end
		if opts.Sound ~= nil then Sounds.Play(opts.Sound, opts.SoundVolume) else Sounds.PlayUI("Toggle") end
		self:Set(not self.Value)
	end))

	if keyed then
		local holding = false
		table.insert(self.Connections, UIS.InputBegan:Connect(function(input)
			if listening then
				local name
				if input.UserInputType == Enum.UserInputType.Keyboard then
					if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.Backspace then
						name = input.KeyCode.Name
					end
				elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
					name = Util.InputKey(input)
				elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					listening = false -- clicked somewhere else: keep the key
					renderKey()
					return
				else
					return
				end
				listening = false
				self:SetKeybind(name)
				return
			end
			if not self.Keybind or self.Locked or UIS:GetFocusedTextBox() or not self.Frame.Parent then return end
			if Util.InputKey(input) ~= self.Keybind then return end
			if self.KeybindMode == "Hold" then
				holding = true
				self:Set(true)
			else
				self:Set(not self.Value)
			end
		end))
		table.insert(self.Connections, UIS.InputEnded:Connect(function(input)
			if holding and Util.InputKey(input) == self.Keybind then
				holding = false
				self:Set(false)
			end
		end))

		-- the keybind list
		function self:_keyInfo()
			if not self.Keybind then return nil end
			return { Key = self.Keybind, Title = self.Title, On = self.Value, Mode = self.KeybindMode }
		end
		Watch.AddKeyed(self.Library, self)

		-- configs keep the key next to the value
		local keyFlag
		if opts.Flag and self.Library then
			keyFlag = { Type = "Keybind", Save = opts.Save }
			local toggle = self
			function keyFlag:Get() return toggle.Keybind end
			function keyFlag:Set(v) toggle:SetKeybind(v, true) end
			self.Library.Flags[opts.Flag .. "/Key"] = keyFlag
		end
		self.OnDestroy = function()
			Watch.RemoveKeyed(self.Library, self)
			if keyFlag and self.Library.Flags[opts.Flag .. "/Key"] == keyFlag then
				self.Library.Flags[opts.Flag .. "/Key"] = nil
			end
		end
	end

	self:_flag(opts)
	if self.Value and opts.FireOnStart ~= false then Util.SafeCall(self.Callback, true) end
	return self
end
