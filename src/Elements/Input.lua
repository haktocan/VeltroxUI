-- VeltroxUI / Elements / Input
-- opts: Title, Desc, Icon, Placeholder, Default, Numeric, MultiLine, Live, ClearOnFocus, MaxLength, Flag, Callback

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")

return function(container, opts)
	opts = opts or {}
	local multiLine = opts.MultiLine == true or opts.Type == "Textarea"
	local self = Base.new(container, {
		Title = opts.Title or "Input",
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = multiLine and 0 or (opts.Width or 170),
		RightHeight = 30,
	}, "Input")
	self.Value = tostring(opts.Default or opts.Value or "")
	self.Callback = opts.Callback

	local holder
	if multiLine then
		holder = Base.Pill(self:AddBody(), { Color = "Content", Size = UDim2.new(1, 0, 0, 0) })
		holder.AutomaticSize = Enum.AutomaticSize.Y
		Util.New("UISizeConstraint", { MinSize = Vector2.new(0, 70), Parent = holder })
	else
		holder = Base.Pill(self.Right, { Color = "Content" })
	end
	local stroke = holder:FindFirstChildOfClass("UIStroke")

	local leftPad = 10
	if opts.InputIcon then
		Icons.Create(opts.InputIcon, { Size = 14, Color = "Placeholder", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = holder })
		leftPad = 30
	end

	local box = Util.New("TextBox", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(leftPad, multiLine and 8 or 0),
		Size = multiLine and UDim2.new(1, -leftPad - 10, 0, 0) or UDim2.new(1, -leftPad - 10, 1, 0),
		AutomaticSize = multiLine and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
		Text = self.Value,
		PlaceholderText = opts.Placeholder or Locale.T("Type here..."),
		ClearTextOnFocus = opts.ClearOnFocus == true,
		MultiLine = multiLine,
		TextWrapped = multiLine,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = multiLine and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
		ClipsDescendants = true,
		FontFace = Util.Font(),
		TextSize = 13,
		ThemeTag = { TextColor3 = "Text", PlaceholderColor3 = "Placeholder" },
		Parent = holder,
	})
	if multiLine then Util.Padding(holder, 0, 0, 8, 0) end
	self.TextBox = box

	local function sanitize(text)
		if opts.Numeric then text = text:gsub("[^%d%.%-]", "") end
		if opts.MaxLength and #text > opts.MaxLength then text = text:sub(1, opts.MaxLength) end
		return text
	end

	table.insert(self.Connections, box:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = sanitize(box.Text)
		if clean ~= box.Text then box.Text = clean return end
		if opts.Live and not self.Locked then
			self.Value = clean
			self:_changed()
			Util.SafeCall(self.Callback, clean)
		end
	end))
	table.insert(self.Connections, box.Focused:Connect(function()
		if stroke then
			Util.Tween(stroke, 0.15, { Transparency = 0.4 })
			stroke.Color = require("Core/Theme").Get("Accent")
		end
	end))
	table.insert(self.Connections, box.FocusLost:Connect(function(enter)
		if stroke then
			Util.Tween(stroke, 0.2, { Transparency = 0.92 })
			stroke.Color = require("Core/Theme").Get("Stroke")
		end
		if self.Locked then box.Text = self.Value return end
		if not opts.Live then
			self.Value = box.Text
			self:_changed()
			Util.SafeCall(self.Callback, self.Value, enter)
		end
	end))

	function self:Set(value, silent)
		self.Value = sanitize(tostring(value or ""))
		box.Text = self.Value
		self:_changed()
		if not silent and not opts.Live then Util.SafeCall(self.Callback, self.Value) end
	end
	function self:Get() return self.Value end
	function self:SetPlaceholder(t) box.PlaceholderText = tostring(t) end
	function self:SetCallback(fn) self.Callback = fn end
	function self:OnLockChanged(locked)
		box.TextEditable = not locked
		if locked then box:ReleaseFocus() end
	end

	self:_flag(opts)
	return self
end
