-- VeltroxUI / Elements / Base
-- Shared element card: title/description/icon, right-side slot, optional body,
-- hover feedback and the Lock/Unlock overlay.

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Watch = require("Core/Watch")

local Base = {}
Base.__index = Base

-- opts: Title, Desc, Icon, RightWidth, RightHeight, Clickable, NoCard, BackgroundKey
function Base.new(container, opts, kind)
	local self = setmetatable({}, Base)
	self.Type = kind or "Element"
	self.Container = container
	self.Window = container.Window
	self.Library = container.Library
	self.Title = opts.Title or kind or "Element"
	self.Desc = opts.Desc
	self.Locked = false
	self.Connections = {}
	self.ThemeConns = {}
	self.BackgroundKey = opts.BackgroundKey or "Element"

	local outer = Util.New("Frame", {
		Name = kind or "Element",
		BackgroundTransparency = opts.Transparent and 1 or 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ThemeTag = { BackgroundColor3 = self.BackgroundKey },
		Parent = container.Holder,
	})
	Util.Corner(opts.Radius or 14, outer)
	self.Frame = outer

	local inner = Util.New("Frame", {
		Name = "Inner",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = outer,
	})
	Util.Padding(inner, opts.PaddingY or 13, 14, opts.PaddingY or 13, 16)
	Util.List(inner, 10)
	self.Inner = inner

	local header = Util.New("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = inner,
	})
	Util.New("UISizeConstraint", { MinSize = Vector2.new(0, opts.MinHeight or 22), Parent = header })
	Util.List(header, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	self.Header = header

	local rightW = opts.RightWidth or 0
	local iconW = 0
	if opts.Icon then
		local iconSize = opts.IconSize or 18
		iconW = iconSize + 10
		self.IconInstance = Icons.Create(opts.Icon, { Size = iconSize, Color = opts.IconColorKey or "Icon", LayoutOrder = 0, Parent = header })
	end

	local texts = Util.New("Frame", {
		Name = "Texts",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -(rightW + iconW + (rightW > 0 and 10 or 0)), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = header,
	})
	Util.List(texts, 3)
	self.Texts = texts

	self.TitleLabel = Util.Label({
		Name = "Title",
		Text = Locale.U(self.Title),
		TextSize = 15,
		Weight = Enum.FontWeight.SemiBold,
		Color = opts.TitleColor or "Text",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextXAlignment = opts.CenterTitle and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
		Parent = texts,
	})
	self.DescLabel = Util.Label({
		Name = "Desc",
		Text = self.Desc ~= nil and Locale.U(self.Desc) or "",
		TextSize = 13,
		Weight = Enum.FontWeight.Regular,
		Color = opts.DescColor or "SubText",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		Visible = self.Desc ~= nil and self.Desc ~= "",
		LayoutOrder = 2,
		TextXAlignment = opts.CenterTitle and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
		Parent = texts,
	})

	if rightW > 0 then
		self.Right = Util.New("Frame", {
			Name = "Right",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(rightW, opts.RightHeight or 26),
			LayoutOrder = 2,
			Parent = header,
		})
	end

	if opts.Clickable then
		local hit = Util.New("TextButton", {
			Name = "Hit",
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
			Parent = outer,
		})
		self.Hit = hit
		self:_hover(hit)
	end

	-- Search registry
	if container.RegisterElement then container:RegisterElement(self) end
	Locale.Track(self)
	return self
end

function Base:_hover(btn)
	table.insert(self.Connections, btn.MouseEnter:Connect(function()
		if self.Locked or self.NoHover then return end
		Util.Tween(self.Frame, 0.15, { BackgroundColor3 = Theme.Get("ElementHover") })
	end))
	table.insert(self.Connections, btn.MouseLeave:Connect(function()
		Util.Tween(self.Frame, 0.2, { BackgroundColor3 = Theme.Get(self.BackgroundKey) })
	end))
end

function Base:AddBody(height)
	local body = Util.New("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height or 0),
		AutomaticSize = height and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
		LayoutOrder = 5,
		Parent = self.Inner,
	})
	self.Body = body
	return body
