-- VertoxUI / Elements / Banner & StatGrid

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")

local M = {}

-- opts: Title, Desc, Icon, Image (asset / rbxthumb), Height, Buttons = { {Title, Icon, Callback} }
function M.Banner(container, opts)
	opts = opts or {}
	local height = opts.Height or 128
	local banner = { Type = "Banner", Title = opts.Title }

	local frame = Util.New("Frame", {
		Name = "Banner", Size = UDim2.new(1, 0, 0, height), ClipsDescendants = true,
		ThemeTag = { BackgroundColor3 = "Accent" }, Parent = container.Holder,
	})
	Util.Corner(18, frame)
	local grad = Util.New("UIGradient", {
		Rotation = 20,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 70, 80)),
		}),
		Parent = frame,
	})
	banner.Frame = frame

	-- decorative orbs
	for i, d in ipairs({ { 1.02, -0.35, 200, 0.82 }, { 0.82, 0.55, 140, 0.88 }, { 0.62, -0.6, 110, 0.9 } }) do
		local orb = Util.New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(d[1], d[2]),
			Size = UDim2.fromOffset(d[3], d[3]), BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = d[4], Parent = frame,
		})
		Util.Round(orb)
	end

	local rightW = 0
	if opts.Image then
		local data = Icons.Get(opts.Image)
		local size = height - 36
		local imgHolder = Util.New("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.5, 0), Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.8, ZIndex = 2, Parent = frame,
		})
		Util.Round(imgHolder)
		Util.New("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.5, Thickness = 2, Parent = imgHolder })
		local img = Util.New("ImageLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = data and data.Image or "",
			ZIndex = 3, Parent = imgHolder,
		})
		Util.Round(img)
		banner.ImageLabel = img
		rightW = size + 30
	end

	local content = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -(44 + rightW), 1, 0),
		ZIndex = 2, Parent = frame,
	})
	Util.List(content, 4, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	if opts.Icon then
		local chip = Util.New("Frame", {
			BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.8, Size = UDim2.fromOffset(0, 24),
			AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = content,
		})
		Util.Round(chip)
		Util.Padding(chip, 0, 10, 0, 8)
		Util.List(chip, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		Icons.Create(opts.Icon, { Size = 14, Color = "AccentText", ZIndex = 3, Parent = chip })
		Util.Label({
			Text = tostring(opts.Tag or "VertoxUI"), TextSize = 12, Weight = Enum.FontWeight.Bold, Color = "AccentText",
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 3, Parent = chip,
		})
	end
	banner.TitleLabel = Util.Label({
		Text = tostring(opts.Title or "Welcome"), TextSize = opts.TitleSize or 24, Weight = Enum.FontWeight.Bold,
		Color = "AccentText", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
		LayoutOrder = 2, ZIndex = 2, Parent = content,
	})
	banner.DescLabel = Util.Label({
		Text = tostring(opts.Desc or ""), TextSize = 14, Weight = Enum.FontWeight.Medium, Color = "AccentText",
		TextTransparency = 0.25, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
		LayoutOrder = 3, ZIndex = 2, Visible = opts.Desc ~= nil, Parent = content,
	})

	function banner:SetTitle(t) self.TitleLabel.Text = tostring(t) end
	function banner:SetDesc(t) self.DescLabel.Text = tostring(t) self.DescLabel.Visible = t ~= nil end
	function banner:SetImage(img)
		if self.ImageLabel then self.ImageLabel.Image = (Icons.Get(img) or {}).Image or "" end
	end
	function banner:SetVisible(v) frame.Visible = v and true or false end
	function banner:Destroy() frame:Destroy() end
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
	Util.New("UIGridLayout", {
		CellPadding = UDim2.fromOffset(gap, gap),
		CellSize = UDim2.new(1 / cols, -gap * (cols - 1) / cols, 0, opts.CardHeight or 74),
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
