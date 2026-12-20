-- VeltroxUI / Window
-- Window shell: topbar (controls, title, version badge, drag), sidebar
-- (search, collapsible categories, icon-badge tabs, profile card) and content pages.

local Util = require("Core/Util")
local Sounds = require("Core/Sounds")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Config = require("Core/Config")
local Assets = require("Core/Assets")
local Container = require("Elements/Container")
local Base = require("Elements/Base")
local Locale = require("Core/Locale")
local HttpService = game:GetService("HttpService")

local UIS = Util.Services.UserInputService
local RunService = Util.Services.RunService
local Players = Util.Services.Players

local Window = {}
Window.__index = Window

local TOPBAR_H = 50
local SIDEBAR_W = 214
local COMPACT_W = 66 -- the sidebar with icons only

-- set at once (time 0) or tween
local function put(inst, t, props)
	if t <= 0 then
		for k, v in pairs(props) do inst[k] = v end
	else
		Util.Tween(inst, t, props)
	end
end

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
	self.TitleLabel.Text = Locale.For(self)(t)
end
-- search finds the words the player sees (in their language) and the original ones
local function shows(obj, q)
	if obj.Title and tostring(obj.Title):lower():find(q, 1, true) then return true end
	local label = obj.TitleLabel
	return typeof(label) == "Instance" and label.Text:lower():find(q, 1, true) ~= nil
end
function Tab:Matches(q)
	if q == "" then return true end
	if shows(self, q) then return true end
	for _, el in ipairs(self.SearchIndex) do
		if shows(el, q) then return true end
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
		Text = Locale.U(tab.Title), TextSize = 15, Color = "SubText", Weight = Enum.FontWeight.Medium,
		Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -(x + 8), 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = btn,
	})
	tab.TabButton = btn
	tab.Stroke = stroke
	Locale.Track(tab)

	-- compact sidebar: only the icon (or the first letter), centred; the name shows on hover
	local iconHolder = tab.IconInstance and (opts.IconColor and tab.IconInstance.Parent or tab.IconInstance) or nil
	local iconX = iconHolder and iconHolder.Position.X.Offset or 0
	local letter
	function tab._compact(on)
		tab.TitleLabel.Visible = not on
		if iconHolder then
			local w = iconHolder.Size.X.Offset
			if w <= 0 then w = 18 end
			iconHolder.Position = UDim2.new(0, on and math.floor((COMPACT_W - 20 - w) / 2) or iconX, 0.5, 0)
		elseif on and not letter then
			local title = tostring(tab.Title)
			local ok, stop = pcall(utf8.offset, title, 2)
			letter = Util.Label({
				Text = title:sub(1, ok and stop and stop - 1 or 1):upper(), TextSize = 16,
				Weight = Enum.FontWeight.Bold, Color = "SubText", Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center, Parent = btn,
			})
		end
		if letter then letter.Visible = on end
	end
	Base.AttachTooltip(window.Library.ScreenGui, btn, function()
		return window.Compact and tab.TitleLabel.Text or nil
	end, window.Connections)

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
			window.Library:Notify({ Title = tab.TitleLabel.Text, Content = tab.LockMessage or Locale.T("This tab is locked."), Type = "Warning", Icon = "lock", Duration = 3 })
			return
		end
		if window.CurrentTab ~= tab then Sounds.PlayUI("Tab") end
		window:SelectTab(tab)
	end)

	table.insert(window.Tabs, tab)
	if window.Compact then tab._compact(true) end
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
-- compact sidebar: the heading becomes a thin line and every tab shows
function Category:_compact(on)
	self.Header.Size = UDim2.new(1, 0, 0, on and 11 or 32)
	self.Label.Visible = not on
	self.Chevron.Visible = not on
	self.Line.Visible = on
	self.List.Visible = on or self.Opened
end

