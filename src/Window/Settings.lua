-- VeltroxUI / Window / Settings
-- Window:SettingsTab(opts) builds a complete settings page for the people using your hub.
-- Their choices are saved to <Config.Folder>/interface.json and restored on the next run.
--
-- opts: Title ("Settings"), Icon ("settings"), IconColor, Category (put the tab in a category),
--       Save (true), Watermark (options for Window:Watermark),
--       and section switches (all true by default):
--       Appearance, Holiday, Interface, Sounds, Notifications, Background, Configs

local HttpService = game:GetService("HttpService")

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Sounds = require("Core/Sounds")
local Notify = require("Core/Notify")
local Config = require("Core/Config")
local Seasonal = require("Core/Seasonal")
local Locale = require("Core/Locale")
local T = Locale.T

local ANIMATIONS = { "Off", "Slow", "Normal", "Fast" }
local ANIMATION_SPEED = { Off = 0, Slow = 0.6, Normal = 1, Fast = 1.6 }
local POSITIONS = { "Bottom Right", "Top Right", "Bottom Left", "Top Left" }
local NOTIFY_KEYS = { "Default", "Info", "Success", "Warning", "Error" }
local SAMPLE_NOTIFY = {
	Info = "This is an info notification.", Success = "This is a success notification.",
	Warning = "This is a warning notification.", Error = "This is an error notification.",
}
local SNOW_LABELS = { "Off", "In front", "Behind", "Whole screen" }
local SNOW_LAYER = { ["In front"] = "Front", Behind = "Back", ["Whole screen"] = "Screen" }

local function snowLabel(layer)
	for label, l in pairs(SNOW_LAYER) do
		if l == layer then return label end
	end
	return "Off"
end

local STYLE_LABELS = {
	"Auto (by date)", "Christmas", "New Year", "Halloween", "Valentine's Day", "Easter", "Lunar New Year",
	"Eid al-Fitr", "Eid al-Adha",
}
local STYLE_VALUE = {
	["Auto (by date)"] = "Auto", Christmas = "Christmas", ["New Year"] = "NewYear",
	Halloween = "Halloween", ["Valentine's Day"] = "Valentine", Easter = "Easter",
	["Lunar New Year"] = "LunarNewYear", ["Eid al-Fitr"] = "EidFitr", ["Eid al-Adha"] = "EidAdha",
}

local function decorated(cfg)
	return cfg ~= nil and (cfg.Lights or cfg.Hat or cfg.Holly) and true or false
end

local function styleLabel(style)
	for label, v in pairs(STYLE_VALUE) do
		if v == style then return label end
	end
	return STYLE_LABELS[1]
end

-- the holiday style the window follows: "Auto" (the date decides) or a style name
local function styleOf(window)
	if window._holidayStyle then return window._holidayStyle end
	local spec = window._decorationSpec
	if spec == nil or spec == "Auto" or spec == "auto" or (type(spec) == "table" and spec.Auto) then return "Auto" end
	local base = window._decorationBase
	return base and base.Style or "Auto"
end

local function animationName(speed)
	local best, diff = "Normal", math.huge
	for _, name in ipairs(ANIMATIONS) do
		local d = math.abs(ANIMATION_SPEED[name] - (tonumber(speed) or 1))
		if d < diff then best, diff = name, d end
	end
	return best
end

local function spaced(position)
	return (tostring(position):gsub("(%l)(%u)", "%1 %2"))
end

local function fontName(family)
	for _, name in ipairs(Util.FontPresets) do
		if Util.ResolveFont(name) == family then return name end
	end
	return nil
end

