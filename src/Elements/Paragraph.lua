-- VeltroxUI / Elements / Paragraph
-- opts: Title, Desc, Icon, Image, ImageSize, Color ("Accent" | "Success" | "Danger" | ... theme key), Buttons = { {Title, Icon, Callback} }

local Util = require("Core/Util")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")

return function(container, opts)
	opts = opts or {}
	local tinted = opts.Color ~= nil
	local self = Base.new(container, {
		Title = opts.Title or "Paragraph",
		Desc = opts.Desc or opts.Content,
		Icon = opts.Icon,
		IconSize = 20,
		IconColorKey = tinted and opts.Color or "Icon",
	}, "Paragraph")

	if tinted then
		self.Frame.BackgroundTransparency = 0.85
		require("Core/Theme").Bind(self.Frame, { BackgroundColor3 = opts.Color })
		self.BackgroundKey = opts.Color
		Util.Stroke(self.Frame, opts.Color, 0.6)
	end

	if opts.Image then
		local size = opts.ImageSize or 44
		local img = Util.New("ImageLabel", {
			BackgroundTransparency = 1, Image = (Icons.Get(opts.Image) or {}).Image or "",
			Size = UDim2.fromOffset(size, size), LayoutOrder = -1, ScaleType = Enum.ScaleType.Crop, Parent = self.Header,
		})
		Util.Corner(10, img)
		self.Texts.Size = UDim2.new(1, -(size + 10 + (opts.Icon and 28 or 0)), 0, 0)
	end

	if type(opts.Buttons) == "table" and #opts.Buttons > 0 then
		local row = self:AddBody()
		Util.List(row, 8, Enum.FillDirection.Horizontal)
		local n = #opts.Buttons
		for i, b in ipairs(opts.Buttons) do
			local btn = Util.New("TextButton", {
				Text = "", AutoButtonColor = false, Size = UDim2.new(1 / n, -(8 * (n - 1)) / n, 0, 34),
				LayoutOrder = i, ThemeTag = { BackgroundColor3 = b.Variant == "Primary" and "Accent" or "Content" }, Parent = row,
			})
			Util.Corner(10, btn)
			local inner = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = btn })
			Util.List(inner, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
			local textKey = b.Variant == "Primary" and "AccentText" or "Text"
			if b.Icon then Icons.Create(b.Icon, { Size = 15, Color = textKey, Parent = inner }) end
			Util.Label({
				Text = tostring(b.Title or "Button"), TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = textKey,
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = inner,
			})
			btn.MouseButton1Click:Connect(function()
				if not self.Locked then Util.SafeCall(b.Callback) end
			end)
		end
	end

	function self:SetContent(text) self:SetDesc(text) end
	return self
end
