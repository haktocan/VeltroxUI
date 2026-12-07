
local function loadVertox()
	if isfile and readfile and isfile("VertoxUI/main.lua") then
		return loadstring(readfile("VertoxUI/main.lua"))()
	end
	return loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VertoxUI/main/dist/main.lua"))()
end

local VertoxUI = loadVertox()
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

-- Brand assets hosted in the repo (downloaded once, then cached by the executor)
local ASSETS = "https://raw.githubusercontent.com/haktocan/VertoxUI/main/assets/"
local LOGO = ASSETS .. "veltrox-logo.png"
local EMBLEM = ASSETS .. "veltrox-emblem.png"

-- A custom palette on top of the built-in themes
VertoxUI:AddTheme("Veltrox", {
	Accent = "#3ED6E8",
	AccentText = "#061418",
	Background = "#0B0E12",
	Content = "#11161C",
	Element = "#18202A",
	ElementHover = "#1F2935",
	Section = "#141B23",
})
-- Themes can carry a background image too (asset ID, link or file)
VertoxUI:AddTheme("Veltrox Glass", {
	Accent = "#3ED6E8",
	AccentText = "#061418",
	Background = "#07090C",
	BackgroundImage = LOGO,
	BackgroundImageTransparency = 0.55,
})

local Window = VertoxUI:CreateWindow({
	Title = "Veltrox Hub",
	Author = "VertoxUI",
	Icon = EMBLEM,
	Logo = LOGO,
	Theme = "Veltrox",
	Size = UDim2.fromOffset(720, 480),
	ToggleKey = Enum.KeyCode.RightShift,
	Intro = { Title = "Veltrox Hub", Subtitle = "Loading your scripts...", Duration = 2 },
	Profile = { Status = "Premium", StatusColor = "Accent" },
	Config = { Folder = "VeltroxHub" },

	-- Key system: the window is only built after a valid key.
	-- Keys are read from keys.txt in the repo, so they can be changed without updating the script.
	-- For Work.ink use Provider = "workink"; for your own server use API = { URL = ".../check?key={key}&hwid={hwid}" }.
	KeySystem = {
		Title = "Veltrox Hub",
		Subtitle = "Key required to continue",
		Note = "Press Get Key, finish the steps and paste your key below.\nDemo key: VELTROX-DEMO",
		KeyURL = "https://raw.githubusercontent.com/haktocan/VertoxUI/main/keys.txt",
		Key = { "VELTROX-DEMO" }, -- offline fallback
		Link = "https://github.com/haktocan/VertoxUI#-key-system",
		SaveKey = true,
	},
})

----------------------------------------------------------------------
-- Home
----------------------------------------------------------------------
local Home = Window:Tab({ Title = "Home", Icon = "home", IconColor = Color3.fromRGB(62, 214, 232) })

Home:Banner({
	Title = "Welcome back, " .. LocalPlayer.DisplayName .. "!",
	Desc = "Veltrox Hub is loaded. Explore the tabs or search anything.",
	Icon = "sparkles",
	Tag = "VELTROX HUB",
	Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150",
	-- animated background (spritesheet made with tools/gif2sheet.py); a static image works with Background = ...
	Background = ASSETS .. "veltrox-banner.png",
	Animation = { Sheet = ASSETS .. "veltrox-banner-anim.png", Columns = 2, Rows = 6, Count = 11, FPS = 11 },
	Height = 140,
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
		{ Title = "Copy Discord", Icon = "link", Variant = "Primary", Callback = function()
			if setclipboard then setclipboard("discord.gg/veltrox") end
			VertoxUI:Notify({ Title = "Copied", Content = "Invite link copied to clipboard.", Icon = "copy", Type = "Success" })
		end },
	},
})

