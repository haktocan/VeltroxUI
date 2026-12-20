-- VeltroxUI — modern Roblox UI library
-- Entry module: exposes CreateWindow, Notify, theming, icons and config.

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Config = require("Core/Config")
local Notify = require("Core/Notify")
local Window = require("Window/Window")
local KeySystem = require("Core/KeySystem")
local Sounds = require("Core/Sounds")
local Seasonal = require("Core/Seasonal")
local Locale = require("Core/Locale")

local VeltroxUI = {
	Version = "1.8.0",
	Flags = {},
	Windows = {},
	Theme = Theme,
	Themes = Theme.Themes,
	Icons = Icons,
	Config = Config,
	Util = Util,
	Assets = require("Core/Assets"),
	Gif = require("Core/Gif"), -- .Decode(data, opts, onFrame), .EncodePNG(...)
	NotifyConfig = Notify, -- .Max, .Width, .Position
	Sounds = Sounds, -- .Volume, .Notify, .UI, .Presets, .Play(src)
	Seasonal = Seasonal, -- .Season(), .Calendar, .Presets, .BulbColors, .TimeOffset
	Keys = KeySystem, -- .Check, .GetHWID, .Providers, .ClearSaved
}

-- Re-execution: shut the previous copy down completely (its key listeners included),
-- otherwise the old copy keeps reacting to input and can tear down the new GUI.
-- "__VertoxUI_Instance" is the key used before the rename; checking it shuts old copies down too.
local genv = (type(getgenv) == "function" and getgenv()) or _G
for _, key in ipairs({ "__VeltroxUI_Instance", "__VertoxUI_Instance" }) do
	local previous = rawget(genv, key)
	if type(previous) == "table" and type(previous.Destroy) == "function" and not previous.Destroyed then
		pcall(previous.Destroy, previous)
	end
	rawset(genv, key, VeltroxUI)
end

-- In season, start downloading the decorations' pictures while the script builds its window
-- (deferred, so a script that changes Seasonal.Default or Seasonal.BaseURL first is respected)
task.defer(function()
	if not VeltroxUI.Destroyed and Seasonal.Safe(Seasonal.Resolve, nil) then Seasonal.Safe(Seasonal.Preload) end
end)

local function ensureGui(self)
	if self.Destroyed then return nil end
	if self.ScreenGui and self.ScreenGui.Parent then return self.ScreenGui end
	local parent = Util.GetGuiParent()
	-- leftover GUI from an older build that had no shutdown hook
	if not self.ScreenGui then
		pcall(function()
			for _, name in ipairs({ "VeltroxUI", "VertoxUI" }) do
				local old = parent:FindFirstChild(name)
				if old and old:IsA("ScreenGui") then old:Destroy() end
			end
		end)
	end
	local gui = Util.New("ScreenGui", {
		Name = "VeltroxUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 999,
	})
	Util.Protect(gui)
	gui.Parent = parent
	self.ScreenGui = gui
	Notify.Init(gui)
	Sounds.Preload()
	return gui
end

function VeltroxUI:CreateWindow(opts)
	opts = opts or {}
	if self.Destroyed then error("[VeltroxUI] this instance was destroyed; load the library again", 2) end
	ensureGui(self)
	if opts.Language ~= nil then Locale.Set(opts.Language) end
	-- holidays: decorations everywhere in season, and the season's theme when the script picked none
	local festive = Seasonal.Safe(Seasonal.Resolve, opts.Decorations)
	if opts.Theme then
		Theme.Set(opts.Theme, true)
	elseif festive and not self._themeChosen and Theme.Themes[festive.Theme or "Christmas"] then
		Theme.Set(festive.Theme or "Christmas", true)
	end
	if opts.IconType then Icons.SetType(opts.IconType) end
	if opts.Font then Util.FontFamily = Util.ResolveFont(opts.Font) or Util.FontFamily end
	if opts.AnimationSpeed ~= nil then self:SetAnimationSpeed(opts.AnimationSpeed) end
	if opts.Sounds ~= nil then
		if type(opts.Sounds) == "table" then Sounds.Configure(opts.Sounds) else Sounds.Enabled = opts.Sounds and true or false end
	end
	if opts.KeySystem then
		local ks = type(opts.KeySystem) == "table" and opts.KeySystem or {}
		ks.Title = ks.Title or opts.Title
		ks.Logo = ks.Logo or opts.Logo
		ks.Icon = ks.Icon or (not opts.Logo and opts.Icon) or nil
		ks.Folder = ks.Folder or (type(opts.Config) == "table" and opts.Config.Folder) or "VeltroxUI"
		if ks.Decorations == nil then ks.Decorations = opts.Decorations end
		if not self:KeySystem(ks) then
			-- closed without a valid key: shut down and stop the calling script here
			self:Destroy()
			coroutine.yield()
			return nil
		end
	end
	local win = Window.new(self, opts)
	table.insert(self.Windows, win)
	return win
