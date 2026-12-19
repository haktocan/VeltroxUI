-- VeltroxUI / Core / Seasonal
-- Christmas decorations: a string of glass bulbs that glow and light up the window, a Santa
-- hat, holly, little sparkles and falling snow. They show on the window, the key screen, the
-- loading screen, notifications and the open button.
--
-- On by default from 1 December to 6 January (Seasonal.Default = "Auto"), so scripts written
-- before this version keep working unchanged and simply get the decorations in season.
--
--   CreateWindow({ Decorations = "Auto" })       -- the default: Christmas in season, nothing otherwise
--   CreateWindow({ Decorations = "Christmas" })  -- always on
--   CreateWindow({ Decorations = false })        -- never
--   Window:SetDecorations({
--       Lights = true, Hat = true, Holly = true,
--       Snow = "Front",            -- "Front" (over the menu) | "Back" (behind it) | "Screen" | false
--       SnowAmount = 26,
--       Mode = "Twinkle",          -- "Twinkle" | "Chase" | "Fade" | "Steady"
--       Glow = true,               -- coloured light from the bulbs falls on the window
--       Sparkles = true,           -- tiny glints around the bulbs
--       SnowCap = true,            -- snow piled up along the top edge
--       Swing = true,              -- bulbs and hat swing when the window moves or the mouse brushes them
--       Colors = { Color3, ... },  -- your own bulb colours
--   })
--   VeltroxUI.Seasonal.Default = false   -- before CreateWindow: no decorations unless asked for
--   VeltroxUI.Seasonal.Lite = true       -- fewer snowflakes, fewer light updates (on by default on phones and tablets)
--
-- All the pictures are in one small file (assets/seasonal/atlas-2.png), downloaded once while the
-- library loads and then read from disk. It needs getcustomasset; without it the bulbs are drawn
-- with frames and the snowflakes are round. A decoration that fails never stops the hub.

local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Assets = require("Core/Assets")

local Seasonal = {}

Seasonal.BaseURL = "https://raw.githubusercontent.com/haktocan/VeltroxUI/main/assets/seasonal/"
Seasonal.Default = "Auto"
Seasonal.Presets = {
	Christmas = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 26,
		Mode = "Twinkle", Glow = true, Sparkles = true, SnowCap = true,
	},
}
Seasonal.Modes = { "Twinkle", "Chase", "Fade", "Steady" }
-- phones and tablets: fewer snowflakes and 20 light updates a second instead of 30
Seasonal.Lite = UIS.TouchEnabled and not UIS.KeyboardEnabled
Seasonal.SnowLayers = { "Front", "Back", "Screen" }
-- same order as the bulbs in bulbs.png
Seasonal.BulbColors = {
	Color3.fromRGB(255, 196, 64),  -- warm yellow
	Color3.fromRGB(242, 66, 76),   -- red
	Color3.fromRGB(70, 206, 112),  -- green
	Color3.fromRGB(72, 152, 255),  -- blue
	Color3.fromRGB(255, 142, 52),  -- orange
}
-- settings of the decorations on screen: windows set it, notifications follow it
-- (nil = no window yet, so Default decides; false = switched off)
Seasonal.Current = nil

-- 1 December - 6 January
function Seasonal.IsChristmas(date)
	date = date or os.date("*t")
	return date.month == 12 or (date.month == 1 and date.day <= 6)
end

-- spec -> full settings table, or nil when nothing should show
function Seasonal.Normalize(spec)
	if spec == "Auto" or spec == "auto" then
		if not Seasonal.IsChristmas() then return nil end
		spec = "Christmas"
	end
	if spec == true or type(spec) == "string" then spec = { Style = spec == true and "Christmas" or spec } end
	if type(spec) ~= "table" then return nil end
	if spec.Auto and not Seasonal.IsChristmas() then return nil end
	local out = {}
	for k, v in pairs(Seasonal.Presets[spec.Style or "Christmas"] or Seasonal.Presets.Christmas) do out[k] = v end
	for k, v in pairs(spec) do out[k] = v end
	-- the snow cap comes with the lights, hat and holly unless asked for (1.5.0 tables stay as they were)
	if spec.SnowCap == nil then out.SnowCap = (out.Lights or out.Hat or out.Holly) and true or false end
	if out.Snow == true then out.Snow = "Front" end
	if out.Snow ~= false and not table.find(Seasonal.SnowLayers, out.Snow) then out.Snow = false end
	if out.Twinkle == false then out.Mode = "Steady" end -- 1.5 beta option
	if not table.find(Seasonal.Modes, out.Mode) then out.Mode = "Twinkle" end
	if not (out.Lights or out.Hat or out.Holly or out.Snow or out.SnowCap) then return nil end
	return out
end

-- what a window with this Decorations option (nil = the default) shows
function Seasonal.Resolve(spec)
	if spec == nil then spec = Seasonal.Default end
	return Seasonal.Normalize(spec)
end

