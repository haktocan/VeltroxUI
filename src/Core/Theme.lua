-- VeltroxUI / Core / Theme
-- Theme registry, live binding of instance properties and runtime switching.

local TweenService = game:GetService("TweenService")

local Theme = {}

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- Every theme key used by the library. Custom themes inherit missing keys from "Dark".
Theme.Keys = {
	"Accent", "AccentText", "Background", "Topbar", "Sidebar", "Content", "Element", "ElementHover",
	"Section", "Stroke", "Text", "SubText", "Placeholder", "Toggle", "Knob", "Icon",
	"Success", "Warning", "Danger", "Highlight", "Overlay", "Shadow", "Notification",
}

Theme.Themes = {
	Dark = {
		Accent = rgb(62, 214, 232), AccentText = rgb(10, 18, 22),
		Background = rgb(17, 17, 19), Topbar = rgb(17, 17, 19), Sidebar = rgb(17, 17, 19),
		Content = rgb(26, 26, 29), Element = rgb(38, 38, 42), ElementHover = rgb(46, 46, 51),
		Section = rgb(31, 31, 35), Stroke = rgb(255, 255, 255), Text = rgb(240, 240, 245),
		SubText = rgb(150, 150, 160), Placeholder = rgb(110, 110, 120), Toggle = rgb(62, 62, 68),
		Knob = rgb(255, 255, 255), Icon = rgb(220, 220, 228),
		Success = rgb(52, 211, 120), Warning = rgb(250, 190, 60), Danger = rgb(244, 72, 60),
		Highlight = rgb(160, 240, 40), Overlay = rgb(10, 10, 12), Shadow = rgb(0, 0, 0),
		Notification = rgb(24, 24, 27),
	},
	Midnight = {
		Accent = rgb(59, 99, 255), AccentText = rgb(255, 255, 255),
		Background = rgb(10, 13, 26), Topbar = rgb(10, 13, 26), Sidebar = rgb(10, 13, 26),
		Content = rgb(16, 21, 40), Element = rgb(25, 31, 56), ElementHover = rgb(32, 40, 70),
		Section = rgb(20, 26, 48), Text = rgb(232, 236, 255), SubText = rgb(138, 148, 190),
		Placeholder = rgb(98, 108, 150), Toggle = rgb(44, 52, 86), Icon = rgb(200, 210, 255),
		Overlay = rgb(6, 8, 18), Notification = rgb(15, 19, 36),
	},
	["Vanta Red"] = {
		Accent = rgb(232, 36, 56), AccentText = rgb(255, 255, 255),
		Background = rgb(9, 8, 9), Topbar = rgb(9, 8, 9), Sidebar = rgb(9, 8, 9),
		Content = rgb(18, 15, 16), Element = rgb(29, 23, 25), ElementHover = rgb(38, 29, 31),
		Section = rgb(23, 19, 20), Text = rgb(245, 235, 236), SubText = rgb(160, 136, 140),
		Placeholder = rgb(120, 98, 102), Toggle = rgb(52, 40, 43), Icon = rgb(240, 210, 214),
		Overlay = rgb(6, 4, 5), Notification = rgb(17, 13, 14),
	},
	Emerald = {
		Accent = rgb(16, 200, 130), AccentText = rgb(4, 24, 16),
		Background = rgb(9, 20, 16), Topbar = rgb(9, 20, 16), Sidebar = rgb(9, 20, 16),
		Content = rgb(14, 30, 24), Element = rgb(21, 42, 34), ElementHover = rgb(27, 52, 42),
		Section = rgb(17, 36, 29), Text = rgb(226, 250, 240), SubText = rgb(128, 176, 156),
		Placeholder = rgb(92, 136, 118), Toggle = rgb(36, 64, 54), Icon = rgb(190, 240, 220),
		Overlay = rgb(5, 12, 9), Notification = rgb(13, 27, 22),
	},
	Violet = {
		Accent = rgb(140, 92, 255), AccentText = rgb(255, 255, 255),
		Background = rgb(16, 12, 26), Topbar = rgb(16, 12, 26), Sidebar = rgb(16, 12, 26),
		Content = rgb(24, 18, 40), Element = rgb(35, 27, 58), ElementHover = rgb(44, 34, 72),
		Section = rgb(29, 22, 48), Text = rgb(240, 234, 255), SubText = rgb(160, 146, 200),
		Placeholder = rgb(116, 104, 156), Toggle = rgb(56, 44, 88), Icon = rgb(220, 206, 255),
		Overlay = rgb(9, 7, 16), Notification = rgb(22, 17, 36),
	},
	-- winter themes
	Christmas = {
		Accent = rgb(230, 57, 70), AccentText = rgb(255, 255, 255),
		Background = rgb(11, 20, 15), Topbar = rgb(11, 20, 15), Sidebar = rgb(11, 20, 15),
		Content = rgb(16, 29, 22), Element = rgb(24, 41, 32), ElementHover = rgb(31, 52, 41),
		Section = rgb(19, 34, 26), Text = rgb(244, 248, 245), SubText = rgb(152, 180, 164),
		Placeholder = rgb(110, 138, 122), Toggle = rgb(40, 62, 50), Icon = rgb(216, 238, 224),
		Highlight = rgb(255, 204, 92), Overlay = rgb(6, 12, 9), Notification = rgb(15, 27, 21),
	},
	Frost = {
		Accent = rgb(120, 196, 255), AccentText = rgb(8, 20, 34),
		Background = rgb(12, 17, 27), Topbar = rgb(12, 17, 27), Sidebar = rgb(12, 17, 27),
		Content = rgb(18, 25, 39), Element = rgb(27, 37, 56), ElementHover = rgb(35, 47, 70),
		Section = rgb(22, 30, 46), Text = rgb(236, 244, 255), SubText = rgb(146, 166, 196),
		Placeholder = rgb(104, 122, 152), Toggle = rgb(44, 58, 84), Icon = rgb(206, 226, 255),
		Overlay = rgb(7, 10, 17), Notification = rgb(16, 22, 35),
	},
	Halloween = {
		Accent = rgb(255, 128, 32), AccentText = rgb(22, 12, 4),
		Background = rgb(16, 11, 20), Topbar = rgb(16, 11, 20), Sidebar = rgb(16, 11, 20),
		Content = rgb(23, 16, 29), Element = rgb(34, 24, 42), ElementHover = rgb(44, 31, 54),
		Section = rgb(28, 20, 35), Text = rgb(248, 240, 232), SubText = rgb(178, 158, 176),
		Placeholder = rgb(128, 110, 128), Toggle = rgb(52, 38, 62), Icon = rgb(255, 196, 140),
		Highlight = rgb(176, 112, 255), Overlay = rgb(8, 5, 10), Notification = rgb(21, 15, 27),
	},
	Valentine = {
		Accent = rgb(255, 84, 140), AccentText = rgb(255, 255, 255),
		Background = rgb(22, 11, 17), Topbar = rgb(22, 11, 17), Sidebar = rgb(22, 11, 17),
		Content = rgb(31, 16, 24), Element = rgb(44, 23, 34), ElementHover = rgb(56, 30, 44),
		Section = rgb(37, 19, 29), Text = rgb(255, 242, 246), SubText = rgb(206, 160, 178),
		Placeholder = rgb(150, 112, 128), Toggle = rgb(66, 36, 51), Icon = rgb(255, 196, 214),
		Highlight = rgb(255, 196, 92), Overlay = rgb(10, 5, 8), Notification = rgb(28, 14, 22),
	},
	Spring = {
		Accent = rgb(126, 214, 140), AccentText = rgb(16, 26, 18),
		Background = rgb(18, 16, 26), Topbar = rgb(18, 16, 26), Sidebar = rgb(18, 16, 26),
		Content = rgb(26, 23, 37), Element = rgb(37, 33, 52), ElementHover = rgb(48, 43, 66),
		Section = rgb(31, 28, 44), Text = rgb(246, 244, 255), SubText = rgb(184, 176, 214),
		Placeholder = rgb(130, 124, 160), Toggle = rgb(56, 50, 76), Icon = rgb(255, 200, 226),
		Highlight = rgb(255, 214, 110), Overlay = rgb(8, 7, 12), Notification = rgb(22, 20, 32),
	},
	Lunar = {
		Accent = rgb(240, 62, 56), AccentText = rgb(255, 255, 255),
		Background = rgb(22, 10, 10), Topbar = rgb(22, 10, 10), Sidebar = rgb(22, 10, 10),
		Content = rgb(32, 14, 14), Element = rgb(46, 20, 20), ElementHover = rgb(60, 26, 26),
		Section = rgb(38, 16, 16), Text = rgb(255, 244, 232), SubText = rgb(214, 170, 150),
		Placeholder = rgb(150, 112, 100), Toggle = rgb(70, 32, 30), Icon = rgb(255, 206, 120),
		Highlight = rgb(255, 196, 64), Overlay = rgb(10, 4, 4), Notification = rgb(28, 12, 12),
	},
	Eid = {
		Accent = rgb(232, 186, 80), AccentText = rgb(22, 20, 12),
		Background = rgb(10, 20, 18), Topbar = rgb(10, 20, 18), Sidebar = rgb(10, 20, 18),
		Content = rgb(14, 28, 25), Element = rgb(20, 40, 36), ElementHover = rgb(28, 52, 47),
		Section = rgb(17, 34, 30), Text = rgb(240, 248, 240), SubText = rgb(160, 196, 184),
		Placeholder = rgb(110, 140, 130), Toggle = rgb(32, 58, 52), Icon = rgb(240, 206, 130),
		Highlight = rgb(64, 200, 170), Overlay = rgb(4, 10, 9), Notification = rgb(12, 24, 22),
	},
	Light = {
		Accent = rgb(37, 99, 235), AccentText = rgb(255, 255, 255),
		Background = rgb(236, 237, 241), Topbar = rgb(236, 237, 241), Sidebar = rgb(236, 237, 241),
		Content = rgb(248, 248, 250), Element = rgb(255, 255, 255), ElementHover = rgb(242, 243, 247),
		Section = rgb(241, 242, 246), Stroke = rgb(0, 0, 0), Text = rgb(24, 24, 30),
		SubText = rgb(100, 100, 115), Placeholder = rgb(150, 150, 160), Toggle = rgb(208, 210, 218),
		Icon = rgb(50, 50, 60), Overlay = rgb(230, 231, 236), Notification = rgb(255, 255, 255),
	},
}

