-- VertoxUI / Elements / Base
-- Shared element card: title/description/icon, right-side slot, optional body,
-- hover feedback and the Lock/Unlock overlay.

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")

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
		Text = tostring(self.Title),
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
		Text = tostring(self.Desc or ""),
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
	self.TitleLabel.Text = tostring(text)
end

function Base:SetDesc(text)
	self.Desc = text
	self.DescLabel.Text = tostring(text or "")
	self.DescLabel.Visible = text ~= nil and text ~= ""
end

function Base:SetVisible(v)
	self.Frame.Visible = v and true or false
end

function Base:Lock(message)
	if self.Locked then
		if self.LockLabel then self.LockLabel.Text = tostring(message or "This element is locked") end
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
		Text = tostring(message or "This element is locked"),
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
	Util.Disconnect(self.Connections)
	for _, c in ipairs(self.ThemeConns) do c.Disconnect() end
	if self.Flag and self.Library and self.Library.Flags[self.Flag] == self then
		self.Library.Flags[self.Flag] = nil
	end
	if self.Container and self.Container.UnregisterElement then self.Container:UnregisterElement(self) end
	if self.OnDestroy then pcall(self.OnDestroy, self) end
	self.Frame:Destroy()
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
