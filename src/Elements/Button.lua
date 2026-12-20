-- VeltroxUI / Elements / Button
-- Variants: "Default", "Highlight" (accent outline), "Primary", "Success", "Danger", "Warning", "Lime",
--           "Ghost" (no background, accent text), "Outline" (no background, a thin outline)
-- Confirm = true | { Title, Content, Wait, ConfirmText }: asks "Are you sure?" first; Wait = seconds
--           before the confirm button can be pressed
-- Hold = seconds: press and hold it that long to run it (a bar fills while held)
-- ScreenButton = true (phones and tablets) | "Always": a button for it on the screen as well

local Util = require("Core/Util")
local Locale = require("Core/Locale")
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
	Ghost = { Bg = "Element", Text = "Accent", Sub = "SubText", Icon = "Accent", Clear = true },
	Outline = { Bg = "Element", Text = "Text", Sub = "SubText", Icon = "Text", Stroke = "Stroke", StrokeAlpha = 0.75, Clear = true },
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
		Transparent = variant.Clear,
	}, "Button")
	self.Callback = opts.Callback

	if variant.Hover then self.NoHover = true end
	if variant.Stroke then Util.Stroke(self.Frame, variant.Stroke, variant.StrokeAlpha or 0.55, 1) end
	if variant.Clear then
		-- see-through until hovered
		table.insert(self.Connections, self.Hit.MouseEnter:Connect(function()
			if not self.Locked then Util.Tween(self.Frame, 0.15, { BackgroundTransparency = 0.4 }) end
		end))
		table.insert(self.Connections, self.Hit.MouseLeave:Connect(function()
			Util.Tween(self.Frame, 0.2, { BackgroundTransparency = 1 })
		end))
	end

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
	local function sound()
		-- Sound = "Chime" / asset id / link plays on click; otherwise the UI click sound (if switched on)
		if opts.Sound ~= nil then Sounds.Play(opts.Sound, opts.SoundVolume) else Sounds.PlayUI("Click") end
	end

	-- Confirm: a dialog asks first (in the window; without one it just runs)
	local function press()
		if self.Locked then return end
		local c = opts.Confirm
		if c and self.Window and self.Window.Dialog then
			c = type(c) == "table" and c or {}
			self.Window:Dialog({
				Title = c.Title, Icon = c.Icon or "triangle-alert", Color = c.Color or "Warning",
				Content = c.Content or (opts.Desc and Locale.U(opts.Desc)) or nil,
				OutsideClick = true,
				Buttons = {
					{ Title = c.CancelText or Locale.T("Cancel") },
					{
						Title = c.ConfirmText or self.TitleLabel.Text, Wait = c.Wait,
						Variant = c.Variant or (opts.Variant == "Danger" and "Danger" or "Primary"),
						Callback = function() Util.SafeCall(self.Callback) end,
					},
				},
			})
		else
			Util.SafeCall(self.Callback)
		end
	end

	local hold = tonumber(opts.Hold)
	if hold and hold > 0 then
		-- Hold: a bar fills while it is held; let go early and nothing happens
		local fill = Util.New("Frame", {
			Name = "HoldFill", Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, ZIndex = 1,
			BackgroundTransparency = variant.Hover and 0.75 or 0.8,
			BackgroundColor3 = variant.Hover and Color3.new(1, 1, 1) or Theme.Get("Accent"), Parent = self.Frame,
		})
		Util.Corner(14, fill)
		local token = 0
		local function cancel()
			token = token + 1
			Util.Tween(fill, 0.2, { Size = UDim2.fromScale(0, 1) })
		end
		table.insert(self.Connections, self.Hit.MouseButton1Down:Connect(function()
			if self.Locked then return end
			token = token + 1
			local my = token
			fill.Size = UDim2.fromScale(0, 1)
			Util.Tween(fill, hold, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Linear)
			task.delay(hold, function()
				if token ~= my or self.Locked then return end
				token = token + 1
				sound()
				press()
				Util.Tween(fill, 0.25, { Size = UDim2.fromScale(0, 1) })
			end)
		end))
		table.insert(self.Connections, self.Hit.MouseButton1Up:Connect(cancel))
		table.insert(self.Connections, self.Hit.MouseLeave:Connect(cancel))
		table.insert(self.Connections, self.Hit.InputEnded:Connect(function(input)
			if Util.IsClick(input) then cancel() end
		end))
	else
		table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
			if self.Locked then return end
			sound()
			press()
		end))
	end

	-- a button for it on the screen too
	local sb = opts.ScreenButton
	if sb and (sb == "Always" or Util.IsMobile()) and self.Window and self.Window.ScreenButton then
		self._screenButton = self.Window:ScreenButton({
			Title = opts.Title or "Button", Icon = opts.Icon, Id = opts.Flag or opts.Title, Callback = press,
		})
		self.OnDestroy = function(s)
			if s._screenButton then s._screenButton:Destroy() s._screenButton = nil end
		end
	end

	function self:Fire()
		if not self.Locked then Util.SafeCall(self.Callback) end
	end
	function self:SetCallback(fn) self.Callback = fn end

	return self
end