-- Window -------------------------------------------------------------------
function Window.new(library, opts)
	opts = opts or {}
	local self = setmetatable({}, Window)
	self.Library = library
	self.Title = opts.Title or "Veltrox Hub"
	self.Icon = opts.Icon
	self.Tabs = {}
	self.Categories = {}
	self._tabOrder = 0
	self.Connections = {}
	self.Visible = true
	self.Minimized = false
	self.ToggleKey = opts.ToggleKey or Enum.KeyCode.RightShift
	self.SidebarWidth = math.clamp(tonumber(opts.SidebarWidth) or SIDEBAR_W, 150, 340)
	self.Compact = false
	self.Snapping = opts.Snapping ~= false
	self.UnlockMouse = opts.UnlockMouse ~= false
	self.GlobalSearch = opts.GlobalSearch ~= false

	local size = opts.Size or UDim2.fromOffset(700, 470)
	self.Size = UDim2.fromOffset(math.max(size.X.Offset, 420), math.max(size.Y.Offset, 300))
	self.ScaleMultiplier = tonumber(opts.Scale) or 1

	local main = Util.New("Frame", {
		Name = "VeltroxWindow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = self.Size,
		BackgroundTransparency = 1,
		Parent = library.ScreenGui,
	})
	self.Main = main
	local uiScale = Util.New("UIScale", { Scale = 0.94, Parent = main })
	self.UIScale = uiScale

	local bg = Util.New("Frame", {
		Name = "Background", Size = UDim2.fromScale(1, 1), ZIndex = 1,
		ThemeTag = { BackgroundColor3 = "Background" }, Parent = main,
	})
	-- soft shadow: Roblox's own where the client has it (it follows the rounded corners and the
	-- minimized bar), else a picture below the background so it never tints the window
	self.Shadow = Util.NativeShadow(bg, { Transparency = 0.42, Blur = 32, Y = 12 })
	if not self.Shadow then
		self.Shadow = Util.New("ImageLabel", {
			Name = "Shadow", BackgroundTransparency = 1, Image = "rbxassetid://6014261993",
			ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.5, ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(49, 49, 450, 450), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 70, 1, 70), ZIndex = 0, Parent = main,
		})
	end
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
		BackgroundTransparency = 1, Position = UDim2.fromOffset(92, 0), Size = UDim2.new(1, -140, 1, 0), Parent = topbar,
	})
	Util.List(titleRow, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	self.TitleRow = titleRow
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

	-- let go near a screen edge or the middle: it snaps there
	for _, c in ipairs(Util.MakeDraggable(topbar, main, nil, function()
		task.delay(0.1, function() self:_snap() end)
	end)) do table.insert(self.Connections, c) end

	-- the button that folds the sidebar to icons (and back)
	if opts.CompactButton ~= false then
		local fold = Util.New("TextButton", {
			Name = "Compact", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 1,
			ThemeTag = { BackgroundColor3 = "Element" }, Parent = topbar,
		})
		Util.Corner(9, fold)
		self.CompactIcon = Icons.Create("chevrons-left", {
			Size = 17, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = fold,
		})
		fold.MouseEnter:Connect(function() Util.Tween(fold, 0.12, { BackgroundTransparency = 0 }) end)
		fold.MouseLeave:Connect(function() Util.Tween(fold, 0.15, { BackgroundTransparency = 1 }) end)
		fold.MouseButton1Click:Connect(function()
			Sounds.PlayUI("Click")
			self:SetCompact(not self.Compact)
		end)
		self.CompactButton = fold
	end

	-- Sidebar ------------------------------------------------------------------
	local sidebar = Util.New("Frame", {
		Name = "Sidebar", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, TOPBAR_H),
		Size = UDim2.new(0, self.SidebarWidth, 1, -TOPBAR_H), ClipsDescendants = true, Parent = clip,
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
		BackgroundTransparency = 1, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -70, 1, 0), Text = "",
		ClearTextOnFocus = false, FontFace = Util.Font(), TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		ThemeTag = { TextColor3 = "Text", PlaceholderColor3 = "SubText" }, Parent = search,
	})
	self.SearchBox = searchBox
	self.SearchFrame = search
	-- x clears the search
	local clear = Util.New("TextButton", {
		Name = "Clear", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(24, 24), Visible = false, Parent = search,
	})
	Icons.Create("x", { Size = 15, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = clear })
	clear.MouseButton1Click:Connect(function() searchBox.Text = "" end)
	self.SearchClear = clear
	-- compact: the search box is a button that opens the sidebar and starts a search
	local searchHit = Util.New("TextButton", {
		Name = "Open", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		Visible = false, ZIndex = 3, Parent = search,
	})
	searchHit.MouseButton1Click:Connect(function()
		self:SetCompact(false)
		task.delay(0.05, function() searchBox:CaptureFocus() end)
	end)
	self.SearchHit = searchHit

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
		Name = "Content", Position = UDim2.fromOffset(self.SidebarWidth, TOPBAR_H),
		Size = UDim2.new(1, -(self.SidebarWidth + 10), 1, -(TOPBAR_H + 10)), ClipsDescendants = true,
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = clip,
	})
	Util.Corner(14, content)
	self.Content = content
	local pages = Util.New("Frame", { Name = "Pages", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = content })
	self.Pages = pages

	-- drag the line between the sidebar and the page to make the sidebar wider or narrower;
	-- dragged far enough left it folds to icons
	if opts.SidebarResize ~= false then
		local grip = Util.New("TextButton", {
			Name = "SidebarGrip", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Position = UDim2.fromOffset(self.SidebarWidth - 5, TOPBAR_H), Size = UDim2.new(0, 10, 1, -(TOPBAR_H + 10)),
			ZIndex = 6, Parent = clip,
		})
		local line = Util.New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 2, 0.3, 0),
			BackgroundTransparency = 1, ZIndex = 6, ThemeTag = { BackgroundColor3 = "Accent" }, Parent = grip,
		})
		Util.Round(line)
		local dragging, startX, startW = false, 0, 0
		grip.MouseEnter:Connect(function() Util.Tween(line, 0.15, { BackgroundTransparency = 0.35 }) end)
		grip.MouseLeave:Connect(function() if not dragging then Util.Tween(line, 0.2, { BackgroundTransparency = 1 }) end end)
		table.insert(self.Connections, grip.InputBegan:Connect(function(input)
			if not Util.IsClick(input) then return end
			dragging, startX, startW = true, input.Position.X, self:_sidebarW()
			local c
			c = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					c:Disconnect()
					Util.Tween(line, 0.2, { BackgroundTransparency = 1 })
					self:_saveSidebar()
				end
			end)
		end))
		table.insert(self.Connections, UIS.InputChanged:Connect(function(input)
			if not dragging or not Util.IsMove(input) then return end
			local scale = math.max(self.UIScale.Scale, 0.1)
			local w = startW + (input.Position.X - startX) / scale
			if w < 118 then
				if not self.Compact then self:SetCompact(true, false, true) end
			else
				local most = math.clamp(self.Main.AbsoluteSize.X / scale - 320, 150, 340)
				self.SidebarWidth = math.clamp(w, 150, most)
				if self.Compact then self:SetCompact(false, true, true) else self:_layoutSidebar(true) end
			end
		end))
		self.SidebarGrip = grip
	end

	-- Resize grip: two short diagonal lines tucked inside the rounded corner, faint until hovered
	if opts.Resizable ~= false then
		local grip = Util.New("TextButton", {
			Name = "ResizeGrip", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(24, 24), ZIndex = 10, Parent = main,
		})
		local lines = {}
		-- distance of each line's centre from the corner along the diagonal, and its length
		for i, l in ipairs({ { 8.5, 5 }, { 12.5, 11 } }) do
			local line = Util.New("Frame", {
				Name = "Line" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -l[1], 1, -l[1]),
				Size = UDim2.fromOffset(l[2], 2), Rotation = -45, BackgroundTransparency = 0.6, BorderSizePixel = 0,
				ZIndex = 10, ThemeTag = { BackgroundColor3 = "SubText" }, Parent = grip,
			})
			Util.Round(line)
			table.insert(lines, line)
		end
		local function shade(alpha)
			for _, line in ipairs(lines) do Util.Tween(line, 0.15, { BackgroundTransparency = alpha }) end
		end
		grip.MouseEnter:Connect(function() shade(0.1) end)
		grip.MouseLeave:Connect(function() shade(0.6) end)
		self.ResizeGrip = grip
		for _, c in ipairs(Util.MakeResizable(grip, main, Vector2.new(520, 340))) do table.insert(self.Connections, c) end
	end

	-- Floating open button (shown when window is closed)
	local opener = Util.New("TextButton", {
		Name = "VeltroxOpen", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X,
		Visible = false, ThemeTag = { BackgroundColor3 = "Background" }, Parent = library.ScreenGui,
	})
	Util.Round(opener)
	Util.Stroke(opener, "Accent", 0.4, 1.5)
	Util.Padding(opener, 0, 16, 0, 12)
	Util.List(opener, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	Icons.Create(opts.Icon or "zap", { Size = 18, Color = "Accent", Parent = opener })
	local openLabel = Util.Label({
		TextSize = 14, Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = opener,
	})
	Locale.Bind(openLabel, "Text", "Open %s", Locale.U(self.Title))
	local openerMoved = false
	Locale.Bind(searchBox, "PlaceholderText", "Search")
	for _, c in ipairs(Util.MakeDraggable(opener, opener, function(pos)
		openerMoved = true
		self:_savePosition("Open", pos)
	end)) do table.insert(self.Connections, c) end
	opener.MouseButton1Down:Connect(function() openerMoved = false end)
	opener.MouseButton1Click:Connect(function()
		if not openerMoved then self:Open() end
	end)
	self.Opener = opener

	-- Search behaviour: the tabs that match stay in the sidebar, and the page lists every setting
	-- that matches (click one, or press Enter for the first, to jump to it)
	table.insert(self.Connections, searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local q = searchBox.Text:lower()
		clear.Visible = q ~= "" and not self.Compact
		self:_filter(q)
		if self.GlobalSearch then self:_showResults(q) end
	end))
	table.insert(self.Connections, searchBox.FocusLost:Connect(function(enter)
		if enter and self._firstResult then self:Reveal(self._firstResult) end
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
	self:_restorePosition("Open", opener)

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

	if opts.Transparency then self:SetTransparency(opts.Transparency) end
	-- Christmas decorations: on by default in season (Seasonal.Default), Decorations = false turns them off
	self:SetDecorations(opts.Decorations)

	-- intro splash, then open animation
	if opts.Intro then
		self:_intro(type(opts.Intro) == "table" and opts.Intro or {}, opts)
	else
		Util.Tween(uiScale, 0.45, { Scale = self:_fitScale() }, Enum.EasingStyle.Back)
	end

	-- keep the window inside the screen on phones, tablets and when the game window is resized
	local function watchViewport()
		local cam = workspace.CurrentCamera
		if not cam then return end
		table.insert(self.Connections, cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if self.Visible and self.Main.Visible then
				Util.Tween(self.UIScale, 0.2, { Scale = self:_fitScale() })
			end
		end))
	end
	watchViewport()
	table.insert(self.Connections, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchViewport))
	-- KeybindList = true (or its options): the list of bound keys on screen from the start
	if opts.KeybindList then self:KeybindList(type(opts.KeybindList) == "table" and opts.KeybindList or nil) end

	-- the sidebar as the player left it (width, folded), else Compact = true folds it from the start
	local saved = self:_loadSpot("Sidebar")
	if type(saved) == "table" and tonumber(saved[1]) then
		self.SidebarWidth = math.clamp(tonumber(saved[1]), 150, 340)
		self:_layoutSidebar(true)
		if saved[2] == 1 then self:SetCompact(true, true, true) end
	elseif opts.Compact then
		self:SetCompact(true, true, true)
	end

	self:_watchMouse()
	return self
