-- VertoxUI / Window
-- Window shell: topbar (controls, title, version badge, drag), sidebar
-- (search, collapsible categories, icon-badge tabs, profile card) and content pages.

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Config = require("Core/Config")
local Assets = require("Core/Assets")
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
	-- optional background image (window option or the theme's BackgroundImage)
	local bgImage = Util.New("ImageLabel", {
		Name = "BackgroundImage", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop,
		ImageTransparency = 1, Visible = false, Parent = bg,
	})
	Util.Corner(18, bgImage)
	self.BackgroundImage = bgImage
	self.BackgroundFrame = bg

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

	-- background image: window option first, theme image as fallback
	self._userBackground = opts.Background
	self._userBackgroundTransparency = opts.BackgroundImageTransparency
	self._contentTransparency = opts.ContentTransparency
	local function applyThemeBackground()
		local t = Theme.Current
		if self._userBackground then return end
		if t.BackgroundImage then
			self:SetBackground(t.BackgroundImage, t.BackgroundImageTransparency, true)
		elseif self._themeBackground then
			self:SetBackground(nil, nil, true)
		end
	end
	if opts.Background then
		self:SetBackground(opts.Background, opts.BackgroundImageTransparency)
	else
		applyThemeBackground()
	end
	local themeConn = Theme.OnChanged(applyThemeBackground)
	table.insert(self.Connections, { Disconnect = themeConn.Disconnect })

	-- intro splash, then open animation
	if opts.Intro then
		self:_intro(type(opts.Intro) == "table" and opts.Intro or {}, opts)
	else
		Util.Tween(uiScale, 0.45, { Scale = Util.IsMobile() and 0.82 or 1 }, Enum.EasingStyle.Back)
	end
	return self
end

-- SetBackground(source | nil, imageTransparency?) - any asset source (id, URL, Discord link, workspace file)
function Window:SetBackground(src, transparency, fromTheme)
	local img = self.BackgroundImage
	if not fromTheme then self._userBackground = src end
	self._themeBackground = fromTheme and src ~= nil or nil
	if src == nil or src == "" then
		Util.Tween(img, 0.3, { ImageTransparency = 1 })
		task.delay(0.3, function() if not self._userBackground and not self._themeBackground then img.Visible = false end end)
		Util.Tween(self.Content, 0.3, { BackgroundTransparency = 0 })
		return
	end
	img.Visible = true
	local target = tonumber(transparency) or 0.35
	Assets.Apply(img, src, "Image", function(ok)
		if ok then Util.Tween(img, 0.4, { ImageTransparency = target }) end
	end)
	Util.Tween(self.Content, 0.3, { BackgroundTransparency = self._contentTransparency or 0.18 })
end

function Window:_intro(intro, opts)
	local gui = self.Library.ScreenGui
	self.Main.Visible = false
	local splash = Util.New("CanvasGroup", {
		Name = "VertoxIntro", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(300, 250), GroupTransparency = 1, BackgroundTransparency = 0.02,
		ThemeTag = { BackgroundColor3 = "Background" }, ZIndex = 200, Parent = gui,
	})
	Util.Corner(22, splash)
	Util.Stroke(splash, "Stroke", 0.88)
	local scale = Util.New("UIScale", { Scale = 0.85, Parent = splash })
	local glow = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(170, 170),
		BackgroundTransparency = 0.86, ThemeTag = { BackgroundColor3 = "Accent" }, Parent = splash,
	})
	Util.Round(glow)
	local logo = Util.New("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(104, 104),
		BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Parent = splash,
	})
	local logoSrc = intro.Image or opts.Logo
	if logoSrc then
		Util.Corner(22, logo)
		Assets.Apply(logo, logoSrc)
	else
		logo:Destroy()
		Icons.Create(opts.Icon or "zap", {
			Size = 56, Color = "Accent", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Parent = splash,
		})
	end
	Util.Label({
		Text = tostring(intro.Title or self.Title), TextSize = 22, Weight = Enum.FontWeight.Bold,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.66, 0), Size = UDim2.new(1, -40, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = splash,
	})
	Util.Label({
		Text = tostring(intro.Subtitle or "Loading..."), TextSize = 13, Color = "SubText",
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.66, 28), Size = UDim2.new(1, -40, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = splash,
	})
	local track = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.new(1, -80, 0, 4),
		ThemeTag = { BackgroundColor3 = "Toggle" }, Parent = splash,
	})
	Util.Round(track)
	local fill = Util.New("Frame", { Size = UDim2.fromScale(0, 1), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = track })
	Util.Round(fill)

	local duration = tonumber(intro.Duration) or 2.2
	task.spawn(function()
		Util.Tween(splash, 0.4, { GroupTransparency = 0 })
		Util.Tween(scale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
		Util.Tween(fill, duration, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		task.wait(duration + 0.1)
		Util.Tween(splash, 0.3, { GroupTransparency = 1 })
		Util.Tween(scale, 0.3, { Scale = 1.08 })
		task.wait(0.3)
		splash:Destroy()
		if self.Visible and self.Main.Parent then
			self.Main.Visible = true
			Util.Tween(self.UIScale, 0.45, { Scale = Util.IsMobile() and 0.82 or 1 }, Enum.EasingStyle.Back)
		end
	end)
end

-- Modal dialog inside the window.
-- opts: Title, Content, Icon, Buttons = { { Title, Icon, Variant = "Primary" | "Danger", Callback } }
function Window:Dialog(opts)
	opts = opts or {}
	local overlay = Util.New("TextButton", {
		Name = "Dialog", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 50, Parent = self.Clip,
	})
	Util.Corner(18, overlay)
	local card = Util.New("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 0),
		AutomaticSize = Enum.AutomaticSize.Y, GroupTransparency = 1, ZIndex = 51,
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = overlay,
	})
	Util.Corner(18, card)
	Util.Stroke(card, "Stroke", 0.88)
	local scale = Util.New("UIScale", { Scale = 0.9, Parent = card })
	Util.Padding(card, 20, 20, 18, 20)
	Util.List(card, 12)

	local head = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), ZIndex = 52, Parent = card })
	local x = 0
	if opts.Icon then
		local box = Util.New("Frame", {
			Size = UDim2.fromOffset(36, 36), BackgroundTransparency = 0.82, ZIndex = 52,
			ThemeTag = { BackgroundColor3 = opts.Color or "Accent" }, Parent = head,
		})
		Util.Corner(11, box)
		Icons.Create(opts.Icon, {
			Size = 18, Color = opts.Color or "Accent", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 53, Parent = box,
		})
		x = 48
	end
	Util.Label({
		Text = tostring(opts.Title or "Are you sure?"), TextSize = 18, Weight = Enum.FontWeight.Bold,
		Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x, 1, 0), ZIndex = 52, Parent = head,
	})
	if opts.Content then
		Util.Label({
			Text = tostring(opts.Content), TextSize = 14, Color = "SubText", Weight = Enum.FontWeight.Regular,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 2,
			ZIndex = 52, Parent = card,
		})
	end

	local dialog = { Closed = false }
	function dialog:Close()
		if self.Closed then return end
		self.Closed = true
		Util.Tween(card, 0.18, { GroupTransparency = 1 })
		Util.Tween(scale, 0.18, { Scale = 0.94 })
		Util.Tween(overlay, 0.2, { BackgroundTransparency = 1 })
		task.delay(0.22, function() overlay:Destroy() end)
	end

	local buttons = opts.Buttons or { { Title = "OK", Variant = "Primary" } }
	local row = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 3, ZIndex = 52, Parent = card })
	local n = #buttons
	Util.List(row, 8, Enum.FillDirection.Horizontal)
	for i, b in ipairs(buttons) do
		local bgKey = b.Variant == "Primary" and "Accent" or (b.Variant == "Danger" and "Danger" or "Element")
		local fgKey = b.Variant == "Primary" and "AccentText" or (b.Variant == "Danger" and "Knob" or "Text")
		local btn = Util.New("TextButton", {
			Text = "", AutoButtonColor = false, Size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0), LayoutOrder = i, ZIndex = 52,
			ThemeTag = { BackgroundColor3 = bgKey }, Parent = row,
		})
		Util.Corner(11, btn)
		local c = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 53, Parent = btn })
		Util.List(c, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		if b.Icon then Icons.Create(b.Icon, { Size = 15, Color = fgKey, ZIndex = 54, Parent = c }) end
		Util.Label({
			Text = tostring(b.Title or "OK"), TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = fgKey,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 54, Parent = c,
		})
		btn.MouseButton1Click:Connect(function()
			dialog:Close()
			Util.SafeCall(b.Callback)
		end)
	end

	Util.Tween(overlay, 0.2, { BackgroundTransparency = 0.45 })
	Util.Tween(card, 0.25, { GroupTransparency = 0 })
	Util.Tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	return dialog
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
