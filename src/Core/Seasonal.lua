-- VeltroxUI / Core / Seasonal
-- Holiday decorations: a string of glass bulbs that glow and light up the window, a picture on
-- each top corner, sparkles and falling snow (or leaves, or hearts). They show on the window, the
-- key screen, the loading screen, notifications and the open button.
--
-- The date picks the style (Seasonal.Default = "Auto"), so scripts written before this version
-- keep working unchanged and simply get the decorations in season:
--   Christmas   1 December - 6 January    lights, Santa hat, holly, snow and a snow cap
--   NewYear     31 December - 1 January   Christmas plus fireworks and a countdown to midnight
--   Halloween   24 October - 1 November   orange and purple lights, a pumpkin, a web, leaves, bats
--   Valentine   10 - 15 February          red and pink lights, hearts
--   Easter        Thursday before Easter - Easter Monday (worked out each year)   eggs, a bunny, petals
--   LunarNewYear  the day before - 6 days after (dates to 2035)   a red lantern, plum blossom, fireworks
--   EidFitr       Ramazan Bayramı: the day before and its 3 days (dates to 2035)   a crescent, a lantern, stars
--   EidAdha       Kurban Bayramı: the day before and its 4 days (dates to 2035)    the same
--
--   CreateWindow({ Decorations = "Auto" })       -- the default: the style of the season, nothing otherwise
--   CreateWindow({ Decorations = "Halloween" })  -- always this style
--   CreateWindow({ Decorations = false })        -- never
--   Window:SetDecorations({
--       Style = "Christmas",       -- the base the other options change
--       Lights = true,
--       Hat = true, Holly = true,  -- the left and right corner pictures (a hat and holly at Christmas)
--       Snow = "Front",            -- falling snow/leaves/hearts: "Front" | "Back" | "Screen" | false
--       SnowAmount = 26,
--       Mode = "Twinkle",          -- "Twinkle" | "Chase" | "Fade" | "Steady"
--       Glow = true,               -- coloured light from the bulbs falls on the window
--       Sparkles = true,           -- tiny glints around the bulbs
--       SnowCap = true,            -- snow piled up along the top edge
--       Garland = "grass",         -- without snow, the band the lights hang on: "grass" | "silk" |
--                                  -- "gold" | "ribbon" | "night" | false
--       Swing = true,              -- bulbs and hat swing when the window moves or the mouse brushes them
--       Bats = true,               -- (Halloween) bats fly past now and then
--       Fireworks = true,          -- (NewYear) fireworks behind the window
--       Countdown = true,          -- (NewYear) time left to midnight in the title bar
--       Colors = { Color3, ... },  -- your own bulb colours
--   })
--   VeltroxUI.Seasonal.Default = false   -- before CreateWindow: no decorations unless asked for
--   VeltroxUI.Seasonal.Lite = true       -- fewer snowflakes, fewer light updates (on by default on phones and tablets)
--   VeltroxUI.Seasonal.Calendar          -- the dates above; remove an entry to skip that season
--   VeltroxUI.Seasonal.TimeOffset = 3600 -- seconds added to the clock (try a season or the countdown)
--
-- All the pictures are in one small file (assets/seasonal/atlas-5.png), downloaded once while the
-- library loads and then read from disk. It needs getcustomasset; without it the bulbs are drawn
-- with frames and the snowflakes are round. A decoration that fails never stops the hub.

local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Assets = require("Core/Assets")

local Seasonal = {}

Seasonal.BaseURL = "https://raw.githubusercontent.com/haktocan/VeltroxUI/main/assets/seasonal/"
Seasonal.Default = "Auto"
-- Left/Right: the corner pictures, Bulbs: which bulbs of the atlas (see BulbColors), Falling:
-- what falls ("snow", "leaves", "hearts"), Theme: used when the script picks no theme
local christmas = {
	Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 26,
	Mode = "Twinkle", Glow = true, Sparkles = true, SnowCap = true,
	Left = "santa-hat", Right = "holly", Bulbs = { 1, 2, 3, 4, 5 }, Falling = "snow", Theme = "Christmas",
}
local newYear = table.clone(christmas)
newYear.Fireworks, newYear.Countdown = true, true
Seasonal.Presets = {
	Christmas = christmas,
	NewYear = newYear,
	Halloween = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 18,
		Mode = "Twinkle", Glow = true, Sparkles = false, SnowCap = false, Garland = "night", Bats = true,
		Left = "pumpkin", Right = "web", Bulbs = { 5, 6, 3 }, Falling = "leaves", Theme = "Halloween",
		WireColor = Color3.fromRGB(28, 20, 30),
	},
	Valentine = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 20,
		Mode = "Fade", Glow = true, Sparkles = true, SnowCap = false,
		Left = "heart-bow", Right = "hearts", Bulbs = { 2, 7, 8, 7 }, Falling = "hearts", Theme = "Valentine", Garland = "ribbon",
		WireColor = Color3.fromRGB(58, 24, 36),
	},
	Easter = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 18,
		Mode = "Fade", Glow = true, Sparkles = true, SnowCap = false,
		Left = "egg", Right = "bunny", Bulbs = { 1, 7, 3, 4, 6 }, Falling = "petals", Theme = "Spring", Garland = "grass",
		WireColor = Color3.fromRGB(46, 70, 44),
	},
	LunarNewYear = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 16,
		Mode = "Chase", Glow = true, Sparkles = true, SnowCap = false, Fireworks = true,
		Left = "lantern", Right = "blossom", Bulbs = { 2, 1, 2, 5 }, Falling = "blossoms", Theme = "Lunar", Garland = "silk",
		WireColor = Color3.fromRGB(70, 22, 16),
	},
	EidFitr = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 16,
		Mode = "Twinkle", Glow = true, Sparkles = true, SnowCap = false,
		Left = "crescent", Right = "fanoos", Bulbs = { 1, 3, 8, 1 }, Falling = "stars", Theme = "Eid", Garland = "gold",
		WireColor = Color3.fromRGB(70, 56, 24),
	},
}
Seasonal.Presets.EidAdha = table.clone(Seasonal.Presets.EidFitr)
-- the day of Easter Sunday in `year` (Western churches), as month, day
function Seasonal.Easter(year)
	local fl = math.floor
	local a, b, c = year % 19, fl(year / 100), year % 100
	local d, e = fl(b / 4), b % 4
	local f = fl((b + 8) / 25)
	local g = fl((b - f + 1) / 3)
	local h = (19 * a + b - d - g + 15) % 30
	local i, k = fl(c / 4), c % 4
	local l = (32 + 2 * e + 2 * i - h - k) % 7
	local m = fl((a + 11 * h + 22 * l) / 451)
	local n = h + l - 7 * m + 114
	return fl(n / 31), n % 31 + 1
