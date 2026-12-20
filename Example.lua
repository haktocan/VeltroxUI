
local function loadVeltrox()
	if isfile and readfile and isfile("VeltroxUI/main.lua") then
		return loadstring(readfile("VeltroxUI/main.lua"))()
	end
	return loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VeltroxUI/main/dist/main.min.lua"))()
end

local VeltroxUI = loadVeltrox()
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

-- Brand assets hosted in the repo (downloaded once, then cached by the executor)
local ASSETS = "https://raw.githubusercontent.com/haktocan/VeltroxUI/main/assets/"
local LOGO = ASSETS .. "veltrox-logo.png"
local EMBLEM = ASSETS .. "veltrox-emblem.png"
local DISCORD = "https://discord.gg/5rGn2s3af" -- your Discord invite

-- A custom palette on top of the built-in themes
VeltroxUI:AddTheme("Veltrox", {
	Accent = "#3ED6E8",
	AccentText = "#061418",
	Background = "#0B0E12",
	Content = "#11161C",
	Element = "#18202A",
	ElementHover = "#1F2935",
	Section = "#141B23",
})
-- Themes can carry a background image too (asset ID, link or file)
VeltroxUI:AddTheme("Veltrox Glass", {
	Accent = "#3ED6E8",
	AccentText = "#061418",
	Background = "#07090C",
	BackgroundImage = LOGO,
	BackgroundImageTransparency = 0.55,
})