-- runs fn(...) and returns its result; an error only prints a warning, so a decoration that
-- fails never stops a window, key screen or notification from opening
function Seasonal.Safe(fn, ...)
	local ok, res = pcall(fn, ...)
	if ok then return res end
	warn("[VeltroxUI] decorations: " .. tostring(res))
	return nil
end

-- One Heartbeat drives every decoration ------------------------------------------------------
local tickers = {}
local tickConn
local clock = 0

local renderers = {}
local renderConn

-- runs right before each frame is drawn: layers that follow a card stay exactly on it while it moves
local function trackRender(fn)
	renderers[fn] = true
	if not renderConn then
		renderConn = RunService.RenderStepped:Connect(function()
			for f in pairs(renderers) do
				local ok, err = pcall(f)
				if not ok then
					renderers[f] = nil
					warn("[VeltroxUI] decorations: " .. tostring(err))
				end
			end
			if next(renderers) == nil and renderConn then
				renderConn:Disconnect()
				renderConn = nil
			end
		end)
	end
	return { Disconnect = function() renderers[fn] = nil end }
end

local function track(fn)
	tickers[fn] = true
	if not tickConn then
		tickConn = RunService.Heartbeat:Connect(function(dt)
			clock = clock + dt
			local still = (Util.AnimationSpeed or 1) <= 0
			for f in pairs(tickers) do
				local ok, err = pcall(f, dt, clock, still)
				if not ok then
					tickers[f] = nil
					warn("[VeltroxUI] decorations: " .. tostring(err))
				end
			end
			if next(tickers) == nil and tickConn then
				tickConn:Disconnect()
				tickConn = nil
			end
		end)
	end
	return { Disconnect = function() tickers[fn] = nil end }
end

-- Pictures -------------------------------------------------------------------------------------
-- where each picture sits in the atlas: x, y, width, height (keep in step with tools/make_seasonal.py)
local ATLAS = {
	["santa-hat"] = { 4, 4, 128, 128 },
	holly = { 140, 4, 128, 128 },
	bulbs = { 276, 4, 200, 64 },        -- five bulbs, 40 x 64 each
	glow = { 276, 76, 64, 64 },
	sparkle = { 348, 76, 32, 32 },
	snowflake = { 388, 76, 32, 32 },
	["cap-left"] = { 4, 140, 52, 48 },
	["cap-middle"] = { 72, 140, 360, 48 },
	["cap-right"] = { 444, 140, 52, 48 },
}
Seasonal.Atlas = ATLAS

-- players keep a downloaded copy: give the file a new name when the art changes
Seasonal.AtlasFile = "atlas-2.png"

local atlasId, atlasFor          -- content id of the atlas, and the URL it came from
local waiting, loading, failedAt = {}, false, nil

-- fn(id) once the atlas is available: right away when it already is, so nothing flickers
local onAtlas
function onAtlas(fn)
	local url = Seasonal.BaseURL .. Seasonal.AtlasFile
	if atlasId and atlasFor == url then fn(atlasId) return end
	table.insert(waiting, fn)
	if loading then return end
	if failedAt and os.clock() - failedAt < 30 then return end -- don't hammer a link that just failed
	loading = true
	task.spawn(function()
		local ok, id = pcall(Assets.Resolve, url, "image")
		loading = false
		if ok and type(id) == "string" and id ~= "" and url == Seasonal.BaseURL .. Seasonal.AtlasFile then
			atlasId, atlasFor, failedAt = id, url, nil
		else
			failedAt = os.clock()
		end
		local list = waiting
		waiting = {}
		if atlasId then
			for _, f in ipairs(list) do task.spawn(f, atlasId) end
		elseif not failedAt and #list > 0 then
			-- BaseURL changed while the old link was loading: load the new one
			for _, f in ipairs(list) do onAtlas(f) end
		end
	end)
end

-- start the download early (the library does this while it loads, in season)
function Seasonal.Preload()
	onAtlas(function() end)
end

-- point an ImageLabel at one picture of the atlas (column picks a bulb)
local function usePicture(img, id, name, column)
	local r = ATLAS[name]
	if not r then return end
	img.Image = id
	if name == "bulbs" then
		img.ImageRectOffset = Vector2.new(r[1] + ((column or 1) - 1) * 40, r[2])
		img.ImageRectSize = Vector2.new(40, 64)
	else
		img.ImageRectOffset = Vector2.new(r[1], r[2])
		img.ImageRectSize = Vector2.new(r[3], r[4])
	end
end

