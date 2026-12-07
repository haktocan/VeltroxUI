-- VertoxUI — modern Roblox UI library
-- Entry module: exposes CreateWindow, Notify, theming, icons and config.

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Config = require("Core/Config")
local Notify = require("Core/Notify")
local Window = require("Window/Window")
local KeySystem = require("Core/KeySystem")

local VertoxUI = {
	Version = "1.3.0",
	Flags = {},
	Windows = {},
	Theme = Theme,
	Themes = Theme.Themes,
	Icons = Icons,
	Config = Config,
	Util = Util,
	Assets = require("Core/Assets"),
	Gif = require("Core/Gif"), -- .Decode(data, opts, onFrame), .EncodePNG(...)
	NotifyConfig = Notify, -- .Max, .Width, .DefaultSound
	Keys = KeySystem, -- .Check, .GetHWID, .Providers, .ClearSaved
}

-- Re-execution: shut the previous copy down completely (its key listeners included),
-- otherwise the old copy keeps reacting to input and can tear down the new GUI.
local genv = (type(getgenv) == "function" and getgenv()) or _G
local previous = rawget(genv, "__VertoxUI_Instance")
if type(previous) == "table" and type(previous.Destroy) == "function" then
	pcall(previous.Destroy, previous)
end
rawset(genv, "__VertoxUI_Instance", VertoxUI)

local function ensureGui(self)
	if self.Destroyed then return nil end
	if self.ScreenGui and self.ScreenGui.Parent then return self.ScreenGui end
	local parent = Util.GetGuiParent()
	-- leftover GUI from an older build that had no shutdown hook
	if not self.ScreenGui then
		pcall(function()
			local old = parent:FindFirstChild("VertoxUI")
			if old then old:Destroy() end
		end)
	end
	local gui = Util.New("ScreenGui", {
		Name = "VertoxUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 999,
	})
	Util.Protect(gui)
	gui.Parent = parent
	self.ScreenGui = gui
	Notify.Init(gui)
	return gui
end

function VertoxUI:CreateWindow(opts)
	opts = opts or {}
	if self.Destroyed then error("[VertoxUI] this instance was destroyed; load the library again", 2) end
	ensureGui(self)
	if opts.Theme then Theme.Set(opts.Theme, true) end
	if opts.IconType then Icons.SetType(opts.IconType) end
	if opts.Font then Util.FontFamily = opts.Font end
	if opts.KeySystem then
		local ks = type(opts.KeySystem) == "table" and opts.KeySystem or {}
		ks.Title = ks.Title or opts.Title
		ks.Logo = ks.Logo or opts.Logo
		ks.Icon = ks.Icon or (not opts.Logo and opts.Icon) or nil
		ks.Folder = ks.Folder or (type(opts.Config) == "table" and opts.Config.Folder) or "VertoxUI"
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
function VertoxUI:KeySystem(opts)
	local gui = ensureGui(self)
	if not gui then return false end
	return KeySystem.Prompt(gui, opts or {})
end

function VertoxUI:ClearSavedKey(folder)
	KeySystem.ClearSaved({ Folder = folder })
end

function VertoxUI:Notify(opts)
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
function VertoxUI:SetNotifyPosition(position)
	Notify.SetPosition(position)
end

function VertoxUI:SetTheme(name)
	return Theme.Set(name)
end

-- fn(name, palette) runs after every theme change; returns a connection with :Disconnect()
function VertoxUI:OnThemeChanged(fn)
	assert(type(fn) == "function", "OnThemeChanged expects a function")
	return Theme.OnChanged(function(palette, name) fn(name, palette) end)
end

-- palette: { Accent = Color3 | "#hex", Background = ..., ... } — missing keys inherit from Dark
function VertoxUI:AddTheme(name, palette)
	return Theme.Add(name, palette)
end

function VertoxUI:GetThemes()
	local list = {}
	for _, n in ipairs(Theme.Order) do table.insert(list, n) end
	return list
end

function VertoxUI:GetCurrentTheme()
	return Theme.CurrentName
end

function VertoxUI:SetFont(fontFamily)
	Util.FontFamily = fontFamily
end

function VertoxUI:Destroy()
	self.Destroyed = true
	for i = #self.Windows, 1, -1 do
		pcall(function() self.Windows[i]:Destroy() end)
	end
	table.clear(self.Flags)
	pcall(self.Assets.Shutdown)
	if self.ScreenGui then self.ScreenGui:Destroy() end
	self.ScreenGui = nil
end

-- start fetching the remote icon pack early (non-blocking)
Icons.Preload()

return VertoxUI