-- Notifications & dialogs
local Alerts = Home:Section({ Title = "Notifications & dialogs", Icon = "bell" })
local ag = Alerts:Group()
ag:Button({ Title = "Info", Center = true, Callback = function()
	VertoxUI:Notify({ Title = "Heads up", Content = "Hover a notification to pause its timer.", Type = "Info" })
end })
ag:Button({ Title = "Success", Center = true, Callback = function()
	VertoxUI:Notify({ Title = "Saved", Content = "Your settings were stored.", Type = "Success" })
end })
ag:Button({ Title = "Warning", Center = true, Callback = function()
	VertoxUI:Notify({ Title = "Careful", Content = "This feature is risky in this game.", Type = "Warning" })
end })
ag:Button({ Title = "Error", Center = true, Callback = function()
	VertoxUI:Notify({ Title = "Failed", Content = "Could not reach the server.", Type = "Error" })
end })
Alerts:Button({ Title = "Notification with logo & actions", Desc = "Image, buttons and a click callback", Callback = function()
	VertoxUI:Notify({
		Title = "Veltrox Hub update",
		Content = "Version 1.1 is available with new features.",
		Image = EMBLEM,
		Duration = 10,
		Buttons = {
			{ Title = "Changelog", Icon = "list", Variant = "Primary", Callback = function()
				VertoxUI:Notify({ Title = "Changelog", Content = "Animated banners, link audio, dialogs.", Type = "Success" })
			end },
			{ Title = "Later" },
		},
	})
end })
Alerts:Button({ Title = "Open dialog", Desc = "Modal confirmation inside the window", Callback = function()
	Window:Dialog({
		Title = "Reset settings?",
		Content = "This restores every option in the hub to its default value.",
		Icon = "triangle-alert",
		Color = "Warning",
		Buttons = {
			{ Title = "Cancel" },
			{ Title = "Reset", Variant = "Danger", Icon = "rotate-ccw", Callback = function()
				VertoxUI:Notify({ Title = "Reset", Content = "Everything is back to default.", Type = "Warning" })
			end },
		},
	})
end })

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
	Tooltip = "Sets Humanoid.WalkSpeed",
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

-- Extras: code blocks, images/GIFs, progress bars, Discord card, tooltips
local ExtrasTab = Elements:Tab({ Title = "Extras", Icon = "sparkles", IconColor = Color3.fromRGB(232, 36, 120) })
ExtrasTab:Code({
	Title = "Load VertoxUI",
	Code = [[
local VertoxUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VertoxUI/main/dist/main.lua"))()

local Window = VertoxUI:CreateWindow({ Title = "My Hub", Icon = "zap" })
local Main = Window:Tab({ Title = "Main", Icon = "home" })
Main:Button({ Title = "Hello", Callback = function() print("hi") end })]],
})
ExtrasTab:Image({ Title = "Animated GIF", Desc = "GIF links, Discord GIFs and files play anywhere", Image = ASSETS .. "veltrox-banner.gif", Height = 140 })
local Quest = ExtrasTab:Progress({ Title = "Daily quest", Desc = "Progress bars animate on :Set()", Icon = "target", Value = 35,
	Tooltip = "Quest:Set(value)" })
local qg = ExtrasTab:Group()
qg:Button({ Title = "- 10", Center = true, Callback = function() Quest:Set(Quest:Get() - 10) end })
qg:Button({ Title = "+ 10", Center = true, Variant = "Primary", Callback = function() Quest:Set(Quest:Get() + 10) end })
ExtrasTab:Discord({ Invite = "discord.gg/veltrox" })
ExtrasTab:Button({ Title = "Hover me", Desc = "Any element can show a tooltip", Icon = "info",
	Tooltip = 'Add Tooltip = "text" to any element. Long press on mobile.' })