local function frame(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 0
	props.BorderSizePixel = 0
	props.Active = false
	return Util.New("Frame", props)
end

-- an ImageLabel showing one picture of the atlas ("santa-hat", "holly", ...); it fades in if
-- the atlas is still downloading
function Seasonal.Picture(name, props)
	name = tostring(name):gsub("%.png$", "")
	local target = props.ImageTransparency or 0
	props.BackgroundTransparency = 1
	props.Active = false
	props.ImageTransparency = 1
	local img = Util.New("ImageLabel", props)
	local now = true
	onAtlas(function(id)
		if not now and not img.Parent then return end
		usePicture(img, id, name)
		img:SetAttribute("Loaded", true)
		if now then img.ImageTransparency = target else Util.Tween(img, 0.4, { ImageTransparency = target }) end
	end)
	now = false
	return img
end

-- Swing --------------------------------------------------------------------------------------
-- What hangs from the window swings like a pendulum: when the window (or card) starts moving,
-- speeds up or stops, the bulbs lag behind, swing back and settle. Angles are in degrees.
local function newSwing(stiff, damp, gain, limit)
	return { A = 0, V = 0, Stiff = stiff, Damp = damp, Gain = gain, Limit = limit }
end

-- one step; ax = horizontal acceleration of the holder on screen (pixels/s²)
local function stepSwing(w, ax, dt)
	dt = math.min(dt, 1 / 20)
	w.V = w.V + (w.Gain * ax - w.Stiff * w.A - w.Damp * w.V) * dt
	w.A = w.A + w.V * dt
	if w.A > w.Limit then
		w.A, w.V = w.Limit, math.min(w.V, 0)
	elseif w.A < -w.Limit then
		w.A, w.V = -w.Limit, math.max(w.V, 0)
	end
	return w.A
end

-- horizontal acceleration of a GuiObject on screen, smoothed: drags move in uneven steps
local function newMotion(inst)
	return { Inst = inst, X = nil, V = 0, At = 0 }
end

local function stepMotion(m, dt)
	local x = m.Inst.AbsolutePosition.X
	local now = os.clock()
	local gap = now - m.At
	m.At = now
	-- first look, or not looked at for a while (hidden, minimized): start again from here
	if not m.X or dt <= 0 or gap > 0.25 then
		m.X, m.V = x, 0
		return 0
	end
	local v = (x - m.X) / dt
	m.X = x
	if math.abs(v) > 8000 then
		-- a jump, not a drag (shown again somewhere else, screen resized): no swing
		m.V = 0
		return 0
	end
	local nv = m.V + (v - m.V) * math.min(1, dt * 14)
	local a = (nv - m.V) / dt
	m.V = nv
	return a
end

-- Lights ---------------------------------------------------------------------------------------
local BULB = Vector2.new(11, 18)   -- shown size of a bulb

-- A string of lights along the top edge of `holder` (a frame that does not clip).
-- o.Left / o.Right: free space at the corners, o.Scale: size, o.Spill: a frame that clips,
-- where the light of each bulb falls (the window or the card under the lights).
local function newLights(holder, cfg, o)
	local L = { Bulbs = {}, Sparkles = {}, Width = nil }
	local s = o.Scale or 1
	local rng = Random.new()
	local colors = cfg.Colors or Seasonal.BulbColors
	local useSprite = cfg.Colors == nil
	local wireColor = cfg.WireColor or Color3.fromRGB(22, 42, 30)
	local layer = frame({ Name = "Lights", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), ZIndex = 2, Parent = holder })
	-- zero-height layers: only the pictures themselves sit over the window, never a full-size frame
	local spill = o.Spill and frame({
		Name = "VeltroxBulbLight", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), ZIndex = o.SpillZ or 58, Parent = o.Spill,
	})
	L.Layer, L.SpillLayer = layer, spill

	function L.Build(width)
		L.Width = width
		layer:ClearAllChildren()
		if spill then spill:ClearAllChildren() end
		table.clear(L.Bulbs)
		table.clear(L.Sparkles)
		local left, right = o.Left or 20 * s, width - (o.Right or 20 * s)
		if right - left < 50 * s then return end
		local count = math.max(2, math.floor((right - left) / (44 * s) + 0.5))
		local span = (right - left) / count
		local wireY, sag = -6 * s, 6 * s
		local function point(x0, t) return x0 + span * t, wireY + sag * 4 * t * (1 - t) end
		local function pin(x)
			local p = frame({
				Name = "Clip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, wireY),
				Size = UDim2.fromOffset(4 * s + 1, 4 * s + 1), BackgroundColor3 = wireColor, ZIndex = 2, Parent = layer,
			})
			Util.Round(p)
		end

		for i = 0, count - 1 do
			local x0 = left + span * i
			-- the wire sags between two clips; a few straight pieces follow the curve
			for st = 0, 7 do
				local ax, ay = point(x0, st / 8)
				local bx, by = point(x0, (st + 1) / 8)
				local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
				frame({
					Name = "Wire", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((ax + bx) / 2, (ay + by) / 2),
					Size = UDim2.fromOffset(len + 1, math.max(2, 2 * s)), Rotation = math.deg(math.atan2(by - ay, bx - ax)),
					BackgroundColor3 = wireColor, ZIndex = 1, Parent = layer,
				})
			end
			pin(x0)

			-- the bulb hangs from the lowest point; its frame is twice its height so that
			-- rotating it swings the bulb around the point where it hangs
			local hx, hy = point(x0, 0.5)
			local ci = i % #colors + 1
			local color = colors[ci]
			local bw, bh = BULB.X * s, BULB.Y * s
			local pivot = frame({
				Name = "Bulb", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(hx, hy),
				Size = UDim2.fromOffset(bw, bh * 2), ZIndex = 3, Parent = layer,
			})
			local b = {
				Pivot = pivot, Color = color, Dim = color:Lerp(Color3.new(0, 0, 0), 0.5),
				X = hx, Y = hy + bh * 0.62, Base = (i % 2 == 0 and 1 or -1) * (2 + (i * 7) % 5),
				Phase = (i * 2.399) % (math.pi * 2), Speed = 1.3 + (i * 0.37) % 1.2,
				Next = rng:NextNumber(0.5, 6), BlinkAt = -10,
				-- slightly different lengths: the bulbs don't swing in step
				Swing = newSwing(38 + (i * 13) % 14, 3.4, 0.11, 30), PushAt = -10,
			}
			pivot.Rotation = b.Base
			if L.AtlasId then
				b.Glow = Util.New("ImageLabel", {
					Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, bh * 0.62),
					Size = UDim2.fromOffset(44 * s, 44 * s), BackgroundTransparency = 1, ImageColor3 = color,
					ImageTransparency = 0.5, Active = false, ZIndex = 1, Parent = pivot,
				})
				usePicture(b.Glow, L.AtlasId, "glow")
				if spill then
					b.Spill = Util.New("ImageLabel", {
						Name = "Light", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(hx, 0),
						Size = UDim2.fromOffset(130 * s, 86 * s), BackgroundTransparency = 1, ImageColor3 = color,
						ImageTransparency = 0.85, Active = false, Parent = spill,
					})
					usePicture(b.Spill, L.AtlasId, "glow")
				end
			end
			if useSprite and L.AtlasId then
				b.Sprite = Util.New("ImageLabel", {
					Name = "Glass", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(bw, bh),
					BackgroundTransparency = 1, Active = false, ZIndex = 2, Parent = pivot,
				})
				usePicture(b.Sprite, L.AtlasId, "bulbs", ci)
			else
				-- drawn bulb: socket, glass and a shine
				local socket = frame({
					Name = "Socket", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(math.max(5, 6 * s), math.max(4, 5 * s)), BackgroundColor3 = Color3.fromRGB(30, 66, 42),
					ZIndex = 3, Parent = pivot,
				})
				Util.Corner(1, socket)
				local glass = frame({
					Name = "Glass", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, math.max(3, 4 * s)),
					Size = UDim2.fromOffset(math.max(6, 8 * s), math.max(9, 12 * s)), BackgroundColor3 = color, ZIndex = 2, Parent = pivot,
				})
				Util.Round(glass)
				Util.New("UIGradient", {
					Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)), Parent = glass,
				})
				local shine = frame({
					Name = "Shine", Position = UDim2.fromOffset(2, 3), Size = UDim2.fromOffset(2, 4),
					BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.35, ZIndex = 3, Parent = glass,
				})
				Util.Round(shine)
				b.Glass = glass
			end
			table.insert(L.Bulbs, b)
		end
		pin(right)
	end

	-- brightness in 1/40 steps: properties are only written when the step changes
	local function light(b, k)
		local q = math.floor(k * 40 + 0.5)
		if q == b.Q then return end
		b.Q = q
		k = q / 40
		if b.Sprite then
			local d = 0.38 + 0.62 * k
			b.Sprite.ImageColor3 = Color3.new(d, d, d)
		elseif b.Glass then
			b.Glass.BackgroundColor3 = b.Dim:Lerp(b.Color, 0.3 + 0.7 * k)
		end
		if b.Glow then b.Glow.ImageTransparency = 1 - 0.75 * k end
		if b.Spill then b.Spill.ImageTransparency = 1 - (cfg.GlowStrength or 0.3) * k end
	end

	local swings = cfg.Swing ~= false
	local motion = newMotion(layer)
	local mouseX
	local inset

	-- the mouse (or a finger) brushing past the bulbs pushes them
	local function brush(dt, t)
		local m = UIS:GetMouseLocation()
		local mvx = mouseX and (m.X - mouseX) / dt or 0
		mouseX = m.X
		if math.abs(mvx) < 40 or #L.Bulbs == 0 then return end
		if not inset then
			-- GetMouseLocation counts from the screen corner; a ScreenGui that keeps the top bar inset doesn't
			local gui = layer:FindFirstAncestorWhichIsA("ScreenGui")
			inset = (gui and not gui.IgnoreGuiInset) and GuiService:GetGuiInset() or Vector2.zero
		end
		m = m - inset
		local first = L.Bulbs[1].Pivot
		local scale = first.AbsoluteSize.Y / math.max(1, BULB.Y * s * 2) -- screen pixels per bulb pixel
		local top = layer.AbsolutePosition.Y
		if m.Y < top - 8 * scale or m.Y > top + 30 * s * scale then return end
		local reach = BULB.Y * s * scale * 0.85
		for _, b in ipairs(L.Bulbs) do
			local p = b.Pivot
			local c = p.AbsolutePosition + Vector2.new(p.AbsoluteSize.X * 0.5, p.AbsoluteSize.Y * 0.75)
			if (m - c).Magnitude < reach and t - b.PushAt > 0.2 then
				b.PushAt = t
				-- moving right pushes the bottom of the bulb right: anticlockwise
				b.Swing.V = math.clamp(b.Swing.V - mvx * 0.12, -170, 170)
			end
		end
	end

	local acc = 0
	function L.Update(dt, t, still)
		-- 30 updates a second are plenty for lights (20 in Lite)
		acc = acc + dt
		if acc < (Seasonal.Lite and 1 / 20 or 1 / 30) then return end
		dt, acc = acc, 0
		local mode = cfg.Mode
		local ax = 0
		if swings and not still then
			ax = stepMotion(motion, dt)
			brush(dt, t)
		end
		for i, b in ipairs(L.Bulbs) do
			local k
			if still then
				k = 1
			elseif mode == "Chase" then
				-- every third bulb lit, the light runs along the string
				local c = math.cos((t * 1.5 - (i - 1) / 3) * math.pi * 2)
				k = 0.2 + 0.8 * math.max(c, 0) ^ 2
			elseif mode == "Fade" then
				k = 0.5 + 0.5 * math.sin(t * 1.4 + i * 0.8)
			elseif mode == "Steady" then
				k = 0.96 + 0.04 * math.sin(t * 9 + b.Phase)
			else
				-- Twinkle: a warm glow that breathes a little, and every bulb blinks now and then
				k = 0.88 + 0.12 * math.sin(t * b.Speed + b.Phase)
				if t >= b.Next then
					b.BlinkAt = t
					b.Next = t + rng:NextNumber(2.5, 8)
				end
				local since = t - b.BlinkAt
				if since < 0.7 then k = k * (1 - 0.8 * math.sin(math.pi * since / 0.7)) end
			end
			b.K = k
			light(b, k)
			if not still then
				local swing = swings and stepSwing(b.Swing, ax, dt) or 0
				local r = math.floor((b.Base + math.sin(t * 0.9 + b.Phase) * 2.5 + swing) * 4 + 0.5) / 4
				if r ~= b.R then
					b.R = r
					b.Pivot.Rotation = r
				end
			end
		end

		-- sparkles: tiny four-point glints next to lit bulbs
		if L.AtlasId and cfg.Sparkles ~= false and not still and #L.Bulbs > 0 then
			L.NextSparkle = (L.NextSparkle or 0) - dt
			if L.NextSparkle <= 0 and #L.Sparkles < 4 then
				L.NextSparkle = rng:NextNumber(0.25, 0.75)
				local b = L.Bulbs[rng:NextInteger(1, #L.Bulbs)]
				if (b.K or 1) > 0.6 then
					local img = Util.New("ImageLabel", {
						Name = "Sparkle", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1,
						ImageColor3 = b.Color:Lerp(Color3.new(1, 1, 1), 0.65), Active = false, ZIndex = 5,
						Position = UDim2.fromOffset(b.X + rng:NextNumber(-8, 8) * s, b.Y + rng:NextNumber(-4, 8) * s),
						Size = UDim2.fromOffset(0, 0), Parent = layer,
					})
					usePicture(img, L.AtlasId, "sparkle")
					table.insert(L.Sparkles, { Inst = img, T = 0, Life = rng:NextNumber(0.6, 0.95), Max = rng:NextNumber(8, 13) * s, Spin = rng:NextNumber(-90, 90) })
				end
			end
		end
		for i = #L.Sparkles, 1, -1 do
			local sp = L.Sparkles[i]
			sp.T = sp.T + dt
			local p = sp.T / sp.Life
			if p >= 1 or still then
				sp.Inst:Destroy()
				table.remove(L.Sparkles, i)
			else
				local z = math.sin(math.pi * p) * sp.Max
				sp.Inst.Size = UDim2.fromOffset(z, z)
				sp.Inst.Rotation = sp.Spin * p
				sp.Inst.ImageTransparency = 0.1 + 0.5 * (1 - math.sin(math.pi * p))
			end
		end
	end

	function L.Destroy()
		pcall(function() layer:Destroy() end)
		if spill then pcall(function() spill:Destroy() end) end
	end

	-- with the atlas already loaded the first build uses it; otherwise rebuild once it arrives
	onAtlas(function(id)
		L.AtlasId = id
		if L.Width and layer.Parent then L.Build(L.Width) end
	end)
	return L
end

-- Snow cap ------------------------------------------------------------------------------------
-- Snow piled up along the top edge of `holder`: a left end that follows the rounded corner, a
-- middle piece repeated along the edge and a right end. `corner` is the corner radius.
local CAP_RADIUS = 51 -- corner radius drawn in the end pieces, in atlas pixels

local function newCap(holder, corner)
	local C = {}
	local k = corner / CAP_RADIUS          -- shown pixels per atlas pixel
	local h, top, endW = 48 * k, -34 * k, 52 * k
	local layer = frame({ Name = "SnowCap", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), ZIndex = 1, Parent = holder })
	local pieces = 0
	local id

	local function piece(name, pos, size)
		local img = Util.New("ImageLabel", {
			Name = name, BackgroundTransparency = 1, Active = false, Position = pos, Size = size, Parent = layer,
		})
		usePicture(img, id, name)
		return img
	end

	-- the middle pieces stretch with the width (scale sizes), so only a new count rebuilds them
	function C.Build(width)
		if not id then return end
		local n = math.max(1, math.floor((width - 2 * endW) / (360 * k) + 0.5))
		if n == pieces then return end
		pieces = n
		layer:ClearAllChildren()
		piece("cap-left", UDim2.fromOffset(0, top), UDim2.fromOffset(endW, h))
		piece("cap-right", UDim2.new(1, -endW, 0, top), UDim2.fromOffset(endW, h))
		for i = 0, n - 1 do
			piece("cap-middle", UDim2.new(i / n, endW - 2 * endW * i / n, 0, top), UDim2.new(1 / n, -2 * endW / n + 1, 0, h))
		end
	end
	function C.Destroy()
		pcall(function() layer:Destroy() end)
	end
	onAtlas(function(atlas)
		if not layer.Parent then return end
		id = atlas
		if C.Width then C.Build(C.Width) end
	end)
	return C
end

-- Lights on the top edge, a hat on the top-left corner and holly on the top-right corner of
-- `holder`. getWidth() gives the logical width; the lights are rebuilt when it changes.
-- o.Corner: corner radius of the box, for the snow cap.
local HAT_TILT = -24

local function decorateBox(holder, cfg, getWidth, o)
	o = o or {}
	local s = o.Scale or 1
	local box = {}
	local cap
	if cfg.SnowCap then
		cap = newCap(holder, o.Corner or 18 * s)
		cap.Width = getWidth()
		cap.Build(cap.Width)
	end
	if cfg.Hat then
		local off = o.HatOffset or Vector2.zero
		box.Hat = Seasonal.Picture("santa-hat", {
			Name = "SantaHat", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(18 * s + off.X, -9 * s + off.Y),
			Size = UDim2.fromOffset(62 * s, 62 * s), Rotation = HAT_TILT, ZIndex = 6, Parent = holder,
		})
	end
	-- the hat sits on the corner: when the box speeds up its top tips back, then settles
	local hatSwing, hatMotion, hatR
	if box.Hat and cfg.Swing ~= false then
		hatSwing, hatMotion = newSwing(80, 5, -0.1, 12), newMotion(holder)
	end
	if cfg.Holly then
		box.Holly = Seasonal.Picture("holly", {
			Name = "Holly", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -14 * s, 0, -2 * s),
			Size = UDim2.fromOffset(52 * s, 52 * s), Rotation = 14, ZIndex = 6, Parent = holder,
		})
	end
	local lights, wantW, wantAt
	if cfg.Lights then
		lights = newLights(holder, cfg, {
			Left = cfg.Hat and 54 * s or 20 * s, Right = cfg.Holly and 50 * s or 20 * s,
			Scale = s, Spill = o.Spill, SpillZ = o.SpillZ,
		})
		lights.Build(getWidth())
		box.Lights = lights
	end
	function box.Update(dt, t, still)
		if hatSwing and not still then
			local a = stepSwing(hatSwing, stepMotion(hatMotion, dt), dt)
			local r = math.floor((HAT_TILT + a) * 4 + 0.5) / 4
			if r ~= hatR then
				hatR = r
				box.Hat.Rotation = r
			end
		end
		if not (lights or cap) then return end
		local w = getWidth()
		if cap and w ~= cap.Width then
			cap.Width = w
			cap.Build(w)
		end
		if not lights then return end
		if math.abs(w - (lights.Width or 0)) >= 2 then
			-- wait until the size settles (resize drag, maximize tween)
			if wantW ~= w then wantW, wantAt = w, t end
			if t - wantAt > 0.08 then lights.Build(w) end
		end
		lights.Update(dt, t, still)
	end
	function box.Destroy()
		if lights then lights.Destroy() end
		if cap then cap.Destroy() end
	end
	return box
