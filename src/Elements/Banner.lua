-- VeltroxUI / Elements / Banner & StatGrid

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Assets = require("Core/Assets")

local M = {}

local WHITE = Color3.new(1, 1, 1)

-- opts:
--   Title, Desc, Icon, Tag, Height
--   Image                -- round avatar/logo on the right (any asset source)
--   Background           -- full-size background image (asset id, URL, Discord link, workspace file)
--   Animation            -- animated background: { Frames = {...}, FPS } or { Sheet, Columns, Rows, Count, FPS }
--   BackgroundTransparency, Overlay (0..1 darkness behind the text, default 0.35 with a background)
--   Buttons = { { Title, Icon, Variant = "Primary", Callback } }
function M.Banner(container, opts)
	opts = opts or {}
	local height = opts.Height or 132
	local hasMedia = opts.Background ~= nil or opts.Animation ~= nil
	local textColor = hasMedia and WHITE or "AccentText"
	local banner = { Type = "Banner", Title = opts.Title }

	local frame = Util.New("Frame", {
		Name = "Banner", Size = UDim2.new(1, 0, 0, height), ClipsDescendants = true,
		ThemeTag = { BackgroundColor3 = hasMedia and "Element" or "Accent" }, Parent = container.Holder,
	})
	Util.Corner(18, frame)
	banner.Frame = frame

	if not hasMedia then
		Util.New("UIGradient", {
			Rotation = 20,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, WHITE),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 70, 80)),
			}),
			Parent = frame,
		})
		for _, d in ipairs({ { 1.02, -0.35, 200, 0.82 }, { 0.82, 0.55, 140, 0.88 }, { 0.62, -0.6, 110, 0.9 } }) do
			local orb = Util.New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(d[1], d[2]),
				Size = UDim2.fromOffset(d[3], d[3]), BackgroundColor3 = WHITE,
				BackgroundTransparency = d[4], Parent = frame,
			})
			Util.Round(orb)
		end
	else
		local media = Util.New("Frame", {
			Name = "Media", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = frame,
		})
		Util.Corner(18, media)
		if opts.Background then
			local bg = Util.New("ImageLabel", {
				Name = "Background", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
				ScaleType = Enum.ScaleType.Crop, ImageTransparency = opts.BackgroundTransparency or 0, Parent = media,
			})
			Util.Corner(18, bg)
			Assets.Apply(bg, opts.Background)
			banner.BackgroundLabel = bg
		end
		if opts.Animation then
			banner.Animation = Assets.Animate(media, opts.Animation, { ImageTransparency = opts.BackgroundTransparency })
		end
		-- readability scrim: dark on the text side, fading out
		local scrim = Util.New("Frame", {
			Name = "Scrim", BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = frame,
		})
		Util.Corner(18, scrim)
		local dark = 1 - (opts.Overlay or 0.55)
		Util.New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, dark), NumberSequenceKeypoint.new(0.6, math.min(dark + 0.35, 1)), NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = scrim,
		})
	end

	local rightW = 0
	if opts.Image then
		local size = height - 36
		local imgHolder = Util.New("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.5, 0), Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = WHITE, BackgroundTransparency = 0.8, ZIndex = 2, Parent = frame,
		})
		Util.Round(imgHolder)
		Util.New("UIStroke", { Color = WHITE, Transparency = 0.5, Thickness = 2, Parent = imgHolder })
		local img = Util.New("ImageLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, ZIndex = 3, Parent = imgHolder,
		})
		Util.Round(img)
		Assets.Apply(img, opts.Image)
		banner.ImageLabel = img
		rightW = size + 30
	end

	local content = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -(44 + rightW), 1, 0),
		ZIndex = 2, Parent = frame,
	})
	Util.List(content, 4, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	if opts.Icon or opts.Tag then
		local chip = Util.New("Frame", {
			BackgroundColor3 = WHITE, BackgroundTransparency = hasMedia and 0.85 or 0.8, Size = UDim2.fromOffset(0, 24),
			AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = content,
		})
		Util.Round(chip)
		Util.Padding(chip, 0, 10, 0, 8)
		Util.List(chip, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		if opts.Icon then Icons.Create(opts.Icon, { Size = 14, Color = textColor, ZIndex = 3, Parent = chip }) end
		Util.Label({
			Text = tostring(opts.Tag or "VeltroxUI"), TextSize = 12, Weight = Enum.FontWeight.Bold, Color = textColor,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 3, Parent = chip,
		})
	end
	banner.TitleLabel = Util.Label({
		Text = tostring(opts.Title or "Welcome"), TextSize = opts.TitleSize or 24, Weight = Enum.FontWeight.Bold,
		Color = textColor, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
		LayoutOrder = 2, ZIndex = 2, Parent = content,
	})
	banner.DescLabel = Util.Label({
		Text = tostring(opts.Desc or ""), TextSize = 14, Weight = Enum.FontWeight.Medium, Color = textColor,
		TextTransparency = 0.2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
		LayoutOrder = 3, ZIndex = 2, Visible = opts.Desc ~= nil, Parent = content,
	})

	if type(opts.Buttons) == "table" and #opts.Buttons > 0 then
		local row = Util.New("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 4, ZIndex = 2, Parent = content,
		})
		Util.List(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom)
		for i, b in ipairs(opts.Buttons) do
			local primary = b.Variant == "Primary"
			local btn = Util.New("TextButton", {
				Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = WHITE, BackgroundTransparency = primary and 0 or 0.82, LayoutOrder = i, ZIndex = 3, Parent = row,
			})
			Util.Round(btn)
			Util.Padding(btn, 0, 12, 0, 10)
			Util.List(btn, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
			local fg = primary and Color3.fromRGB(15, 15, 18) or WHITE
			if b.Icon then Icons.Create(b.Icon, { Size = 13, Color = fg, ZIndex = 4, Parent = btn }) end
			local l = Util.Label({
				Text = tostring(b.Title or "Button"), TextSize = 13, Weight = Enum.FontWeight.SemiBold, Color = fg,
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 4, Parent = btn,
			})
			btn.MouseButton1Click:Connect(function() Util.SafeCall(b.Callback) end)
		end
		content.Size = UDim2.new(1, -(44 + rightW), 1, -10)
	end

	function banner:SetTitle(t) self.TitleLabel.Text = tostring(t) end
	function banner:SetDesc(t) self.DescLabel.Text = tostring(t) self.DescLabel.Visible = t ~= nil end
	function banner:SetImage(img)
		if self.ImageLabel then Assets.Apply(self.ImageLabel, img) end
	end
	function banner:SetBackground(src)
		if self.BackgroundLabel then Assets.Apply(self.BackgroundLabel, src) end
	end
	function banner:SetVisible(v) frame.Visible = v and true or false end
	function banner:Destroy()
		if self.Animation then self.Animation:Stop() end
		frame:Destroy()
	end
	return banner
end

-- opts: Columns (default 3), Stats = { { Title, Value, Icon, Color = themeKey } }
function M.StatGrid(container, opts)
	opts = opts or {}
	local cols = opts.Columns or 3
	local gap = 8
	local grid = { Type = "StatGrid", Cards = {} }

	local frame = Util.New("Frame", {
		Name = "StatGrid", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = container.Holder,
	})
	-- ceil() leaves a pixel of slack so rounding never pushes the last card onto a new row
	Util.New("UIGridLayout", {
		CellPadding = UDim2.fromOffset(gap, gap),
		CellSize = UDim2.new(1 / cols, -math.ceil(gap * (cols - 1) / cols), 0, opts.CardHeight or 74),
		FillDirectionMaxCells = cols,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = frame,
	})
	grid.Frame = frame

	for i, st in ipairs(opts.Stats or {}) do
		local colorKey = st.Color or "Accent"
		local card = Util.New("Frame", { LayoutOrder = i, ThemeTag = { BackgroundColor3 = "Element" }, Parent = frame })
		Util.Corner(14, card)
		Util.Padding(card, 12, 12, 12, 14)
		local badge = Util.New("Frame", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(30, 30),
			BackgroundTransparency = 0.82, ThemeTag = { BackgroundColor3 = colorKey }, Parent = card,
		})
		Util.Corner(9, badge)
		Icons.Create(st.Icon or "activity", {
			Size = 16, Color = colorKey, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = badge,
		})
		local value = Util.Label({
			Text = tostring(st.Value or "-"), TextSize = 22, Weight = Enum.FontWeight.Bold,
			Size = UDim2.new(1, -36, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
		})
		local title = Util.Label({
			Text = tostring(st.Title or ""), TextSize = 13, Color = "SubText", Weight = Enum.FontWeight.Medium,
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 16),
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
		})
		grid.Cards[i] = { Frame = card, Value = value, Title = title, Key = st.Title }
	end

	-- Set(indexOrTitle, value)
	function grid:Set(key, value)
		for i, c in ipairs(self.Cards) do
			if i == key or c.Key == key then
				c.Value.Text = tostring(value)
				return true
			end
		end
		return false
	end
	function grid:SetVisible(v) frame.Visible = v and true or false end
	function grid:Destroy() frame:Destroy() end
	return grid
end

return M
