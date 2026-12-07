-- VertoxUI / Window
-- Window shell: topbar (controls, title, version badge, drag), sidebar
-- (search, collapsible categories, icon-badge tabs, profile card) and content pages.

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Config = require("Core/Config")
local Container = require("Elements/Container")

local UIS = Util.Services.UserInputService
local Players = Util.Services.Players

local Window = {}
Window.__index = Window

local TOPBAR_H = 50
local SIDEBAR_W = 214

-- Tab ----------------------------------------------------------------------
local Tab = {}
Tab.__index = function(t, k)
	return Tab[k] or Container.Methods[k]
end

function Tab:RegisterElement(el)
	table.insert(self.SearchIndex, el)
end
function Tab:UnregisterElement(el)
	for i, e in ipairs(self.SearchIndex) do
		if e == el then table.remove(self.SearchIndex, i) break end
	end
end
function Tab:Select() self.Window:SelectTab(self) end
function Tab:SetTitle(t)
	self.Title = t
	self.TitleLabel.Text = tostring(t)
end
function Tab:Matches(q)
	if q == "" then return true end
	if self.Title:lower():find(q, 1, true) then return true end
	for _, el in ipairs(self.SearchIndex) do
		if el.Title and tostring(el.Title):lower():find(q, 1, true) then return true end
	end
	return false
end
function Tab:Lock(msg)
	self.Locked = true
	self.TabButton.BackgroundTransparency = 1
	self.TitleLabel.TextTransparency = 0.5
	if msg then self.LockMessage = msg end
end
function Tab:Unlock()
	self.Locked = false
	self.TitleLabel.TextTransparency = 0
end

local function createTab(window, parentList, opts, category)
	opts = opts or {}
	window._tabOrder = window._tabOrder + 1
	local tab = setmetatable({
		Type = "Tab",
		Title = tostring(opts.Title or "Tab"),
		Icon = opts.Icon,
		Window = window,
		Library = window.Library,
		Category = category,
		SearchIndex = {},
		Index = window._tabOrder,
		Locked = opts.Locked == true,
	}, Tab)

	-- sidebar button
	local btn = Util.New("TextButton", {
		Name = tab.Title, Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 40), LayoutOrder = window._tabOrder,
		ThemeTag = { BackgroundColor3 = "Element" }, Parent = parentList,
	})
	Util.Corner(12, btn)
	local stroke = Util.Stroke(btn, "Stroke", 1)
	local x = 12
	if opts.Icon then
		if opts.IconColor then
			local badge = Util.New("Frame", {
				AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(28, 28),
				BackgroundColor3 = typeof(opts.IconColor) == "Color3" and opts.IconColor or Color3.new(1, 1, 1), Parent = btn,
			})
			if type(opts.IconColor) == "string" then Theme.Bind(badge, { BackgroundColor3 = opts.IconColor }) end
			Util.Corner(8, badge)
			Util.New("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200)),
				Parent = badge,
			})
			tab.IconInstance = Icons.Create(opts.Icon, {
				Size = 16, Color = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = badge,
			})
			x = 44
		else
			tab.IconInstance = Icons.Create(opts.Icon, {
				Size = 18, Color = "SubText", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = btn,
			})
			tab.PlainIcon = true
			x = 38
		end
	end
	tab.TitleLabel = Util.Label({
		Text = tab.Title, TextSize = 15, Color = "SubText", Weight = Enum.FontWeight.Medium,
		Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -(x + 8), 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = btn,
	})
	tab.TabButton = btn
	tab.Stroke = stroke

	-- page
	local page = Util.New("ScrollingFrame", {
		Name = tab.Title, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
		ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false,
		ThemeTag = { ScrollBarImageColor3 = "SubText" }, Parent = window.Pages,
	})
	Util.Padding(page, 14, 16, 16, 14)
	Util.List(page, 8)
	tab.Page = page
	tab.Holder = page

	local function renderSel(instant)
		local sel = window.CurrentTab == tab
		local t = instant and 0 or 0.2
		Util.Tween(btn, t, { BackgroundTransparency = sel and 0 or 1 })
		Util.Tween(stroke, t, { Transparency = sel and 0.94 or 1 })
		tab.TitleLabel.TextColor3 = sel and Theme.Get("Text") or Theme.Get("SubText")
		if tab.PlainIcon then Icons.SetColor(tab.IconInstance, sel and "Accent" or "SubText") end
	end
	tab._render = renderSel
	renderSel(true)

	btn.MouseEnter:Connect(function()
		if window.CurrentTab ~= tab then Util.Tween(btn, 0.15, { BackgroundTransparency = 0.6 }) end
	end)
	btn.MouseLeave:Connect(function()
		if window.CurrentTab ~= tab then Util.Tween(btn, 0.15, { BackgroundTransparency = 1 }) end
	end)
	btn.MouseButton1Click:Connect(function()
		if tab.Locked then
			window.Library:Notify({ Title = tab.Title, Content = tab.LockMessage or "This tab is locked.", Type = "Warning", Icon = "lock", Duration = 3 })
			return
		end
		window:SelectTab(tab)
	end)

	table.insert(window.Tabs, tab)
	if not window.CurrentTab and not tab.Locked then window:SelectTab(tab) end
	return tab
