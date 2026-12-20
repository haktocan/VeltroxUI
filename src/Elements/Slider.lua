-- VeltroxUI / Elements / Slider
-- opts: Title, Desc, Icon, Min, Max, Default, Step, Suffix, Flag, Callback
--       (WindUI-style opts.Value = { Min, Max, Default } also accepted)

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Base = require("Elements/Base")

return function(container, opts)
	opts = opts or {}
	local v = type(opts.Value) == "table" and opts.Value or {}
	local min = tonumber(opts.Min or v.Min) or 0
	local max = tonumber(opts.Max or v.Max) or 100
	local step = tonumber(opts.Step) or 1
	local suffix = opts.Suffix or ""

	local self = Base.new(container, {
		Title = opts.Title or "Slider",
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = 64,
		RightHeight = 26,
	}, "Slider")
	self.Min, self.Max, self.Step = min, max, step
	self.Callback = opts.Callback

	local function round(x)
		local r = math.floor((x - min) / step + 0.5) * step + min
		r = math.clamp(r, min, max)
		local decimals = tostring(step):match("%.(%d+)")
		if decimals then
			local m = 10 ^ #decimals
			r = math.floor(r * m + 0.5) / m
		end
		return r
	end
	self.Value = round(tonumber(opts.Default or v.Default) or min)

	local box = Base.Pill(self.Right, { Color = "Content" })
	local valueBox = Util.New("TextBox", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ClearTextOnFocus = false,
		FontFace = Util.Font(Enum.FontWeight.SemiBold),
		TextSize = 13,
		ThemeTag = { TextColor3 = "Text" },
		Parent = box,
	})

	local body = self:AddBody(18)
	local hit = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1), Parent = body,
	})
	local track = Util.New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 6), ThemeTag = { BackgroundColor3 = "Toggle" }, Parent = hit,
	})
	Util.Round(track)
	local fill = Util.New("Frame", {
		Size = UDim2.fromScale(0, 1), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = track,
	})
	Util.Round(fill)
	local knob = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(16, 16), ThemeTag = { BackgroundColor3 = "Knob" }, ZIndex = 2, Parent = track,
	})
	Util.Round(knob)
	local knobScale = Util.New("UIScale", { Parent = knob })

	local function fmt(x)
		return tostring(x) .. suffix
	end

	local function render(instant)
		local alpha = (max == min) and 0 or (self.Value - min) / (max - min)
		local t = instant and 0 or 0.12
		Util.Tween(fill, t, { Size = UDim2.fromScale(alpha, 1) }, Enum.EasingStyle.Quad)
		Util.Tween(knob, t, { Position = UDim2.new(alpha, 0, 0.5, 0) }, Enum.EasingStyle.Quad)
		valueBox.Text = fmt(self.Value)
	end
	render(true)

	function self:Set(value, silent)
		value = round(tonumber(value) or self.Value)
		local changed = value ~= self.Value
		self.Value = value
		render(false)
		if changed then self:_changed() end
		if changed and not silent then Util.SafeCall(self.Callback, value) end
	end
	function self:Get() return self.Value end
	function self:SetMin(x) min = x self.Min = x self:Set(self.Value, true) end
	function self:SetMax(x) max = x self.Max = x self:Set(self.Value, true) end
	function self:SetCallback(fn) self.Callback = fn end

	local dragConns = Util.MakeSlider(hit, function(alpha)
		if self.Locked then return end
		Util.Tween(knobScale, 0.12, { Scale = 1.2 })
		self:Set(min + (max - min) * alpha)
	end, function()
		Util.Tween(knobScale, 0.15, { Scale = 1 })
	end)
	for _, c in ipairs(dragConns) do table.insert(self.Connections, c) end

	table.insert(self.Connections, valueBox.FocusLost:Connect(function()
		if self.Locked then valueBox.Text = fmt(self.Value) return end
		local n = tonumber((valueBox.Text:gsub("[^%d%.%-]", "")))
		if n then self:Set(n) end
		valueBox.Text = fmt(self.Value)
	end))

	self:_flag(opts)
	return self
end