Theme.Order = { "Dark", "Midnight", "Vanta Red", "Emerald", "Violet", "Christmas", "Frost", "Halloween", "Valentine", "Spring", "Lunar", "Eid", "Light" }
Theme.CurrentName = "Dark"
Theme.Current = Theme.Themes.Dark
Theme.StrokeTransparency = { Dark = 0.93, Light = 0.9 }

-- Strong keys on purpose: Roblox may collect an Instance's Lua wrapper while the Instance is
-- still on screen, and a weak-keyed table would then silently drop the binding (that element
-- would stop following theme changes). Entries are removed when the Instance is destroyed.
local bindings = {}
local destroyConns = {}
local listeners = {}

local function resolve(name)
	local base = Theme.Themes.Dark
	local t = Theme.Themes[name]
	if not t then return nil end
	if t == base then return t end
	return setmetatable({}, {
		__index = function(_, k)
			local v = rawget(t, k)
			if v == nil then v = base[k] end
			return v
		end,
	})
end

function Theme.Get(key)
	local v = Theme.Current[key]
	if v == nil then v = Theme.Themes.Dark[key] end
	return v or Color3.new(1, 0, 1)
end

local function valueOf(key, theme)
	if type(key) == "function" then return key(theme) end
	if typeof(key) == "Color3" then return key end
	return Theme.Get(key)