end

-- Category -----------------------------------------------------------------
local Category = {}
Category.__index = Category

function Category:Tab(opts)
	local tab = createTab(self.Window, self.List, opts, self)
	table.insert(self.Tabs, tab)
	return tab
end
function Category:Open()
	self.Opened = true
	self.List.Visible = true
	Util.Tween(self.Chevron, 0.2, { Rotation = 180 })
end
function Category:Close()
	self.Opened = false
	self.List.Visible = false
	Util.Tween(self.Chevron, 0.2, { Rotation = 0 })
end

-- Window -------------------------------------------------------------------
function Window.new(library, opts)
	opts = opts or {}
	local self = setmetatable({}, Window)
	self.Library = library
	self.Title = opts.Title or "Vertox Hub"
	self.Tabs = {}
	self.Categories = {}
	self._tabOrder = 0
	self.Connections = {}
	self.Visible = true
	self.Minimized = false
	self.ToggleKey = opts.ToggleKey or Enum.KeyCode.RightShift

	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local size = opts.Size or UDim2.fromOffset(700, 470)
	local w = math.min(size.X.Offset, vp.X - 24)
	local h = math.min(size.Y.Offset, vp.Y - 24)
	self.Size = UDim2.fromOffset(w, h)

	local main = Util.New("Frame", {
		Name = "VertoxWindow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = self.Size,
		BackgroundTransparency = 1,
		Parent = library.ScreenGui,
	})
	self.Main = main
	local uiScale = Util.New("UIScale", { Scale = 0.94, Parent = main })
	self.UIScale = uiScale

	-- soft shadow (sibling below the background so it never tints the window)
	Util.New("ImageLabel", {
		Name = "Shadow", BackgroundTransparency = 1, Image = "rbxassetid://6014261993",
		ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.5, ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(49, 49, 450, 450), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 70, 1, 70), ZIndex = 0, Parent = main,
	})
	local bg = Util.New("Frame", {
		Name = "Background", Size = UDim2.fromScale(1, 1), ZIndex = 1,
		ThemeTag = { BackgroundColor3 = "Background" }, Parent = main,
	})
	Util.Corner(18, bg)
	Util.Stroke(bg, "Stroke", 0.9)

	local clip = Util.New("Frame", {
		Name = "Clip", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 2, Parent = main,
	})
	Util.Corner(18, clip)
	self.Clip = clip

	-- Topbar -----------------------------------------------------------------
	local topbar = Util.New("Frame", {
		Name = "Topbar", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, TOPBAR_H), Parent = clip,
	})
	self.Topbar = topbar
	local dots = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(0, 60, 1, 0), Parent = topbar,
	})
	Util.List(dots, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local function dot(color, glyph, order, fn)
		local d = Util.New("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = color, Size = UDim2.fromOffset(13, 13),
			LayoutOrder = order, Parent = dots,
		})
		Util.Round(d)
		local g = Util.New("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = glyph, TextSize = 10,
			FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold),
			TextColor3 = Color3.fromRGB(80, 20, 20), TextTransparency = 1, Parent = d,
		})
		d.MouseEnter:Connect(function() for _, c in ipairs(dots:GetChildren()) do local l = c:FindFirstChildOfClass("TextLabel") if l then Util.Tween(l, 0.12, { TextTransparency = 0.2 }) end end end)
		d.MouseLeave:Connect(function() for _, c in ipairs(dots:GetChildren()) do local l = c:FindFirstChildOfClass("TextLabel") if l then Util.Tween(l, 0.12, { TextTransparency = 1 }) end end end)
		d.MouseButton1Click:Connect(fn)
		return d, g
	end
	dot(Color3.fromRGB(255, 95, 87), "×", 1, function() self:Close() end)
	dot(Color3.fromRGB(254, 188, 46), "−", 2, function() self:Minimize() end)
	dot(Color3.fromRGB(40, 200, 64), "+", 3, function() self:Maximize() end)

	local titleRow = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(92, 0), Size = UDim2.new(1, -110, 1, 0), Parent = topbar,
	})
	Util.List(titleRow, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	if opts.Icon then
		Icons.Create(opts.Icon, { Size = 20, Color = "Accent", LayoutOrder = 1, Parent = titleRow })
	end
	self.TitleLabel = Util.Label({
		Text = tostring(self.Title), TextSize = 17, Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = titleRow,
	})
	if opts.Author then
		Util.New("Frame", { Size = UDim2.fromOffset(2, 18), LayoutOrder = 3, ThemeTag = { BackgroundColor3 = "Text" }, Parent = titleRow })
		self.AuthorLabel = Util.Label({
			Text = tostring(opts.Author), TextSize = 16, Weight = Enum.FontWeight.Medium, Color = "SubText",
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 4, Parent = titleRow,
		})
	end
	if opts.Version then
		local badge = Util.New("Frame", {
			Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 5,
			ThemeTag = { BackgroundColor3 = "Element" }, Parent = titleRow,
		})
		Util.Round(badge)
		Util.Stroke(badge, "Stroke", 0.92)
		Util.Padding(badge, 0, 11, 0, 9)
		Util.List(badge, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		Icons.Create(opts.VersionIcon or "sparkles", { Size = 14, Color = "Accent", Parent = badge })
		self.VersionLabel = Util.Label({
			Text = tostring(opts.Version or "v1.0"), TextSize = 13, Weight = Enum.FontWeight.Bold,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = badge,
		})
	end

	for _, c in ipairs(Util.MakeDraggable(topbar, main)) do table.insert(self.Connections, c) end

	-- Sidebar ------------------------------------------------------------------
	local sidebar = Util.New("Frame", {
		Name = "Sidebar", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, TOPBAR_H),
		Size = UDim2.new(0, SIDEBAR_W, 1, -TOPBAR_H), Parent = clip,
	})
	self.Sidebar = sidebar

	local search = Util.New("Frame", {
		Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 0, 40),
		ThemeTag = { BackgroundColor3 = "Element" }, Parent = sidebar,
	})
	Util.Corner(12, search)
	Util.Stroke(search, "Stroke", 0.95)
	Icons.Create("search", { Size = 18, Color = "SubText", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Parent = search })
	local searchBox = Util.New("TextBox", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -48, 1, 0), Text = "",
		PlaceholderText = "Search", ClearTextOnFocus = false, FontFace = Util.Font(), TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		ThemeTag = { TextColor3 = "Text", PlaceholderColor3 = "SubText" }, Parent = search,
	})
	self.SearchBox = searchBox

	local profileEnabled = not (type(opts.Profile) == "table" and opts.Profile.Enabled == false) and opts.Profile ~= false
	local bottomInset = profileEnabled and 76 or 8

	local tabScroll = Util.New("ScrollingFrame", {
		Name = "Tabs", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 1, -(50 + bottomInset)), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = sidebar,
	})
	Util.Padding(tabScroll, 2, 10, 8, 10)
	Util.List(tabScroll, 4)
	self.TabList = tabScroll

	if profileEnabled then
		self:_buildProfile(sidebar, type(opts.Profile) == "table" and opts.Profile or {})
	end

	-- Content ------------------------------------------------------------------
	local content = Util.New("Frame", {
		Name = "Content", Position = UDim2.fromOffset(SIDEBAR_W, TOPBAR_H),
		Size = UDim2.new(1, -(SIDEBAR_W + 10), 1, -(TOPBAR_H + 10)), ClipsDescendants = true,
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = clip,
	})
	Util.Corner(14, content)
	self.Content = content
	local pages = Util.New("Frame", { Name = "Pages", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = content })
	self.Pages = pages

	-- Resize grip
	if opts.Resizable ~= false then
		local grip = Util.New("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(18, 18), ZIndex = 10, Parent = main,
		})
		local gl = Util.New("Frame", {
			AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -5, 1, -5), Size = UDim2.fromOffset(8, 8),
			BackgroundTransparency = 1, ZIndex = 10, Parent = grip,
		})
		local gs = Util.Stroke(gl, "SubText", 0.5, 2)
		gs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		Util.New("UICorner", { CornerRadius = UDim.new(0, 3), Parent = gl })
		for _, c in ipairs(Util.MakeResizable(grip, main, Vector2.new(520, 340))) do table.insert(self.Connections, c) end
	end

	-- Floating open button (shown when window is closed)
	local opener = Util.New("TextButton", {
		Name = "VertoxOpen", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X,
		Visible = false, ThemeTag = { BackgroundColor3 = "Background" }, Parent = library.ScreenGui,
	})
	Util.Round(opener)
	Util.Stroke(opener, "Accent", 0.4, 1.5)
	Util.Padding(opener, 0, 16, 0, 12)
	Util.List(opener, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	Icons.Create(opts.Icon or "zap", { Size = 18, Color = "Accent", Parent = opener })
	Util.Label({
		Text = "Open " .. tostring(self.Title), TextSize = 14, Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = opener,
	})
	local openerMoved = false
	for _, c in ipairs(Util.MakeDraggable(opener, opener, function() openerMoved = true end)) do table.insert(self.Connections, c) end
	opener.MouseButton1Down:Connect(function() openerMoved = false end)
	opener.MouseButton1Click:Connect(function()
		if not openerMoved then self:Open() end
	end)
	self.Opener = opener

	-- Search behaviour
	table.insert(self.Connections, searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		self:_filter(searchBox.Text:lower())
	end))

	-- Toggle key
	-- gameProcessed is ignored on purpose: Roblox marks Shift keys as processed (shift lock),
	-- so only a focused TextBox blocks the toggle key.
	table.insert(self.Connections, UIS.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard or input.KeyCode ~= self.ToggleKey then return end
		if UIS:GetFocusedTextBox() then return end
		self:Toggle()
	end))

	-- Config manager
	local cfg = type(opts.Config) == "table" and opts.Config or {}
	self.ConfigManager = Config.new(library, cfg.Folder or opts.Folder or tostring(self.Title):gsub("[^%w%-%_ ]", ""))

	-- open animation
	Util.Tween(uiScale, 0.45, { Scale = Util.IsMobile() and 0.82 or 1 }, Enum.EasingStyle.Back)
	return self
