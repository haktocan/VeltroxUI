-- VeltroxUI / Elements / Keybind
-- opts: Title, Desc, Icon, Default ("Q" | Enum.KeyCode.Q), Flag, Callback(keyName) on press,
--       ChangedCallback(keyName) on rebind, Mode ("Press" | "Toggle" | "Hold"),
--       KeyList (false: leave it out of the keybind list)

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Base = require("Elements/Base")
local Watch = require("Core/Watch")

local UIS = game:GetService("UserInputService")

local MouseNames = {
	[Enum.UserInputType.MouseButton1] = "MB1",
	[Enum.UserInputType.MouseButton2] = "MB2",
	[Enum.UserInputType.MouseButton3] = "MB3",
}

local function keyName(k)
	if typeof(k) == "EnumItem" then return k.Name end
	if type(k) == "string" and k ~= "" then return k end
	return nil
end

return function(container, opts)
	opts = opts or {}
	local self = Base.new(container, {
		Title = opts.Title or "Keybind",
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = 90,
		RightHeight = 28,
		Clickable = true,
	}, "Keybind")
	self.Value = keyName(opts.Default or opts.Value)
	self.Callback = opts.Callback
	self.ChangedCallback = opts.ChangedCallback
	self.Mode = opts.Mode or "Press"
	self.Listening = false
	self.Active = false

	local pill = Base.Pill(self.Right, {
		Color = "Content", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(0, 0, 1, 0),
	})
	pill.AutomaticSize = Enum.AutomaticSize.X
	local label = Util.Label({
		Text = "", TextSize = 13, Weight = Enum.FontWeight.SemiBold, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 20, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, Parent = pill,
	})
	Util.Padding(pill, 0, 12, 0, 12)

	local function render()
		if self.Listening then
			label.Text = "..."
			label.TextColor3 = Theme.Get("Accent")
		else
			label.Text = self.Value and Util.ShortKey(self.Value) or Locale.T("None")
			label.TextColor3 = self.Value and Theme.Get("Text") or Theme.Get("Placeholder")
		end
	end
	render()
	self:OnTheme(render)

	function self:Set(value, silent)
		self.Value = keyName(value)
		render()
		self:_changed()
		if not silent then Util.SafeCall(self.ChangedCallback, self.Value) end
	end
	function self:Get() return self.Value end
	function self:SetCallback(fn) self.Callback = fn end

	table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
		if self.Locked or self.Listening then return end
		self.Listening = true
		render()
	end))

	local function matches(input)
		if not self.Value then return false end
		if input.UserInputType == Enum.UserInputType.Keyboard then return input.KeyCode.Name == self.Value end
		return MouseNames[input.UserInputType] == self.Value
	end

	table.insert(self.Connections, UIS.InputBegan:Connect(function(input, processed)
		if self.Listening then
			local name
			if input.UserInputType == Enum.UserInputType.Keyboard then
				if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then
					name = nil
				else
					name = input.KeyCode.Name
				end
			elseif MouseNames[input.UserInputType] and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				name = MouseNames[input.UserInputType]
			else
				return
			end
			self.Listening = false
			self:Set(name)
			return
		end
		if self.Locked or UIS:GetFocusedTextBox() then return end
		if matches(input) then
			if self.Mode == "Toggle" then
				self.Active = not self.Active
				self:_changed()
				Util.SafeCall(self.Callback, self.Active)
			elseif self.Mode == "Hold" then
				self.Active = true
				self:_changed()
				Util.SafeCall(self.Callback, true)
			else
				Util.SafeCall(self.Callback, self.Value)
			end
		end
	end))
	table.insert(self.Connections, UIS.InputEnded:Connect(function(input)
		if self.Mode == "Hold" and self.Active and matches(input) then
			self.Active = false
			self:_changed()
			Util.SafeCall(self.Callback, false)
		end
	end))

	-- the keybind list
	function self:_keyInfo()
		if not self.Value then return nil end
		local on = nil
		if self.Mode == "Toggle" or self.Mode == "Hold" then on = self.Active end
		return { Key = self.Value, Title = self.Title, On = on, Mode = self.Mode }
	end
	if opts.KeyList ~= false then
		Watch.AddKeyed(self.Library, self)
		self.OnDestroy = function() Watch.RemoveKeyed(self.Library, self) end
	end

	self:_flag(opts)
	return self
end
