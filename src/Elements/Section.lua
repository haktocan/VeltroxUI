-- VeltroxUI / Elements / Section, Group, Divider, Space, Tabbox, Columns
-- A Section is a collapsible container that accepts every element method.

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Icons = require("Core/Icons")
local Theme = require("Core/Theme")
local Sounds = require("Core/Sounds")

local Layout = {}

function Layout.Section(container, opts)
	opts = opts or {}
	local Container = require("Elements/Container")
	local boxed = opts.Box ~= false
	local section = {
		Type = "Section",
		Title = opts.Title or "Section",
		Window = container.Window,
		Library = container.Library,
		Parent = container,
		Opened = opts.Opened ~= false,
		Elements = {},
	}

	local frame = Util.New("Frame", {
		Name = "Section",
		BackgroundTransparency = boxed and 0 or 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ThemeTag = { BackgroundColor3 = "Section" },
		Parent = container.Holder,
	})
	Util.Corner(16, frame)
	if boxed then
		Util.Stroke(frame, "Stroke", 0.95)
		Util.Padding(frame, 12, 10, 10, 10)
	end
	Util.List(frame, 10)
	section.Frame = frame

	local header = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = frame,
	})
	Util.Padding(header, 0, 6, 0, 6)
	local x = 0
	if opts.Icon then
		Icons.Create(opts.Icon, { Size = 18, Color = "Accent", AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(0, 1), Parent = header })
		x = 26
	end
	local texts = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -(x + 26), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = header,
	})
	Util.List(texts, 2)
	section.TitleLabel = Util.Label({
		Text = Locale.U(section.Title), TextSize = opts.TextSize or 17, Weight = Enum.FontWeight.SemiBold,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Parent = texts,
	})
	if opts.Desc then
		Util.Label({
			Text = tostring(opts.Desc), TextSize = 13, Color = "SubText", Weight = Enum.FontWeight.Regular,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 2, Parent = texts,
		})
	end
	local chevron
	if opts.Collapsible ~= false then
		chevron = Icons.Create("chevron-down", {
			Size = 16, Color = "SubText", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2),
			Parent = header,
		})
		chevron.Rotation = section.Opened and 180 or 0
	end

	local holder = Util.New("Frame", {
		Name = "Holder", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Visible = section.Opened, Parent = frame,
	})
	Util.List(holder, 8)
	section.Holder = holder

	Container.Extend(section)

	function section:Open()
		self.Opened = true
		holder.Visible = true
		if chevron then Util.Tween(chevron, 0.25, { Rotation = 180 }) end
	end
	function section:Close()
		self.Opened = false
		holder.Visible = false
		if chevron then Util.Tween(chevron, 0.25, { Rotation = 0 }) end
	end
	section.Reveal = section.Open -- search opens it to show what it found
	function section:SetTitle(t)
		self.Title = t
		self.TitleLabel.Text = Locale.For(self)(t)
	end
	Locale.Track(section)
	function section:SetVisible(v) frame.Visible = v and true or false end
	function section:Destroy() frame:Destroy() end
	-- search: forward registrations to the owning tab
	function section:RegisterElement(el)
		table.insert(self.Elements, el)
		if container.RegisterElement then container:RegisterElement(el) end
	end
	function section:UnregisterElement(el)
		if container.UnregisterElement then container:UnregisterElement(el) end
	end

	if chevron then
		header.MouseButton1Click:Connect(function()
			if section.Opened then section:Close() else section:Open() end
		end)
	end
	return section
end

-- Horizontal row; elements inside share the width equally.
function Layout.Group(container, opts)
	opts = opts or {}
	local Container = require("Elements/Container")
	local gap = opts.Gap or 8
	local group = {
		Type = "Group", Window = container.Window, Library = container.Library, Parent = container,
	}
	local frame = Util.New("Frame", {
		Name = "Group", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = container.Holder,
	})
	Util.List(frame, gap, Enum.FillDirection.Horizontal)
	group.Frame = frame
	group.Holder = frame

	-- the visible children share the row (a hidden one, e.g. by ShowWhen, leaves no gap)
	local function relayout()
		local items = {}
		for _, c in ipairs(frame:GetChildren()) do
			if c:IsA("GuiObject") and c.Visible then table.insert(items, c) end
		end
		local n = #items
		for _, c in ipairs(items) do
			c.Size = UDim2.new(1 / n, -gap * (n - 1) / n, c.Size.Y.Scale, c.Size.Y.Offset)
		end
	end
	frame.ChildAdded:Connect(function(c)
		if c:IsA("GuiObject") then c:GetPropertyChangedSignal("Visible"):Connect(relayout) end
		task.defer(relayout)
	end)
	frame.ChildRemoved:Connect(function() task.defer(relayout) end)

	Container.Extend(group)
	function group:RegisterElement(el) if container.RegisterElement then container:RegisterElement(el) end end
	function group:UnregisterElement(el) if container.UnregisterElement then container:UnregisterElement(el) end end
	function group:Destroy() frame:Destroy() end
	return group
