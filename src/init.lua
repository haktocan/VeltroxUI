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
	Version = "1.2.0",
	Flags = {},
	Windows = {},
	Theme = Theme,
	Themes = Theme.Themes,
	Icons = Icons,
	Config = Config,
	Util = Util,
	Assets = require("Core/Assets"),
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
	return Notify.Send(opts)
end

-- "BottomRight" | "TopRight" | "BottomLeft" | "TopLeft"
function VertoxUI:SetNotifyPosition(position)
	Notify.SetPosition(position)
end

function VertoxUI:SetTheme(name)
	return Theme.Set(name)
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
	if self.ScreenGui then self.ScreenGui:Destroy() end
	self.ScreenGui = nil
end

-- start fetching the remote icon pack early (non-blocking)
Icons.Preload()

return VertoxUI