end

-- First-person games and shift lock keep the mouse locked in the middle of the screen, so the window
-- can't be clicked. While it is open the mouse is free (UnlockMouse = false leaves it to the game).
-- Only a mouse locked in the middle is freed: holding the right button to turn the camera still works.
function Window:_watchMouse()
	local name = "VeltroxMouse" .. tostring(math.random(1, 1e9))
	local modal = Util.New("TextButton", {
		Name = "MouseUnlock", Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), Parent = self.Main,
	})
	local shown = false -- we turned the game's hidden mouse icon on
	local function step()
		local want = self.UnlockMouse and self.Visible and self.Main.Visible and self.Main.Parent ~= nil
		modal.Modal = want and true or false
		if want then
			if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then UIS.MouseBehavior = Enum.MouseBehavior.Default end
			if not UIS.MouseIconEnabled then
				UIS.MouseIconEnabled = true
				shown = true
			end
		elseif shown then
			shown = false
			UIS.MouseIconEnabled = false
		end
	end
	local ok = pcall(function()
		RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, step)
	end)
	if not ok then
		local c = RunService.RenderStepped:Connect(step)
		table.insert(self.Connections, c)
	end
	table.insert(self.Connections, { Disconnect = function()
		pcall(function() RunService:UnbindFromRenderStep(name) end)
		if shown then pcall(function() UIS.MouseIconEnabled = false end) end
	end })
end

function Window:SetUnlockMouse(on)
	self.UnlockMouse = on and true or false
end

-- Sidebar --------------------------------------------------------------------
function Window:_sidebarW()
	return self.Compact and COMPACT_W or self.SidebarWidth
end

function Window:_layoutSidebar(instant)
	local w = self:_sidebarW()
	local t = instant and 0 or 0.22
	local sb, cs = self.Sidebar.Size, self.Content.Size
	put(self.Sidebar, t, { Size = UDim2.new(0, w, sb.Y.Scale, sb.Y.Offset) })
	put(self.Content, t, { Position = UDim2.fromOffset(w, TOPBAR_H), Size = UDim2.new(1, -(w + 10), cs.Y.Scale, cs.Y.Offset) })
	if self.SidebarGrip then put(self.SidebarGrip, t, { Position = UDim2.fromOffset(w - 5, TOPBAR_H) }) end
end

function Window:_saveSidebar()
	self:_saveSpot("Sidebar", { math.floor(self.SidebarWidth + 0.5), self.Compact and 1 or 0 })
end

-- SetCompact(true): the sidebar shows only the tab icons (their names on hover); false: back to full
function Window:SetCompact(on, instant, nosave)
	on = on and true or false
	self.Compact = on
	for _, tab in ipairs(self.Tabs) do if tab._compact then tab._compact(on) end end
	for _, cat in ipairs(self.Categories) do cat:_compact(on) end
	self.SearchBox.Visible = not on
	self.SearchHit.Visible = on
	self.SearchClear.Visible = not on and self.SearchBox.Text ~= ""
	if on and self.SearchBox.Text ~= "" then self.SearchBox.Text = "" end
	if self.ProfileTexts then
		self.ProfileTexts.Visible = not on
		self.ProfileAvatar.Position = UDim2.new(0, on and 4 or 10, 0.5, 0)
	end
	if self.CompactIcon then Util.Tween(self.CompactIcon, instant and 0 or 0.25, { Rotation = on and 180 or 0 }) end
	self:_layoutSidebar(instant)
	if not nosave then self:_saveSidebar() end
end

function Window:IsCompact() return self.Compact end

-- SetSidebarWidth(150 - 340): the sidebar's width when it isn't folded
function Window:SetSidebarWidth(w)
	self.SidebarWidth = math.clamp(tonumber(w) or SIDEBAR_W, 150, 340)
	self:_layoutSidebar()
	self:_saveSidebar()
end
function Window:GetSidebarWidth() return self:_sidebarW() end

-- Snapping -------------------------------------------------------------------
-- let go of the window near a screen edge: it lines up with that edge; near the middle: it centres
function Window:_snap()
	if not self.Snapping or self._maximized or not self.Main.Parent then return end
	local gui = self.Library.ScreenGui
	local gp, gs = gui.AbsolutePosition, gui.AbsoluteSize
	local p, size = self.Main.AbsolutePosition - gp, self.Main.AbsoluteSize
	local inset = 0
	pcall(function() inset = Util.Services.GuiService:GetGuiInset().Y end)
	local margin, near = 10, tonumber(self.SnapDistance) or 26
	local function axis(pos, len, room, low)
		if len > room - low - margin * 2 then return 0 end
		if pos < low + margin + near then return low + margin - pos end
		if pos + len > room - margin - near then return room - margin - (pos + len) end
		local mid = pos + len / 2 - (low + room) / 2
		if math.abs(mid) < near then return -mid end
		return 0
	end
	local dx = axis(p.X, size.X, gs.X, 0)
	local dy = axis(p.Y, size.Y, gs.Y, inset)
	if dx == 0 and dy == 0 then return end
	local pos = self.Main.Position
	Util.Tween(self.Main, 0.28, { Position = UDim2.new(pos.X.Scale, pos.X.Offset + dx, pos.Y.Scale, pos.Y.Offset + dy) }, Enum.EasingStyle.Quart)
end

function Window:SetSnapping(on) self.Snapping = on and true or false end

-- Screen buttons and labels (Window/Screen.lua) --------------------------------
function Window:ScreenButton(opts) return require("Window/Screen").Button(self, opts) end
function Window:ScreenLabel(opts) return require("Window/Screen").Label(self, opts) end