end

-- holidays that move each year: the first day, by year (a day may be off by one in some countries,
-- so the decorations start a day early)
Seasonal.Dates = {
	LunarNewYear = {
		[2026] = { 2, 17 }, [2027] = { 2, 6 }, [2028] = { 1, 26 }, [2029] = { 2, 13 }, [2030] = { 2, 3 },
		[2031] = { 1, 23 }, [2032] = { 2, 11 }, [2033] = { 1, 31 }, [2034] = { 2, 19 }, [2035] = { 2, 8 },
	},
	EidFitr = {
		[2026] = { 3, 20 }, [2027] = { 3, 9 }, [2028] = { 2, 26 }, [2029] = { 2, 14 }, [2030] = { 2, 4 },
		[2031] = { 1, 24 }, [2032] = { 1, 14 }, [2033] = { { 1, 2 }, { 12, 23 } }, [2034] = { 12, 12 }, [2035] = { 12, 1 },
	},
	EidAdha = {
		[2026] = { 5, 27 }, [2027] = { 5, 16 }, [2028] = { 5, 5 }, [2029] = { 4, 24 }, [2030] = { 4, 13 },
		[2031] = { 4, 2 }, [2032] = { 3, 22 }, [2033] = { 3, 11 }, [2034] = { 3, 1 }, [2035] = { 2, 18 },
	},
}

-- first match wins, so short holidays come before long ones (the New Year and the Eids before the
-- weeks of Christmas); From/To are { month, day }. An entry with Date = function(year) -> month, day
-- (or a Seasonal.Dates table) runs Before days early and lasts Days days.
Seasonal.Calendar = {
	{ Style = "Halloween", From = { 10, 24 }, To = { 11, 1 } },
	{ Style = "NewYear", From = { 12, 31 }, To = { 1, 1 } },
	{ Style = "EidFitr", Date = Seasonal.Dates.EidFitr, Before = 1, Days = 3 },
	{ Style = "EidAdha", Date = Seasonal.Dates.EidAdha, Before = 1, Days = 4 },
	{ Style = "LunarNewYear", Date = Seasonal.Dates.LunarNewYear, Before = 1, Days = 7 },
	{ Style = "Easter", Date = Seasonal.Easter, Before = 3, Days = 2 },
	{ Style = "Christmas", From = { 12, 1 }, To = { 1, 6 } },
	{ Style = "Valentine", From = { 2, 10 }, To = { 2, 15 } },
}
Seasonal.Modes = { "Twinkle", "Chase", "Fade", "Steady" }
-- phones and tablets: fewer snowflakes and 20 light updates a second instead of 30
Seasonal.Lite = UIS.TouchEnabled and not UIS.KeyboardEnabled
Seasonal.SnowLayers = { "Front", "Back", "Screen" }
-- same order as the bulbs in the atlas
Seasonal.BulbColors = {
	Color3.fromRGB(255, 196, 64),  -- warm yellow
	Color3.fromRGB(242, 66, 76),   -- red
	Color3.fromRGB(70, 206, 112),  -- green
	Color3.fromRGB(72, 152, 255),  -- blue
	Color3.fromRGB(255, 142, 52),  -- orange
	Color3.fromRGB(170, 96, 255),  -- purple
	Color3.fromRGB(255, 96, 180),  -- pink
	Color3.fromRGB(255, 244, 222), -- warm white
}
-- settings of the decorations on screen: windows set it, notifications follow it
-- (nil = no window yet, so Default decides; false = switched off)
Seasonal.Current = nil
-- seconds added to the clock, to try a season or the New Year countdown on any day
Seasonal.TimeOffset = 0
-- how fast the decorations move: 0.5 = slow motion (handy for recording a demo)
Seasonal.Speed = 1

function Seasonal.Now()
	return os.time() + (tonumber(Seasonal.TimeOffset) or 0)
end

function Seasonal.Today()
	return os.date("*t", Seasonal.Now())
end