end

function Window:_buildProfile(sidebar, popts)
	local lp = Players and Players.LocalPlayer
	local card = Util.New("Frame", {
		Name = "Profile", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10),
		Size = UDim2.new(1, -20, 0, 58), ThemeTag = { BackgroundColor3 = "Element" }, Parent = sidebar,
	})
	Util.Corner(14, card)
	Util.Stroke(card, "Stroke", 0.95)

	local avatar = Util.New("ImageLabel", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(38, 38),
		Image = lp and ("rbxthumb://type=AvatarHeadShot&id=" .. tostring(lp.UserId) .. "&w=150&h=150") or "",
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = card,
	})
	Util.Round(avatar)
	local statusDot = Util.New("Frame", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 1, 1, 1), Size = UDim2.fromOffset(11, 11),
		ThemeTag = { BackgroundColor3 = popts.StatusColor or "Success" }, ZIndex = 2, Parent = avatar,
	})
	Util.Round(statusDot)
	Util.New("UIStroke", { Thickness = 2, ThemeTag = { Color = "Element" }, Parent = statusDot })

	local anonymous = popts.Anonymous == true
	local display = anonymous and "Anonymous" or (lp and lp.DisplayName or "Player")
	local username = anonymous and "@hidden" or ("@" .. (lp and lp.Name or "player"))

	local texts = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(58, 0), Size = UDim2.new(1, -66, 1, 0), Parent = card,
	})
	Util.List(texts, 1, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	self.ProfileName = Util.Label({
		Text = display, TextSize = 15, Weight = Enum.FontWeight.SemiBold, Size = UDim2.new(1, 0, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = texts,
	})
	local sub = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 2, Parent = texts })
	Util.List(sub, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	Util.Label({
		Text = username, TextSize = 12, Color = "SubText", AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0), Parent = sub,
	})
	self.ProfileStatus = Util.Label({
		Text = tostring(popts.Status or "Online"), TextSize = 12, Weight = Enum.FontWeight.SemiBold,
		Color = popts.StatusColor or "Success", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0),
		LayoutOrder = 2, Parent = sub,
	})
	self.ProfileCard = card
