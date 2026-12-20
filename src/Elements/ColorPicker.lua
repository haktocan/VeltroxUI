-- VeltroxUI / Elements / ColorPicker
-- opts: Title, Desc, Icon, Default (Color3 or "#hex"), Flag, Callback(Color3, transparency)
--       Transparency = 0 - 1: adds a see-through slider (0 = solid); the callback gets it second

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Base = require("Elements/Base")

return function(container, opts)
	opts = opts or {}
	local self = Base.new(container, {
		Title = opts.Title or "Color",
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = 40,
		RightHeight = 26,
		Clickable = true,
	}, "Colorpicker")
	self.Callback = opts.Callback
	self.Opened = false

	local start = Util.FromHex(opts.Default) or Color3.fromRGB(62, 214, 232)
	local h, s, v = start:ToHSV()
	self.Value = start
	local alpha = tonumber(opts.Transparency)
	local hasAlpha = alpha ~= nil
	if hasAlpha then alpha = math.clamp(alpha, 0, 1) end
	self.Transparency = alpha

	-- the swatch sits on a checkerboard, so a see-through colour looks see-through
	-- (a CanvasGroup clips the checkerboard to the rounded corners)
	local swatchBox = Util.New(hasAlpha and "CanvasGroup" or "Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(40, 26),
		BackgroundTransparency = 1, Parent = self.Right,
	})
	Util.Corner(8, swatchBox)
	if hasAlpha then Util.Checker(swatchBox, 6, 4) end
	local swatch = Util.New("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = start, ZIndex = 2, Parent = swatchBox,
	})
	Util.Corner(8, swatch)
	Util.Stroke(swatch, "Stroke", 0.85)

	local body = self:AddBody(0)
	body.ClipsDescendants = true
	body.Visible = false
	local panelH = hasAlpha and 208 or 186
	local bottomY = hasAlpha and 184 or 162

	local sv = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 130),
		BackgroundColor3 = Color3.fromHSV(h, 1, 1), Parent = body,
	})
	Util.Corner(10, sv)
	local white = Util.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = sv })
	Util.Corner(10, white)
	Util.New("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		Parent = white,
	})
	local black = Util.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 2, Parent = sv })
	Util.Corner(10, black)
	Util.New("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }),
		Parent = black,
	})
	local svKnob = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, ZIndex = 3, Parent = sv,
	})
	Util.Round(svKnob)
	Util.New("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, Parent = svKnob })

	local hue = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(0, 140), Size = UDim2.new(1, 0, 0, 12),
		BackgroundColor3 = Color3.new(1, 1, 1), Parent = body,
	})
	Util.Round(hue)
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 6) % 1, 1, 1)))
	end
	keys[#keys] = ColorSequenceKeypoint.new(1, Color3.fromHSV(0, 1, 1))
	Util.New("UIGradient", { Color = ColorSequence.new(keys), Parent = hue })
	local hueKnob = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(h, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Color3.new(1, 1, 1), Parent = hue,
	})
	Util.Round(hueKnob)

	-- see-through slider: the colour fades out over a checkerboard
	local alphaBar, alphaFill, alphaKnob
	if hasAlpha then
		alphaBar = Util.New("TextButton", {
			Name = "Transparency", Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(0, 162),
			Size = UDim2.new(1, 0, 0, 12), BackgroundTransparency = 1, Parent = body,
		})
		local track = Util.New("CanvasGroup", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = alphaBar })
		Util.Round(track)
		Util.Checker(track, 9, 2)
		alphaFill = Util.New("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = track })
		Util.Round(alphaFill)
		Util.New("UIGradient", {
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
			Parent = alphaFill,
		})
		alphaKnob = Util.New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(alpha, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16),
			BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = alphaBar,
		})
		Util.Round(alphaKnob)
		Util.New("UIStroke", { Color = Color3.fromRGB(40, 40, 40), Transparency = 0.6, Parent = alphaKnob })
	end

	local bottom = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, bottomY), Size = UDim2.new(1, 0, 0, 24), Parent = body,
	})
	local hexPill = Base.Pill(bottom, { Color = "Content", Size = UDim2.new(0, 110, 1, 0) })
	local hexBox = Util.New("TextBox", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "", ClearTextOnFocus = false,
		FontFace = Util.Font(Enum.FontWeight.SemiBold), TextSize = 13, ThemeTag = { TextColor3 = "Text" }, Parent = hexPill,
	})
	local rgbLabel = Util.Label({
		Text = "", TextSize = 13, Color = "SubText", Position = UDim2.fromOffset(122, 0), Size = UDim2.new(1, -122, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = bottom,
	})

	local function render(fire)
		local c = Color3.fromHSV(h, s, v)
		self.Value = c
		swatch.BackgroundColor3 = c
		sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svKnob.Position = UDim2.new(s, 0, 1 - v, 0)
		hueKnob.Position = UDim2.new(h, 0, 0.5, 0)
		hexBox.Text = Util.ToHex(c)
		rgbLabel.Text = string.format("RGB %d, %d, %d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
		if hasAlpha then
			self.Transparency = alpha
			swatch.BackgroundTransparency = alpha
			alphaFill.BackgroundColor3 = c
			alphaKnob.Position = UDim2.new(alpha, 0, 0.5, 0)
			-- how solid it is first: in a narrow column the end of the line is cut off
			rgbLabel.Text = string.format("%d%%  ·  %s", math.floor((1 - alpha) * 100 + 0.5), rgbLabel.Text)
		end
		self:_changed()
		if fire then Util.SafeCall(self.Callback, c, alpha) end
	end
	render(false)

	for _, c in ipairs(Util.MakeSlider(sv, function(ax, ay)
		if self.Locked then return end
		s, v = ax, 1 - ay
		render(true)
	end)) do table.insert(self.Connections, c) end
	for _, c in ipairs(Util.MakeSlider(hue, function(ax)
		if self.Locked then return end
		h = math.clamp(ax, 0, 0.999)
		render(true)
	end)) do table.insert(self.Connections, c) end

	if hasAlpha then
		for _, c in ipairs(Util.MakeSlider(alphaBar, function(ax)
			if self.Locked then return end
			alpha = math.floor(ax * 100 + 0.5) / 100
			render(true)
		end)) do table.insert(self.Connections, c) end
	end

	table.insert(self.Connections, hexBox.FocusLost:Connect(function()
		local c = Util.FromHex(hexBox.Text)
		if c and not self.Locked then
			h, s, v = c:ToHSV()
			render(true)
		else
			render(false)
		end
	end))

	function self:Open()
		if self.Locked or self.Opened then return end
		self.Opened = true
		body.Visible = true
		Util.Tween(body, 0.25, { Size = UDim2.new(1, 0, 0, panelH) })
	end
	function self:Close()
		if not self.Opened then return end
		self.Opened = false
		Util.Tween(body, 0.2, { Size = UDim2.new(1, 0, 0, 0) })
		task.delay(0.21, function() if not self.Opened then body.Visible = false end end)
	end
	-- Set(Color3 | "#hex" | { Color = ..., Transparency = ... }, silent); "#RRGGBBTT" carries the transparency too
	function self:Set(color, silent)
		local t
		if type(color) == "table" then
			color, t = color.Color, color.Transparency
		elseif type(color) == "string" then
			local hex = color:gsub("#", "")
			if #hex == 8 then
				t = (tonumber(hex:sub(7, 8), 16) or 0) / 255
				color = "#" .. hex:sub(1, 6)
			end
		end
		local c = Util.FromHex(color)
		if not c then return end
		h, s, v = c:ToHSV()
		if hasAlpha and tonumber(t) then alpha = math.clamp(tonumber(t), 0, 1) end
		render(not silent)
	end
	function self:SetTransparency(t, silent)
		if not hasAlpha then return end
		alpha = math.clamp(tonumber(t) or 0, 0, 1)
		render(not silent)
	end
	function self:GetTransparency() return self.Transparency end
	function self:Get() return self.Value end
	-- what configs keep: the colour, and how see-through it is when it has the slider
	function self:SaveValue()
		if hasAlpha then return { Color = self.Value, Transparency = self.Transparency } end
		return self.Value
	end
	function self:SetCallback(fn) self.Callback = fn end
	function self:OnLockChanged(locked) if locked then self:Close() end end

	self.Hit.Size = UDim2.new(1, 0, 0, 0)
	local function syncHit() self.Hit.Size = UDim2.new(1, 0, 0, self.Header.AbsoluteSize.Y + 26) end
	syncHit()
	table.insert(self.Connections, self.Header:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncHit))
	table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
		if self.Opened then self:Close() else self:Open() end
	end))

	self:_flag(opts)
	return self
end