end

function Layout.Divider(container)
	local d = Util.New("Frame", {
		Name = "Divider", BorderSizePixel = 0, BackgroundTransparency = 0.92, Size = UDim2.new(1, 0, 0, 1),
		ThemeTag = { BackgroundColor3 = "Stroke" }, Parent = container.Holder,
	})
	return { Frame = d, Destroy = function() d:Destroy() end }
end

function Layout.Space(container, opts)
	local size = type(opts) == "table" and (opts.Size or 8) or tonumber(opts) or 8
	local s = Util.New("Frame", {
		Name = "Space", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, size), Parent = container.Holder,
	})
	return { Frame = s, Destroy = function() s:Destroy() end }
end

-- Plain heading label (non-collapsible title text between elements)
function Layout.Label(container, opts)
	opts = type(opts) == "table" and opts or { Title = tostring(opts) }
	local l = Util.Label({
		Text = tostring(opts.Title or ""), TextSize = opts.TextSize or 16, Weight = Enum.FontWeight.SemiBold,
		Color = opts.Color or "Text", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true, Parent = container.Holder,
	})
	Util.Padding(l, 6, 4, 2, 4)
	return {
		Frame = l,
		Set = function(_, t) l.Text = tostring(t) end,
		Destroy = function() l:Destroy() end,
	}
end

