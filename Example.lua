--[[
	VertoxUI — Example Hub
	Showcases every component: window/topbar/sidebar/profile, Banner, StatGrid,
	all elements + Lock/Unlock, MusicPlayer, themes and the config system.
]]

-- Load the library: local build (executor workspace) first, then remote.
local function loadVertox()
	if isfile and readfile and isfile("VertoxUI/main.lua") then
		return loadstring(readfile("VertoxUI/main.lua"))()
	end
	return loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan5345/Vertox-Library/vertoxui-v1/dist/main.lua"))()
end

local VertoxUI = loadVertox()
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

-- Optional: a custom palette on top of the built-in themes
VertoxUI:AddTheme("Vertox Ice", {
	Accent = "#5FE3F5",
	AccentText = "#061418",
	Background = "#0B0F14",
	Content = "#111821",
	Element = "#18212C",
	ElementHover = "#1E2A37",
	Section = "#141C25",
})

local Window = VertoxUI:CreateWindow({
	Title = "Vertox Hub",
	Author = "VertoxUI",
	Icon = "lucide:zap",
	Version = "v1.0",
	Theme = "Dark",
	Size = UDim2.fromOffset(720, 480),
	ToggleKey = Enum.KeyCode.RightShift,
	Profile = { Status = "Premium", StatusColor = "Accent" },
	Config = { Folder = "VertoxHub" },
})

----------------------------------------------------------------------
-- Home
----------------------------------------------------------------------
local Home = Window:Tab({ Title = "Home", Icon = "home", IconColor = Color3.fromRGB(62, 214, 232) })

Home:Banner({
	Title = "Welcome back, " .. LocalPlayer.DisplayName .. "!",
	Desc = "VertoxUI is loaded. Explore the tabs on the left or search anything.",
	Icon = "sparkles",
	Tag = "VERTOX v1.0",
	Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150",
})