end

-- Blocking key prompt; returns valid:boolean, key:string?
-- (CreateWindow runs this for you when opts.KeySystem is set)
function VeltroxUI:KeySystem(opts)
	local gui = ensureGui(self)
	if not gui then return false end
	return KeySystem.Prompt(gui, opts or {})
end

function VeltroxUI:ClearSavedKey(folder)
	KeySystem.ClearSaved({ Folder = folder })
end

function VeltroxUI:Notify(opts)
	if not ensureGui(self) then return nil end
	for _, w in ipairs(self.Windows) do
		if w._introRunning then
			-- keep the loading screen clean: show it once the window is open
			local real = nil
			local proxy = setmetatable({}, {
				__index = function(_, k)
					return function(_, ...)
						if real and type(real[k]) == "function" then return real[k](real, ...) end
					end
				end,
			})
			task.spawn(function()
				while w._introRunning and not self.Destroyed do task.wait(0.05) end
				if self.Destroyed then return end
				task.wait(0.3)
				real = Notify.Send(opts)
			end)
			return proxy
		end
	end
	return Notify.Send(opts)
end

-- "BottomRight" | "TopRight" | "BottomLeft" | "TopLeft"
function VeltroxUI:SetNotifyPosition(position)
	Notify.SetPosition(position)
end

function VeltroxUI:SetTheme(name)
	self._themeChosen = true
	return Theme.Set(name)
end

-- fn(name, palette) runs after every theme change; returns a connection with :Disconnect()
function VeltroxUI:OnThemeChanged(fn)
	assert(type(fn) == "function", "OnThemeChanged expects a function")
	return Theme.OnChanged(function(palette, name) fn(name, palette) end)
end

-- palette: { Accent = Color3 | "#hex", Background = ..., ... } — missing keys inherit from Dark
function VeltroxUI:AddTheme(name, palette)
	return Theme.Add(name, palette)
end

function VeltroxUI:GetThemes()
	local list = {}
	for _, n in ipairs(Theme.Order) do table.insert(list, n) end
	return list
end

function VeltroxUI:GetCurrentTheme()
	return Theme.CurrentName
end

-- SetFont("Montserrat" | "rbxasset://fonts/families/X.json" | Enum.Font): text on screen changes too
function VeltroxUI:SetFont(font)
	return Util.SetFont(font, { self.ScreenGui })
end

function VeltroxUI:GetFonts()
	return table.clone(Util.FontPresets)
end

-- 1 = normal, 2 = faster, 0.5 = slower, 0 = no animations
function VeltroxUI:SetAnimationSpeed(speed)
	Util.AnimationSpeed = math.clamp(tonumber(speed) or 1, 0, 4)
end

-- Sounds ---------------------------------------------------------------------
-- SetNotifySound(false | true)             -> notification sounds off / on
-- SetNotifySound("Chime")                  -> one sound for every type
-- SetNotifySound("Error", "Ding")          -> sound for one type ("Info" | "Success" | "Warning" | "Error")
-- A sound is a preset name (VeltroxUI.Sounds.Presets), an asset id, a link or a workspace file.
function VeltroxUI:SetNotifySound(a, b)
	local cfg = Sounds.Notify
	if type(a) == "boolean" and b == nil then
		cfg.Enabled = a
	elseif b ~= nil then
		cfg[tostring(a)] = b
		cfg.Enabled = true
	else
		for _, k in ipairs({ "Default", "Info", "Success", "Warning", "Error" }) do cfg[k] = a end
		cfg.Enabled = a ~= nil and a ~= false
	end
	Sounds.Preload()
end

-- true from 1 December to 6 January (handy for seasonal content of your own)
function VeltroxUI:IsChristmas()
	return Seasonal.IsChristmas()
end

-- the holiday today: "Christmas", "NewYear", "Halloween", "Valentine", "Easter", "LunarNewYear",
-- "EidFitr", "EidAdha" or nil (see Seasonal.Calendar)
function VeltroxUI:Season()
	return Seasonal.Season()
end

-- Languages ------------------------------------------------------------------------
-- The library's own words (settings page, key screen, dialogs, lists) follow the player's Roblox
-- language: English, Türkçe, Español, Português, Français, Deutsch, Русский, Italiano, Polski,
-- Bahasa Indonesia, Tiếng Việt. Players can switch on the settings page.