end

function Base:OnTheme(fn)
	local c = Theme.OnChanged(fn)
	table.insert(self.ThemeConns, c)
	return c
end

function Base:SetTitle(text)
	self.Title = text
	self.TitleLabel.Text = Locale.For(self)(text)
end

function Base:SetDesc(text)
	self.Desc = text
	self.DescLabel.Text = text ~= nil and Locale.For(self)(text) or ""
	self.DescLabel.Visible = text ~= nil and text ~= ""
end

function Base:SetVisible(v)
	self.Frame.Visible = v and true or false
end

-- show this element only while cond is met (see Core/Watch): a toggle, a flag name,
-- { element, value }, or a function; nil shows it again
function Base:ShowWhen(cond)
	return Watch.ShowWhen(self.Library, self, cond)
end

-- elements call this when their value changes (ShowWhen conditions, the keybind list)
function Base:_changed()
	Watch.Changed(self.Library)
end

function Base:Lock(message)
	if self.Locked then
		if self.LockLabel then self.LockLabel.Text = message and tostring(message) or Locale.T("This element is locked") end
		return
	end
	self.Locked = true
	local overlay = Util.New("TextButton", {
		Name = "LockOverlay",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 20,
		ThemeTag = { BackgroundColor3 = "Overlay" },
		Parent = self.Frame,
	})
	Util.Corner(14, overlay)
	local row = Util.New("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -24, 0, 22),
		ZIndex = 21,
		Parent = overlay,
	})
	Util.List(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local icon = Icons.Create("lock", { Size = 17, Color = "Text", ZIndex = 22, Parent = row })
	local label = Util.Label({
		Text = message and tostring(message) or Locale.T("This element is locked"),
		TextSize = 15,
		Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		TextTransparency = 1,
		ZIndex = 22,
		LayoutOrder = 2,
		Parent = row,
	})
	if icon:IsA("ImageLabel") then icon.ImageTransparency = 1 else icon.TextTransparency = 1 end
	self.LockOverlay = overlay
	self.LockLabel = label
	Util.Tween(overlay, 0.25, { BackgroundTransparency = 0.25 })
	Util.Tween(label, 0.25, { TextTransparency = 0 })
	Util.Tween(icon, 0.25, icon:IsA("ImageLabel") and { ImageTransparency = 0 } or { TextTransparency = 0 })
	Util.Tween(self.Frame, 0.2, { BackgroundColor3 = Theme.Get(self.BackgroundKey) })
	if self.OnLockChanged then self:OnLockChanged(true) end
end

function Base:Unlock()
	if not self.Locked then return end
	self.Locked = false
	local overlay = self.LockOverlay
	self.LockOverlay, self.LockLabel = nil, nil
	if overlay then
		Util.Tween(overlay, 0.2, { BackgroundTransparency = 1 })
		for _, d in ipairs(overlay:GetDescendants()) do
			if d:IsA("TextLabel") then Util.Tween(d, 0.2, { TextTransparency = 1 }) end
			if d:IsA("ImageLabel") then Util.Tween(d, 0.2, { ImageTransparency = 1 }) end
		end
		task.delay(0.22, function() overlay:Destroy() end)
	end
	if self.OnLockChanged then self:OnLockChanged(false) end
end

function Base:Destroy()
	self.Destroyed = true
	Util.Disconnect(self.Connections)
	for _, c in ipairs(self.ThemeConns) do c.Disconnect() end
	if self.Flag and self.Library and self.Library.Flags[self.Flag] == self then
		self.Library.Flags[self.Flag] = nil
	end
	if self.Container and self.Container.UnregisterElement then self.Container:UnregisterElement(self) end
	if self.OnDestroy then pcall(self.OnDestroy, self) end
	self.Frame:Destroy()
end

-- Tooltip: shown after hovering for a moment (mouse) or on a long press (touch).
local UIS = Util.Services.UserInputService
local shared = nil
local function tooltipFor(gui)
	if shared and shared.Frame.Parent == gui then return shared end
	local frame = Util.New("Frame", {
		Name = "VeltroxTooltip", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(),
		BackgroundTransparency = 0.04, Visible = false, ZIndex = 500,
		ThemeTag = { BackgroundColor3 = "Notification" }, Parent = gui,
	})
	Util.Corner(8, frame)
	Util.Stroke(frame, "Stroke", 0.88)
	Util.Padding(frame, 6, 10, 6, 10)
	local label = Util.Label({
		Text = "", TextSize = 13, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(),
		TextWrapped = true, ZIndex = 501, Parent = frame,
	})
	Util.New("UISizeConstraint", { MaxSize = Vector2.new(260, math.huge), Parent = label })
	shared = { Frame = frame, Label = label, Owner = nil }
	return shared
end

local function placeTooltip(tip, pos)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local size = tip.Frame.AbsoluteSize
	local x = math.clamp(pos.X + 14, 4, math.max(4, vp.X - size.X - 4))
	local y = pos.Y + 18
	if y + size.Y > vp.Y - 4 then y = pos.Y - size.Y - 10 end
	tip.Frame.Position = UDim2.fromOffset(x, y)
end

-- a tooltip on any frame: getText() is asked each time it shows (nil or "" shows nothing);
-- the connections go into conns
function Base.AttachTooltip(gui, frame, getText, conns)
	local hovering, token = false, 0
	local function text()
		local ok, t = pcall(getText)
		return ok and t ~= nil and tostring(t) or ""
	end
	local function show(pos)
		local t = text()
		if t == "" or not frame.Parent then return end
		local tip = tooltipFor(gui)
		tip.Owner = frame
		tip.Label.Text = t
		tip.Frame.Visible = true
		placeTooltip(tip, pos or UIS:GetMouseLocation())
	end
	local function hide()
		if shared and shared.Owner == frame then
			shared.Frame.Visible = false
			shared.Owner = nil
		end
	end
	table.insert(conns, frame.MouseEnter:Connect(function()
		hovering = true
		token = token + 1
		local my = token
		task.delay(0.45, function()
			if hovering and token == my then show() end
		end)
	end))
	table.insert(conns, frame.MouseLeave:Connect(function()
		hovering = false
		token = token + 1
		hide()
	end))
	table.insert(conns, frame.MouseMoved:Connect(function()
		if shared and shared.Owner == frame and shared.Frame.Visible then placeTooltip(shared, UIS:GetMouseLocation()) end
	end))
	table.insert(conns, frame.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then return end
		token = token + 1
		local my = token
		local start = input.Position
		task.delay(0.5, function()
			if token == my and input.UserInputState ~= Enum.UserInputState.End
				and (input.Position - start).Magnitude < 12 then
				show(Vector2.new(input.Position.X, input.Position.Y))
				task.delay(2.5, function() if token == my then hide() end end)
			end
		end)
	end))
	table.insert(conns, { Disconnect = hide })
end

function Base:SetTooltip(text)
	self.Tooltip = text
	if self._tooltipHooked or not text then return end
	local gui = self.Library and self.Library.ScreenGui
	if not gui then return end
	self._tooltipHooked = true
	Base.AttachTooltip(gui, self.Frame, function() return self.Tooltip end, self.Connections)
end

-- Register a flag for the config system.
function Base:_flag(opts)
	if opts.Flag and self.Library then
		self.Flag = opts.Flag
		self.Save = opts.Save
		self.Library.Flags[opts.Flag] = self
	end
end

-- Element-style builder helpers
function Base.Pill(parent, props)
	local p = Util.New("Frame", {
		BackgroundTransparency = 0,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		ThemeTag = { BackgroundColor3 = props.Color or "Content" },
		Parent = parent,
	})
	Util.Corner(props.Radius or 9, p)
	if props.Stroke ~= false then Util.Stroke(p, "Stroke", 0.92) end
	return p
end

return Base