-- SetBackground(source | nil, imageTransparency?) - any asset source (id, URL, Discord link, workspace file)
function Window:SetBackground(src, transparency, fromTheme)
	local img = self.BackgroundImage
	if not fromTheme then self._userBackground = src end
	self._themeBackground = fromTheme and src ~= nil or nil
	if src == nil or src == "" then
		self._backgroundSource, self._backgroundLoaded = nil, false
		Util.Tween(img, 0.3, { ImageTransparency = 1 })
		task.delay(0.3, function()
			if not self._userBackground and not self._themeBackground then
				img.Visible = false
				Assets.Stop(img) -- stop GIF playback, free its frames
			end
		end)
		self._backgroundActive = false
		Util.Tween(self.Content, 0.3, { BackgroundTransparency = self:_contentAlpha() })
		return
	end
	img.Visible = true
	local target = tonumber(transparency) or 0.35
	self._backgroundTransparency = target
	if self._backgroundSource == src and self._backgroundLoaded then
		Util.Tween(img, 0.25, { ImageTransparency = target })
	else
		self._backgroundSource, self._backgroundLoaded = src, false
		Assets.Apply(img, src, "Image", function(ok)
			if ok and self._backgroundSource == src then
				self._backgroundLoaded = true
				Util.Tween(img, 0.4, { ImageTransparency = self._backgroundTransparency or target })
			end
		end)
	end
	self._backgroundActive = true
	Util.Tween(self.Content, 0.3, { BackgroundTransparency = self:_contentAlpha() })
end

-- content panel transparency: lets a background image show through, combined with the window transparency
function Window:_contentAlpha()
	local base = self._backgroundActive and (self._contentTransparency or 0.18) or 0
	local v = self.Transparency or 0
	return 1 - (1 - base) * (1 - v)
end

-- SetTransparency(0 - 0.9): 0 = solid window, higher = the game shows through the window panels
function Window:SetTransparency(v)
	v = math.clamp(tonumber(v) or 0, 0, 0.9)
	self.Transparency = v
	Util.Tween(self.BackgroundFrame, 0.2, { BackgroundTransparency = v })
	Util.Tween(self.Content, 0.2, { BackgroundTransparency = self:_contentAlpha() })
end

-- Change only the background image transparency (no reload)
function Window:SetBackgroundTransparency(v)
	self._backgroundTransparency = tonumber(v) or 0.35
	if self.BackgroundImage.Visible and self._backgroundLoaded then
		Util.Tween(self.BackgroundImage, 0.2, { ImageTransparency = self._backgroundTransparency })
	end
end