end

function Window:SetStatus(text, colorKey)
	if self.ProfileStatus then
		self.ProfileStatus.Text = tostring(text)
		if colorKey then Theme.Bind(self.ProfileStatus, { TextColor3 = colorKey }) end
	end
end

function Window:_filter(q)
	for _, tab in ipairs(self.Tabs) do
		tab.TabButton.Visible = tab:Matches(q)
	end
	for _, cat in ipairs(self.Categories) do
		local any = false
		for _, tab in ipairs(cat.Tabs) do if tab.TabButton.Visible then any = true end end
		cat.Frame.Visible = q == "" or any
		if q ~= "" then
			cat.List.Visible = true
		else
			cat.List.Visible = cat.Opened
		end
	end
end

function Window:Category(opts)
	opts = opts or {}
	self._tabOrder = self._tabOrder + 1
	local cat = setmetatable({
		Window = self, Title = opts.Title or "Category", Tabs = {}, Opened = opts.Opened ~= false,
	}, Category)
	local frame = Util.New("Frame", {
		Name = "Category", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = self._tabOrder, Parent = self.TabList,
	})
	Util.List(frame, 4)
	local header = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Parent = frame,
	})
	Util.Label({
		Text = tostring(cat.Title), TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = "Placeholder",
		Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -36, 1, 0), Parent = header,
	})
	cat.Chevron = Icons.Create("chevron-down", {
		Size = 15, Color = "Placeholder", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Parent = header,
	})
	cat.Chevron.Rotation = cat.Opened and 180 or 0
	local list = Util.New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2, Visible = cat.Opened, Parent = frame,
	})
	Util.List(list, 4)
	cat.Frame, cat.List = frame, list
	header.MouseButton1Click:Connect(function()
		if cat.Opened then cat:Close() else cat:Open() end
	end)
	table.insert(self.Categories, cat)
	return cat