end

-- Snow -----------------------------------------------------------------------------------------
local function snowColor()
	local bg = Theme.Get("Background")
	local light = (bg.R * 0.299 + bg.G * 0.587 + bg.B * 0.114) > 0.6
	return light and Color3.fromRGB(150, 176, 214) or Color3.new(1, 1, 1)
end

-- Falling snow inside a new frame that fills `parent` (and clips). The flakes sit on three
-- sheets (far, middle, near) that are twice as tall as the box and hold every flake twice, one
-- box height apart: moving a sheet down by a box height and back looks seamless, so a frame
-- of snow costs three position updates instead of one per flake.
local SHEETS = {
	{ Share = 0.42, Size = { 2, 3 }, Alpha = { 0.45, 0.7 }, Speed = 0.05, Sway = 4, Freq = 0.45 },
	{ Share = 0.34, Size = { 3, 4 }, Alpha = { 0.25, 0.5 }, Speed = 0.075, Sway = 7, Freq = 0.6, Pictures = 0.35 },
	{ Share = 0.24, Size = { 4, 5 }, Alpha = { 0.1, 0.35 }, Speed = 0.105, Sway = 10, Freq = 0.8, Pictures = 0.6 },
}

local function newSnow(parent, amount, z)
	if Seasonal.Lite then amount = math.ceil(amount * 0.6) end
	local S = { Sheets = {} }
	local rng = Random.new()
	local container = frame({
		Name = "VeltroxSnow", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z or 1,
		ClipsDescendants = true, Parent = parent,
	})
	S.Box = container
	local flakes = {}

	local function fill(flakeImage)
		for _, sh in ipairs(S.Sheets) do sh.Frame:Destroy() end
		table.clear(S.Sheets)
		table.clear(flakes)
		local color = snowColor()
		for li, def in ipairs(SHEETS) do
			local sheet = frame({
				Name = "Sheet", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 2), Position = UDim2.fromScale(0, -1),
				ZIndex = li, Parent = container,
			})
			for _ = 1, math.max(1, math.floor(amount * def.Share + 0.5)) do
				local picture = flakeImage and def.Pictures and rng:NextNumber() < def.Pictures
				local size = picture and rng:NextInteger(9, 14) or rng:NextInteger(def.Size[1], def.Size[2])
				local alpha = rng:NextNumber(def.Alpha[1], def.Alpha[2])
				local x, y = rng:NextNumber(), rng:NextNumber(0, 0.5)
				local rot = rng:NextNumber(0, 60)
				for copy = 0, 1 do
					local inst
					if picture then
						inst = Util.New("ImageLabel", {
							BackgroundTransparency = 1, ImageColor3 = color, ImageTransparency = alpha,
							Rotation = rot, Active = false, Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(x, y + copy * 0.5), Parent = sheet,
						})
						usePicture(inst, flakeImage, "snowflake")
					else
						inst = frame({
							BackgroundColor3 = color, BackgroundTransparency = alpha, Size = UDim2.fromOffset(size, size),
							AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y + copy * 0.5), Parent = sheet,
						})
						Util.Round(inst)
					end
					table.insert(flakes, { Inst = inst, Image = picture })
				end
			end
			table.insert(S.Sheets, { Frame = sheet, Def = def, Offset = rng:NextNumber(), Phase = rng:NextNumber(0, math.pi * 2) })
		end
	end
	-- pictures of snowflakes when the atlas is there (now or once it arrives), round flakes until then
	local filled = false
	onAtlas(function(id)
		if not container.Parent then return end
		filled = true
		fill(id)
	end)
	if not filled then fill(nil) end
	local themeConn = Theme.OnChanged(function()
		local c = snowColor()
		for _, f in ipairs(flakes) do
			if f.Image then f.Inst.ImageColor3 = c else f.Inst.BackgroundColor3 = c end
		end
	end)

	function S.Update(dt, t)
		-- the same speed in pixels whatever the height of the box
		local h = math.max(container.AbsoluteSize.Y, 1)
		local speed = math.clamp(420 / h, 0.35, 1.6)
		for _, sh in ipairs(S.Sheets) do
			sh.Offset = (sh.Offset + sh.Def.Speed * speed * dt) % 1
			sh.Frame.Position = UDim2.new(0, math.sin(t * sh.Def.Freq + sh.Phase) * sh.Def.Sway, sh.Offset - 1, 0)
		end
	end
	function S.Destroy()
		pcall(function() themeConn:Disconnect() end)
		pcall(function() container:Destroy() end)
	end
	return S
