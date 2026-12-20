-- VeltroxUI / Core / Notify
-- Stacked toast notifications.
-- opts: Title, Content, Type ("Info" | "Success" | "Warning" | "Error"), Icon, Image (avatar/logo, any asset source),
--       Duration (seconds, 0 = stays until closed), Buttons = { { Title, Icon, Variant = "Primary", Callback } },
--       Callback (click on the card), OnClose, Color (theme key overriding the type color),
--       Sound (preset name, asset id, link or file; false = silent; default comes from Sounds.Notify),
--       SoundVolume (0 - 1, multiplies the notification volume)

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Assets = require("Core/Assets")
local Sounds = require("Core/Sounds")
local Seasonal = require("Core/Seasonal")

local RunService = game:GetService("RunService")

local Notify = {}

Notify.Position = "BottomRight" -- BottomRight | TopRight | BottomLeft | TopLeft
Notify.Max = 5
Notify.Width = 330
Notify.DefaultSound = nil -- legacy: one sound for every type (use Sounds.Notify instead)

local holder
local active = {}
local order = 0

local TypeStyle = {
	Info = { Icon = "info", Color = "Accent" },
	Success = { Icon = "circle-check", Color = "Success" },
	Warning = { Icon = "triangle-alert", Color = "Warning" },
	Error = { Icon = "circle-x", Color = "Danger" },
}

local function placeHolder()
	if not holder then return end
	local right = Notify.Position:find("Right") ~= nil
	local bottom = Notify.Position:find("Bottom") ~= nil
	holder.AnchorPoint = Vector2.new(right and 1 or 0, bottom and 1 or 0)
	holder.Position = UDim2.new(right and 1 or 0, right and -16 or 16, bottom and 1 or 0, bottom and -16 or 16)
	holder.Size = UDim2.new(0, Notify.Width, 1, -32)
	local layout = holder:FindFirstChildOfClass("UIListLayout")
	if layout then
		layout.HorizontalAlignment = right and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left
		layout.VerticalAlignment = bottom and Enum.VerticalAlignment.Bottom or Enum.VerticalAlignment.Top
	end
end

function Notify.Init(screenGui)
	if holder and holder.Parent then return holder end
	holder = Util.New("Frame", {
		Name = "Notifications",
		BackgroundTransparency = 1,
		ZIndex = 100,
		Parent = screenGui,
	})
	Util.List(holder, 10)
	placeHolder()
	return holder
end

function Notify.SetPosition(pos)
	Notify.Position = pos
	placeHolder()
end