----------------------------------------------------------------------
-- Music
----------------------------------------------------------------------
local Media = Window:Category({ Title = "Media" })
local MusicTab = Media:Tab({ Title = "Music", Icon = "music", IconColor = Color3.fromRGB(232, 36, 120) })
MusicTab:MusicPlayer({
	Title = "Veltrox Radio",
	Volume = 50,
	Loop = false,
	ShowList = true,
	Flag = "Music",
	-- Id accepts: Roblox audio IDs, direct web links (Discord attachment links, GitHub raw .mp3/.ogg)
	-- and files in the executor workspace ("VeltroxHub/song.mp3"). Links need getcustomasset.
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
	Desc = "Paste an audio ID, a Discord attachment link (right click the file > Copy Link), a direct .mp3/.ogg URL or a workspace file path, then press Load.",
	Icon = "music-2",
})

----------------------------------------------------------------------
-- Settings: themes + config
----------------------------------------------------------------------
local Settings = Window:Category({ Title = "Settings" })
local ThemeTab = Settings:Tab({ Title = "Appearance", Icon = "palette", IconColor = Color3.fromRGB(140, 92, 255) })
local ThemeDropdown = ThemeTab:Dropdown({ Title = "Theme", Icon = "palette", Values = VertoxUI:GetThemes(), Default = VertoxUI:GetCurrentTheme(),
	Callback = function(name) VertoxUI:SetTheme(name) end })
-- keep the dropdown in sync when the theme changes from anywhere else (custom accent, configs, code)
VertoxUI:OnThemeChanged(function(name)
	ThemeDropdown:Refresh(VertoxUI:GetThemes(), true)
	ThemeDropdown:Set(name, true)
end)
ThemeTab:Colorpicker({ Title = "Custom accent", Desc = "Creates a 'Custom' theme from the current one", Default = "#3ED6E8",
	Callback = function(c)
		VertoxUI:AddTheme("Custom", { Accent = c })
		VertoxUI:SetTheme("Custom")
	end })
ThemeTab:Keybind({ Title = "Toggle UI key", Default = "RightShift", ChangedCallback = function(key)
	if key then Window:SetToggleKey(key) end
end })
ThemeTab:Slider({ Title = "UI scale", Desc = "Make the window smaller or bigger", Min = 0.6, Max = 1.3, Step = 0.05, Default = 1,
	Flag = "UIScale", Callback = function(v) Window:SetScale(v) end })
local Watermark
ThemeTab:Toggle({ Title = "Watermark", Desc = "FPS, ping and time bar (drag it anywhere)", Flag = "Watermark",
	Callback = function(on)
		if on and not Watermark then
			Watermark = Window:Watermark({ Text = "Veltrox Hub", Icon = EMBLEM })
		elseif not on and Watermark then
			Watermark:Destroy()
			Watermark = nil
		end
	end })

local bgSection = ThemeTab:Section({ Title = "Window background", Icon = "image" })
local bgSource, bgTransparency = "", 0.35
bgSection:Input({ Title = "Image", Desc = "Asset ID, image/GIF link (Discord too) or workspace file", Placeholder = "rbxassetid://... or https://...",
	Flag = "BackgroundSource", Callback = function(text) bgSource = text end })
bgSection:Slider({ Title = "Image transparency", Min = 0, Max = 1, Step = 0.05, Default = 0.35, Flag = "BackgroundTransparency",
	Callback = function(v)
		bgTransparency = v
		Window:SetBackgroundTransparency(v)
	end })
local bgRow = bgSection:Group()
bgRow:Button({ Title = "Apply", Icon = "check", Variant = "Primary", Callback = function()
	if bgSource == "" then bgSource = LOGO end
	Window:SetBackground(bgSource, bgTransparency)
end })
bgRow:Button({ Title = "GIF", Icon = "film", Center = true, Tooltip = "Animated background from a GIF link",
	Callback = function() Window:SetBackground(ASSETS .. "veltrox-banner.gif", bgTransparency) end })
bgRow:Button({ Title = "Remove", Icon = "x", Center = true, Callback = function() Window:SetBackground(nil) end })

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

VertoxUI:Notify({ Title = "Veltrox Hub", Content = "Loaded successfully. Press RightShift to toggle.", Image = EMBLEM, Duration = 5 })