-- Loading screen shown before the window opens.
-- intro: { Title, Subtitle, Steps = { "Loading assets", ... }, Duration, Image, Blur = true }
function Window:_intro(intro, opts)
	local gui = self.Library.ScreenGui
	self.Main.Visible = false
	self._introRunning = true
	local alive = true
	local root = Util.New("Frame", {
		Name = "VeltroxIntro", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		ThemeTag = { BackgroundColor3 = "Overlay" }, ZIndex = 200, Parent = gui,
	})
	local blur = nil
	if intro.Blur ~= false then
		pcall(function()
			blur = Instance.new("BlurEffect")
			blur.Name = "VeltroxIntroBlur"
			blur.Size = 0
			blur.Parent = workspace.CurrentCamera
		end)
	end
	local function cleanup()
		alive = false
		self._introRunning = false
		if blur then blur:Destroy() blur = nil end
		if root.Parent then root:Destroy() end
	end
	table.insert(self.Connections, { Disconnect = cleanup })

	local group = Util.New("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 330),
		BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 201, Parent = root,
	})
	local scale = Util.New("UIScale", { Scale = 0.9, Parent = group })
	local LOGO_Y = 100

	local glow = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, LOGO_Y), Size = UDim2.fromOffset(170, 170),
		BackgroundTransparency = 0.88, ThemeTag = { BackgroundColor3 = "Accent" }, Parent = group,
	})
	Util.Round(glow)
	local glowScale = Util.New("UIScale", { Parent = glow })
	local track = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, LOGO_Y), Size = UDim2.fromOffset(136, 136),
		BackgroundTransparency = 1, Parent = group,
	})
	Util.Round(track)
	Util.Stroke(track, "Stroke", 0.9, 3)
	local ring = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, LOGO_Y), Size = UDim2.fromOffset(136, 136),
		BackgroundTransparency = 1, Parent = group,
	})
	Util.Round(ring)
	local ringStroke = Util.Stroke(ring, "Accent", 0, 3)
	local ringGradient = Util.New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.15),
			NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = ringStroke,
	})

	local logoSrc = intro.Image or opts.Logo
	if logoSrc then
		local logo = Util.New("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, LOGO_Y), Size = UDim2.fromOffset(96, 96),
			BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, Parent = group,
		})
		Util.Corner(26, logo)
		Assets.Apply(logo, logoSrc)
	else
		local holder = Util.New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, LOGO_Y), Size = UDim2.fromOffset(96, 96),
			ThemeTag = { BackgroundColor3 = "Element" }, Parent = group,
		})
		Util.Corner(26, holder)
		Icons.Create(opts.Icon or "zap", {
			Size = 46, Color = "Accent", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = holder,
		})
	end

	-- holidays: the season's picture on the logo (a Santa hat, a pumpkin...) and snow behind the splash
	local festive = self:GetDecorations()
	if festive then
		local Seasonal = require("Core/Seasonal")
		Seasonal.Safe(function()
			if festive.Hat then
				local c = Seasonal.Corners[festive.Left or "santa-hat"] or Seasonal.Corners["santa-hat"]
				Seasonal.Picture(festive.Left or "santa-hat", {
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -42, 0, LOGO_Y - 46), Size = UDim2.fromOffset(c.Size, c.Size),
					Rotation = c.Tilt + 2, ZIndex = 5, Parent = group,
				})
			end
			if festive.Snow then Seasonal.Snowfall(root, 46, 1, festive.Falling) end
		end)
	end

	Util.Label({
		Text = tostring(intro.Title or self.Title), TextSize = 26, Weight = Enum.FontWeight.Bold,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 190), Size = UDim2.new(1, -20, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = group,
	})
	local steps = intro.Steps
	if type(steps) ~= "table" or #steps == 0 then
		steps = { intro.Subtitle or Locale.T("Preparing interface"), Locale.T("Loading assets"), Locale.T("Applying theme"), Locale.T("Almost ready") }
	end
	local status = Util.Label({
		Text = tostring(steps[1]), TextSize = 14, Color = "SubText",
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 224), Size = UDim2.new(1, -20, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = group,
	})
	local bar = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 264), Size = UDim2.fromOffset(230, 5),
		ThemeTag = { BackgroundColor3 = "Toggle" }, Parent = group,
	})
	Util.Round(bar)
	local fill = Util.New("Frame", { Size = UDim2.fromScale(0, 1), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = bar })
	Util.Round(fill)
	Util.New("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) }),
		Parent = fill,
	})
	local percent = Util.Label({
		Text = "0%", TextSize = 12, Color = "SubText", Weight = Enum.FontWeight.SemiBold,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 278), Size = UDim2.fromOffset(80, 16),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = group,
	})

	local duration = math.max(tonumber(intro.Duration) or 2.4, 0.6)
	local fitScale = self:_fitScale()
	Util.Tween(root, 0.35, { BackgroundTransparency = 0.35 })
	Util.Tween(group, 0.4, { GroupTransparency = 0 })
	Util.Tween(scale, 0.5, { Scale = math.min(fitScale + 0.1, 1) }, Enum.EasingStyle.Back)
	if blur then Util.Tween(blur, 0.4, { Size = 14 }) end

	task.spawn(function()
		local start = os.clock()
		local stepIndex = 1
		while alive do
			local t = os.clock() - start
			local p = math.clamp(t / duration, 0, 1)
			local eased = 1 - (1 - p) ^ 3
			fill.Size = UDim2.fromScale(eased, 1)
			percent.Text = math.floor(eased * 100 + 0.5) .. "%"
			ringGradient.Rotation = (t * 300) % 360
			glowScale.Scale = 1 + math.sin(t * 3) * 0.05
			local want = math.min(#steps, math.floor(eased * #steps) + 1)
			if want ~= stepIndex then
				stepIndex = want
				status.TextTransparency = 1
				status.Text = tostring(steps[stepIndex])
				Util.Tween(status, 0.25, { TextTransparency = 0 })
			end
			if p >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		if not alive then return end
		task.wait(0.15)
		Util.Tween(group, 0.3, { GroupTransparency = 1 })
		Util.Tween(scale, 0.3, { Scale = math.min(fitScale + 0.18, 1.1) })
		Util.Tween(root, 0.35, { BackgroundTransparency = 1 })
		if blur then Util.Tween(blur, 0.35, { Size = 0 }) end
		self._introRunning = false
		if self.Visible and self.Main.Parent then
			-- read the scale now: saved settings (SetScale) may have changed it during the splash
			local fit = self:_fitScale()
			self.Main.Visible = true
			self.UIScale.Scale = fit * 0.9
			Util.Tween(self.UIScale, 0.45, { Scale = fit }, Enum.EasingStyle.Back)
		end
		task.wait(0.36)
		cleanup()
	end)
end

-- button colours in a dialog: background, text (nil background = see-through), outline
local DIALOG_STYLES = {
	Primary = { "Accent", "AccentText" }, Danger = { "Danger", "Knob" }, Success = { "Success", "Background" },
	Warning = { "Warning", "Background" }, Ghost = { nil, "Accent" }, Outline = { nil, "Text", true },
	Default = { "Element", "Text" }, Secondary = { "Element", "Text" },
}

-- Modal dialog inside the window.
-- opts: Title, Content, Icon, Color, OutsideClick (a click beside it closes it),
--       Buttons = { { Title, Icon, Variant = "Primary" | "Danger" | "Success" | "Warning" | "Ghost" | "Outline",
--                     Wait = seconds (can't be pressed until then, a bar fills meanwhile), Callback } }
function Window:Dialog(opts)
	opts = opts or {}
	local overlay = Util.New("TextButton", {
		Name = "Dialog", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 50, Parent = self.Clip,
	})
	Util.Corner(18, overlay)
	local card = Util.New("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 0),
		AutomaticSize = Enum.AutomaticSize.Y, GroupTransparency = 1, ZIndex = 51, Active = true,
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = overlay,
	})
	Util.Corner(18, card)
	Util.Stroke(card, "Stroke", 0.88)
	Util.NativeShadow(card, { Transparency = 0.5, Blur = 28, Y = 10 })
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
		Text = opts.Title and tostring(opts.Title) or Locale.T("Are you sure?"), TextSize = 18, Weight = Enum.FontWeight.Bold,
		Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x, 1, 0), ZIndex = 52, Parent = head,
	})
	if opts.Content then
		Util.Label({
			Text = tostring(opts.Content), TextSize = 14, Color = "SubText", Weight = Enum.FontWeight.Regular,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 2,
			ZIndex = 52, Parent = card,
		})
	end

	local dialog = { Closed = false, Frame = card }
	if opts.OutsideClick then
		overlay.MouseButton1Click:Connect(function() dialog:Close() end)
	end
	function dialog:Close()
		if self.Closed then return end
		self.Closed = true
		overlay.Name = "ClosingDialog" -- what looks for the open dialog doesn't find this one
		Util.Tween(card, 0.18, { GroupTransparency = 1 })
		Util.Tween(scale, 0.18, { Scale = 0.94 })
		Util.Tween(overlay, 0.2, { BackgroundTransparency = 1 })
		task.delay(0.22, function() overlay:Destroy() end)
	end

	local buttons = opts.Buttons or { { Title = "OK", Variant = "Primary" } }
	local row = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 3, ZIndex = 52, Parent = card })
	local n = #buttons
	Util.List(row, 8, Enum.FillDirection.Horizontal)
	dialog.Buttons = {}
	for i, b in ipairs(buttons) do
		local style = DIALOG_STYLES[b.Variant or "Default"] or DIALOG_STYLES.Default
		local bgKey, fgKey = style[1], style[2]
		local btn = Util.New("TextButton", {
			Text = "", AutoButtonColor = false, Size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0), LayoutOrder = i, ZIndex = 52,
			BackgroundTransparency = bgKey and 0 or 1, ThemeTag = { BackgroundColor3 = bgKey or "Element" }, Parent = row,
		})
		Util.Corner(11, btn)
		if style[3] then Util.Stroke(btn, "Stroke", 0.55, 1) end
		local c = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 54, Parent = btn })
		Util.List(c, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		if b.Icon then Icons.Create(b.Icon, { Size = 15, Color = fgKey, ZIndex = 55, Parent = c }) end
		local title = b.Title and tostring(b.Title) or Locale.T("OK")
		local label = Util.Label({
			Text = title, TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = fgKey,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 55, Parent = c,
		})
		local wait = tonumber(b.Wait) or 0
		local ready = wait <= 0
		if not ready then
			-- a bar fills the button while it waits, with the seconds left after its name
			local fill = Util.New("Frame", {
				Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0.78, BackgroundColor3 = Color3.new(1, 1, 1),
				ZIndex = 53, Parent = btn,
			})
			Util.Corner(11, fill)
			label.TextTransparency = 0.45
			Util.Tween(fill, wait, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Linear)
			task.spawn(function()
				local start = os.clock()
				while not dialog.Closed do
					local left = wait - (os.clock() - start)
					if left <= 0 then break end
					label.Text = string.format("%s (%d)", title, math.ceil(left))
					task.wait(0.1)
				end
				ready = true
				label.Text = title
				Util.Tween(label, 0.2, { TextTransparency = 0 })
				Util.Tween(fill, 0.25, { BackgroundTransparency = 1 })
			end)
		end
		btn.MouseButton1Click:Connect(function()
			if not ready or dialog.Closed then return end
			dialog:Close()
			Util.SafeCall(b.Callback)
		end)
		dialog.Buttons[i] = btn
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

	local hideAvatar = popts.Anonymous == true
	local avatar = Util.New("ImageLabel", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(38, 38),
		Image = (lp and not hideAvatar) and ("rbxthumb://type=AvatarHeadShot&id=" .. tostring(lp.UserId) .. "&w=150&h=150") or "",
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = card,
	})
	Util.Round(avatar)
	self.ProfileAvatar = avatar
	if hideAvatar then
		Icons.Create("user", { Size = 20, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = avatar })
	end
	local statusDot = Util.New("Frame", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 1, 1, 1), Size = UDim2.fromOffset(11, 11),
		ThemeTag = { BackgroundColor3 = popts.StatusColor or "Success" }, ZIndex = 2, Parent = avatar,
	})
	Util.Round(statusDot)
	Util.New("UIStroke", { Thickness = 2, ThemeTag = { Color = "Element" }, Parent = statusDot })

	local anonymous = popts.Anonymous == true
	local display = anonymous and Locale.T("Anonymous") or (lp and lp.DisplayName or Locale.T("Player"))
	local username = anonymous and "@hidden" or ("@" .. (lp and lp.Name or "player"))

	local texts = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(58, 0), Size = UDim2.new(1, -66, 1, 0), Parent = card,
	})
	self.ProfileTexts = texts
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
		Text = popts.Status and tostring(popts.Status) or "", TextSize = 12, Weight = Enum.FontWeight.SemiBold,
		Color = popts.StatusColor or "Success", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0),
		LayoutOrder = 2, Parent = sub,
	})
	if not popts.Status then Locale.Bind(self.ProfileStatus, "Text", "Online") end
	self.ProfileCard = card
