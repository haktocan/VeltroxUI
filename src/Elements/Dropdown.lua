-- VeltroxUI / Elements / Dropdown
-- opts: Title, Desc, Icon, Values, Default (value or table), Multi, AllowNone, Search, Flag, Callback
-- Values may be strings or { Title = "...", Icon = "..." } tables.

local Util = require("Core/Util")
local Sounds = require("Core/Sounds")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")

local function titleOf(v)
	if type(v) == "table" then return tostring(v.Title or v.Name or v[1]) end
	return tostring(v)
end

return function(container, opts)
	opts = opts or {}
	local multi = opts.Multi == true
	local self = Base.new(container, {
		Title = opts.Title or "Dropdown",
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = opts.Width or 170,
		RightHeight = 30,
		Clickable = true,
	}, "Dropdown")
	self.Multi = multi
	self.Values = opts.Values or {}
	self.Callback = opts.Callback
	self.Opened = false

	if multi then
		self.Value = {}
		if type(opts.Default) == "table" then
			for _, v in ipairs(opts.Default) do table.insert(self.Value, titleOf(v)) end
		elseif opts.Default ~= nil then
			table.insert(self.Value, titleOf(opts.Default))
		end
	else
		if type(opts.Default) == "number" and self.Values[opts.Default] then
			self.Value = titleOf(self.Values[opts.Default])
		elseif opts.Default ~= nil then
			self.Value = titleOf(opts.Default)
		end
	end

	-- right pill
	local pill = Base.Pill(self.Right, { Color = "Content" })
	local selLabel = Util.Label({
		Text = "", TextSize = 13, Color = "Text",
		Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -34, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = pill,
	})
	local chevron = Icons.Create("chevron-down", {
		Size = 14, Color = "SubText", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Parent = pill,
	})

	-- options panel (inline expansion)
	local body = self:AddBody(0)
	body.ClipsDescendants = true
	body.Visible = false

	local panel = Util.New("Frame", {
		BackgroundTransparency = 0, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = body,
	})
	Util.Corner(10, panel)
	Util.Stroke(panel, "Stroke", 0.93)
	Util.Padding(panel, 6)
	Util.List(panel, 6)

	local searchBox
	local showSearch = opts.Search == true or (opts.Search ~= false and #self.Values > 7)
	if showSearch then
		local sb = Base.Pill(panel, { Color = "Element", Size = UDim2.new(1, 0, 0, 30), Stroke = false })
		Icons.Create("search", { Size = 14, Color = "Placeholder", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = sb })
		searchBox = Util.New("TextBox", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -40, 1, 0),
			Text = "", PlaceholderText = "Search...", ClearTextOnFocus = false, FontFace = Util.Font(),
			TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
			ThemeTag = { TextColor3 = "Text", PlaceholderColor3 = "Placeholder" }, Parent = sb,
		})
	end

	local list = Util.New("ScrollingFrame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y, LayoutOrder = 2,
		ThemeTag = { ScrollBarImageColor3 = "SubText" }, Parent = panel,
	})
	local listLayout = Util.List(list, 3)

	local optionRows = {}

	local function isSelected(name)
		if multi then
			for _, v in ipairs(self.Value) do if v == name then return true end end
			return false
		end
		return self.Value == name
	end

	local function displayText()
		if multi then
			if #self.Value == 0 then return "None" end
			return table.concat(self.Value, ", ")
		end
		return self.Value ~= nil and tostring(self.Value) or "Select..."
	end

	local function renderRows()
		for name, row in pairs(optionRows) do
			local on = isSelected(name)
			Util.Tween(row.Frame, 0.15, { BackgroundTransparency = on and 0 or 1 })
			row.Label.TextColor3 = on and Theme.Get("Text") or Theme.Get("SubText")
			row.Check.Visible = on
		end
		selLabel.Text = displayText()
		selLabel.TextColor3 = (multi and #self.Value == 0 or (not multi and self.Value == nil)) and Theme.Get("Placeholder") or Theme.Get("Text")
	end

	local function panelHeight()
		local rows = 0
		for _, row in pairs(optionRows) do if row.Frame.Visible then rows = rows + 1 end end
		local listH = math.min(rows, 6) * 33
		list.Size = UDim2.new(1, 0, 0, listH)
		return listH + 12 + (showSearch and 36 or 0)
	end

	local function fire()
		if multi then
			local copy = {}
			for i, v in ipairs(self.Value) do copy[i] = v end
			Util.SafeCall(self.Callback, copy)
		else
			Util.SafeCall(self.Callback, self.Value)
		end
	end

	local function choose(name)
		if self.Locked then return end
		if multi then
			local idx
			for i, v in ipairs(self.Value) do if v == name then idx = i end end
			if idx then table.remove(self.Value, idx) else table.insert(self.Value, name) end
		else
			if self.Value == name and opts.AllowNone then
				self.Value = nil
			else
				self.Value = name
			end
		end
		renderRows()
		fire()
		if not multi then self:Close() end
	end

	local function build()
		for _, row in pairs(optionRows) do row.Frame:Destroy() end
		optionRows = {}
		for i, v in ipairs(self.Values) do
			local name = titleOf(v)
			local frame = Util.New("TextButton", {
				Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, -4, 0, 30),
				LayoutOrder = i, ThemeTag = { BackgroundColor3 = "Element" }, Parent = list,
			})
			Util.Corner(8, frame)
			local x = 10
			if type(v) == "table" and v.Icon then
				Icons.Create(v.Icon, { Size = 15, Color = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = frame })
				x = 32
			end
			local label = Util.Label({
				Text = name, TextSize = 14, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -(x + 30), 1, 0),
				TextTruncate = Enum.TextTruncate.AtEnd, Parent = frame,
			})
			local check = Icons.Create("check", { Size = 14, Color = "Accent", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Parent = frame })
			frame.MouseButton1Click:Connect(function()
				Sounds.PlayUI("Click")
				choose(name)
			end)
			frame.MouseEnter:Connect(function()
				if not isSelected(name) then Util.Tween(frame, 0.12, { BackgroundTransparency = 0.5 }) end
			end)
			frame.MouseLeave:Connect(function()
				Util.Tween(frame, 0.15, { BackgroundTransparency = isSelected(name) and 0 or 1 })
			end)
			optionRows[name] = { Frame = frame, Label = label, Check = check }
		end
		renderRows()
	end
	build()

	if searchBox then
		table.insert(self.Connections, searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			local q = searchBox.Text:lower()
			for name, row in pairs(optionRows) do
				row.Frame.Visible = q == "" or name:lower():find(q, 1, true) ~= nil
			end
			if self.Opened then body.Size = UDim2.new(1, 0, 0, panelHeight()) end
		end))
	end

	function self:Open()
		if self.Locked or self.Opened then return end
		self.Opened = true
		body.Visible = true
		Util.Tween(body, 0.25, { Size = UDim2.new(1, 0, 0, panelHeight()) })
		Util.Tween(chevron, 0.25, { Rotation = 180 })
	end
	function self:Close()
		if not self.Opened then return end
		self.Opened = false
		Util.Tween(chevron, 0.25, { Rotation = 0 })
		local tw = Util.Tween(body, 0.2, { Size = UDim2.new(1, 0, 0, 0) })
		task.delay(0.21, function() if not self.Opened then body.Visible = false end end)
	end
	function self:Set(value, silent)
		if multi then
			self.Value = {}
			if type(value) == "table" then
				for _, v in ipairs(value) do table.insert(self.Value, titleOf(v)) end
			elseif value ~= nil then
				table.insert(self.Value, titleOf(value))
			end
		else
			self.Value = value ~= nil and titleOf(value) or nil
		end
		renderRows()
		if not silent then fire() end
	end
	self.Select = self.Set
	function self:Get()
		if multi then
			local copy = {}
			for i, v in ipairs(self.Value) do copy[i] = v end
			return copy
		end
		return self.Value
	end
	function self:Refresh(values, keepSelection)
		self.Values = values or {}
		if not keepSelection then
			if multi then self.Value = {} else self.Value = nil end
		end
		build()
		if self.Opened then body.Size = UDim2.new(1, 0, 0, panelHeight()) end
	end
	function self:SetCallback(fn) self.Callback = fn end
	function self:OnLockChanged(locked) if locked then self:Close() end end

	table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
		if self.Opened then self:Close() else self:Open() end
	end))
	self:OnTheme(function() renderRows() end)

	-- keep the hit area to the header so clicks on options aren't captured
	self.Hit.Size = UDim2.new(1, 0, 0, 0)
	local function syncHit()
		self.Hit.Size = UDim2.new(1, 0, 0, self.Header.AbsoluteSize.Y + 26)
	end
	syncHit()
	table.insert(self.Connections, self.Header:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncHit))

	self:_flag(opts)
	return self
end