return function(window, opts)
	opts = opts or {}
	local lib = window.Library
	local FS = Config.FS
	local path = window.ConfigManager.Folder .. "/interface.json"
	local saveEnabled = opts.Save ~= false

	-- the developer's setup, used by "Reset"
	local defaults = {
		theme = Theme.CurrentName,
		font = Util.FontFamily,
		scale = window.ScaleMultiplier or 1,
		transparency = window.Transparency or 0,
		animation = animationName(Util.AnimationSpeed),
		toggleKey = window.ToggleKey and window.ToggleKey.Name or "RightShift",
		watermark = window._watermark ~= nil,
		keyList = window._keyList ~= nil,
		sounds = Sounds.Enabled,
		volume = math.floor(Sounds.Volume * 100 + 0.5),
		notifySound = "Default",
		uiSounds = Sounds.UI.Enabled,
		notifyPosition = Notify.Position,
		background = type(window._userBackground) == "string" and window._userBackground or "",
		backgroundTransparency = window._backgroundTransparency or 0.35,
		decorations = decorated(window:GetDecorations()),
		holidayStyle = styleLabel(styleOf(window)),
		snow = snowLabel(window:GetDecorations() and window:GetDecorations().Snow),
		lightMode = window:GetDecorations() and window:GetDecorations().Mode or "Twinkle",
		language = Locale.Chosen() or "Auto",
	}
	local notifyDefaults = {}
	for _, k in ipairs(NOTIFY_KEYS) do notifyDefaults[k] = Sounds.Notify[k] end
	notifyDefaults.Enabled = Sounds.Notify.Enabled

	-- saved choices ------------------------------------------------------------
	local prefs = {}
	if saveEnabled then
		local raw = FS.Read(path)
		if type(raw) == "string" and raw ~= "" then
			local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
			if ok and type(data) == "table" then prefs = data end
		end
	end

	local applying = false
	local saveQueued = false
	local function save()
		if not saveEnabled or applying or saveQueued then return end
		saveQueued = true
		task.delay(0.5, function()
			saveQueued = false
			if next(prefs) == nil then FS.Delete(path) return end -- nothing chosen (e.g. right after Reset)
			local ok, json = pcall(HttpService.JSONEncode, HttpService, prefs)
			if ok then FS.Write(path, json) end
		end)
	end
	local function set(key, value)
		if applying then return end
		prefs[key] = value
		save()
	end

	-- appliers -----------------------------------------------------------------
	local function applyAccent(hex, base)
		local color = Util.FromHex(hex)
		if not color then return end
		if base and base ~= "Custom" and Theme.Themes[base] then Theme.Set(base, true) end
		local palette = {}
		for k, v in pairs(Theme.Current) do palette[k] = v end
		palette.Accent = color
		lib:AddTheme("Custom", palette)
		lib:SetTheme("Custom")
	end

	local function applyNotifySound(name)
		if name == nil or name == "Default" then
			for k, v in pairs(notifyDefaults) do Sounds.Notify[k] = v end
		else
			for _, k in ipairs(NOTIFY_KEYS) do Sounds.Notify[k] = name end
			Sounds.Notify.Enabled = name ~= "None"
		end
	end

	-- decorations: true/false, snow: a SNOW_LABELS entry, mode: a light effect, styleName: a
	-- STYLE_LABELS entry (nil keeps each)
	local function applyHoliday(decorations, snow, mode, styleName)
		local current = window:GetDecorations()
		if decorations == nil then decorations = decorated(current) end
		if snow == nil then snow = snowLabel(current and current.Snow) end
		local base = window._decorationBase or {}
		local style = styleName and STYLE_VALUE[styleName]
		if style then
			local oldTheme = Seasonal.Presets[base.Style or "Christmas"] and Seasonal.Presets[base.Style or "Christmas"].Theme
			window._holidayStyle = style
			local resolved = style == "Auto" and Seasonal.Season() or style
			if not resolved then
				window:SetDecorations(false) -- "Auto" on a day without a holiday
				window._holidayStyle = style
				return
			end
			base = Seasonal.Normalize({ Style = resolved }) or base
			-- the theme came with the old holiday: switch it to the new one's
			if oldTheme and Theme.CurrentName == oldTheme and base.Theme and Theme.Themes[base.Theme] and base.Theme ~= oldTheme then
				lib:SetTheme(base.Theme)
			end
		end
		local preset = Seasonal.Presets[base.Style or "Christmas"] or {}
		local spec = {}
		for k, v in pairs(base) do spec[k] = v end
		spec.Lights, spec.Hat, spec.Holly = decorations, decorations, decorations
		-- the extras of the style come and go with the decorations
		spec.SnowCap = decorations and preset.SnowCap or false
		spec.Fireworks = decorations and preset.Fireworks or false
		spec.Countdown = decorations and preset.Countdown or false
		spec.Bats = decorations and preset.Bats or false
		spec.Snow = SNOW_LAYER[snow] or false
		if mode then spec.Mode = mode end
		spec.Auto = nil
		window:SetDecorations(spec)
		if window._holidayStyle == nil then window._holidayStyle = styleOf(window) end
	end

	local function setKeyList(on)
		if on and not window._keyList then
			window:KeybindList(opts.KeybindList)
		elseif not on and window._keyList then
			window:KeybindList(false)
		end
	end

	local function setWatermark(on)
		if on and not window._watermark then
			window:Watermark(opts.Watermark or {})
		elseif not on and window._watermark then
			window._watermark:Destroy()
		end
	end

	-- p holds only the values to apply
	local function applyValues(p)
		if p.language ~= nil then Locale.Set(p.language) end
		if p.theme ~= nil then
			if p.theme == "Custom" and p.accent then
				applyAccent(p.accent, p.baseTheme)
			elseif Theme.Themes[p.theme] then
				lib:SetTheme(p.theme)
			end
		end
		if p.font ~= nil then lib:SetFont(p.font) end
		if p.scale ~= nil then window:SetScale(p.scale) end
		if p.transparency ~= nil then window:SetTransparency(p.transparency) end
		if p.animation ~= nil then lib:SetAnimationSpeed(ANIMATION_SPEED[p.animation] or 1) end
		if p.toggleKey ~= nil then window:SetToggleKey(p.toggleKey) end
		if p.watermark ~= nil then setWatermark(p.watermark) end
		if p.keyList ~= nil then setKeyList(p.keyList) end
		if p.sounds ~= nil then Sounds.Enabled = p.sounds and true or false end
		if p.volume ~= nil then Sounds.SetVolume((tonumber(p.volume) or 50) / 100) end
		if p.notifySound ~= nil then applyNotifySound(p.notifySound) end
		if p.uiSounds ~= nil then Sounds.UI.Enabled = p.uiSounds and true or false end
		if p.notifyPosition ~= nil then lib:SetNotifyPosition(p.notifyPosition) end
		if p.background ~= nil then
			if p.background == "" then
				if window._userBackground then window:SetBackground(nil) end
			elseif p.background ~= window._backgroundSource then
				window:SetBackground(p.background, p.backgroundTransparency or window._backgroundTransparency)
			end
		end
		if p.backgroundTransparency ~= nil then window:SetBackgroundTransparency(p.backgroundTransparency) end
		if p.decorations ~= nil or p.snow ~= nil or p.lightMode ~= nil or p.holidayStyle ~= nil then
			applyHoliday(p.decorations, p.snow, p.lightMode, p.holidayStyle)
		end
		Sounds.Preload()
	end
	local function apply(p)
		applying = true
		local ok, err = pcall(applyValues, p)
		applying = false
		if not ok then warn("[VeltroxUI] settings: " .. tostring(err)) end
	end

	apply(prefs)

	-- page ---------------------------------------------------------------------
	local tabOpts = { Title = opts.Title or "Settings", Icon = opts.Icon or "settings", IconColor = opts.IconColor }
	local tab = opts.Category and opts.Category:Tab(tabOpts) or window:Tab(tabOpts)
	-- this page is the library's own: its words come in the player's language
	Locale.Builtin(tab)
	local function on(key) return opts[key] ~= false end
	local ui = {}

	if on("Appearance") then
		local sec = tab:Section({ Title = "Appearance", Icon = "palette" })
		ui.theme = sec:Dropdown({
			Title = "Theme", Values = lib:GetThemes(), Default = Theme.CurrentName,
			Callback = function(name)
				if not name then return end
				lib:SetTheme(name)
				if name ~= "Custom" then set("baseTheme", name) end
				set("theme", name)
			end,
		})
		-- keep the controls in step when the script changes the theme, and remember that choice
		local themeConn = lib:OnThemeChanged(function(name)
			if not ui.theme then return end
			ui.theme:Refresh(lib:GetThemes(), true)
			ui.theme:Set(name, true)
			if name ~= "Custom" then
				-- not while dragging the picker: that path always lands on "Custom"
				if ui.accent then ui.accent:Set(Theme.Get("Accent"), true) end
				if Theme.Themes[name] then set("baseTheme", name) end
				set("theme", name)
			end
		end)
		table.insert(window.Connections, themeConn)

		-- the picker fires while dragging; rebuild the theme at most every 0.12 s
		local latest, scheduled = nil, false
		ui.accent = sec:Colorpicker({
			Title = "Accent color", Desc = "Builds a 'Custom' theme from the current one",
			Default = Util.ToHex(Theme.Get("Accent")),
			Callback = function(color)
				latest = Util.ToHex(color)
				if scheduled then return end
				scheduled = true
				task.delay(0.12, function()
					scheduled = false
					if Theme.CurrentName ~= "Custom" then prefs.baseTheme = Theme.CurrentName end
					applyAccent(latest, prefs.baseTheme)
					set("accent", latest)
					set("theme", "Custom")
				end)
			end,
		})
		ui.font = sec:Dropdown({
			Title = "Font", Values = lib:GetFonts(), Default = fontName(Util.FontFamily) or "Builder Sans",
			Callback = function(name)
				if not name then return end
				lib:SetFont(name)
				set("font", name)
			end,
		})
	end

	if on("Holiday") then
		local sec = tab:Section({ Title = "Holiday", Icon = "snowflake" })
		local cfg = window:GetDecorations()
		ui.holidayStyle = sec:Dropdown({
			Title = "Season", Desc = "Auto picks the holiday from today's date",
			Values = STYLE_LABELS, Default = styleLabel(styleOf(window)),
			Callback = function(label)
				if not label then return end
				applyHoliday(nil, nil, nil, label)
				set("holidayStyle", label)
			end,
		})
		ui.decorations = sec:Toggle({
			Title = "Decorations", Desc = "String lights and the holiday's pictures on the corners",
			Default = decorated(cfg), FireOnStart = false,
			Callback = function(v)
				applyHoliday(v, nil)
				set("decorations", v)
			end,
		})
		ui.snow = sec:Dropdown({
			Title = "Snowfall", Desc = "Snow, leaves or hearts: in front of the menu, behind it or over the whole screen",
			Values = SNOW_LABELS, Default = snowLabel(cfg and cfg.Snow),
			Callback = function(label)
				if not label then return end
				applyHoliday(nil, label)
				set("snow", label)
			end,
		})
		ui.lightMode = sec:Dropdown({
			Title = "Light effect", Desc = "How the bulbs light up",
			Values = Seasonal.Modes, Default = cfg and cfg.Mode or "Twinkle",
			Callback = function(mode)
				if not mode then return end
				applyHoliday(nil, nil, mode)
				set("lightMode", mode)
			end,
		})
	end

	if on("Interface") then
		local sec = tab:Section({ Title = "Interface", Icon = "monitor" })
		local languages = { { Title = "Auto", Label = "Auto" } }
		for _, code in ipairs(Locale.List()) do table.insert(languages, { Title = code, Label = Locale.Names[code] }) end
		ui.language = sec:Dropdown({
			Title = "Language", Desc = "Auto uses your Roblox language",
			Values = languages, Default = Locale.Chosen() or "Auto", Search = false,
			Callback = function(code)
				if not code then return end
				Locale.Set(code)
				set("language", code)
			end,
		})
		ui.scale = sec:Slider({
			Title = "UI scale", Desc = "Make the window smaller or bigger", Min = 0.6, Max = 1.4, Step = 0.05,
			Default = window.ScaleMultiplier or 1,
			Callback = function(v) window:SetScale(v) set("scale", v) end,
		})
		ui.transparency = sec:Slider({
			Title = "Window transparency", Desc = "See the game through the window", Min = 0, Max = 0.8, Step = 0.05,
			Default = window.Transparency or 0,
			Callback = function(v) window:SetTransparency(v) set("transparency", v) end,
		})
		ui.animation = sec:Dropdown({
			Title = "Animations", Values = ANIMATIONS, Default = animationName(Util.AnimationSpeed),
			Callback = function(name)
				if not name then return end
				lib:SetAnimationSpeed(ANIMATION_SPEED[name] or 1)
				set("animation", name)
			end,
		})
		ui.toggleKey = sec:Keybind({
			Title = "Toggle UI key", Default = window.ToggleKey and window.ToggleKey.Name or "RightShift", KeyList = false,
			ChangedCallback = function(key)
				if not key then return end
				window:SetToggleKey(key)
				set("toggleKey", key)
			end,
		})
		ui.watermark = sec:Toggle({
			Title = "Watermark", Desc = "FPS, ping and time bar (drag it anywhere)", Default = window._watermark ~= nil,
			FireOnStart = false,
			Callback = function(v) setWatermark(v) set("watermark", v) end,
		})
		ui.keyList = not Util.IsMobile() and sec:Toggle({
			Title = "Keybind list", Desc = "Your keys and which are on, on screen (drag it anywhere)", Default = window._keyList ~= nil,
			FireOnStart = false,
			Callback = function(v) setKeyList(v) set("keyList", v) end,
		})
	end

	if on("Sounds") then
		local sec = tab:Section({ Title = "Sounds", Icon = "volume-2" })
		ui.sounds = sec:Toggle({
			Title = "Sounds", Desc = "Turn every sound on or off", Default = Sounds.Enabled, FireOnStart = false,
			Callback = function(v)
				Sounds.Enabled = v
				if v then Sounds.Preload() end
				set("sounds", v)
			end,
		})
		ui.volume = sec:Slider({
			Title = "Volume", Min = 0, Max = 100, Step = 1, Suffix = "%", Default = math.floor(Sounds.Volume * 100 + 0.5),
			Callback = function(v) Sounds.SetVolume(v / 100) set("volume", v) end,
		})
		local values = { "Default" }
		for _, name in ipairs(Sounds.Presets) do
			if name ~= "Click" and name ~= "Toggle" then table.insert(values, name) end
		end
		ui.notifySound = sec:Dropdown({
			Title = "Notification sound", Desc = "Default uses a different sound for each type",
			Values = values, Default = prefs.notifySound or "Default",
			Callback = function(name)
				if not name then return end
				applyNotifySound(name)
				Sounds.Preload()
				local preview = name == "Default" and notifyDefaults.Info or name
				Sounds.Play(preview, Sounds.Notify.Volume)
				set("notifySound", name)
			end,
		})
		ui.uiSounds = sec:Toggle({
			Title = "Click sounds", Desc = "Buttons, toggles, dropdowns and tabs", Default = Sounds.UI.Enabled,
			FireOnStart = false,
			Callback = function(v) lib:SetUISounds(v) set("uiSounds", v) end,
		})
	end

	if on("Notifications") then
		local sec = tab:Section({ Title = "Notifications", Icon = "bell" })
		ui.notifyPosition = sec:Dropdown({
			Title = "Position", Values = POSITIONS, Default = spaced(Notify.Position),
			Callback = function(v)
				if not v then return end
				local position = v:gsub("%s", "")
				lib:SetNotifyPosition(position)
				set("notifyPosition", position)
			end,
		})
		local row = sec:Group()
		for _, kind in ipairs({ "Info", "Success", "Warning", "Error" }) do
			row:Button({
				Title = kind, Center = true,
				Callback = function()
					lib:Notify({ Title = T(kind), Content = T(SAMPLE_NOTIFY[kind]), Type = kind, Duration = 3 })
				end,
			})
		end
	end

	if on("Background") then
		local sec = tab:Section({ Title = "Window background", Icon = "image", Opened = false })
		local source = type(window._userBackground) == "string" and window._userBackground or ""
		local transparency = window._backgroundTransparency or 0.35
		ui.background = sec:Input({
			Title = "Image or GIF", Desc = "Asset ID, image / GIF link (Discord too) or workspace file",
			Placeholder = "https://...", Default = source,
			Callback = function(text) source = text end,
		})
		ui.backgroundTransparency = sec:Slider({
			Title = "Image transparency", Min = 0, Max = 1, Step = 0.05, Default = transparency,
			Callback = function(v)
				transparency = v
				window:SetBackgroundTransparency(v)
				set("backgroundTransparency", v)
			end,
		})
		local row = sec:Group()
		row:Button({
			Title = "Apply", Icon = "check", Variant = "Primary",
			Callback = function()
				if source == "" then return end
				window:SetBackground(source, transparency)
				set("background", source)
			end,
		})
		row:Button({
			Title = "Remove", Icon = "x", Center = true,
			Callback = function()
				window:SetBackground(nil)
				set("background", "")
			end,
		})
	end

	if on("Configs") then
		local CM = window.ConfigManager
		local sec = tab:Section({ Title = "Configs", Icon = "save", Opened = false })
		local where = sec:Paragraph({
			Title = CM.Persistent and "Saved to disk" or "Memory only",
			Desc = CM.Persistent and T("Configs are stored in %s.", "<b>" .. CM.ConfigFolder .. "</b>")
				or "This executor has no file functions; configs last until you leave.",
			Icon = CM.Persistent and "folder" or "triangle-alert",
			Color = CM.Persistent and "Success" or "Warning",
		})
		if CM.Persistent and where then
			function where:_localize(tr)
				self.Desc = tr("Configs are stored in %s.", "<b>" .. CM.ConfigFolder .. "</b>")
				self.DescLabel.Text = self.Desc
			end
			Locale.Apply(where)
		end
		local name = "default"
		sec:Input({ Title = "Config name", Placeholder = "default", Default = name, Callback = function(t)
			if t ~= "" then name = t end
		end })
		local list = sec:Dropdown({ Title = "Saved configs", Values = CM:List(), Callback = function(v)
			if v then name = v end
		end })
		local function refresh() list:Refresh(CM:List(), true) end
		local row = sec:Group()
		row:Button({ Title = "Save", Icon = "save", Variant = "Primary", Callback = function()
			local ok, res = CM:Save(name)
			refresh()
			lib:Notify({ Title = T(ok and "Config saved" or "Save failed"), Content = tostring(res), Type = ok and "Success" or "Error", Duration = 3 })
		end })
		row:Button({ Title = "Load", Icon = "download", Center = true, Callback = function()
			local ok, res = CM:Load(name)
			lib:Notify({
				Title = T(ok and "Config loaded" or "Load failed"),
				Content = ok and T("%s values applied", tostring(res)) or tostring(res),
				Type = ok and "Success" or "Error", Duration = 3,
			})
		end })
		row:Button({ Title = "Delete", Icon = "trash-2", Variant = "Danger", Callback = function()
			CM:Delete(name)
			refresh()
			lib:Notify({ Title = T("Config deleted"), Content = name, Type = "Warning", Duration = 3 })
		end })
		sec:Toggle({
			Title = "Auto load", Desc = "Load the selected config when the script runs", Default = CM:GetAutoLoad() ~= nil,
			FireOnStart = false,
			Callback = function(v) CM:SetAutoLoad(v and name or nil) end,
		})
	end

	-- reset --------------------------------------------------------------------
	local function syncControls()
		local function quiet(el, value) if el and value ~= nil then pcall(el.Set, el, value, true) end end
		quiet(ui.theme, Theme.CurrentName)
		quiet(ui.accent, Theme.Get("Accent"))
		quiet(ui.font, fontName(Util.FontFamily) or "Builder Sans")
		quiet(ui.scale, window.ScaleMultiplier or 1)
		quiet(ui.transparency, window.Transparency or 0)
		quiet(ui.animation, animationName(Util.AnimationSpeed))
		quiet(ui.toggleKey, window.ToggleKey and window.ToggleKey.Name)
		quiet(ui.watermark, window._watermark ~= nil)
		quiet(ui.keyList, window._keyList ~= nil)
		quiet(ui.sounds, Sounds.Enabled)
		quiet(ui.volume, math.floor(Sounds.Volume * 100 + 0.5))
		quiet(ui.notifySound, "Default")
		quiet(ui.uiSounds, Sounds.UI.Enabled)
		quiet(ui.notifyPosition, spaced(Notify.Position))
		quiet(ui.background, defaults.background)
		quiet(ui.backgroundTransparency, defaults.backgroundTransparency)
		quiet(ui.holidayStyle, defaults.holidayStyle)
		quiet(ui.decorations, decorated(window:GetDecorations()))
		quiet(ui.snow, snowLabel(window:GetDecorations() and window:GetDecorations().Snow))
		quiet(ui.lightMode, window:GetDecorations() and window:GetDecorations().Mode or "Twinkle")
		quiet(ui.language, Locale.Chosen() or "Auto")
	end

	tab:Button({
		Title = "Reset settings", Desc = "Back to the defaults of this script", Icon = "rotate-ccw", Variant = "Danger",
		Callback = function()
			window:Dialog({
				Title = T("Reset settings?"),
				Content = T("Theme, font, sounds and the other choices on this page go back to their defaults."),
				Icon = "rotate-ccw",
				Buttons = {
					{ Title = T("Cancel") },
					{ Title = T("Reset"), Variant = "Danger", Callback = function()
						prefs = {}
						apply(defaults)
						syncControls()
						if saveEnabled then FS.Delete(path) end
						lib:Notify({ Title = T("Settings reset"), Content = T("Defaults restored."), Type = "Success", Duration = 3 })
					end },
				},
			})
		end,
	})

	if opts.Unload ~= false then
		tab:Button({
			Title = "Unload script", Desc = "Close the menu and stop everything the script runs", Icon = "power", Variant = "Danger",
			Callback = function()
				window:Dialog({
					Title = T("Unload the script?"),
					Content = T("The menu closes and its features stop. Run the script again to bring it back."),
					Icon = "power",
					Buttons = {
						{ Title = T("Cancel") },
						{ Title = T("Unload"), Variant = "Danger", Callback = function() lib:Unload() end },
					},
				})
			end,
		})
	end

	return tab
end