end

function Window:SetStatus(text, colorKey)
	if self.ProfileStatus then
		Locale.Unbind(self.ProfileStatus, "Text")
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

-- an element hidden by its section or group (ShowWhen) can't be shown, so search skips it;
-- closed sections and other sub-tabs are fine: jumping opens them
local function hiddenByOwner(el)
	local c = el.Container
	while c and c.Type ~= "Tab" do
		local f = c.OwnerFrame or c.Frame
		if typeof(f) == "Instance" and not f.Visible then return true end
		c = c.Parent
	end
	return false
end

local function textOf(label)
	return typeof(label) == "Instance" and label.Text or ""
end

-- "Tab > Section > Sub-tab" for a search result
local function trail(el)
	local parts, c = {}, el.Container
	while c do
		local t = textOf(c.TitleLabel)
		if t ~= "" then table.insert(parts, 1, t) end
		if c.Type == "Tab" then break end
		c = c.Parent
	end
	return table.concat(parts, "  ›  ")
end

function Window:_resultsPanel()
	if self._results then return self._results end
	local panel = Util.New("ScrollingFrame", {
		Name = "SearchResults", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
		ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false, ZIndex = 5,
		ThemeTag = { ScrollBarImageColor3 = "SubText" }, Parent = self.Content,
	})
	Util.Padding(panel, 14, 16, 16, 14)
	Util.List(panel, 6)
	self._results = panel
	return panel
end

-- the settings from every tab that match q (titles first, then descriptions)
function Window:Search(q)
	q = tostring(q or ""):lower()
	local first, second = {}, {}
	if q == "" then return first end
	for _, tab in ipairs(self.Tabs) do
		if not tab.Locked then
			for _, el in ipairs(tab.SearchIndex) do
				if el.Frame and el.Frame.Parent and el.Frame.Visible and not hiddenByOwner(el) then
					local title = (tostring(el.Title or "") .. "\n" .. textOf(el.TitleLabel)):lower()
					if title:find(q, 1, true) then
						table.insert(first, el)
					elseif (tostring(el.Desc or "") .. "\n" .. textOf(el.DescLabel)):lower():find(q, 1, true) then
						table.insert(second, el)
					end
				end
			end
		end
	end
	for _, el in ipairs(second) do table.insert(first, el) end
	return first
end

function Window:_showResults(q)
	local panel = self:_resultsPanel()
	for _, c in ipairs(panel:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	self._firstResult = nil
	if q == "" then
		panel.Visible = false
		self.Pages.Visible = true
		return
	end
	panel.Visible = true
	self.Pages.Visible = false
	panel.CanvasPosition = Vector2.zero
	local found = self:Search(q)
	self._firstResult = found[1]
	if #found == 0 then
		Util.Label({
			Text = Locale.T("No results"), TextSize = 15, Color = "SubText", Size = UDim2.new(1, 0, 0, 60),
			TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6, Parent = panel,
		})
		return
	end
	for i, el in ipairs(found) do
		if i > 40 then break end
		local tab = el.Container
		while tab and tab.Type ~= "Tab" do tab = tab.Parent end
		local row = Util.New("TextButton", {
			Name = "Result", Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = i, ZIndex = 6,
			ThemeTag = { BackgroundColor3 = "Element" }, Parent = panel,
		})
		Util.Corner(12, row)
		Icons.Create(tab and tab.Icon or "search", {
			Size = 18, Color = "Accent", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), ZIndex = 7, Parent = row,
		})
		Util.Label({
			Text = textOf(el.TitleLabel) ~= "" and textOf(el.TitleLabel) or tostring(el.Title or ""), TextSize = 15,
			Weight = Enum.FontWeight.SemiBold, Position = UDim2.fromOffset(44, 8), Size = UDim2.new(1, -84, 0, 20),
			TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 7, Parent = row,
		})
		Util.Label({
			Text = trail(el), TextSize = 12, Color = "SubText", Position = UDim2.fromOffset(44, 28), Size = UDim2.new(1, -84, 0, 16),
			TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 7, Parent = row,
		})
		Icons.Create(i == 1 and "corner-down-left" or "chevron-right", {
			Size = 15, Color = "SubText", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), ZIndex = 7, Parent = row,
		})
		row.MouseEnter:Connect(function() Util.Tween(row, 0.12, { BackgroundColor3 = Theme.Get("ElementHover") }) end)
		row.MouseLeave:Connect(function() Util.Tween(row, 0.15, { BackgroundColor3 = Theme.Get("Element") }) end)
		row.MouseButton1Click:Connect(function()
			Sounds.PlayUI("Tab")
			self:Reveal(el)
		end)
	end
end

-- a short accent ring around the setting search jumped to
local function flash(frame)
	if frame:FindFirstChildWhichIsA("UIGridStyleLayout") then return end
	local ring = Util.New("Frame", {
		Name = "Found", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 30, Parent = frame,
	})
	Util.Corner(14, ring)
	local stroke = Util.New("UIStroke", {
		Thickness = 2, Color = Theme.Get("Accent"), ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = ring,
	})
	task.delay(1.8, function()
		Util.Tween(stroke, 0.9, { Transparency = 1 })
		task.delay(0.95, function() ring:Destroy() end)
	end)
end

-- Reveal(element | flag name): opens its tab (and section, sub-tab), scrolls to it and marks it
function Window:Reveal(el)
	if type(el) == "string" then el = self.Library.Flags[el] end
	if type(el) ~= "table" or not el.Frame or not el.Frame.Parent then return false end
	local chain, c = {}, el.Container
	while c and c.Type ~= "Tab" do
		table.insert(chain, 1, c)
		c = c.Parent
	end
	if not c or c.Window ~= self or c.Locked then return false end
	if self.SearchBox.Text ~= "" then self.SearchBox.Text = "" end
	if not self.Visible then self:Open() end
	if self.Minimized then self:Minimize() end
	self:SelectTab(c)
	for _, k in ipairs(chain) do
		if k.Reveal then pcall(k.Reveal, k) end
	end
	local page = c.Page
	task.delay(0.08, function()
		if not el.Frame.Parent then return end
		local scale = math.max(self.UIScale.Scale, 0.1)
		local y = (el.Frame.AbsolutePosition.Y - page.AbsolutePosition.Y) / scale + page.CanvasPosition.Y - 16
		Util.Tween(page, 0.35, { CanvasPosition = Vector2.new(0, math.max(0, y)) })
		flash(el.Frame)
	end)
	return true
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
	cat.Header = header
	cat.Label = Util.Label({
		Text = Locale.U(cat.Title), TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = "Placeholder",
		Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -36, 1, 0), Parent = header,
	})
	cat.TitleLabel = cat.Label -- follows the language like tab titles (VeltroxUI:AddTranslations)
	Locale.Track(cat)
	cat.Line = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -12, 0, 1),
		BorderSizePixel = 0, BackgroundTransparency = 0.85, Visible = false, ThemeTag = { BackgroundColor3 = "SubText" }, Parent = header,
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
		if self.Compact then return end
		if cat.Opened then cat:Close() else cat:Open() end
	end)
	table.insert(self.Categories, cat)
	if self.Compact then cat:_compact(true) end
	return cat