end

-- Snowfall on its own (key screen, loading screen). Stops when `parent` goes away.
function Seasonal.Snowfall(parent, amount, z)
	local snow = newSnow(parent, amount or 40, z)
	local ctl = {}
	local ticker
	function ctl:Destroy()
		if ticker then ticker.Disconnect() end
		snow.Destroy()
	end
	ticker = track(function(dt, t, still)
		if not snow.Box.Parent then ctl:Destroy() return end
		snow.Box.Visible = not still
		if not still then snow.Update(dt, t) end
	end)
	ctl.Box = snow.Box
	return ctl
end

-- Window ---------------------------------------------------------------------------------------
function Seasonal.Apply(window, spec)
	local cfg = Seasonal.Normalize(spec)
	if not cfg then return nil end

	local ctl = { Config = cfg, Destroyed = false }
	local main = window.Main
	local root = frame({
		Name = "VeltroxDecorations", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), ZIndex = 10, Parent = main,
	})
	ctl.Root = root
	local box = decorateBox(root, cfg, function() return main.Size.X.Offset end, {
		Spill = cfg.Glow ~= false and window.Clip or nil, Corner = 18,
	})
	ctl.Hat, ctl.Holly = box.Hat, box.Holly

	local snow
	if cfg.Snow then
		local parent, z, amount = window.Clip, 60, cfg.SnowAmount or 26
		if cfg.Snow == "Back" then
			parent, z = window.BackgroundFrame, 2
		elseif cfg.Snow == "Screen" then
			parent, z, amount = window.Library.ScreenGui, 0, math.floor(amount * 2.2)
		end
		snow = newSnow(parent, amount, z)
		ctl.Snow = snow.Box
	end

	local ticker
	function ctl:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		if ticker then ticker.Disconnect() end
		box.Destroy()
		if snow then snow.Destroy() end
		pcall(function() root:Destroy() end)
	end
	ticker = track(function(dt, t, still)
		if ctl.Destroyed then return end
		if not root.Parent then ctl:Destroy() return end
		local shown = window.Visible and main.Visible
		if snow then snow.Box.Visible = shown and not still and not window.Minimized end
		if not shown then return end
		box.Update(dt, t, still)
		if snow and snow.Box.Visible then snow.Update(dt, t) end
	end)
	return ctl