-- Tabbox: a card with its own small tabs. box:Tab({ Title, Icon }) gives a container for elements.
-- opts: Title (above the tabs, optional), Box = true
function Layout.Tabbox(container, opts)
	opts = opts or {}
	local Container = require("Elements/Container")
	local box = {
		Type = "Tabbox", Window = container.Window, Library = container.Library, Parent = container, Tabs = {},
	}
	local boxed = opts.Box ~= false
	local frame = Util.New("Frame", {
		Name = "Tabbox", BackgroundTransparency = boxed and 0 or 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, ThemeTag = { BackgroundColor3 = "Section" }, Parent = container.Holder,
	})
	Util.Corner(16, frame)
	if boxed then
		Util.Stroke(frame, "Stroke", 0.95)
		Util.Padding(frame, 10, 10, 10, 10)
	end
	Util.List(frame, 10)
	box.Frame = frame
	if opts.Title then
		box.TitleLabel = Util.Label({
			Text = Locale.U(tostring(opts.Title)), TextSize = 16, Weight = Enum.FontWeight.SemiBold,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Parent = frame,
		})
		Util.Padding(box.TitleLabel, 2, 6, 0, 6)
		box.Title = opts.Title
	end

	-- the tab row: a segmented bar, every tab the same width
	local bar = Util.New("Frame", {
		Name = "Bar", Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 1, ThemeTag = { BackgroundColor3 = "Content" }, Parent = frame,
	})
	Util.Corner(11, bar)
	Util.Padding(bar, 3, 3, 3, 3)
	Util.List(bar, 3, Enum.FillDirection.Horizontal)
	local pages = Util.New("Frame", {
		Name = "Pages", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2, Parent = frame,
	})

	local function relayout()
		local n = #box.Tabs
		for _, t in ipairs(box.Tabs) do t.TabButton.Size = UDim2.new(1 / n, -3 * (n - 1) / n, 1, 0) end
	end

	function box:Select(sub)
		if type(sub) == "number" then sub = self.Tabs[sub] end
		if not sub then return end
		self.Current = sub
		for _, t in ipairs(self.Tabs) do
			local on = t == sub
			t.Holder.Visible = on
			Util.Tween(t.TabButton, 0.18, { BackgroundTransparency = on and 0 or 1 })
			t.TitleLabel.TextColor3 = Theme.Get(on and "Text" or "SubText")
			if t.IconInstance then Icons.SetColor(t.IconInstance, on and "Accent" or "SubText") end
		end
	end

	function box:Tab(o)
		o = type(o) == "table" and o or { Title = tostring(o) }
		local sub = {
			Type = "SubTab", Title = tostring(o.Title or "Tab"), Window = self.Window, Library = self.Library,
			Parent = self, OwnerFrame = frame,
		}
		local btn = Util.New("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundTransparency = 1, LayoutOrder = #self.Tabs + 1,
			ThemeTag = { BackgroundColor3 = "Element" }, Parent = bar,
		})
		Util.Corner(9, btn)
		local row = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = btn })
		Util.List(row, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		if o.Icon then sub.IconInstance = Icons.Create(o.Icon, { Size = 15, Color = "SubText", Parent = row }) end
		sub.TitleLabel = Util.Label({
			Text = Locale.U(sub.Title), TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = "SubText",
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2,
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
		})
		sub.TabButton = btn -- (not .Button: that is the element method)
		local page = Util.New("Frame", {
			Name = sub.Title, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Visible = false, Parent = pages,
		})
		Util.List(page, 8)
		sub.Holder = page
		Container.Extend(sub)
		Locale.Track(sub)
		function sub:Select() box:Select(self) end
		sub.Reveal = sub.Select
		function sub:SetTitle(t)
			self.Title = t
			self.TitleLabel.Text = Locale.For(self)(t)
		end
		function sub:RegisterElement(el) if container.RegisterElement then container:RegisterElement(el) end end
		function sub:UnregisterElement(el) if container.UnregisterElement then container:UnregisterElement(el) end end
		btn.MouseEnter:Connect(function() if box.Current ~= sub then Util.Tween(btn, 0.12, { BackgroundTransparency = 0.6 }) end end)
		btn.MouseLeave:Connect(function() if box.Current ~= sub then Util.Tween(btn, 0.15, { BackgroundTransparency = 1 }) end end)
		btn.MouseButton1Click:Connect(function()
			if box.Current ~= sub then Sounds.PlayUI("Tab") end
			box:Select(sub)
		end)
		table.insert(self.Tabs, sub)
		relayout()
		if not self.Current then self:Select(sub) else self:Select(self.Current) end
		return sub
	end

	local themeConn = Theme.OnChanged(function() if box.Current then box:Select(box.Current) end end)
	function box:SetVisible(v) frame.Visible = v and true or false end
	function box:Destroy()
		themeConn.Disconnect()
		frame:Destroy()
	end
	for _, t in ipairs(opts.Tabs or {}) do box:Tab(t) end
	return box
end

-- Columns: elements side by side. local left, right = Tab:Columns() (or Columns(3)).
-- When the page is too narrow for them (a phone), they stack.
-- opts: Count = 2, Gap = 8, MinWidth = 200 (narrower columns stack)
function Layout.Columns(container, opts)
	if type(opts) ~= "table" then opts = { Count = opts } end
	local Container = require("Elements/Container")
	local n = math.clamp(math.floor(tonumber(opts.Count) or 2), 2, 4)
	local gap = tonumber(opts.Gap) or 8
	local minW = tonumber(opts.MinWidth) or 200
	local row = {
		Type = "Columns", Window = container.Window, Library = container.Library, Parent = container, Columns = {},
	}
	local frame = Util.New("Frame", {
		Name = "Columns", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = container.Holder,
	})
	local layout = Util.List(frame, gap, Enum.FillDirection.Horizontal)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	row.Frame = frame
	for i = 1, n do
		local holder = Util.New("Frame", {
			Name = "Column" .. i, BackgroundTransparency = 1, Size = UDim2.new(1 / n, -gap * (n - 1) / n, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = i, Parent = frame,
		})
		Util.List(holder, 8)
		local col = { Type = "Column", Window = row.Window, Library = row.Library, Parent = row, Holder = holder, Index = i }
		Container.Extend(col)
		function col:RegisterElement(el) if container.RegisterElement then container:RegisterElement(el) end end
		function col:UnregisterElement(el) if container.UnregisterElement then container:UnregisterElement(el) end end
		row.Columns[i] = col
	end
	local stacked = nil
	local function relayout()
		local w = frame.AbsoluteSize.X
		if w <= 0 then return end
		local scale = 1
		local s = frame:FindFirstAncestorWhichIsA("GuiObject")
		while s do
			local ui = s:FindFirstChildOfClass("UIScale")
			if ui then scale = scale * ui.Scale end
			s = s.Parent and s.Parent:IsA("GuiObject") and s.Parent or nil
		end
		local narrow = (w / scale) < n * minW + gap * (n - 1)
		if narrow == stacked then return end
		stacked = narrow
		layout.FillDirection = narrow and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
		for _, col in ipairs(row.Columns) do
			col.Holder.Size = narrow and UDim2.new(1, 0, 0, 0) or UDim2.new(1 / n, -gap * (n - 1) / n, 0, 0)
		end
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	task.defer(relayout)
	function row:SetVisible(v) frame.Visible = v and true or false end
	function row:Destroy() frame:Destroy() end
	return row
end

return Layout