end

-- Bind: map of Property -> ThemeKey (or Color3, or function(theme) -> value)
function Theme.Bind(inst, map)
	local existing = bindings[inst]
	if existing then
		for k, v in pairs(map) do existing[k] = v end
	else
		bindings[inst] = map
		existing = map
		if typeof(inst) == "Instance" then
			local ok, conn = pcall(function()
				return inst.Destroying:Connect(function()
					bindings[inst] = nil
					destroyConns[inst] = nil
				end)
			end)
			if ok then destroyConns[inst] = conn end
		end
	end
	for prop, key in pairs(map) do
		local value = valueOf(key, Theme.Current)
		pcall(function() inst[prop] = value end)
	end
	return inst
end

function Theme.Unbind(inst)
	bindings[inst] = nil
	local conn = destroyConns[inst]
	destroyConns[inst] = nil
	if conn then conn:Disconnect() end
end

function Theme.OnChanged(fn)
	table.insert(listeners, fn)
	return {
		Disconnect = function()
			for i, f in ipairs(listeners) do
				if f == fn then table.remove(listeners, i) break end
			end
		end,
	}
end

function Theme.Add(name, palette)
	assert(type(name) == "string", "Theme name must be a string")
	local t = {}
	for k, v in pairs(palette or {}) do
		if typeof(v) == "Color3" then
			t[k] = v
		elseif k == "BackgroundImage" or k == "BackgroundImageTransparency" then
			t[k] = v
		elseif type(v) == "string" and v:sub(1, 1) == "#" then
			local hex = v:sub(2)
			if #hex == 6 then
				t[k] = Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
			end
		end
	end
	local isNew = Theme.Themes[name] == nil
	Theme.Themes[name] = t
	if isNew then table.insert(Theme.Order, name) end
	if Theme.CurrentName == name then Theme.Set(name, true) end
	return t
end

function Theme.Set(name, instant)
	local resolved = resolve(name)
	if not resolved then
		warn("[VeltroxUI] Unknown theme: " .. tostring(name))
		return false
	end
	Theme.CurrentName = name
	Theme.Current = resolved
	local info = TweenInfo.new(instant and 0 or 0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	for inst, map in pairs(bindings) do
		if typeof(inst) == "Instance" then
			local goal = {}
			for prop, key in pairs(map) do
				goal[prop] = valueOf(key, resolved)
			end
			-- tween what is on screen; set the rest directly so it is right when shown again
			local ok = inst.Parent ~= nil and pcall(function() TweenService:Create(inst, info, goal):Play() end)
			if not ok then
				for prop, value in pairs(goal) do pcall(function() inst[prop] = value end) end
			end
		end
	end
	for _, fn in ipairs(listeners) do
		task.spawn(pcall, fn, resolved, name)
	end
	return true
end

function Theme.GetStrokeTransparency()
	return Theme.CurrentName == "Light" and 0.9 or 0.93
end

return Theme