end
Window.Section = Window.Category

function Window:Tab(opts)
	return createTab(self, self.TabList, opts, nil)
end

-- A ready-made settings page (theme, font, scale, sounds, notifications, background, configs).
-- What the player changes is saved and restored on the next run. See Window/Settings.lua.
function Window:SettingsTab(opts)
	return require("Window/Settings")(self, opts)
end

-- Holiday decorations: string lights, corner pictures and snow (see Core/Seasonal.lua).
-- SetDecorations("Auto" | "Christmas" | "NewYear" | "Halloween" | "Valentine" | { Style, Lights, Snow, ... } | false)
-- nil = the default
function Window:SetDecorations(spec)
	local Seasonal = require("Core/Seasonal")
	if spec == nil then spec = Seasonal.Default end
	self._decorationSpec = spec
	if self._decorations then Seasonal.Safe(self._decorations.Destroy, self._decorations) end
	if self._openerDecorations then Seasonal.Safe(self._openerDecorations.Destroy, self._openerDecorations) self._openerDecorations = nil end
	-- a decoration that fails only warns: the window itself always opens
	self._decorations = Seasonal.Safe(Seasonal.Apply, self, spec)
	local cfg = self._decorations and self._decorations.Config or nil
	if cfg then self._decorationBase = cfg end
	Seasonal.Current = cfg or false
	-- a little hat on the open button too
	if cfg and cfg.Hat and self.Opener then
		self._openerDecorations = Seasonal.Safe(Seasonal.DecorateCard, self.Opener, nil,
			Seasonal.CardStyle(cfg, { Hat = true, Lights = false, Holly = false, SnowCap = false }), { Scale = 0.5 })
	end
	if self._watermark and self._watermark.Decorate then Seasonal.Safe(self._watermark.Decorate) end
	if self._keyList and self._keyList.Decorate then Seasonal.Safe(self._keyList.Decorate) end
	return self._decorations
end

-- the active decoration settings, or nil when none are showing
function Window:GetDecorations()
	return self._decorations and self._decorations.Config or nil
end

-- the midnight fireworks show, any time (when the New Year decorations are on)
function Window:Celebrate(seconds)
	if self._decorations and self._decorations.Celebrate then self._decorations:Celebrate(seconds) end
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

-- Scale that fits the window on the current screen (phones, tablets, small game windows).
function Window:_fitScale()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	if vp.X < 2 or vp.Y < 2 then vp = Vector2.new(1280, 720) end
	if self._maximized then return 1 end
	local size = self.Size
	local w, h = math.max(size.X.Offset, 1), math.max(size.Y.Offset, 1)
	local mult = self.ScaleMultiplier or 1
	local room = math.min((vp.X - 20) / w, (vp.Y - 20) / h)
	return math.clamp(math.min(room, mult, math.min(room, 1) * mult), 0.4, 1.5)
end

-- User scale on top of the automatic screen fit (e.g. 0.8 smaller, 1.2 bigger)
function Window:SetScale(multiplier)
	self.ScaleMultiplier = math.clamp(tonumber(multiplier) or 1, 0.5, 1.5)
	if self.Visible then Util.Tween(self.UIScale, 0.2, { Scale = self:_fitScale() }) end
end

function Window:Open()
	self.Visible = true
	self.Main.Visible = true
	self.Opener.Visible = false
	local fit = self:_fitScale()
	self.UIScale.Scale = fit * 0.94
	Util.Tween(self.UIScale, 0.35, { Scale = fit }, Enum.EasingStyle.Back)
end

function Window:Close()
	self.Visible = false
	Util.Tween(self.UIScale, 0.18, { Scale = self:_fitScale() * 0.92 })
	task.delay(0.16, function()
		if not self.Visible then self.Main.Visible = false end
	end)
	self.Opener.Visible = true
	self.Library:Notify({
		Title = Locale.T("%s hidden", Locale.U(self.Title)),
		Content = Locale.T("Press %s or use the Open button to restore.", Util.ShortKey(self.ToggleKey.Name)),
		Icon = "eye-off", Duration = 4,
	})
end

function Window:Toggle()
	if self.Visible then self:Close() else self:Open() end
end

-- Minimized, only the title bar shows. The sidebar and the page keep their full height while the
-- window closes over them (and opens again), so nothing that sits at their bottom, like the
-- profile card, slides up over the title bar; once closed they are hidden, and so is the resize grip.
function Window:Minimize()
	self.Minimized = not self.Minimized
	self._minimizeStep = (self._minimizeStep or 0) + 1
	local step = self._minimizeStep
	local function after(tw, fn)
		if tw then
			tw.Completed:Connect(function()
				if self._minimizeStep == step then fn() end
			end)
		else
			fn()
		end
	end
	local function body(fixed, height)
		self._bodyFixed = fixed
		local w = self:_sidebarW()
		if fixed then
			self.Sidebar.Size = UDim2.new(0, w, 0, height - TOPBAR_H)
			self.Content.Size = UDim2.new(1, -(w + 10), 0, height - TOPBAR_H - 10)
		else
			self.Sidebar.Size = UDim2.new(0, w, 1, -TOPBAR_H)
			self.Content.Size = UDim2.new(1, -(w + 10), 1, -(TOPBAR_H + 10))
		end
	end
	if self.Minimized then
		local size = self.Main.Size
		-- remember the full size, not a half-open one (minimize pressed again while it opens)
		if not self._bodyFixed then self._restoreSize = size end
		body(true, (self._restoreSize or self.Size).Y.Offset)
		if self.ResizeGrip then self.ResizeGrip.Visible = false end
		local tw = Util.Tween(self.Main, 0.3, { Size = UDim2.fromOffset(size.X.Offset, TOPBAR_H) })
		after(tw, function()
			self.Sidebar.Visible = false
			self.Content.Visible = false
		end)
	else
		local target = self._restoreSize or self.Size
		body(true, target.Y.Offset)
		self.Sidebar.Visible = true
		self.Content.Visible = true
		local tw = Util.Tween(self.Main, 0.3, { Size = target })
		after(tw, function()
			body(false)
			if self.ResizeGrip then self.ResizeGrip.Visible = true end
		end)
	end
end

