-- VeltroxUI / Elements / Section, Group, Divider, Space
-- A Section is a collapsible container that accepts every element method.

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Icons = require("Core/Icons")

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

return Layout