-- the style of the season on `date` (default: today), or nil
-- a day count for comparing dates (both read the same way, so the time zone doesn't matter)
local function dayNumber(year, month, day)
	return math.floor(os.time({ year = year, month = month, day = day, hour = 12 }) / 86400)
end

local function onMovingDay(e, date)
	local today = dayNumber(date.year, date.month, date.day)
	for year = date.year, date.year + 1 do -- a holiday early in January starts in December
		local starts = {}
		if type(e.Date) == "function" then
			local ok, m, d = pcall(e.Date, year)
			if ok and m then starts = { { m, d } } end
		elseif type(e.Date) == "table" then
			local v = e.Date[year]
			if type(v) == "table" then starts = type(v[1]) == "table" and v or { v } end
		end
		for _, md in ipairs(starts) do
			local first = dayNumber(year, md[1], md[2])
			if today >= first - (e.Before or 0) and today < first + (e.Days or 1) then return true end
		end
	end
	return false
end

function Seasonal.Season(date)
	date = date or Seasonal.Today()
	local md = date.month * 100 + date.day
	for _, e in ipairs(Seasonal.Calendar) do
		local inside = false
		if e.Date then
			inside = onMovingDay(e, date)
		elseif e.From and e.To then
			local from, to = e.From[1] * 100 + e.From[2], e.To[1] * 100 + e.To[2]
			if from <= to then inside = md >= from and md <= to else inside = md >= from or md <= to end
		end
		if inside and Seasonal.Presets[e.Style] then return e.Style end
	end
	return nil
end

-- 1 December - 6 January
function Seasonal.IsChristmas(date)
	date = date or Seasonal.Today()
	return date.month == 12 or (date.month == 1 and date.day <= 6)
end

-- spec -> full settings table, or nil when nothing should show
function Seasonal.Normalize(spec)
	if spec == "Auto" or spec == "auto" then
		spec = Seasonal.Season()
		if not spec then return nil end
	end
	if spec == true or type(spec) == "string" then spec = { Style = spec == true and "Christmas" or spec } end
	if type(spec) ~= "table" then return nil end
	local style = spec.Style
	if spec.Auto then
		style = Seasonal.Season()
		if not style then return nil end
	end
	if not Seasonal.Presets[style or ""] then style = "Christmas" end
	local out = {}
	for k, v in pairs(Seasonal.Presets[style]) do out[k] = v end
	for k, v in pairs(spec) do out[k] = v end
	out.Style, out.Auto = style, nil
	-- the snow cap comes with the lights and corner pictures unless asked for (1.5.0 tables stay as they were)
	if spec.SnowCap == nil and out.SnowCap then out.SnowCap = (out.Lights or out.Hat or out.Holly) and true or false end
	if out.Snow == true then out.Snow = "Front" end
	if out.Snow ~= false and not table.find(Seasonal.SnowLayers, out.Snow) then out.Snow = false end
	if out.Twinkle == false then out.Mode = "Steady" end -- 1.5 beta option
	if not table.find(Seasonal.Modes, out.Mode) then out.Mode = "Twinkle" end
	if out.Garland ~= nil and not Seasonal.Garlands[out.Garland] then out.Garland = false end
	if not (out.Lights or out.Hat or out.Holly or out.Snow or out.SnowCap or out.Fireworks or out.Countdown) then return nil end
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
			dt = dt * (tonumber(Seasonal.Speed) or 1)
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
	pumpkin = { 276, 4, 128, 128 },
	glow = { 412, 4, 64, 64 },
	sparkle = { 412, 72, 32, 32 },
	snowflake = { 448, 72, 32, 32 },
	leaf = { 412, 108, 32, 32 },
	heart = { 448, 108, 32, 32 },
	web = { 4, 140, 128, 128 },
	["heart-bow"] = { 140, 140, 128, 128 },
	hearts = { 276, 140, 128, 128 },
	bat = { 412, 144, 64, 40 },
	egg = { 4, 404, 128, 128 },
	bunny = { 140, 404, 128, 128 },
	lantern = { 276, 404, 128, 128 },
	petal = { 412, 404, 32, 32 },
	star = { 448, 404, 32, 32 },
	blossom = { 4, 540, 128, 128 },
	crescent = { 140, 540, 128, 128 },
	fanoos = { 276, 540, 128, 128 },
	bulbs = { 4, 276, 320, 64 },        -- eight bulbs, 40 x 64 each, in the order of BulbColors
	["cap-left"] = { 4, 348, 52, 48 },
	["cap-middle"] = { 72, 348, 360, 48 },
	["cap-right"] = { 444, 348, 52, 48 },
}
-- garlands, laid out like the snow cap, one row each (the band the lights hang on when there is
-- no snow): Easter grass, Lunar New Year silk, the Eids' green and gold, a Valentine ribbon, Halloween
Seasonal.Garlands = {}
for i, name in ipairs({ "grass", "silk", "gold", "ribbon", "night" }) do
	local y = 676 + (i - 1) * 52
	ATLAS[name .. "-left"] = { 4, y, 52, 48 }
	ATLAS[name .. "-middle"] = { 72, y, 360, 48 }
	ATLAS[name .. "-right"] = { 444, y, 52, 48 }
	Seasonal.Garlands[name] = true
end
Seasonal.Atlas = ATLAS

-- players keep a downloaded copy: give the file a new name when the art changes
Seasonal.AtlasFile = "atlas-5.png"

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
	-- the style's bulbs from the atlas (cfg.Bulbs = their numbers), or drawn bulbs in cfg.Colors
	local columns = cfg.Colors == nil and (cfg.Bulbs or { 1, 2, 3, 4, 5 }) or nil
	local colors = cfg.Colors
	if not colors then
		colors = {}
		for _, n in ipairs(columns) do table.insert(colors, Seasonal.BulbColors[n] or Seasonal.BulbColors[1]) end
	end
	local useSprite = columns ~= nil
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
				usePicture(b.Sprite, L.AtlasId, "bulbs", columns[ci])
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

	-- the mouse (or a finger) brushing past the bulbs pushes them
	local function brush(dt, t)
		local m = UIS:GetMouseLocation()
		local mvx = mouseX and (m.X - mouseX) / dt or 0
		mouseX = m.X
		if math.abs(mvx) < 40 or #L.Bulbs == 0 then return end
		-- GetMouseLocation counts from the screen corner, AbsolutePosition from below Roblox's top bar
		-- (for every ScreenGui, IgnoreGuiInset or not)
		m = m - GuiService:GetGuiInset()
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