end
Window.Section = Window.Category

function Window:Tab(opts)
	return createTab(self, self.TabList, opts, nil)
end

function Window:SelectTab(tab)
	if type(tab) == "number" then tab = self.Tabs[tab] end
	if not tab or tab == self.CurrentTab then return end
	local prev = self.CurrentTab
	self.CurrentTab = tab
	if prev then
		prev.Page.Visible = false
		prev._render(false)
	end
	tab._render(false)
	local page = tab.Page
	page.Position = UDim2.fromOffset(0, 14)
	page.Visible = true
	Util.Tween(page, 0.35, { Position = UDim2.fromOffset(0, 0) })
end

function Window:Open()
	self.Visible = true
	self.Main.Visible = true
	self.Opener.Visible = false
	self.UIScale.Scale = (Util.IsMobile() and 0.82 or 1) * 0.94
	Util.Tween(self.UIScale, 0.35, { Scale = Util.IsMobile() and 0.82 or 1 }, Enum.EasingStyle.Back)
end

function Window:Close()
	self.Visible = false
	Util.Tween(self.UIScale, 0.18, { Scale = 0.92 })
	task.delay(0.16, function()
		if not self.Visible then self.Main.Visible = false end
	end)
	self.Opener.Visible = true
	self.Library:Notify({
		Title = tostring(self.Title) .. " hidden",
		Content = "Press " .. self.ToggleKey.Name .. " or use the Open button to restore.",
		Icon = "eye-off", Duration = 4,
	})
