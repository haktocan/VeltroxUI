-- VeltroxUI / Elements / Dropdown
-- opts: Title, Desc, Icon, Values, Default (value or table), Multi, AllowNone, Search, Flag, Callback
-- Values may be strings or { Title = "...", Icon = "...", Image = "rbxthumb://...", Color = Color3 } tables
-- (Title is the value; Label, when given, is the text shown instead).
-- Values = "Players": the players in the server, kept up to date as they join and leave (you are left
-- out unless IncludeSelf = true). The value is the player's user name; :GetPlayer() gives the Player.
-- Values = "Teams": the teams, kept up to date; :GetTeam() gives the Team.
-- Someone who leaves (or a team removed) drops out of the selection and the Callback runs.

local Util = require("Core/Util")
local Sounds = require("Core/Sounds")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")
local Locale = require("Core/Locale")

local Players = game:GetService("Players")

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
	local special = (opts.Values == "Players" or opts.Values == "Teams") and opts.Values or nil
	self.Special = special
	self.Values = type(opts.Values) == "table" and opts.Values or {}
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
	local showSearch = opts.Search == true or (opts.Search ~= false and (#self.Values > 7
		or (special == "Players" and Players.MaxPlayers > 7)))
	if showSearch then
		local sb = Base.Pill(panel, { Color = "Element", Size = UDim2.new(1, 0, 0, 30), Stroke = false })
		Icons.Create("search", { Size = 14, Color = "Placeholder", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = sb })
		searchBox = Util.New("TextBox", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -40, 1, 0),
			Text = "", ClearTextOnFocus = false, FontFace = Util.Font(),
			TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
			ThemeTag = { TextColor3 = "Text", PlaceholderColor3 = "Placeholder" }, Parent = sb,
		})
		Locale.Bind(searchBox, "PlaceholderText", "Search...")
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

	-- the text a value shows: its Label (else the value) in the player's language; player and team
	-- lists show the plain name
	local function shownOf(name)
		if special then return name end
		local tr = Locale.For(self)
		for _, v in ipairs(self.Values) do
			if titleOf(v) == name then
				return tr(type(v) == "table" and v.Label and tostring(v.Label) or name)
			end
		end
		return tr(name)
	end

	local function displayText()
		if multi then
			if #self.Value == 0 then return Locale.T("None") end
			local shown = {}
			for i, v in ipairs(self.Value) do shown[i] = shownOf(v) end
			return table.concat(shown, ", ")
		end
		return self.Value ~= nil and shownOf(tostring(self.Value)) or Locale.T("Select...")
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
		self:_changed()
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
			local shown = type(v) == "table" and v.Label and tostring(v.Label) or name
			if not special then shown = Locale.For(self)(shown) end
			if type(v) == "table" and v.Image then
				local pic = Util.New("ImageLabel", {
					Image = tostring(v.Image), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0),
					Size = UDim2.fromOffset(22, 22), ThemeTag = { BackgroundColor3 = "Element" }, Parent = frame,
				})
				Util.Round(pic)
				x = 36
			elseif type(v) == "table" and typeof(v.Color) == "Color3" then
				local dot = Util.New("Frame", {
					BackgroundColor3 = v.Color, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0),
					Size = UDim2.fromOffset(10, 10), Parent = frame,
				})
				Util.Round(dot)
				x = 30
			elseif type(v) == "table" and v.Icon then
				Icons.Create(v.Icon, { Size = 15, Color = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = frame })
				x = 32
			end
			local label = Util.Label({
				Text = shown, TextSize = 14, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -(x + 30), 1, 0),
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
			optionRows[name] = { Frame = frame, Label = label, Check = check, Search = (shown .. " " .. name):lower() }
		end
		renderRows()
	end

	local function applySearch()
		local q = searchBox and searchBox.Text:lower() or ""
		for _, row in pairs(optionRows) do
			row.Frame.Visible = q == "" or row.Search:find(q, 1, true) ~= nil
		end
	end

	-- Players / Teams lists ------------------------------------------------------
	local function playerValues(leaving)
		local list = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= leaving and (opts.IncludeSelf or p ~= Players.LocalPlayer) then
				table.insert(list, {
					Title = p.Name,
					Label = p.DisplayName ~= p.Name and (p.DisplayName .. " (@" .. p.Name .. ")") or p.Name,
					Image = "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=48&h=48",
				})
			end
		end
		table.sort(list, function(a, b) return a.Label:lower() < b.Label:lower() end)
		return list
	end
	local function teamValues(leaving)
		local list = {}
		for _, t in ipairs(game:GetService("Teams"):GetTeams()) do
			if t ~= leaving then table.insert(list, { Title = t.Name, Color = t.TeamColor.Color }) end
		end
		table.sort(list, function(a, b) return a.Title:lower() < b.Title:lower() end)
		return list
	end
	local function syncSpecial(leaving)
		if self.Destroyed then return end
		local values = special == "Players" and playerValues(leaving) or teamValues(leaving)
		local present = {}
		for _, v in ipairs(values) do present[v.Title] = true end
		local dropped = false
		if multi then
			for i = #self.Value, 1, -1 do
				if not present[self.Value[i]] then table.remove(self.Value, i) dropped = true end
			end
		elseif self.Value ~= nil and not present[self.Value] then
			self.Value = nil
			dropped = true
		end
		self.Values = values
		build()
		applySearch()
		if self.Opened then body.Size = UDim2.new(1, 0, 0, panelHeight()) end
		if dropped then fire() end
	end
	if special == "Players" then
		self.Values = playerValues()
		table.insert(self.Connections, Players.PlayerAdded:Connect(function() syncSpecial() end))
		table.insert(self.Connections, Players.PlayerRemoving:Connect(function(p) syncSpecial(p) end))
	elseif special == "Teams" then
		local Teams = game:GetService("Teams")
		self.Values = teamValues()
		table.insert(self.Connections, Teams.ChildAdded:Connect(function(c) if c:IsA("Team") then syncSpecial() end end))
		table.insert(self.Connections, Teams.ChildRemoved:Connect(function(c) if c:IsA("Team") then syncSpecial(c) end end))
	end

	build()

	-- a new language: the rows and the pill show the new words
	function self:_localize()
		build()
		applySearch()
	end

	if searchBox then
		table.insert(self.Connections, searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			applySearch()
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
		if silent then self:_changed() else fire() end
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
		if special then syncSpecial() return end -- player and team lists refresh themselves
		self.Values = values or {}
		if not keepSelection then
			if multi then self.Value = {} else self.Value = nil end
		end
		build()
		applySearch()
		if self.Opened then body.Size = UDim2.new(1, 0, 0, panelHeight()) end
		self:_changed()
	end
	-- Values = "Players": the selected Player (a list of them for Multi), nil when gone
	function self:GetPlayer()
		if multi then
			local out = {}
			for _, name in ipairs(self.Value) do
				local p = Players:FindFirstChild(name)
				if p and p:IsA("Player") then table.insert(out, p) end
			end
			return out
		end
		local p = self.Value and Players:FindFirstChild(self.Value)
		return (p and p:IsA("Player")) and p or nil
	end
	-- Values = "Teams": the selected Team (a list of them for Multi)
	function self:GetTeam()
		local Teams = game:GetService("Teams")
		if multi then
			local out = {}
			for _, name in ipairs(self.Value) do
				local t = Teams:FindFirstChild(name)
				if t and t:IsA("Team") then table.insert(out, t) end
			end
			return out
		end
		local t = self.Value and Teams:FindFirstChild(self.Value)
		return (t and t:IsA("Team")) and t or nil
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