-- kind: "snow" (the snow cap) or the name of a garland; both use the same three pieces
local function newCap(holder, corner, kind)
	local C = {}
	local prefix = (kind == nil or kind == "snow") and "cap" or kind
	local k = corner / CAP_RADIUS          -- shown pixels per atlas pixel
	local h, top, endW = 48 * k, -34 * k, 52 * k
	local layer = frame({
		Name = prefix == "cap" and "SnowCap" or "Garland", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0),
		ZIndex = 1, Parent = holder,
	})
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
		piece(prefix .. "-left", UDim2.fromOffset(0, top), UDim2.fromOffset(endW, h))
		piece(prefix .. "-right", UDim2.new(1, -endW, 0, top), UDim2.fromOffset(endW, h))
		for i = 0, n - 1 do
			piece(prefix .. "-middle", UDim2.new(i / n, endW - 2 * endW * i / n, 0, top), UDim2.new(1 / n, -2 * endW / n + 1, 0, h))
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
-- where each corner picture sits: shown size, centre offset from its corner, tilt, and the room it
-- takes from the lights; Inside = it hangs over the corner, so cards (whose close button is there)
-- leave it out
local CORNERS = {
	["santa-hat"] = { Size = 62, X = 18, Y = -9, Tilt = -24, Room = 54 },
	pumpkin = { Size = 54, X = 20, Y = -10, Tilt = -8, Room = 52 },
	["heart-bow"] = { Size = 56, X = 18, Y = -8, Tilt = -12, Room = 52 },
	holly = { Size = 52, X = -14, Y = -2, Tilt = 14, Room = 50 },
	web = { Size = 70, X = -33, Y = 33, Tilt = 0, Room = 60, Inside = true },
	hearts = { Size = 50, X = -14, Y = -4, Tilt = 10, Room = 48 },
	egg = { Size = 56, X = 18, Y = -8, Tilt = -10, Room = 52 },
	lantern = { Size = 56, X = 16, Y = -10, Tilt = -6, Room = 50 },
	crescent = { Size = 54, X = 16, Y = -8, Tilt = -8, Room = 50 },
	bunny = { Size = 54, X = -16, Y = -8, Tilt = 10, Room = 50 },
	blossom = { Size = 66, X = -26, Y = 14, Tilt = 0, Room = 58 },
	fanoos = { Size = 56, X = -16, Y = -4, Tilt = 4, Room = 50 },
}
Seasonal.Corners = CORNERS

local function decorateBox(holder, cfg, getWidth, o)
	o = o or {}
	local s = o.Scale or 1
	local box = {}
	local cap
	-- snow along the top, or else (with the lights) the style's garland for the wire to lie on
	local capKind = cfg.SnowCap and "snow" or (cfg.Lights and cfg.Garland and Seasonal.Garlands[cfg.Garland] and cfg.Garland) or nil
	if capKind then
		cap = newCap(holder, o.Corner or 18 * s, capKind)
		cap.Width = getWidth()
		cap.Build(cap.Width)
	end
	local left = CORNERS[cfg.Left or "santa-hat"] or CORNERS["santa-hat"]
	local right = CORNERS[cfg.Right or "holly"] or CORNERS.holly
	if cfg.Hat then
		local off = o.HatOffset or Vector2.zero
		box.Hat = Seasonal.Picture(cfg.Left or "santa-hat", {
			Name = "CornerLeft", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(left.X * s + off.X, left.Y * s + off.Y),
			Size = UDim2.fromOffset(left.Size * s, left.Size * s), Rotation = left.Tilt, ZIndex = 6, Parent = holder,
		})
	end
	-- the left picture sits on the corner: when the box speeds up its top tips back, then settles
	local hatSwing, hatMotion, hatR
	if box.Hat and cfg.Swing ~= false then
		hatSwing, hatMotion = newSwing(80, 5, -0.1, 12), newMotion(holder)
	end
	if cfg.Holly and not (right.Inside and o.Card) then
		box.Holly = Seasonal.Picture(cfg.Right or "holly", {
			Name = "CornerRight", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, right.X * s, 0, right.Y * s),
			Size = UDim2.fromOffset(right.Size * s, right.Size * s), Rotation = right.Tilt, ZIndex = 6, Parent = holder,
		})
	end
	local lights, wantW, wantAt
	if cfg.Lights then
		lights = newLights(holder, cfg, {
			Left = cfg.Hat and left.Room * s or 20 * s, Right = box.Holly and right.Room * s or 20 * s,
			Scale = s, Spill = o.Spill, SpillZ = o.SpillZ,
		})
		lights.Build(getWidth())
		box.Lights = lights
	end
	function box.Update(dt, t, still)
		if hatSwing and not still then
			local a = stepSwing(hatSwing, stepMotion(hatMotion, dt), dt)
			local r = math.floor((left.Tilt + a) * 4 + 0.5) / 4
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