function Window:Maximize()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
	if self.Minimized then self:Minimize() return end
	if self._maximized then
		self._maximized = false
		Util.Tween(self.Main, 0.3, { Size = self._preMax or self.Size, Position = self._prePos or UDim2.fromScale(0.5, 0.5) })
		Util.Tween(self.UIScale, 0.3, { Scale = self:_fitScale() })
	else
		self._maximized = true
		self._preMax, self._prePos = self.Main.Size, self.Main.Position
		Util.Tween(self.Main, 0.3, {
			Size = UDim2.fromOffset(math.min(vp.X - 40, 1100), math.min(vp.Y - 40, 720)),
			Position = UDim2.fromScale(0.5, 0.5),
		})
		Util.Tween(self.UIScale, 0.3, { Scale = 1 })
	end
end

-- Small info bar: title, FPS, ping and time. Draggable.
-- opts: Text, Icon, FPS = true, Ping = true, Time = true, Position = "TopLeft" | "TopRight"
function Window:Watermark(opts)
	opts = opts or {}
	if self._watermark then self._watermark:Destroy() end
	local gui = self.Library.ScreenGui
	local inset = 0
	pcall(function() inset = Util.Services.GuiService:GetGuiInset().Y end)
	local right = opts.Position == "TopRight"
	local bar = Util.New("Frame", {
		Name = "VeltroxWatermark", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 32),
		AnchorPoint = Vector2.new(right and 1 or 0, 0),
		Position = right and UDim2.new(1, -12, 0, inset + 8) or UDim2.fromOffset(12, inset + 8),
		BackgroundTransparency = 0.06, ThemeTag = { BackgroundColor3 = "Background" }, ZIndex = 150, Parent = gui,
	})
	Util.Corner(10, bar)
	Util.Stroke(bar, "Stroke", 0.88)
	Util.Padding(bar, 0, 12, 0, 10)
	Util.List(bar, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local accent = Util.New("Frame", { Size = UDim2.fromOffset(3, 14), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = bar })
	Util.Round(accent)
	local icon = opts.Icon or self.Icon
	if icon then Icons.Create(icon, { Size = 16, Color = "Accent", LayoutOrder = 1, Parent = bar }) end
	local label = Util.Label({
		Text = "", TextSize = 13, Weight = Enum.FontWeight.Medium, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 151, Parent = bar,
	})
	local text = tostring(opts.Text or self.Title)
	local frames, last = 0, os.clock()
	local wm = { Frame = bar }
	function wm.Decorate()
		if wm.Decorations then wm.Decorations:Destroy() wm.Decorations = nil end
		local cfg = self:GetDecorations()
		if cfg and cfg.Hat and bar.Parent then
			local Seasonal = require("Core/Seasonal")
			wm.Decorations = Seasonal.DecorateCard(bar, nil,
				Seasonal.CardStyle(cfg, { Hat = true, Lights = false, Holly = false, SnowCap = false }), { Scale = 0.42 })
		end
	end
	pcall(wm.Decorate) -- a decoration that fails never stops the watermark
	local sub = Theme.Get("SubText"):ToHex()
	local function render(fps)
		local parts = { "<b>" .. text .. "</b>" }
		if opts.FPS ~= false then table.insert(parts, fps .. " fps") end
		if opts.Ping ~= false then
			local ok, ping = pcall(function() return Players.LocalPlayer:GetNetworkPing() end)
			table.insert(parts, (ok and math.floor(ping * 1000) or 0) .. " ms")
		end
		if opts.Time ~= false then table.insert(parts, os.date("%H:%M")) end
		label.Text = table.concat(parts, ' <font color="#' .. sub .. '">|</font> ')
	end
	render(0)
	local conn = RunService.Heartbeat:Connect(function()
		frames = frames + 1
		local now = os.clock()
		if now - last >= 0.5 then
			render(math.floor(frames / (now - last) + 0.5))
			frames, last = 0, now
		end
	end)
	local themeConn = Theme.OnChanged(function() sub = Theme.Get("SubText"):ToHex() end)
	local drags = Util.MakeDraggable(bar, bar, function(pos) self:_savePosition("Watermark", pos) end)
	self:_restorePosition("Watermark", bar)
	function wm:SetText(t) text = tostring(t) end
	function wm:SetVisible(v) bar.Visible = v and true or false end
	local owner = self
	function wm:Destroy()
		conn:Disconnect()
		themeConn.Disconnect()
		Util.Disconnect(drags)
		bar:Destroy()
		if owner._watermark == wm then owner._watermark = nil end
	end
	self._watermark = wm
	table.insert(self.Connections, { Disconnect = function() if bar.Parent then wm:Destroy() end end })
	return wm
end

-- a small panel listing the bound keys (toggles with a Keybind, keybinds) and whether each is on;
-- opts: Title, Position, Width. KeybindList(false) removes it.
function Window:KeybindList(opts)
	if self._keyList then self._keyList:Destroy() end
	if opts == false then return nil end
	-- phones and tablets without a keyboard have no keys to list (Mobile = true shows it anyway)
	if Util.IsMobile() and not (type(opts) == "table" and opts.Mobile) then return nil end
	return require("Window/KeyList")(self, opts)
end

-- Spots players drag things to (the open button, the watermark, the keybind list) come back the
-- next time, saved in <Config.Folder>/positions.json.
function Window:_positions()
	if self._posCache then return self._posCache end
	local data = {}
	local path = (self.ConfigManager and self.ConfigManager.Folder or "VeltroxUI") .. "/positions.json"
	local raw = Config.FS.Read(path)
	if type(raw) == "string" and raw ~= "" then
		local ok, t = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(t) == "table" then data = t end
	end
	self._posCache = { Path = path, Data = data }
	return self._posCache
end

function Window:_loadSpot(name)
	local ok, cache = pcall(self._positions, self)
	return ok and cache.Data[name] or nil
end

function Window:_restorePosition(name, frame)
	local p = self:_loadSpot(name)
	if type(p) ~= "table" or #p ~= 4 then return end
	local old = frame.Position
	frame.Position = UDim2.new(tonumber(p[1]) or 0, tonumber(p[2]) or 0, tonumber(p[3]) or 0, tonumber(p[4]) or 0)
	-- on a smaller screen than last time it may be off screen: then back to the usual spot
	task.defer(function()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize
		if not vp or not frame.Parent then return end
		local a, s = frame.AbsolutePosition, frame.AbsoluteSize
		if a.X + s.X * 0.5 < 0 or a.Y + s.Y * 0.5 < 0 or a.X + s.X * 0.5 > vp.X or a.Y + s.Y * 0.5 > vp.Y then
			frame.Position = old
		end
	end)
end

function Window:_savePosition(name, pos)
	self:_saveSpot(name, { pos.X.Scale, pos.X.Offset, pos.Y.Scale, pos.Y.Offset })
end

-- any small thing to keep in positions.json (the sidebar, which toggles have a screen button)
function Window:_saveSpot(name, value)
	if not self.ConfigManager then return end
	local cache = self:_positions()
	cache.Data[name] = value
	if cache.Queued then return end
	cache.Queued = true
	task.delay(0.6, function()
		cache.Queued = false
		local ok, json = pcall(HttpService.JSONEncode, HttpService, cache.Data)
		if ok then Config.FS.Write(cache.Path, json) end
	end)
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
	if self._decorations then pcall(self._decorations.Destroy, self._decorations) self._decorations = nil end
	if self._screenItems then
		for item in pairs(self._screenItems) do pcall(item.Destroy, item) end
	end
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