local Stats = Home:StatGrid({
	Columns = 3,
	Stats = {
		{ Title = "Players", Value = #Players:GetPlayers(), Icon = "users", Color = "Accent" },
		{ Title = "FPS", Value = "--", Icon = "activity", Color = "Success" },
		{ Title = "Session", Value = "0:00", Icon = "clock", Color = "Warning" },
	},
})

task.spawn(function()
	local start, frames, last = os.clock(), 0, os.clock()
	local rs = game:GetService("RunService")
	local conn = rs.RenderStepped:Connect(function() frames = frames + 1 end)
	while VertoxUI.ScreenGui and VertoxUI.ScreenGui.Parent do
		task.wait(1)
		local now = os.clock()
		Stats:Set("FPS", math.floor(frames / (now - last)))
		frames, last = 0, now
		Stats:Set("Players", #Players:GetPlayers())
		local t = math.floor(now - start)
		Stats:Set("Session", string.format("%d:%02d", math.floor(t / 60), t % 60))
	end
	conn:Disconnect()
end)

Home:Paragraph({
	Title = "Getting started",
	Desc = "Press <b>RightShift</b> to hide/show the window. Every element supports <font color='#3ED6E8'>:Lock()</font> and <font color='#3ED6E8'>:Unlock()</font>.",
	Icon = "info",
	Buttons = {
		{ Title = "Notify", Icon = "bell", Variant = "Primary", Callback = function()
			VertoxUI:Notify({ Title = "Hello!", Content = "This is a VertoxUI notification.", Type = "Success" })
		end },
		{ Title = "Copy Discord", Icon = "link", Callback = function()
			if setclipboard then setclipboard("discord.gg/vertox") end
			VertoxUI:Notify({ Title = "Copied", Content = "Invite link copied to clipboard.", Icon = "copy" })
		end },
	},
})

----------------------------------------------------------------------
-- Elements category
----------------------------------------------------------------------
local Elements = Window:Category({ Title = "Elements", Opened = true })

-- Buttons
local ButtonTab = Elements:Tab({ Title = "Button", Icon = "mouse-pointer-click", IconColor = Color3.fromRGB(59, 99, 255) })
ButtonTab:Button({ Title = "Highlight Button", Variant = "Highlight", Callback = function()
	VertoxUI:Notify({ Title = "Highlight", Content = "Highlight button pressed." })
end })
ButtonTab:Button({ Title = "Primary Button", Variant = "Primary", Callback = function() print("primary") end })
ButtonTab:Button({ Title = "Primary Button", Desc = "With description", Variant = "Primary", Callback = function() end })
ButtonTab:Button({ Title = "Notify Button", Desc = "Default variant with a right icon", Callback = function()
	VertoxUI:Notify({ Title = "Notify Button", Content = "Default button clicked.", Type = "Info" })
end })
local g = ButtonTab:Group()
g:Button({ Title = "Success", Variant = "Success", Icon = "check", Callback = function()
	VertoxUI:Notify({ Title = "Success", Content = "Operation completed.", Type = "Success" })
end })
g:Button({ Title = "Danger", Variant = "Danger", Icon = "trash-2", Callback = function()
	VertoxUI:Notify({ Title = "Danger", Content = "Something went wrong.", Type = "Error" })
end })
local LockedBtn = ButtonTab:Button({ Title = "Locked Button", Desc = "Button example" })
LockedBtn:Lock("This element is locked")
ButtonTab:Button({ Title = "Toggle lock on the button above", Variant = "Highlight", RightIcon = "lock", Callback = function()
	if LockedBtn.Locked then LockedBtn:Unlock() else LockedBtn:Lock("This element is locked") end
end })

-- Toggles
local ToggleTab = Elements:Tab({ Title = "Toggle", Icon = "toggle-right", IconColor = Color3.fromRGB(52, 211, 120) })
ToggleTab:Toggle({ Title = "Toggle", Flag = "ToggleA", Callback = function(v) print("ToggleA", v) end })
ToggleTab:Toggle({ Title = "Toggle", Desc = "Toggle example", Flag = "ToggleB", Default = true, Callback = function(v) end })
local tg = ToggleTab:Group()
tg:Toggle({ Title = "Toggle", Flag = "ToggleC" })
tg:Toggle({ Title = "Toggle", Flag = "ToggleD" })
ToggleTab:Checkbox({ Title = "Checkbox", Flag = "CheckA" })
ToggleTab:Checkbox({ Title = "Checkbox", Desc = "Checkbox example", Flag = "CheckB", Default = true })
ToggleTab:Toggle({ Title = "Toggle", Desc = "Locked" }):Lock("This element is locked")

-- Sliders
local SliderTab = Elements:Tab({ Title = "Slider", Icon = "sliders-horizontal", IconColor = Color3.fromRGB(16, 200, 130) })
SliderTab:Slider({ Title = "WalkSpeed", Desc = "Character walk speed", Icon = "zap", Min = 16, Max = 200, Default = 16, Flag = "WalkSpeed",
	Callback = function(v)
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = v end
	end })
SliderTab:Slider({ Title = "Field of View", Min = 50, Max = 120, Default = 70, Suffix = "°", Flag = "FOV",
	Callback = function(v) workspace.CurrentCamera.FieldOfView = v end })
SliderTab:Slider({ Title = "Precision", Min = 0, Max = 1, Step = 0.05, Default = 0.5, Flag = "Precision" })
SliderTab:Slider({ Title = "Locked slider", Min = 0, Max = 10, Default = 3 }):Lock("Premium only")

-- Inputs, keybinds, dropdowns
local InputTab = Elements:Tab({ Title = "Input", Icon = "text-cursor-input", IconColor = Color3.fromRGB(140, 92, 255) })
InputTab:Input({ Title = "Username", Placeholder = "Enter a name...", InputIcon = "user", Flag = "Username",
	Callback = function(text) print("Input:", text) end })
InputTab:Input({ Title = "Amount", Desc = "Numbers only", Numeric = true, Placeholder = "0", Flag = "Amount" })
InputTab:Input({ Title = "Notes", Desc = "Multi-line input", MultiLine = true, Placeholder = "Write something...", Flag = "Notes" })
InputTab:Keybind({ Title = "Fly key", Desc = "Click and press a key", Default = "F", Flag = "FlyKey",
	Callback = function() VertoxUI:Notify({ Title = "Keybind", Content = "Fly key pressed!", Icon = "keyboard", Duration = 2 }) end })
InputTab:Keybind({ Title = "Sprint (hold)", Default = Enum.KeyCode.LeftShift, Mode = "Hold", Flag = "SprintKey",
	Callback = function(down) print("sprint", down) end })

local DropTab = Elements:Tab({ Title = "Dropdown", Icon = "list", IconColor = Color3.fromRGB(245, 166, 35) })
DropTab:Dropdown({ Title = "Weapon", Values = { "Sword", "Bow", "Staff", "Dagger" }, Default = "Sword", Flag = "Weapon",
	Callback = function(v) print("Weapon:", v) end })
DropTab:Dropdown({ Title = "Targets", Desc = "Multi select", Multi = true, Values = { "Players", "NPCs", "Bosses", "Chests" },
	Default = { "Players" }, Flag = "Targets", Callback = function(list) print("Targets:", table.concat(list, ", ")) end })
DropTab:Dropdown({ Title = "Region", Search = true, Values = {
	{ Title = "Europe", Icon = "globe" }, { Title = "North America", Icon = "globe" }, { Title = "Asia", Icon = "globe" },
	{ Title = "Oceania", Icon = "globe" }, { Title = "South America", Icon = "globe" },
}, Default = 1, Flag = "Region" })
DropTab:Dropdown({ Title = "Locked dropdown", Values = { "A", "B" } }):Lock("Unlock at level 10")

-- Sections overview
local Overview = Elements:Tab({ Title = "Overview", Icon = "layout-grid", IconColor = Color3.fromRGB(150, 150, 165) })
Overview:Label("Group's Example")
local og = Overview:Group()
og:Button({ Title = "Button 1", Center = true })
og:Button({ Title = "Button 2", Center = true })
local s1 = Overview:Section({ Title = "Section 1", Desc = "Section example", Icon = "box" })
s1:Button({ Title = "Button 1" })
s1:Toggle({ Title = "Toggle 2" })
s1:Colorpicker({ Title = "Colorpicker 3", Default = Color3.fromRGB(52, 211, 120), Flag = "Color3" })
local s2 = Overview:Section({ Title = "Section 2", Opened = false })
s2:Paragraph({ Title = "Collapsed by default", Desc = "Click the header to expand / collapse." })
s2:Slider({ Title = "Inside a section", Min = 0, Max = 100, Default = 40 })

----------------------------------------------------------------------
-- Music
----------------------------------------------------------------------
local Media = Window:Category({ Title = "Media" })
local MusicTab = Media:Tab({ Title = "Music", Icon = "music", IconColor = Color3.fromRGB(232, 36, 120) })
MusicTab:MusicPlayer({
	Title = "Vertox Radio",
	Volume = 50,
	Loop = false,
	ShowList = true,
	Flag = "Music",
	-- Replace with audio IDs you have permission to play (your own uploads or public Roblox audio).
	Tracks = {
		{ Name = "Track One", Artist = "Your Artist", Id = 1837849285 },
		{ Name = "Track Two", Artist = "Your Artist", Id = 1840684529 },
	},
	OnTrackChanged = function(track)
		VertoxUI:Notify({ Title = "Now playing", Content = track.Name .. " — " .. track.Artist, Icon = "music", Duration = 3 })
	end,
})
MusicTab:Paragraph({
	Title = "Custom audio",
	Desc = "Paste any rbxassetid:// or numeric audio ID into the field above and press Load (or Enter).",
	Icon = "music-2",
})

----------------------------------------------------------------------
-- Settings: themes + config
----------------------------------------------------------------------
local Settings = Window:Category({ Title = "Settings" })
local ThemeTab = Settings:Tab({ Title = "Appearance", Icon = "palette", IconColor = Color3.fromRGB(140, 92, 255) })
ThemeTab:Dropdown({ Title = "Theme", Icon = "palette", Values = VertoxUI:GetThemes(), Default = VertoxUI:GetCurrentTheme(),
	Callback = function(name) VertoxUI:SetTheme(name) end })
ThemeTab:Colorpicker({ Title = "Custom accent", Desc = "Creates a 'Custom' theme from the current one", Default = "#3ED6E8",
	Callback = function(c)
		VertoxUI:AddTheme("Custom", { Accent = c })
		VertoxUI:SetTheme("Custom")
	end })
ThemeTab:Keybind({ Title = "Toggle UI key", Default = "RightShift", ChangedCallback = function(key)
	if key then Window:SetToggleKey(key) end
end })

local ConfigTab = Settings:Tab({ Title = "Config", Icon = "save", IconColor = Color3.fromRGB(52, 211, 120) })
local CM = Window.ConfigManager
ConfigTab:Paragraph({
	Title = CM.Persistent and "Saving to disk" or "Memory mode",
	Desc = CM.Persistent and ("Configs are stored in <b>" .. CM.ConfigFolder .. "</b>.")
		or "File functions are unavailable; configs are kept in memory for this session.",
	Icon = CM.Persistent and "folder" or "triangle-alert",
	Color = CM.Persistent and "Success" or "Warning",
})
local configName = "default"
ConfigTab:Input({ Title = "Config name", Default = configName, Placeholder = "default", Callback = function(t)
	if t ~= "" then configName = t end
end })
local ConfigList = ConfigTab:Dropdown({ Title = "Saved configs", Values = CM:List(), Callback = function(v)
	if v then configName = v end
end })
local function refresh() ConfigList:Refresh(CM:List(), true) end
local row = ConfigTab:Group()
row:Button({ Title = "Save", Icon = "save", Variant = "Primary", Callback = function()
	local ok, name = CM:Save(configName)
	refresh()
	VertoxUI:Notify({ Title = ok and "Saved" or "Save failed", Content = tostring(name), Type = ok and "Success" or "Error" })
end })
row:Button({ Title = "Load", Icon = "download", Variant = "Highlight", Center = true, Callback = function()
	local ok, res = CM:Load(configName)
	VertoxUI:Notify({ Title = ok and "Loaded" or "Load failed", Content = ok and (res .. " values applied") or tostring(res), Type = ok and "Success" or "Error" })
end })
row:Button({ Title = "Delete", Icon = "trash-2", Variant = "Danger", Callback = function()
	CM:Delete(configName)
	refresh()
	VertoxUI:Notify({ Title = "Deleted", Content = configName, Type = "Warning" })
end })
ConfigTab:Toggle({ Title = "Auto load", Desc = "Load the selected config on next execution", Default = CM:GetAutoLoad() ~= nil,
	FireOnStart = false, Callback = function(on)
		CM:SetAutoLoad(on and configName or nil)
	end })
ConfigTab:Button({ Title = "Destroy UI", Variant = "Danger", Icon = "power", Callback = function() VertoxUI:Destroy() end })

----------------------------------------------------------------------
-- Auto-load (after every flagged element exists)
----------------------------------------------------------------------
local ok, res = CM:AutoLoad()
if ok then
	VertoxUI:Notify({ Title = "Config loaded", Content = "Auto-loaded '" .. tostring(CM:GetAutoLoad()) .. "'", Type = "Success" })
end

VertoxUI:Notify({ Title = "Vertox Hub", Content = "Loaded successfully. Press RightShift to toggle.", Icon = "zap", Duration = 5 })