-- what can fall: picture = the atlas picture, Share = how many of the bigger flakes are pictures,
-- Colors = fixed tints (nil = snow colour, which follows the theme), Rise = floats up
local FALLING = {
	snow = { Picture = "snowflake" },
	leaves = {
		Picture = "leaf", All = true, Size = { 11, 16 }, Speed = 0.8, Spin = 40,
		Colors = { Color3.fromRGB(236, 120, 36), Color3.fromRGB(200, 64, 30), Color3.fromRGB(240, 172, 52), Color3.fromRGB(150, 84, 40) },
	},
	hearts = {
		Picture = "heart", All = true, Size = { 9, 14 }, Speed = 0.7, Spin = 14, Rise = true,
		Colors = { Color3.fromRGB(255, 92, 140), Color3.fromRGB(240, 48, 84), Color3.fromRGB(255, 170, 200) },
	},
	petals = {
		Picture = "petal", All = true, Size = { 9, 13 }, Speed = 0.6, Spin = 60,
		Colors = { Color3.fromRGB(255, 190, 220), Color3.fromRGB(190, 230, 160), Color3.fromRGB(255, 236, 150), Color3.fromRGB(180, 210, 255) },
	},
	blossoms = {
		Picture = "petal", All = true, Size = { 9, 13 }, Speed = 0.6, Spin = 60,
		Colors = { Color3.fromRGB(255, 160, 190), Color3.fromRGB(255, 110, 140), Color3.fromRGB(255, 210, 222) },
	},
	stars = {
		Picture = "star", All = true, Size = { 7, 12 }, Speed = 0.5, Spin = 30,
		Colors = { Color3.fromRGB(255, 214, 100), Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 190, 70) },
	},
}
Seasonal.Falling = FALLING

local function newSnow(parent, amount, z, kind)
	if Seasonal.Lite then amount = math.ceil(amount * 0.6) end
	local look = FALLING[kind or "snow"] or FALLING.snow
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
		local direction = look.Rise and -1 or 1
		S.Direction = direction
		for li, def in ipairs(SHEETS) do
			local sheet = frame({
				Name = "Sheet", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 2), Position = UDim2.fromScale(0, -1),
				ZIndex = li, Parent = container,
			})
			for _ = 1, math.max(1, math.floor(amount * def.Share + 0.5)) do
				local picture = flakeImage and (look.All or (def.Pictures and rng:NextNumber() < def.Pictures))
				local size
				if picture then
					local range = look.Size or { 9, 14 }
					size = rng:NextInteger(range[1], range[2])
					if look.All then size = math.max(5, math.floor(size * (0.6 + 0.2 * li))) end -- far sheets: smaller
				else
					size = rng:NextInteger(def.Size[1], def.Size[2])
				end
				local alpha = rng:NextNumber(def.Alpha[1], def.Alpha[2])
				local x, y = rng:NextNumber(), rng:NextNumber(0, 0.5)
				local rot = look.Spin and rng:NextNumber(0, 360) or rng:NextNumber(0, 60)
				local tint = look.Colors and look.Colors[rng:NextInteger(1, #look.Colors)] or color
				local spin = look.Spin and { Base = rot, Amp = rng:NextNumber(0.5, 1) * look.Spin, Freq = rng:NextNumber(0.6, 1.4), Phase = rng:NextNumber(0, 6.28) }
				for copy = 0, 1 do
					local inst
					if picture then
						inst = Util.New("ImageLabel", {
							BackgroundTransparency = 1, ImageColor3 = tint, ImageTransparency = alpha,
							Rotation = rot, Active = false, Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(x, y + copy * 0.5), Parent = sheet,
						})
						usePicture(inst, flakeImage, look.Picture)
					else
						inst = frame({
							BackgroundColor3 = tint, BackgroundTransparency = alpha, Size = UDim2.fromOffset(size, size),
							AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y + copy * 0.5), Parent = sheet,
						})
						Util.Round(inst)
					end
					table.insert(flakes, { Inst = inst, Image = picture, Fixed = look.Colors ~= nil, Spin = picture and spin or nil })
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
			if not f.Fixed then
				if f.Image then f.Inst.ImageColor3 = c else f.Inst.BackgroundColor3 = c end
			end
		end
	end)

	local spinAt = 0
	function S.Update(dt, t)
		-- the same speed in pixels whatever the height of the box
		local h = math.max(container.AbsoluteSize.Y, 1)
		local speed = math.clamp(420 / h, 0.35, 1.6) * (look.Speed or 1) * (S.Direction or 1)
		local sway = look.Spin and 1.8 or 1
		for _, sh in ipairs(S.Sheets) do
			sh.Offset = (sh.Offset + sh.Def.Speed * speed * dt) % 1
			sh.Frame.Position = UDim2.new(0, math.sin(t * sh.Def.Freq + sh.Phase) * sh.Def.Sway * sway, sh.Offset - 1, 0)
		end
		-- leaves and hearts rock as they fall (20 times a second is plenty)
		if look.Spin and t - spinAt >= 0.05 then
			spinAt = t
			for _, f in ipairs(flakes) do
				local sp = f.Spin
				if sp then f.Inst.Rotation = math.floor((sp.Base + math.sin(t * sp.Freq + sp.Phase) * sp.Amp) * 2 + 0.5) / 2 end
			end
		end
	end
	function S.Destroy()
		pcall(function() themeConn:Disconnect() end)
		pcall(function() container:Destroy() end)
	end
	return S
end

-- Snowfall on its own (key screen, loading screen). Stops when `parent` goes away.
function Seasonal.Snowfall(parent, amount, z, kind)
	local snow = newSnow(parent, amount or 40, z, kind)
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

-- Fireworks (New Year) -------------------------------------------------------------------------
local FIREWORK_COLORS = {
	Color3.fromRGB(255, 214, 92), Color3.fromRGB(255, 86, 96), Color3.fromRGB(96, 226, 140),
	Color3.fromRGB(110, 176, 255), Color3.fromRGB(255, 120, 210), Color3.fromRGB(196, 140, 255),
	Color3.fromRGB(255, 255, 255),
}

local function lerp(a, b, k) return a + (b - a) * k end

-- Small fireworks on the screen around the window (behind it, so they never cover the menu).
-- A rocket climbs, then bursts into streaks of light that slow down, sag and fade.
local STREAK_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.45), NumberSequenceKeypoint.new(1, 0),
})