end

function Window:Toggle()
	if self.Visible then self:Close() else self:Open() end
end

function Window:Minimize()
	self.Minimized = not self.Minimized
	if self.Minimized then
		self._restoreSize = self.Main.Size
		Util.Tween(self.Main, 0.3, { Size = UDim2.fromOffset(self.Main.AbsoluteSize.X / self.UIScale.Scale, TOPBAR_H) })
	else
		Util.Tween(self.Main, 0.3, { Size = self._restoreSize or self.Size })
	end
end

function Window:Maximize()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
	if self.Minimized then self:Minimize() return end
	if self._maximized then
		self._maximized = false
		Util.Tween(self.Main, 0.3, { Size = self._preMax or self.Size, Position = self._prePos or UDim2.fromScale(0.5, 0.5) })
	else
		self._maximized = true
		self._preMax, self._prePos = self.Main.Size, self.Main.Position
		Util.Tween(self.Main, 0.3, {
			Size = UDim2.fromOffset(math.min(vp.X - 40, 1100), math.min(vp.Y - 40, 720)),
			Position = UDim2.fromScale(0.5, 0.5),
		})
	end
end

function Window:SetTitle(t)
	self.Title = t
	self.TitleLabel.Text = tostring(t)
end
function Window:SetVersion(v) if self.VersionLabel then self.VersionLabel.Text = tostring(v) end end
function Window:SetToggleKey(key)
	if typeof(key) == "EnumItem" then self.ToggleKey = key
	elseif type(key) == "string" and Enum.KeyCode[key] then self.ToggleKey = Enum.KeyCode[key] end
end
function Window:SetTheme(name) return self.Library:SetTheme(name) end
function Window:Notify(o) return self.Library:Notify(o) end

function Window:Destroy()
	Util.Disconnect(self.Connections)
	for _, tab in ipairs(self.Tabs) do
		for _, el in ipairs(tab.SearchIndex) do
			if el.OnDestroy then pcall(el.OnDestroy, el) end
			if el.Connections then Util.Disconnect(el.Connections) end
			if el.ThemeConns then for _, c in ipairs(el.ThemeConns) do c.Disconnect() end end
		end
	end
	self.Opener:Destroy()
	self.Main:Destroy()
	for i, w in ipairs(self.Library.Windows) do
		if w == self then table.remove(self.Library.Windows, i) break end
	end
end

return Window