-- "tr", "pt-br", "Türkçe" ... or "Auto" (the player's Roblox language); changes everything at once
function VeltroxUI:SetLanguage(code)
	return Locale.Set(code)
end

-- the language in use, as a code ("en", "tr", ...)
function VeltroxUI:GetLanguage()
	return Locale.Current()
end

-- { { Code = "en", Name = "English" }, { Code = "tr", Name = "Türkçe" }, ... }
function VeltroxUI:GetLanguages()
	local out = {}
	for _, code in ipairs(Locale.List()) do table.insert(out, { Code = code, Name = Locale.Names[code] }) end
	return out
end

-- translate your own hub: element, section and tab titles (and dropdown options) that match a key
-- show the translation for players of that language, and switch with the language
--   VeltroxUI:AddTranslations("tr", { ["Auto Farm"] = "Otomatik Farm", ["Fly"] = "Uçuş" })
-- a new code adds a whole language (give its name as the third argument)
function VeltroxUI:AddTranslations(code, map, name)
	Locale.Add(code, map, name)
end

-- text in the current language (your translations first, then the built-in ones);
-- extra arguments fill %s / %d like string.format
function VeltroxUI:Translate(text, ...)
	return Locale.T(text, ...)
end
VeltroxUI.T = VeltroxUI.Translate

-- fn(code) runs whenever the language changes; returns { Disconnect }
function VeltroxUI:OnLanguageChanged(fn)
	return Locale.OnChanged(fn)
end

-- master volume: 0 - 1 (or 0 - 100)
function VeltroxUI:SetSoundVolume(v)
	Sounds.SetVolume(v)
end

-- SetUISounds(true | false) or SetUISounds({ Click = "Pop", Toggle = "Bubble", Tab = "Click", Volume = 0.6 })
function VeltroxUI:SetUISounds(v)
	if type(v) == "table" then
		Sounds.Configure({ UI = v })
	else
		Sounds.UI.Enabled = v and true or false
		Sounds.Preload()
	end
end

function VeltroxUI:PlaySound(src, volume)
	Sounds.Play(src, volume)
end

-- Cleanup --------------------------------------------------------------------
-- The library unloads when the script runs again, when the player presses "Unload" on the settings
-- page, or on VeltroxUI:Unload(). These stop what your script started with it:
--   VeltroxUI:OnUnload(fn)            fn() runs on unload (put walk speed back, remove your ESP, ...)
--   VeltroxUI:Connect(signal, fn)     a connection that is disconnected on unload
--   VeltroxUI:Spawn(fn, ...)          a thread that is stopped on unload
--   VeltroxUI:Loop(seconds, fn)       fn() every `seconds` until unload (an error doesn't stop it)
--   VeltroxUI.Unloaded                true once unloaded (for loops of your own)
local function cleanupList(self, key)
	local list = rawget(self, key)
	if not list then
		list = {}
		rawset(self, key, list)
	end
	return list
end

function VeltroxUI:OnUnload(fn)
	assert(type(fn) == "function", "OnUnload expects a function")
	local list = cleanupList(self, "_unloadFns")
	table.insert(list, fn)
	return {
		Disconnect = function()
			for i, f in ipairs(list) do if f == fn then table.remove(list, i) break end end
		end,
	}
end

function VeltroxUI:Connect(signal, fn)
	local conn = signal:Connect(fn)
	table.insert(cleanupList(self, "_unloadConns"), conn)
	if self.Destroyed then conn:Disconnect() end
	return conn
end

function VeltroxUI:Spawn(fn, ...)
	local thread = task.spawn(fn, ...)
	table.insert(cleanupList(self, "_unloadThreads"), thread)
	return thread
end

function VeltroxUI:Loop(seconds, fn)
	assert(type(fn) == "function", "Loop expects (seconds, function)")
	return self:Spawn(function()
		while not self.Destroyed do
			local ok, err = pcall(fn)
			if not ok then warn("[VeltroxUI] loop error: " .. tostring(err)) end
			task.wait(tonumber(seconds) or 0)
		end
	end)
end

function VeltroxUI:Destroy()
	if self.Destroyed then return end
	self.Destroyed = true
	self.Unloaded = true
	-- the script's own cleanup first, while its window still exists; each in its own thread,
	-- so one that errors or waits doesn't hold up the others
	for _, fn in ipairs(rawget(self, "_unloadFns") or {}) do
		task.spawn(function()
			local ok, err = pcall(fn)
			if not ok then warn("[VeltroxUI] OnUnload error: " .. tostring(err)) end
		end)
	end
	Util.Disconnect(rawget(self, "_unloadConns"))
	local current = coroutine.running()
	for _, thread in ipairs(rawget(self, "_unloadThreads") or {}) do
		if thread ~= current then pcall(task.cancel, thread) end
	end
	for i = #self.Windows, 1, -1 do
		pcall(function() self.Windows[i]:Destroy() end)
	end
	table.clear(self.Flags)
	self._watchItems, self._watchListeners, self._keyed = nil, nil, nil
	pcall(Locale.Reset)
	pcall(self.Assets.Shutdown)
	if self.ScreenGui then self.ScreenGui:Destroy() end
	self.ScreenGui = nil
end
VeltroxUI.Unload = VeltroxUI.Destroy

-- start fetching the remote icon pack early (non-blocking)
Icons.Preload()

return VeltroxUI