local function newFireworks(gui, main)
	local F = {}
	local rng = Random.new()
	local layer = frame({
		Name = "VeltroxFireworks", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = gui,
	})
	F.Layer = layer
	local atlasReady
	onAtlas(function(id) atlasReady = id end)

	-- spare streaks and blooms are hidden and reused, so a burst creates nothing new after the first few
	local spare, spareBlooms = {}, {}
	local function streak()
		local p = table.remove(spare)
		if not p then
			p = frame({ AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = layer })
			Util.Round(p)
			-- the head (right end, the way it flies) is bright, the tail fades out
			Util.New("UIGradient", { Transparency = STREAK_FADE, Parent = p })
		end
		p.Visible = true
		return p
	end
	local function bloom()
		if not atlasReady then return nil end
		local p = table.remove(spareBlooms)
		if not p then
			p = Util.New("ImageLabel", {
				BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Active = false, ZIndex = 1, Parent = layer,
			})
			usePicture(p, atlasReady, "glow")
		end
		p.Visible = true
		return p
	end
	local function free(p, list)
		p.Visible = false
		if #list < 160 then table.insert(list, p) else p:Destroy() end
	end
	-- place a streak whose bright end is at `head`, pointing along `vel`
	local function draw(p, head, vel, thick, alpha)
		local speed = vel.Magnitude
		local u = speed > 0.01 and vel / speed or Vector2.new(0, -1)
		local len = math.clamp(speed * 0.065, thick + 1, 22)
		local c = head - u * (len * 0.5)
		p.Position = UDim2.fromOffset(c.X, c.Y)
		p.Size = UDim2.fromOffset(len, thick)
		p.Rotation = math.deg(math.atan2(u.Y, u.X))
		p.BackgroundTransparency = alpha
	end

	local shows = {}
	local nextAt, finaleUntil = clock + 0.8, 0

	-- a free spot on the screen, away from the window (nil when the window fills the screen)
	local function spot()
		local W, H = layer.AbsoluteSize.X, layer.AbsoluteSize.Y
		if W < 100 or H < 100 then return nil end
		-- in the layer's own coordinates (AbsolutePosition starts below Roblox's top bar, the layer at the very top)
		local p, s = main.AbsolutePosition - layer.AbsolutePosition, main.AbsoluteSize
		-- below Roblox's own top bar (its buttons sit there)
		local top = 60
		pcall(function() top = GuiService:GetGuiInset().Y + 70 end)
		if H * 0.8 - top < 60 then return nil end
		for _ = 1, 12 do
			local x = rng:NextNumber(60, W - 60)
			local y = top + (H * 0.8 - top) * rng:NextNumber() ^ 1.4 -- mostly in the upper part
			local inside = x > p.X - 30 and x < p.X + s.X + 30 and y > p.Y - 40 and y < p.Y + s.Y + 30
			if not inside then return Vector2.new(x, y) end
		end
		return nil
	end

	local function launch(big)
		local at = spot()
		if not at then return false end
		local color = FIREWORK_COLORS[rng:NextInteger(1, #FIREWORK_COLORS)]
		local second = rng:NextNumber() < 0.35 and FIREWORK_COLORS[rng:NextInteger(1, #FIREWORK_COLORS)] or color
		local n = Seasonal.Lite and 14 or (big and 34 or 26)
		local show = {
			At = at, From = at + Vector2.new(rng:NextNumber(-30, 30), rng:NextNumber(110, 170)),
			Age = 0, Rise = rng:NextNumber(0.5, 0.7), Life = rng:NextNumber(1.3, 1.7),
			Radius = big and rng:NextNumber(95, 135) or rng:NextNumber(70, 105), Color = color,
			Thick = big and 3.5 or 3, Rocket = streak(), Sparks = {},
		}
		show.Rocket.BackgroundColor3 = Color3.fromRGB(255, 236, 200)
		local turn = rng:NextNumber(0, math.pi * 2)
		for i = 1, n do
			local a = turn + i / n * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
			table.insert(show.Sparks, {
				Dir = Vector2.new(math.cos(a), math.sin(a)) * rng:NextNumber(0.8, 1.08),
				Color = i % 2 == 0 and second or color, Flicker = rng:NextNumber(0, 6.28),
			})
		end
		table.insert(shows, show)
		return true
	end

	local function finish(show)
		if show.Rocket then free(show.Rocket, spare) show.Rocket = nil end
		if show.Bloom then free(show.Bloom, spareBlooms) show.Bloom = nil end
		for _, sp in ipairs(show.Sparks) do if sp.Inst then free(sp.Inst, spare) sp.Inst = nil end end
	end

	-- midnight: a few seconds of many bigger fireworks
	function F.Celebrate(seconds)
		finaleUntil = math.max(finaleUntil, clock + (seconds or 12))
		nextAt = clock
	end

	function F.Update(dt, t, shown)
		layer.Visible = shown
		if not shown then return end
		local finale = t < finaleUntil
		if t >= nextAt and #shows < (finale and 9 or 4) then
			local ok = launch(finale)
			if finale then
				nextAt = t + rng:NextNumber(0.15, 0.4)
			elseif Seasonal.Lite then
				nextAt = t + (ok and rng:NextNumber(1.4, 2.8) or 1.5)
			else
				nextAt = t + (ok and rng:NextNumber(0.7, 1.9) or 1)
			end
		end
		for i = #shows, 1, -1 do
			local show = shows[i]
			show.Age = show.Age + dt
			if show.Age < show.Rise then
				-- the rocket climbs and slows down
				local k = show.Age / show.Rise
				local pos = show.From:Lerp(show.At, 1 - (1 - k) * (1 - k))
				local vel = (show.At - show.From) * (2 * (1 - k) / show.Rise)
				draw(show.Rocket, pos, vel, 2.5, 0.05 + 0.4 * k)
			else
				if show.Rocket then
					free(show.Rocket, spare)
					show.Rocket = nil
					show.Bloom = bloom()
					for _, sp in ipairs(show.Sparks) do
						sp.Inst = streak()
						sp.Inst.BackgroundColor3 = sp.Color
					end
				end
				local age = show.Age - show.Rise
				local k = age / show.Life
				if k >= 1 then
					finish(show)
					table.remove(shows, i)
				else
					-- a soft coloured light where it bursts
					if show.Bloom then
						local bk = math.min(age / 0.5, 1)
						local size = show.Radius * lerp(1.2, 2.6, bk)
						show.Bloom.ImageColor3 = show.Color
						show.Bloom.ImageTransparency = lerp(0.35, 1, bk)
						show.Bloom.Size = UDim2.fromOffset(size, size)
						show.Bloom.Position = UDim2.fromOffset(show.At.X, show.At.Y)
						if bk >= 1 then free(show.Bloom, spareBlooms) show.Bloom = nil end
					end
					local decay = math.exp(-3.4 * age)
					local drop = Vector2.new(0, 28 * age * age)
					local fall = Vector2.new(0, 56 * age)
					local fade = k < 0.5 and 0 or (k - 0.5) / 0.5
					local thick = show.Thick * (1 - 0.35 * k)
					for _, sp in ipairs(show.Sparks) do
						local head = show.At + sp.Dir * (show.Radius * (1 - decay)) + drop
						local vel = sp.Dir * (show.Radius * 3.4 * decay) + fall
						local twinkle = k > 0.6 and (math.sin(t * 30 + sp.Flicker) > 0.4 and 0.4 or 0) or 0
						draw(sp.Inst, head, vel, thick, math.min(1, fade + twinkle))
					end
				end
			end
		end
	end

	function F.Destroy()
		for _, show in ipairs(shows) do finish(show) end
		table.clear(shows)
		pcall(function() layer:Destroy() end)
	end
	return F
end

-- Bats (Halloween) -------------------------------------------------------------------------------
-- Now and then one to three bats flap past across the top of the window.
local function newBats(gui, main)
	local B = {}
	local rng = Random.new()
	local layer = frame({
		Name = "VeltroxBats", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = gui,
	})
	local batId
	onAtlas(function(id) batId = id end)
	local flock = {}
	local nextAt = clock + rng:NextNumber(2.5, 5)

	local function spawn()
		local W = layer.AbsoluteSize.X
		local p, s = main.AbsolutePosition - layer.AbsolutePosition, main.AbsoluteSize
		local dir = rng:NextNumber() < 0.5 and 1 or -1
		-- across the top of the window, where they show against the title bar
		local baseY = math.max(24, p.Y + rng:NextNumber(-50, math.min(36, s.Y * 0.15)))
		for i = 1, rng:NextInteger(1, 3) do
			local size = rng:NextNumber(34, 48)
			local img = Util.New("ImageLabel", {
				BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Active = false,
				Size = UDim2.fromOffset(size, size * 0.625), Parent = layer,
			})
			usePicture(img, batId, "bat")
			table.insert(flock, {
				Inst = img, Size = size, Dir = dir, X = dir > 0 and -40 - i * rng:NextNumber(30, 60) or W + 40 + i * rng:NextNumber(30, 60),
				Y = baseY + rng:NextNumber(-22, 22), Speed = rng:NextNumber(230, 330), Wave = rng:NextNumber(10, 22),
				Freq = rng:NextNumber(2, 3.4), Phase = rng:NextNumber(0, 6.28), Flap = rng:NextNumber(11, 15),
			})
		end
	end

	function B.Update(dt, t, shown)
		layer.Visible = shown
		if not shown then return end
		if #flock == 0 and t >= nextAt then
			if batId then spawn() end
			nextAt = t + rng:NextNumber(9, 18)
		end
		local W = layer.AbsoluteSize.X
		for i = #flock, 1, -1 do
			local b = flock[i]
			b.X = b.X + b.Dir * b.Speed * dt
			local y = b.Y + math.sin(t * b.Freq + b.Phase) * b.Wave
			-- flapping: the wings fold and open (the picture is squashed)
			local open = 0.45 + 0.55 * math.abs(math.sin(t * b.Flap + b.Phase))
			b.Inst.Position = UDim2.fromOffset(b.X, y)
			b.Inst.Size = UDim2.fromOffset(b.Size, b.Size * 0.625 * open)
			b.Inst.Rotation = math.sin(t * b.Freq + b.Phase + 1.2) * 10
			if (b.Dir > 0 and b.X > W + 80) or (b.Dir < 0 and b.X < -80) then
				b.Inst:Destroy()
				table.remove(flock, i)
			end
		end
	end

	function B.Destroy()
		for _, b in ipairs(flock) do pcall(function() b.Inst:Destroy() end) end
		table.clear(flock)
		pcall(function() layer:Destroy() end)
	end
	return B
end

-- New Year countdown --------------------------------------------------------------------------
-- In the player's language (Core/Locale); Seasonal.Text overrides it (see the header).
Seasonal.Text = nil -- { Countdown = "...%s...", Greeting = "...%d..." }

local function texts()
	local custom = type(Seasonal.Text) == "table" and Seasonal.Text or {}
	return custom.Countdown or Locale.T("New Year in %s"), custom.Greeting or Locale.T("Happy New Year %d!")
end

-- seconds to the next midnight of 1 January, the year that starts then, and whether it is
-- New Year's Day now
-- (worked out from the local date: Roblox reads os.time({...}) as UTC, which would put midnight
-- hours off for most players)
function Seasonal.NewYearClock(now)
	now = now or Seasonal.Now()
	local d = os.date("*t", now)
	if d.month == 1 and d.day == 1 then return 0, d.year, true end
	local y = d.year
	local leap = (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0
	local daysAfterToday = (leap and 366 or 365) - d.yday
	local left = daysAfterToday * 86400 + (86400 - (d.hour * 3600 + d.min * 60 + d.sec))
	return math.max(0, left), y + 1, false
end

local function clockText(left)
	local days = math.floor(left / 86400)
	local h, m, s = math.floor(left % 86400 / 3600), math.floor(left % 3600 / 60), math.floor(left % 60)
	if days > 0 then return string.format("%dd %02d:%02d:%02d", days, h, m, s) end
	return string.format("%02d:%02d:%02d", h, m, s)
end

-- a badge in the title bar: time left to midnight, then a greeting
local function newCountdown(window, onMidnight)
	local row = window.TitleRow
	if not row then return nil end
	local C = {}
	local badge = Util.New("Frame", {
		Name = "NewYearCountdown", Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 60,
		ThemeTag = { BackgroundColor3 = "Element" }, Parent = row,
	})
	Util.Round(badge)
	local stroke = Util.Stroke(badge, "Accent", 0.55)
	Util.Padding(badge, 0, 11, 0, 9)
	Util.List(badge, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local star = Seasonal.Picture("sparkle", {
		Size = UDim2.fromOffset(16, 16), ImageColor3 = Color3.fromRGB(255, 214, 92), LayoutOrder = 1, Parent = badge,
	})
	local label = Util.Label({
		Text = "", TextSize = 13, Weight = Enum.FontWeight.Bold, Color = "Text",
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = badge,
	})
	local layout = row:FindFirstChildOfClass("UIListLayout")
	C.Badge, C.Label = badge, label
	local lastLeft, lastText, compact = nil, nil, false
	local shownAt = -1

	function C.Update(t)
		if t - shownAt < 0.25 then
			star.Rotation = (star.Rotation + 1.5) % 360
			return
		end
		shownAt = t
		local left, year, newYearDay = Seasonal.NewYearClock()
		local countdown, greeting = texts()
		local text
		if newYearDay then
			text = compact and tostring(year) .. "!" or string.format(greeting, year)
		else
			text = compact and clockText(left) or string.format(countdown, clockText(left))
		end
		if text ~= lastText then
			lastText = text
			label.Text = text
		end
		-- midnight: celebrate once, when the clock actually passes it while the window is open
		if newYearDay and lastLeft and lastLeft > 0 then
			Util.Tween(stroke, 0.4, { Transparency = 0 })
			label.TextColor3 = Color3.fromRGB(255, 214, 92)
			if onMidnight then task.spawn(onMidnight) end
		end
		lastLeft = newYearDay and 0 or left
		-- short form when the title row runs out of room
		if layout and row.AbsoluteSize.X > 0 then
			local over = layout.AbsoluteContentSize.X > row.AbsoluteSize.X
			if over ~= compact and (over or layout.AbsoluteContentSize.X + 90 < row.AbsoluteSize.X) then
				compact = over
				lastText = nil
			end
		end
	end

	function C.Destroy()
		pcall(function() badge:Destroy() end)
	end
	C.Update(0)
	return C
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
		snow = newSnow(parent, amount, z, cfg.Falling)
		ctl.Snow = snow.Box
	end

	local gui = window.Library and window.Library.ScreenGui
	local fireworks, bats, countdown
	if cfg.Fireworks and gui then
		fireworks = newFireworks(gui, main)
		ctl.Fireworks = fireworks.Layer
	end
	if cfg.Bats and gui then bats = newBats(gui, main) end
	if cfg.Countdown then
		countdown = newCountdown(window, function()
			if fireworks then fireworks.Celebrate(15) end
		end)
		ctl.Countdown = countdown and countdown.Badge
	end
	-- try the midnight show any time: window:GetDecorations() ... ctl:Celebrate()
	function ctl:Celebrate(seconds)
		if fireworks then fireworks.Celebrate(seconds) end
	end

	local ticker
	function ctl:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		if ticker then ticker.Disconnect() end
		box.Destroy()
		if snow then snow.Destroy() end
		if fireworks then fireworks.Destroy() end
		if bats then bats.Destroy() end
		if countdown then countdown.Destroy() end
		pcall(function() root:Destroy() end)
	end
	ticker = track(function(dt, t, still)
		if ctl.Destroyed then return end
		if not root.Parent then ctl:Destroy() return end
		local shown = window.Visible and main.Visible
		if snow then snow.Box.Visible = shown and not still and not window.Minimized end
		if fireworks then fireworks.Update(dt, t, shown and not still) end
		if bats then bats.Update(dt, t, shown and not still) end
		if countdown then countdown.Update(t) end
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
		Corner = o.Corner, Card = true,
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

-- the same style for something smaller (the extras that only a window shows are left out)
function Seasonal.CardStyle(cfg, changes)
	local out = {}
	for k, v in pairs(cfg) do out[k] = v end
	out.Snow, out.Fireworks, out.Bats, out.Countdown = false, false, false, false
	for k, v in pairs(changes or {}) do out[k] = v end
	return out
end

-- the decorations notifications use (smaller, no right picture: the close button sits there)
function Seasonal.NotifyStyle()
	local cfg = Seasonal.Current
	if cfg == nil then cfg = Seasonal.Resolve(nil) end
	if not cfg or not (cfg.Lights or cfg.Hat) then return nil end
	return Seasonal.CardStyle(cfg, { Holly = false, Sparkles = false, GlowStrength = 0.22 })
end

return Seasonal
