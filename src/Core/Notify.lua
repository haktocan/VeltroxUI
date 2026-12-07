-- VertoxUI / Core / Notify
-- Bottom-right stacked toast notifications.

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")

local Notify = {}

local holder

local TypeStyle = {
	Info = { Icon = "info", Color = "Accent" },
	Success = { Icon = "circle-check", Color = "Success" },
	Warning = { Icon = "triangle-alert", Color = "Warning" },
	Error = { Icon = "circle-x", Color = "Danger" },
}

function Notify.Init(screenGui)
	if holder and holder.Parent then return holder end
	holder = Util.New("Frame", {
		Name = "Notifications",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -16),
		Size = UDim2.new(0, 300, 1, -32),
		ZIndex = 100,
		Parent = screenGui,
	})
	Util.List(holder, 8, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
	return holder
end

local order = 0

function Notify.Send(opts)
	opts = opts or {}
	if not holder then return nil end
	local style = TypeStyle[opts.Type or "Info"] or TypeStyle.Info
	local duration = tonumber(opts.Duration) or 5
	order = order + 1

	-- outer wrapper animates height so the stack slides smoothly
	local wrap = Util.New("Frame", {
		Name = "Toast",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		ClipsDescendants = false,
		LayoutOrder = order,
		ZIndex = 100,
		Parent = holder,
	})

	local card = Util.New("CanvasGroup", {
		BackgroundTransparency = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.new(1, 40, 0, 0),
		GroupTransparency = 1,
		ZIndex = 100,
		ThemeTag = { BackgroundColor3 = "Notification" },
		Parent = wrap,
	})
	Util.Corner(14, card)
	Util.Stroke(card, "Stroke", 0.9)
	Util.Padding(card, 12, 12, 14, 12)

	local accentBar = Util.New("Frame", {
		Size = UDim2.new(0, 3, 1, -24),
		Position = UDim2.new(0, -6, 0, 12),
		BorderSizePixel = 0,
		ThemeTag = { BackgroundColor3 = style.Color },
		Parent = card,
	})
	Util.Round(accentBar)

	local row = Util.New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = card,
	})

	local iconBox = Util.New("Frame", {
		Size = UDim2.fromOffset(30, 30),
		BackgroundTransparency = 0.82,
		ThemeTag = { BackgroundColor3 = style.Color },
		Parent = row,
	})
	Util.Corner(9, iconBox)
	Icons.Create(opts.Icon or style.Icon, {
		Size = 16, Color = style.Color, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Parent = iconBox,
	})

	local texts = Util.New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(40, 0),
		Size = UDim2.new(1, -64, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = row,
	})
	Util.List(texts, 2)
	Util.Label({
		Text = tostring(opts.Title or "Notification"), TextSize = 15, Weight = Enum.FontWeight.SemiBold,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Parent = texts,
	})
	if opts.Content and opts.Content ~= "" then
		Util.Label({
			Text = tostring(opts.Content), TextSize = 13, Color = "SubText", Weight = Enum.FontWeight.Regular,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
			LayoutOrder = 2, Parent = texts,
		})
	end

	local closeBtn = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(20, 20), Parent = row,
	})
	Icons.Create("x", { Size = 14, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = closeBtn })

	local progress = Util.New("Frame", {
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 2),
		Position = UDim2.new(0, 0, 1, 12),
		ThemeTag = { BackgroundColor3 = style.Color },
		Parent = card,
	})

	local closed = false
	local toast = {}

	function toast:Close()
		if closed then return end
		closed = true
		Util.Tween(card, 0.3, { GroupTransparency = 1, Position = UDim2.new(1, 40, 0, 0) })
		task.wait(0.2)
		Util.Tween(wrap, 0.25, { Size = UDim2.new(1, 0, 0, 0) })
		task.wait(0.27)
		Theme.Unbind(card)
		wrap:Destroy()
		if opts.OnClose then Util.SafeCall(opts.OnClose) end
	end

	closeBtn.MouseButton1Click:Connect(function() task.spawn(toast.Close, toast) end)

	-- animate in
	task.defer(function()
		local h = card.AbsoluteSize.Y
		if h <= 1 then task.wait() h = card.AbsoluteSize.Y end
		Util.Tween(wrap, 0.25, { Size = UDim2.new(1, 0, 0, h) })
		Util.Tween(card, 0.4, { GroupTransparency = 0, Position = UDim2.new(0, 0, 0, 0) })
		card:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if not closed then wrap.Size = UDim2.new(1, 0, 0, card.AbsoluteSize.Y) end
		end)
		if duration > 0 then
			Util.Tween(progress, duration, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
			task.wait(duration)
			toast:Close()
		end
	end)

	return toast
end

return Notify