function Notify.Send(opts)
	opts = opts or {}
	if not holder or not holder.Parent then return nil end
	local style = TypeStyle[opts.Type or "Info"] or TypeStyle.Info
	local colorKey = opts.Color or style.Color
	local duration = tonumber(opts.Duration) or 5
	local fromRight = Notify.Position:find("Right") ~= nil
	local slide = fromRight and 60 or -60
	order = order + 1

	-- newest closest to the screen edge
	local bottom = Notify.Position:find("Bottom") ~= nil
	local wrap = Util.New("Frame", {
		Name = "Toast",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = bottom and order or -order,
		ZIndex = 100,
		Parent = holder,
	})

	local card = Util.New("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.fromOffset(slide, 0),
		GroupTransparency = 1,
		BackgroundTransparency = 0.04,
		ZIndex = 100,
		ThemeTag = { BackgroundColor3 = "Notification" },
		Parent = wrap,
	})
	Util.Corner(16, card)
	Util.Stroke(card, "Stroke", 0.9)
	Util.NativeShadow(card, { Transparency = 0.6, Blur = 18, Y = 6 })
	-- holidays: a small corner picture and a string of lights on the card
	local festive = Seasonal.NotifyStyle()
	if festive then Seasonal.Safe(Seasonal.DecorateCard, card, nil, festive, { Scale = 0.7, HatOffset = Vector2.new(2, 7), Corner = 16 }) end

	-- soft accent glow on the leading edge
	local glow = Util.New("Frame", {
		BorderSizePixel = 0, Size = UDim2.new(0.55, 0, 1, 0), BackgroundTransparency = 0,
		ThemeTag = { BackgroundColor3 = colorKey }, Parent = card,
	})
	Util.New("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(1, 1) }),
		Parent = glow,
	})
	local bar = Util.New("Frame", {
		BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 14), Size = UDim2.new(0, 3, 1, -28),
		ThemeTag = { BackgroundColor3 = colorKey }, Parent = card,
	})
	Util.Round(bar)

	local inner = Util.New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card,
	})
	Util.Padding(inner, 14, 14, 16, 16)
	Util.List(inner, 10)

	-- header row: icon/image, texts, close
	local row = Util.New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = inner,
	})
	local leadSize = opts.Image and 40 or 34
	local lead = Util.New("Frame", {
		Size = UDim2.fromOffset(leadSize, leadSize), BackgroundTransparency = opts.Image and 1 or 0.82,
		ThemeTag = { BackgroundColor3 = colorKey }, Parent = row,
	})
	if opts.Image then
		Util.Round(lead)
		local img = Util.New("ImageLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, Parent = lead,
		})
		Util.Round(img)
		Util.Stroke(img, colorKey, 0.3, 1.5)
		Assets.Apply(img, opts.Image)
	else
		Util.Corner(11, lead)
		Icons.Create(opts.Icon or style.Icon, {
			Size = 18, Color = colorKey, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = lead,
		})
	end

	local texts = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(leadSize + 12, 0), Size = UDim2.new(1, -(leadSize + 40), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = row,
	})
	Util.List(texts, 3)
	Util.New("UISizeConstraint", { MinSize = Vector2.new(0, leadSize), Parent = texts })
	local titleLabel = Util.Label({
		Text = tostring(opts.Title or "Notification"), TextSize = 15, Weight = Enum.FontWeight.Bold,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Parent = texts,
	})
	local contentLabel = Util.Label({
		Text = tostring(opts.Content or ""), TextSize = 13, Color = "SubText", Weight = Enum.FontWeight.Regular,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 2,
		Visible = opts.Content ~= nil and opts.Content ~= "", Parent = texts,
	})

	local closeBtn = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 4, 0, -2), Size = UDim2.fromOffset(24, 24), ZIndex = 3, Parent = row,
	})
	Util.Round(closeBtn)
	Theme.Bind(closeBtn, { BackgroundColor3 = "ElementHover" })
	Icons.Create("x", { Size = 14, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = closeBtn })
	closeBtn.MouseEnter:Connect(function() Util.Tween(closeBtn, 0.15, { BackgroundTransparency = 0 }) end)
	closeBtn.MouseLeave:Connect(function() Util.Tween(closeBtn, 0.15, { BackgroundTransparency = 1 }) end)

	local toast = { Closed = false }

	-- action buttons
	if type(opts.Buttons) == "table" and #opts.Buttons > 0 then
		local btnRow = Util.New("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), LayoutOrder = 2, Parent = inner,
		})
		local n = math.min(#opts.Buttons, 3)
		Util.List(btnRow, 8, Enum.FillDirection.Horizontal)
		for i = 1, n do
			local b = opts.Buttons[i]
			local primary = b.Variant == "Primary" or (b.Variant == nil and i == 1 and n > 1)
			local bg = primary and colorKey or "Element"
			local fg = primary and (colorKey == "Accent" and "AccentText" or "Background") or "Text"
			local btn = Util.New("TextButton", {
				Text = "", AutoButtonColor = false, Size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0), LayoutOrder = i,
				ThemeTag = { BackgroundColor3 = bg }, Parent = btnRow,
			})
			Util.Corner(10, btn)
			local c = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = btn })
			Util.List(c, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
			if b.Icon then Icons.Create(b.Icon, { Size = 14, Color = fg, Parent = c }) end
			Util.Label({
				Text = tostring(b.Title or "OK"), TextSize = 13, Weight = Enum.FontWeight.SemiBold, Color = fg,
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = c,
			})
			btn.MouseButton1Click:Connect(function()
				Util.SafeCall(b.Callback)
				if b.KeepOpen ~= true then task.spawn(toast.Close, toast) end
			end)
		end
	end

	-- progress
	local track = Util.New("Frame", {
		BackgroundTransparency = 0.9, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 3), LayoutOrder = 3,
		Visible = duration > 0, ThemeTag = { BackgroundColor3 = "Stroke" }, Parent = inner,
	})
	Util.Round(track)
	local fill = Util.New("Frame", {
		BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ThemeTag = { BackgroundColor3 = colorKey }, Parent = track,
	})
	Util.Round(fill)

	-- click on the card body
	local hover = false
	local hit = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = card,
	})
	hit.MouseEnter:Connect(function() hover = true end)
	hit.MouseLeave:Connect(function() hover = false end)
	if opts.Callback then
		hit.MouseButton1Click:Connect(function()
			Util.SafeCall(opts.Callback)
			task.spawn(toast.Close, toast)
		end)
	end
	-- keep foreground controls above the hit area
	for _, d in ipairs({ row, closeBtn }) do d.ZIndex = 2 end
	inner.ZIndex = 2

	function toast:Close()
		if self.Closed then return end
		self.Closed = true
		for i, t in ipairs(active) do if t == self then table.remove(active, i) break end end
		Util.Tween(card, 0.25, { GroupTransparency = 1, Position = UDim2.fromOffset(slide, 0) })
		task.wait(0.18)
		Util.Tween(wrap, 0.25, { Size = UDim2.new(1, 0, 0, 0) })
		task.wait(0.27)
		wrap:Destroy()
		if opts.OnClose then Util.SafeCall(opts.OnClose) end
	end
	function toast:SetTitle(t) titleLabel.Text = tostring(t) end
	function toast:SetContent(t)
		contentLabel.Text = tostring(t or "")
		contentLabel.Visible = t ~= nil and t ~= ""
	end

	closeBtn.MouseButton1Click:Connect(function() task.spawn(toast.Close, toast) end)

	table.insert(active, toast)
	while #active > Notify.Max do
		local oldest = table.remove(active, 1)
		task.spawn(oldest.Close, oldest)
	end

	local sound = opts.Sound
	if sound == nil then sound = Notify.DefaultSound end
	Sounds.PlayNotify(TypeStyle[opts.Type or "Info"] and (opts.Type or "Info") or "Info", sound, opts.SoundVolume)

	task.defer(function()
		local h = card.AbsoluteSize.Y
		if h <= 1 then task.wait() h = card.AbsoluteSize.Y end
		Util.Tween(wrap, 0.3, { Size = UDim2.new(1, 0, 0, h) })
		Util.Tween(card, 0.45, { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
		card:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if not toast.Closed then wrap.Size = UDim2.new(1, 0, 0, card.AbsoluteSize.Y) end
		end)
		if duration <= 0 then return end
		local remaining = duration
		while remaining > 0 and not toast.Closed do
			local dt = RunService.Heartbeat:Wait()
			if not hover then
				remaining = remaining - dt
				fill.Size = UDim2.fromScale(math.max(remaining / duration, 0), 1)
			end
		end
		toast:Close()
	end)

	return toast
end

return Notify