end

-- Cards ----------------------------------------------------------------------------------------
-- Decorations for something whose children are clipped or laid out (the key screen card,
-- notifications, the open button): they sit on a layer next to it that follows its position,
-- size, scale and fade. `scaleObj` is the UIScale on the target, if any.
function Seasonal.DecorateCard(target, scaleObj, spec, o)
	local cfg = Seasonal.Normalize(spec)
	if not cfg then return nil end
	o = o or {}
	local M = 70 -- room around the card for the hat and the bulbs
	local isGroup = target:IsA("CanvasGroup")
	local follow = Util.New(isGroup and "CanvasGroup" or "Frame", {
		Name = "VeltroxDecorations", BackgroundTransparency = 1, AnchorPoint = target.AnchorPoint,
		ZIndex = target.ZIndex + (o.ZOffset or 1), Active = false, Parent = target.Parent,
	})
	local fscale = Util.New("UIScale", { Parent = follow })
	local holder = frame({
		BackgroundTransparency = 1, Position = UDim2.fromOffset(M, M), Size = UDim2.new(1, -2 * M, 1, -2 * M), Parent = follow,
	})
	local function scaleOf()
		local sc = scaleObj and scaleObj.Scale or 1
		return sc > 0 and sc or 1
	end
	local function logical() return target.AbsoluteSize / scaleOf() end
	local box = decorateBox(holder, cfg, function() return logical().X end, {
		Scale = o.Scale, HatOffset = o.HatOffset, Spill = cfg.Glow ~= false and isGroup and o.Spill ~= false and target or nil, SpillZ = 50,
		Corner = o.Corner,
	})
	local ctl = { Config = cfg, Layer = follow, Hat = box.Hat, Holly = box.Holly }
	local ticker, follower
	function ctl:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		if ticker then ticker.Disconnect() end
		if follower then follower.Disconnect() end
		box.Destroy()
		pcall(function() follow:Destroy() end)
	end
	-- copy the card's place, size, scale and fade; a property is only written when it changed
	local last = {}
	local function put(key, value)
		if last[key] ~= value then
			last[key] = value
			follow[key] = value
		end
	end
	local function sync()
		local size = logical()
		local a = target.AnchorPoint
		local p = target.Position
		local sc = scaleOf()
		local m = M * sc -- the margin as it shows on screen
		put("AnchorPoint", a)
		put("Size", UDim2.fromOffset(size.X + 2 * M, size.Y + 2 * M))
		put("Position", UDim2.new(p.X.Scale, p.X.Offset + m * (2 * a.X - 1), p.Y.Scale, p.Y.Offset + m * (2 * a.Y - 1)))
		if fscale.Scale ~= sc then fscale.Scale = sc end
		put("Visible", target.Visible)
		if isGroup then put("GroupTransparency", target.GroupTransparency) end
	end
	sync()
	-- right before each frame is drawn, so the decorations stay on the card while it is
	-- dragged or slides in, without trailing a frame behind
	follower = trackRender(function()
		if ctl.Destroyed then return end
		if not target.Parent or not follow.Parent then ctl:Destroy() return end
		sync()
	end)
	ticker = track(function(dt, t, still)
		if ctl.Destroyed then return end
		if follow.Visible then box.Update(dt, t, still) end
	end)
	return ctl
end

-- the decorations notifications use (smaller, no holly: the close button sits there)
function Seasonal.NotifyStyle()
	local cfg = Seasonal.Current
	if cfg == nil then cfg = Seasonal.Resolve(nil) end
	if not cfg or not (cfg.Lights or cfg.Hat) then return nil end
	return {
		Lights = cfg.Lights, Hat = cfg.Hat, Holly = false, Mode = cfg.Mode, Glow = cfg.Glow,
		Sparkles = false, Colors = cfg.Colors, GlowStrength = 0.22, SnowCap = cfg.SnowCap, Snow = false,
	}
end

return Seasonal