local Window = VeltroxUI:CreateWindow({
	Title = "Veltrox Hub",
	Author = "VeltroxUI",
	Icon = EMBLEM,
	Logo = LOGO,
	Theme = not VeltroxUI:Season() and "Veltrox" or nil, -- on holidays the library picks the holiday's theme
	Size = UDim2.fromOffset(720, 480),
	ToggleKey = Enum.KeyCode.RightShift,
	Intro = { Title = "Veltrox Hub", Subtitle = "Loading your scripts...", Duration = 2 },
	Profile = { Status = "Premium", StatusColor = "Accent" },
	Decorations = "Auto", -- Christmas, New Year fireworks, Halloween and Valentine's Day, by the date
	Config = { Folder = "VeltroxHub" },

	-- Key system: the window is only built after a valid key.
	-- Keys are read from keys.txt in the repo, so they can be changed without updating the script.
	-- For Work.ink use Provider = "workink"; for your own server use API = { URL = ".../check?key={key}&hwid={hwid}" }.
	KeySystem = {
		Title = "Veltrox Hub",
		Subtitle = "Key required to continue",
		Note = "Press Get Key, finish the steps and paste your key below.\nDemo key: VELTROX-DEMO",
		KeyURL = "https://raw.githubusercontent.com/haktocan/VeltroxUI/main/keys.txt",
		Key = { "VELTROX-DEMO" }, -- offline fallback
		Link = "https://github.com/haktocan/VeltroxUI#-key-system",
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

-- live stats: Connect and Loop stop by themselves when the script unloads or runs again
local start, frames, last = os.clock(), 0, os.clock()
VeltroxUI:Connect(game:GetService("RunService").RenderStepped, function() frames = frames + 1 end)
VeltroxUI:Loop(1, function()
	local now = os.clock()
	if now - last < 0.5 then return end
	Stats:Set("FPS", math.floor(frames / (now - last)))
	frames, last = 0, now
	Stats:Set("Players", #Players:GetPlayers())
	local t = math.floor(now - start)
	Stats:Set("Session", string.format("%d:%02d", math.floor(t / 60), t % 60))
end)

Home:Paragraph({
	Title = "Getting started",
	Desc = "Press <b>RightShift</b> to hide/show the window. Every element supports <font color='#3ED6E8'>:Lock()</font> and <font color='#3ED6E8'>:Unlock()</font>.",
	Icon = "info",
	Buttons = {
		{ Title = "Copy Discord", Icon = "link", Variant = "Primary", Callback = function()
			if setclipboard then setclipboard(DISCORD) end
			VeltroxUI:Notify({ Title = "Copied", Content = "Invite link copied to clipboard.", Icon = "copy", Type = "Success" })
		end },
	},
})

-- Notifications & dialogs
local Alerts = Home:Section({ Title = "Notifications & dialogs", Icon = "bell" })
local ag = Alerts:Group()
ag:Button({ Title = "Info", Center = true, Callback = function()
	VeltroxUI:Notify({ Title = "Heads up", Content = "Hover a notification to pause its timer.", Type = "Info" })
end })
ag:Button({ Title = "Success", Center = true, Callback = function()
	VeltroxUI:Notify({ Title = "Saved", Content = "Your settings were stored.", Type = "Success" })
end })
ag:Button({ Title = "Warning", Center = true, Callback = function()
	VeltroxUI:Notify({ Title = "Careful", Content = "This feature is risky in this game.", Type = "Warning" })
end })
ag:Button({ Title = "Error", Center = true, Callback = function()
	VeltroxUI:Notify({ Title = "Failed", Content = "Could not reach the server.", Type = "Error" })
end })
Alerts:Button({ Title = "Notification with logo & actions", Desc = "Image, buttons and a click callback", Callback = function()
	VeltroxUI:Notify({
		Title = "Veltrox Hub update",
		Content = "Version 1.5 is out: Christmas lights, a Santa hat, holly and snow.",
		Image = EMBLEM,
		Duration = 10,
		Buttons = {
			{ Title = "Changelog", Icon = "list", Variant = "Primary", Callback = function()
				VeltroxUI:Notify({ Title = "Changelog", Content = "Holiday decorations, snowfall, Christmas and Frost themes.", Type = "Success" })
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
				VeltroxUI:Notify({ Title = "Reset", Content = "Everything is back to default.", Type = "Warning" })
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
	VeltroxUI:Notify({ Title = "Highlight", Content = "Highlight button pressed." })
end })
ButtonTab:Button({ Title = "Primary Button", Variant = "Primary", Callback = function() print("primary") end })
ButtonTab:Button({ Title = "Primary Button", Desc = "With description", Variant = "Primary", Callback = function() end })
ButtonTab:Button({ Title = "Notify Button", Desc = "Default variant with a right icon", Callback = function()
	VeltroxUI:Notify({ Title = "Notify Button", Content = "Default button clicked.", Type = "Info" })
end })
local g = ButtonTab:Group()
g:Button({ Title = "Success", Variant = "Success", Icon = "check", Callback = function()
	VeltroxUI:Notify({ Title = "Success", Content = "Operation completed.", Type = "Success" })
end })
g:Button({ Title = "Danger", Variant = "Danger", Icon = "trash-2", Callback = function()
	VeltroxUI:Notify({ Title = "Danger", Content = "Something went wrong.", Type = "Error" })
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
local KeyToggle = ToggleTab:Toggle({ Title = "Toggle with a key", Desc = "Press G, or click the key to change it",
	Keybind = "G", Flag = "KeyToggle", Callback = function(v) print("KeyToggle", v) end })
ToggleTab:Slider({ Title = "Shown while it is on", Min = 0, Max = 100, Default = 50, ShowWhen = KeyToggle })

-- Sliders
local SliderTab = Elements:Tab({ Title = "Slider", Icon = "sliders-horizontal", IconColor = Color3.fromRGB(16, 200, 130) })
SliderTab:Slider({ Title = "WalkSpeed", Desc = "Character walk speed", Icon = "zap", Min = 16, Max = 200, Default = 16, Flag = "WalkSpeed",
	Tooltip = "Sets Humanoid.WalkSpeed",
	Callback = function(v)
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = v end
	end })
-- put the walk speed back when the script unloads
VeltroxUI:OnUnload(function()
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = 16 end
end)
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
	Callback = function() VeltroxUI:Notify({ Title = "Keybind", Content = "Fly key pressed!", Icon = "keyboard", Duration = 2 }) end })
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
DropTab:Dropdown({ Title = "Player", Desc = "Updates as players join and leave", Values = "Players", Flag = "Player",
	Callback = function(name) print("Player:", name) end })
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
	Title = "Load VeltroxUI",
	Code = [[
local VeltroxUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VeltroxUI/main/dist/main.min.lua"))()

local Window = VeltroxUI:CreateWindow({ Title = "My Hub", Icon = "zap" })
local Main = Window:Tab({ Title = "Main", Icon = "home" })
Main:Button({ Title = "Hello", Callback = function() print("hi") end })]],
})
ExtrasTab:Image({ Title = "Animated GIF", Desc = "GIF links, Discord GIFs and files play anywhere", Image = ASSETS .. "veltrox-banner.gif", Height = 140 })
ExtrasTab:Button({ Title = "Use this GIF as the window background", Icon = "film", Variant = "Primary", Callback = function()
	Window:SetBackground(ASSETS .. "veltrox-banner.gif", 0.4)
end })
local Quest = ExtrasTab:Progress({ Title = "Daily quest", Desc = "Progress bars animate on :Set()", Icon = "target", Value = 35,
	Tooltip = "Quest:Set(value)" })
local qg = ExtrasTab:Group()
qg:Button({ Title = "- 10", Center = true, Callback = function() Quest:Set(Quest:Get() - 10) end })
qg:Button({ Title = "+ 10", Center = true, Variant = "Primary", Callback = function() Quest:Set(Quest:Get() + 10) end })
ExtrasTab:Discord({ Invite = DISCORD })
ExtrasTab:Button({ Title = "Hover me", Desc = "Any element can show a tooltip", Icon = "info",
	Tooltip = 'Add Tooltip = "text" to any element. Long press on mobile.' })

-- Sounds: preset names, Roblox asset IDs, links or workspace files
local SoundSection = ExtrasTab:Section({ Title = "Sounds", Icon = "volume-2" })
SoundSection:Dropdown({ Title = "Preview a sound", Values = VeltroxUI.Sounds.Presets, Callback = function(name)
	if name then VeltroxUI:PlaySound(name) end
end })
SoundSection:Button({ Title = "A button with its own sound", Desc = 'Sound = "Chime"', Icon = "bell", Sound = "Chime",
	Callback = function() end })

-- New in 1.8: columns, sub-tabs, tables, a 3D preview, screen buttons, safer buttons
local NewTab = Elements:Tab({ Title = "New in 1.8", Icon = "rocket", IconColor = Color3.fromRGB(62, 214, 232) })
NewTab:Paragraph({ Title = "Try the search", Icon = "search",
	Desc = "Type \"zoom\" or \"hold\" in the search box: it lists settings from every tab and jumps to the one you click." })
local Left, Right = NewTab:Columns()
Left:Toggle({ Title = "Left column", Desc = "Columns stack on narrow screens", Flag = "ColLeft" })
Right:Slider({ Title = "Right column", Min = 0, Max = 100, Default = 60, Flag = "ColRight" })

local Box = NewTab:Tabbox({ Title = "Tabbox" })
local BoxCombat = Box:Tab({ Title = "Combat", Icon = "swords" })
local BoxVisuals = Box:Tab({ Title = "Visuals", Icon = "eye" })
BoxCombat:Toggle({ Title = "Auto parry", Flag = "AutoParry" })
BoxVisuals:Toggle({ Title = "Box ESP", Flag = "BoxESP" })
BoxVisuals:Colorpicker({ Title = "ESP fill", Desc = "With a see-through slider", Default = "#3ED6E8", Transparency = 0.5, Flag = "ESPFill" })

local Btns = NewTab:Section({ Title = "Buttons", Icon = "mouse-pointer-click" })
Btns:Button({ Title = "Reset stats", Desc = "Asks first, then waits 3 seconds", Variant = "Danger", Icon = "rotate-ccw",
	Confirm = { Content = "This puts every stat back to zero.", Wait = 3 },
	Callback = function() VeltroxUI:Notify({ Title = "Reset", Content = "Stats reset.", Type = "Success" }) end })
Btns:Button({ Title = "Hold to rejoin", Desc = "Runs only after holding 1.5 seconds", Hold = 1.5, Icon = "refresh-cw",
	Callback = function() VeltroxUI:Notify({ Title = "Held", Content = "This would rejoin the server.", Icon = "refresh-cw" }) end })
local bg = Btns:Group()
bg:Button({ Title = "Ghost", Variant = "Ghost", Center = true })
bg:Button({ Title = "Outline", Variant = "Outline", Center = true })

local Hud
Btns:Toggle({ Title = "FPS and ping on the screen", Desc = "A label you can drag anywhere", Flag = "ScreenInfo", Callback = function(on)
	if on and not Hud then
		Hud = Window:ScreenLabel({ Text = "{fps} fps  |  {ping} ms", Icon = "activity" })
	elseif not on and Hud then
		Hud:Destroy()
		Hud = nil
	end
end })
Btns:Toggle({ Title = "Speed boost", Desc = "Also a button on the screen (phones get a pin)", Keybind = "B", ScreenButton = true, Flag = "SpeedBoost",
	Callback = function(on)
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = on and 32 or 16 end
	end })

NewTab:Table({
	Title = "Players here",
	Columns = { "Name", { Title = "Team", Width = 0.35 } },
	Rows = (function()
		local rows = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			table.insert(rows, { plr.DisplayName, plr.Team and plr.Team.Name or "-" })
		end
		return rows
	end)(),
	MaxRows = 6,
	Callback = function(row) VeltroxUI:Notify({ Title = row[1], Content = "Team: " .. row[2], Icon = "user", Duration = 3 }) end,
})
NewTab:Viewport({ Title = "Your avatar", Desc = "Drag to turn, scroll to zoom", Object = "Character", Height = 200, AutoRotate = 20 })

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
		VeltroxUI:Notify({ Title = "Now playing", Content = track.Name .. " — " .. track.Artist, Icon = "music", Duration = 3 })
	end,
})
MusicTab:Paragraph({
	Title = "Custom audio",
	Desc = "Paste an audio ID, a Discord attachment link (right click the file > Copy Link), a direct .mp3/.ogg URL or a workspace file path, then press Load.",
	Icon = "music-2",
})

----------------------------------------------------------------------
-- Settings: one line builds the whole page - theme, accent color, font, UI scale, window
-- transparency, animations, toggle key, watermark, sounds, notifications, background and configs.
-- Whatever the player changes there is saved and comes back the next time they run the script.
----------------------------------------------------------------------
local SettingsTab = Window:SettingsTab({
	Title = "Settings",
	Icon = "settings",
	IconColor = Color3.fromRGB(140, 92, 255),
	Watermark = { Text = "Veltrox Hub", Icon = EMBLEM },
})
-- it is a normal tab, so your own elements can go on it too
SettingsTab:Button({ Title = "Destroy UI", Desc = "Close the hub completely", Variant = "Danger", Icon = "power",
	Callback = function() VeltroxUI:Destroy() end })

----------------------------------------------------------------------
-- Auto-load (after every flagged element exists)
----------------------------------------------------------------------
local CM = Window.ConfigManager
if CM:AutoLoad() then
	VeltroxUI:Notify({ Title = "Config loaded", Content = "Auto-loaded '" .. tostring(CM:GetAutoLoad()) .. "'", Type = "Success" })
end

VeltroxUI:Notify({
	Title = "Veltrox Hub",
	Content = "Loaded successfully. Press " .. Window.ToggleKey.Name .. " to toggle.",
	Image = EMBLEM,
	Duration = 5,
})
