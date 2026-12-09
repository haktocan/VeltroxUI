-- VeltroxUI / Elements / Button
-- Variants: "Default", "Highlight" (accent outline), "Primary", "Success", "Danger", "Warning", "Lime"

local Util = require("Core/Util")
local Sounds = require("Core/Sounds")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")

local Variants = {
	Default = { Bg = "Element", Text = "Text", Sub = "SubText", Icon = "Icon" },
	Highlight = { Bg = "Element", Text = "Text", Sub = "SubText", Icon = "Accent", Stroke = "Accent" },
	Primary = { Bg = "Accent", Text = "AccentText", Sub = "AccentText", Icon = "AccentText", Hover = 0.08 },
	Success = { Bg = "Success", Text = "Background", Sub = "Background", Icon = "Background", Hover = 0.08 },
	Danger = { Bg = "Danger", Text = "Knob", Sub = "Knob", Icon = "Knob", Hover = 0.08 },
	Warning = { Bg = "Warning", Text = "Background", Sub = "Background", Icon = "Background", Hover = 0.08 },
	Lime = { Bg = "Highlight", Text = "Background", Sub = "Background", Icon = "Background", Hover = 0.08 },
}

return function(container, opts)
	opts = opts or {}
	local variant = Variants[opts.Variant or "Default"] or Variants.Default
	local centered = opts.Center or (opts.Variant ~= nil and opts.Variant ~= "Default" and opts.Variant ~= "Highlight" and not opts.Desc)
	local hasRightIcon = not centered and opts.RightIcon ~= false

	local self = Base.new(container, {
		Title = opts.Title or "Button",
		Desc = opts.Desc,
		Icon = (not centered) and opts.Icon or nil,
		IconColorKey = variant.Icon,
		RightWidth = hasRightIcon and 22 or 0,
		RightHeight = 22,
		Clickable = true,
		BackgroundKey = variant.Bg,
		TitleColor = variant.Text,
		DescColor = variant.Sub,
	}, "Button")
	self.Callback = opts.Callback

	if variant.Hover then self.NoHover = true end
	if variant.Stroke then Util.Stroke(self.Frame, variant.Stroke, 0.55, 1) end

	if centered then
		self.Texts.Size = UDim2.new(1, 0, 0, 0)
		self.TitleLabel.TextXAlignment = Enum.TextXAlignment.Center
		self.DescLabel.TextXAlignment = Enum.TextXAlignment.Center
		if opts.Icon then
			-- icon + text centered as a row
			self.TitleLabel.AutomaticSize = Enum.AutomaticSize.XY
			self.TitleLabel.Size = UDim2.new(0, 0, 0, 0)
			local row = Util.New("Frame", {
				BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), Parent = self.Texts,
			})
			Util.List(row, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
			Icons.Create(opts.Icon, { Size = 18, Color = variant.Icon, Parent = row })
			self.TitleLabel.Parent = row
			self.TitleLabel.LayoutOrder = 2
		end
	elseif hasRightIcon then
		self.RightIcon = Icons.Create(opts.RightIcon or "mouse-pointer-click", {
			Size = 18, Color = variant.Sub, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Parent = self.Right,
		})
	end

	if variant.Hover then
		table.insert(self.Connections, self.Hit.MouseEnter:Connect(function()
			if self.Locked then return end
			Util.Tween(self.Frame, 0.15, { BackgroundColor3 = Util.Darken(Theme.Get(variant.Bg), variant.Hover) })
		end))
		table.insert(self.Connections, self.Hit.MouseLeave:Connect(function()
			Util.Tween(self.Frame, 0.2, { BackgroundColor3 = Theme.Get(variant.Bg) })
		end))
	end

	local scale = Util.New("UIScale", { Parent = self.Frame })
	table.insert(self.Connections, self.Hit.MouseButton1Down:Connect(function()
		if self.Locked then return end
		Util.Tween(scale, 0.1, { Scale = 0.98 })
	end))
	table.insert(self.Connections, self.Hit.MouseButton1Up:Connect(function()
		Util.Tween(scale, 0.15, { Scale = 1 })
	end))
	table.insert(self.Connections, self.Hit.MouseLeave:Connect(function()
		Util.Tween(scale, 0.15, { Scale = 1 })
	end))
	table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
		if self.Locked then return end
		-- Sound = "Chime" / asset id / link plays on click; otherwise the UI click sound (if switched on)
		if opts.Sound ~= nil then Sounds.Play(opts.Sound, opts.SoundVolume) else Sounds.PlayUI("Click") end
		Util.SafeCall(self.Callback)
	end))

	function self:Fire()
		if not self.Locked then Util.SafeCall(self.Callback) end
	end
	function self:SetCallback(fn) self.Callback = fn end

	return self
end
