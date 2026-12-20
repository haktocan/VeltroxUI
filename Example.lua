--[[
	Veltrox Hub: the VeltroxUI showcase
	Every element and hub tool of the library, ready to try. Demo key: VELTROX-DEMO

	loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VeltroxUI/main/Example.lua"))()

	Read it next to the README: each part of this hub is a short example you can copy.
]]

local REPO = "https://raw.githubusercontent.com/haktocan/VeltroxUI/main/"

-- Always the newest library from GitHub. To try a build of your own, set
-- getgenv().VeltroxSource = "MyFolder/main.lua" (a file in the executor workspace) before running this.
local function loadVeltrox()
	local env = getgenv and getgenv() or _G
	local path = env.VeltroxSource
	if type(path) == "string" and isfile and readfile and isfile(path) then
		return loadstring(readfile(path))()
	end
	return loadstring(game:HttpGet(REPO .. "dist/main.min.lua"))()
end

local VeltroxUI = loadVeltrox()

-- this showcase uses 1.8 features; an older copy would stop halfway, so say so instead
local function versionAtLeast(have, want)
	local a, b = {}, {}
	for n in tostring(have or "0"):gmatch("%d+") do a[#a + 1] = tonumber(n) end
	for n in tostring(want):gmatch("%d+") do b[#b + 1] = tonumber(n) end
	for i = 1, math.max(#a, #b) do
		local x, y = a[i] or 0, b[i] or 0
		if x ~= y then return x > y end
	end
	return true
end
if not versionAtLeast(VeltroxUI.Version, "1.8.0") then
	warn("[Veltrox Hub] This showcase needs VeltroxUI 1.8.0 or newer, but " .. tostring(VeltroxUI.Version) .. " was loaded.")
	return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

-- Brand assets hosted in the repo (downloaded once, then cached by the executor)
local ASSETS = REPO .. "assets/"
local LOGO = ASSETS .. "veltrox-logo.png"
local EMBLEM = ASSETS .. "veltrox-emblem.png"
local DISCORD = "https://discord.gg/5rGn2s3af" -- your Discord invite

local function notify(title, text, kind, icon)
	VeltroxUI:Notify({ Title = title, Content = text, Type = kind, Icon = icon, Duration = 3 })
end
local function humanoid()
	local char = LocalPlayer.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end
local function rootPart()
	local char = LocalPlayer.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end
local function hex(c)
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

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

-- Your own text in other languages. Pick Türkçe in Settings > Interface > Language and these change;
-- the library's own text (settings, dialogs, the key screen) is translated already.
VeltroxUI:AddTranslations("tr", {
	["Home"] = "Ana Sayfa",
	["Elements"] = "Öğeler",
	["Buttons"] = "Butonlar",
	["Toggles"] = "Anahtarlar",
	["Sliders"] = "Kaydırıcılar",
	["Inputs & keys"] = "Yazı ve tuşlar",
	["Dropdowns"] = "Açılır menüler",
	["Colors"] = "Renkler",
	["Layout"] = "Düzen",
	["Data & media"] = "Veri ve medya",
	["Hub tools"] = "Hub araçları",
	["Notifications"] = "Bildirimler",
	["Screen"] = "Ekran",
	["Holidays & languages"] = "Bayramlar ve diller",
	["Game"] = "Oyun",
	["Player"] = "Oyuncu",
	["Media"] = "Medya",
	["Music & video"] = "Müzik ve video",
	["Start here"] = "Buradan başla",
	["Jump to a feature"] = "Bir özelliğe git",
	["Movement"] = "Hareket",
	["Walk speed"] = "Yürüme hızı",
	["Jump power"] = "Zıplama gücü",
	["Infinite jump"] = "Sonsuz zıplama",
	["Fly"] = "Uçma",
	["Fly speed"] = "Uçma hızı",
	["Noclip"] = "Duvardan geçme",
	["Field of view"] = "Görüş açısı",
	["Teleport to them"] = "Yanına ışınlan",
	["Spectate"] = "İzle",
	["Jump again in the air"] = "Havada tekrar zıpla",
	["Look where you want to go; Space up, Ctrl down"] = "Gitmek istediğin yere bak; Space yukarı, Ctrl aşağı",
	["Walk through walls"] = "Duvarların içinden geç",
	["Your camera follows them"] = "Kameran onu takip eder",
})

local Window = VeltroxUI:CreateWindow({
	Title = "Veltrox Hub",
	Author = "VeltroxUI",
	Version = "v" .. VeltroxUI.Version,
	Icon = EMBLEM,
	Logo = LOGO,
	Theme = not VeltroxUI:Season() and "Veltrox" or nil, -- on holidays the library picks the holiday's theme
	Size = UDim2.fromOffset(720, 480),
	ToggleKey = Enum.KeyCode.RightShift,
	Intro = { Title = "Veltrox Hub", Subtitle = "Loading the showcase...", Duration = 2 },
	Profile = { Status = "Premium", StatusColor = "Accent" },
	Decorations = "Auto", -- the holiday of the day dresses the window up by itself
	Config = { Folder = "VeltroxHub" },

	-- Key system: the window is only built after a valid key.
	-- Keys are read from keys.txt in the repo, so they can be changed without updating the script.
	-- For Work.ink use Provider = "workink"; for your own server use API = { URL = ".../check?key={key}&hwid={hwid}" }.
	KeySystem = {
		Title = "Veltrox Hub",
		Subtitle = "Key required to continue",
		Note = "Press Get Key, finish the steps and paste your key below.\nDemo key: VELTROX-DEMO",
		KeyURL = REPO .. "keys.txt",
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
	Desc = "Everything in this hub works. Try it, then copy what you like into your own script.",
	Icon = "sparkles",
	Tag = "VELTROXUI " .. VeltroxUI.Version,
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
VeltroxUI:Connect(RunService.RenderStepped, function() frames = frames + 1 end)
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
	Title = "Start here",
	Desc = "<b>RightShift</b> hides and shows the window. Type in the <b>search</b> box (try \"fly\" or \"hold\"): "
		.. "it finds settings in every tab and jumps to the one you click. The button at the top right folds the sidebar, "
		.. "and <b>Settings</b> has themes, fonts, languages, holidays and configs.",
	Icon = "info",
	Buttons = {
		{ Title = "Copy Discord", Icon = "link", Variant = "Primary", Callback = function()
			if setclipboard then setclipboard(DISCORD) end
			notify("Copied", "Invite link copied to clipboard.", "Success", "copy")
		end },
		{ Title = "Copy loader", Icon = "code", Callback = function()
			if setclipboard then setclipboard('loadstring(game:HttpGet("' .. REPO .. 'dist/main.min.lua"))()') end
			notify("Copied", "The one line that loads VeltroxUI.", "Success", "copy")
		end },
	},
})
-- the "Jump to a feature" buttons are added at the end, once the elements they open exist

----------------------------------------------------------------------
-- Elements
----------------------------------------------------------------------
local Elements = Window:Category({ Title = "Elements", Opened = true })

-- Buttons -----------------------------------------------------------
local ButtonTab = Elements:Tab({ Title = "Buttons", Icon = "mouse-pointer-click", IconColor = Color3.fromRGB(59, 99, 255) })

local Variants = ButtonTab:Section({ Title = "Variants", Icon = "palette" })
Variants:Button({ Title = "Default", Desc = "With a description and the arrow on the right", Callback = function()
	notify("Default", "Default button pressed.", "Info")
end })
local function variantRow(names)
	local row = Variants:Group()
	for _, name in ipairs(names) do
		row:Button({ Title = name, Variant = name, Center = true, Callback = function()
			notify(name, name .. " button pressed.")
		end })
	end
end
variantRow({ "Primary", "Highlight", "Success" })
variantRow({ "Danger", "Warning", "Lime" })
variantRow({ "Ghost", "Outline" })

local Safer = ButtonTab:Section({ Title = "Safer buttons", Icon = "shield-check" })
local ResetBtn = Safer:Button({ Title = "Reset stats", Desc = "Asks first; the button can be pressed after 3 seconds",
	Variant = "Danger", Icon = "rotate-ccw",
	Confirm = { Content = "This puts every stat back to zero.", Wait = 3 },
	Callback = function() notify("Reset", "Stats reset.", "Success") end })
local HoldBtn = Safer:Button({ Title = "Hold to claim", Desc = "Runs only after holding it 1.5 seconds (good on phones)",
	Hold = 1.5, Icon = "gift", Variant = "Primary",
	Callback = function() notify("Claimed", "You held it long enough.", "Success", "gift") end })

local More = ButtonTab:Section({ Title = "Icons, sounds and tooltips", Icon = "sparkles" })
More:Button({ Title = "Hover me", Desc = "Any element can show a tooltip", Icon = "info",
	Tooltip = 'Add Tooltip = "text" to any element. Long press on phones.' })
local soundRow = More:Group()
for _, name in ipairs({ "Pop", "Chime", "Bubble" }) do
	soundRow:Button({ Title = name, Icon = "volume-2", Sound = name, Center = true, Callback = function() end })
end
local LockedBtn = More:Button({ Title = "VIP only", Desc = "A locked element" })
LockedBtn:Lock("Premium required")
More:Button({ Title = "Lock / unlock the button above", Variant = "Highlight", Icon = "lock", Callback = function()
	if LockedBtn.Locked then LockedBtn:Unlock() else LockedBtn:Lock("Premium required") end
end })

-- Toggles -----------------------------------------------------------
local ToggleTab = Elements:Tab({ Title = "Toggles", Icon = "toggle-right", IconColor = Color3.fromRGB(52, 211, 120) })
local FirstToggle = ToggleTab:Toggle({ Title = "Toggle", Flag = "ToggleA", Callback = function(v) print("ToggleA", v) end })
ToggleTab:Toggle({ Title = "On by default", Desc = "Default = true", Flag = "ToggleB", Default = true })
local tg = ToggleTab:Group()
tg:Toggle({ Title = "Side", Flag = "ToggleC" })
tg:Toggle({ Title = "By side", Flag = "ToggleD" })
ToggleTab:Checkbox({ Title = "Checkbox", Flag = "CheckA" })
ToggleTab:Checkbox({ Title = "Checkbox", Desc = "On by default", Flag = "CheckB", Default = true })
ToggleTab:Toggle({ Title = "Locked toggle" }):Lock("Unlocks at level 10")
ToggleTab:Button({ Title = "Flip the first toggle from code", Icon = "code", Callback = function()
	FirstToggle:Set(not FirstToggle:Get())
end })

local Keys = ToggleTab:Section({ Title = "A key on any toggle", Icon = "keyboard" })
Keys:Toggle({ Title = "Press G", Desc = "Click the key to change it; Esc clears it", Keybind = "G", Flag = "KeyToggle",
	Callback = function(on) notify("Press G", on and "On" or "Off", nil, "keyboard") end })
Keys:Toggle({ Title = "Hold H", Desc = "On only while the key is held", Keybind = "H", KeybindMode = "Hold", Flag = "HoldToggle" })
Keys:Toggle({ Title = "Your own key", Desc = "Click the key box and press any key", Keybind = true, Flag = "FreeKeyToggle" })

local Shown = ToggleTab:Section({ Title = "Show options only when they matter", Icon = "eye" })
local MoreOpts = Shown:Toggle({ Title = "Show more options", Flag = "MoreOptions" })
Shown:Slider({ Title = "Shown while it is on", Min = 0, Max = 100, Default = 50, ShowWhen = MoreOpts, Flag = "MoreValue" })
local Mode = Shown:Dropdown({ Title = "Mode", Values = { "Walk", "Teleport", "Spectate" }, Default = "Walk", Flag = "ShowMode" })
Shown:Button({ Title = "Only in Teleport mode", Icon = "map-pin", ShowWhen = { Mode, "Teleport" },
	Callback = function() notify("Teleport mode", "This button shows only while Mode is Teleport.") end })
Shown:Label({ Title = "Not in Walk mode", ShowWhen = { Mode, { "Teleport", "Spectate" } } })

-- Sliders -----------------------------------------------------------
local SliderTab = Elements:Tab({ Title = "Sliders", Icon = "sliders-horizontal", IconColor = Color3.fromRGB(16, 200, 130) })
local SVolume = SliderTab:Slider({ Title = "Volume", Desc = "With an icon and a suffix", Icon = "volume-2", Min = 0, Max = 100,
	Default = 60, Suffix = "%", Flag = "SliderVolume" })
local SPrecise = SliderTab:Slider({ Title = "Precision", Desc = "Step = 0.05", Min = 0, Max = 1, Step = 0.05, Default = 0.5, Flag = "SliderPrecision" })
local SOffset = SliderTab:Slider({ Title = "Offset", Desc = "Below zero too", Min = -50, Max = 50, Default = 0, Suffix = " studs",
	Tooltip = "Min = -50, Max = 50", Flag = "SliderOffset" })
SliderTab:Slider({ Title = "Locked slider", Min = 0, Max = 10, Default = 3 }):Lock("Premium only")
SliderTab:Button({ Title = "Random values", Icon = "shuffle", Callback = function()
	SVolume:Set(math.random(0, 100))
	SPrecise:Set(math.random(0, 20) / 20)
	SOffset:Set(math.random(-50, 50))
end })

-- Inputs and keys ---------------------------------------------------
local InputTab = Elements:Tab({ Title = "Inputs & keys", Icon = "text-cursor-input", IconColor = Color3.fromRGB(140, 92, 255) })
local Echo = InputTab:Paragraph({ Title = "You typed", Desc = "Nothing yet: type in a box below and press Enter.", Icon = "message-square" })
InputTab:Input({ Title = "Username", Placeholder = "Enter a name...", InputIcon = "user", Flag = "Username",
	Callback = function(text) Echo:SetDesc(text ~= "" and text or "(empty)") end })
InputTab:Input({ Title = "Amount", Desc = "Numbers only", Numeric = true, Default = "10", Placeholder = "0", Flag = "Amount",
	Callback = function(text) Echo:SetDesc("Amount: " .. tostring(tonumber(text) or 0)) end })
InputTab:Input({ Title = "Notes", Desc = "Several lines", MultiLine = true, Placeholder = "Write something...", Flag = "Notes",
	Callback = function(text) Echo:SetDesc(text) end })

local KeySec = InputTab:Section({ Title = "Keybinds", Icon = "keyboard" })
KeySec:Keybind({ Title = "Press", Desc = "Runs once per press", Default = "J", Mode = "Press", Flag = "PressKey",
	Callback = function() notify("Keybind", "J was pressed.", nil, "keyboard") end })
KeySec:Keybind({ Title = "Toggle", Desc = "Each press switches it", Default = "K", Mode = "Toggle", Flag = "ToggleKeyDemo",
	Callback = function(active) notify("Keybind", active and "Switched on" or "Switched off", nil, "keyboard") end })
KeySec:Keybind({ Title = "Hold", Desc = "Active while held", Default = "LeftAlt", Mode = "Hold", Flag = "HoldKeyDemo",
	Callback = function(down) Echo:SetDesc(down and "Holding LeftAlt" or "Let go of LeftAlt") end })

-- Dropdowns ---------------------------------------------------------
local DropTab = Elements:Tab({ Title = "Dropdowns", Icon = "list", IconColor = Color3.fromRGB(245, 166, 35) })
local Weapon = DropTab:Dropdown({ Title = "Weapon", Values = { "Sword", "Bow", "Staff", "Dagger" }, Default = "Sword", Flag = "Weapon",
	Callback = function(v) print("Weapon:", v) end })
DropTab:Dropdown({ Title = "Targets", Desc = "Pick several", Multi = true, Values = { "Players", "NPCs", "Bosses", "Chests" },
	Default = { "Players" }, Flag = "Targets", Callback = function(list) print("Targets:", table.concat(list, ", ")) end })
DropTab:Dropdown({ Title = "Region", Desc = "With icons and a search box", Search = true, Values = {
	{ Title = "Europe", Icon = "globe" }, { Title = "North America", Icon = "globe" }, { Title = "Asia", Icon = "globe" },
	{ Title = "Oceania", Icon = "globe" }, { Title = "South America", Icon = "globe" }, { Title = "Africa", Icon = "globe" },
}, Default = 1, Flag = "Region" })
local wg = DropTab:Group()
wg:Button({ Title = "New weapons", Icon = "refresh-cw", Center = true, Callback = function()
	Weapon:Refresh({ "Axe", "Spear", "Hammer", "Scythe" })
	notify("Refreshed", "The Weapon menu has new options.")
end })
wg:Button({ Title = "Pick Bow quietly", Icon = "volume-x", Center = true, Callback = function()
	Weapon:Refresh({ "Sword", "Bow", "Staff", "Dagger" })
	Weapon:Set("Bow", true) -- true: without running the callback
end })
DropTab:Dropdown({ Title = "Locked dropdown", Values = { "A", "B" } }):Lock("Unlocks at level 10")

local Lists = DropTab:Section({ Title = "Player and team lists", Icon = "users" })
local Who = Lists:Dropdown({ Title = "Player", Desc = "Follows players joining and leaving", Values = "Players", Flag = "WhoPlayer" })
Lists:Button({ Title = "Who is it?", Icon = "user-search", ShowWhen = function() return Who:Get() ~= nil and Who:Get() ~= "" end,
	Callback = function()
		local plr = Who:GetPlayer()
		if plr then
			notify(plr.DisplayName, "@" .. plr.Name .. ", account age " .. plr.AccountAge .. " days", nil, "user")
		else
			notify("Gone", "That player left.", "Warning")
		end
	end })
Lists:Dropdown({ Title = "Several players", Desc = "You are in this one (IncludeSelf)", Values = "Players", Multi = true, IncludeSelf = true })
Lists:Dropdown({ Title = "Team", Desc = "Empty in games without teams", Values = "Teams" })

-- Colors ------------------------------------------------------------
local ColorTab = Elements:Tab({ Title = "Colors", Icon = "palette", IconColor = Color3.fromRGB(232, 36, 120) })
local Swatch = ColorTab:Paragraph({ Title = "Picked color", Desc = "#3ED6E8, solid", Icon = "pipette" })
local function showColor(color, transparency)
	local t = tonumber(transparency) or 0
	Swatch:SetDesc(hex(color) .. (t > 0 and string.format(", %d%% see-through", math.floor(t * 100 + 0.5)) or ", solid"))
end
ColorTab:Colorpicker({ Title = "Color", Default = "#3ED6E8", Flag = "PickColor", Callback = function(c) showColor(c, 0) end })
local Glow = ColorTab:Colorpicker({ Title = "See-through color", Desc = "With a transparency slider", Default = "#FF5A5A",
	Transparency = 0.3, Flag = "PickGlow", Callback = function(c, t) showColor(c, t) end })
ColorTab:Button({ Title = "Set it to green, half see-through", Icon = "code", Callback = function()
	Glow:Set("#34D37880") -- 8 digits: the last two are the transparency
end })

-- Layout ------------------------------------------------------------
local LayoutTab = Elements:Tab({ Title = "Layout", Icon = "layout-grid", IconColor = Color3.fromRGB(150, 150, 165) })
LayoutTab:Label("A label: plain text")
LayoutTab:Paragraph({ Title = "Paragraph", Desc = "Rich text works: <b>bold</b>, <i>italic</i>, <font color='#3ED6E8'>color</font>.", Icon = "type" })
local pg = LayoutTab:Group()
pg:Paragraph({ Title = "Success", Desc = "Color = \"Success\"", Icon = "circle-check", Color = "Success" })
pg:Paragraph({ Title = "Warning", Desc = "Color = \"Warning\"", Icon = "triangle-alert", Color = "Warning" })
LayoutTab:Divider()

local Left, Right = LayoutTab:Columns()
Left:Toggle({ Title = "Left column", Desc = "Columns stack on narrow screens", Flag = "ColLeft" })
Right:Slider({ Title = "Right column", Min = 0, Max = 100, Default = 60, Flag = "ColRight" })
local C1, C2, C3 = LayoutTab:Columns({ Count = 3, MinWidth = 110 }) -- three narrow columns
C1:Button({ Title = "One", Center = true })
C2:Button({ Title = "Two", Center = true })
C3:Button({ Title = "Three", Center = true })

local Box = LayoutTab:Tabbox({ Title = "Tabbox: a card with its own tabs" })
local BoxCombat = Box:Tab({ Title = "Combat", Icon = "swords" })
local BoxVisuals = Box:Tab({ Title = "Visuals", Icon = "eye" })
BoxCombat:Toggle({ Title = "Auto parry", Flag = "AutoParry" })
BoxCombat:Slider({ Title = "Reach", Min = 1, Max = 20, Default = 8, Flag = "Reach" })
BoxVisuals:Toggle({ Title = "Box ESP", Flag = "BoxESP" })
BoxVisuals:Colorpicker({ Title = "ESP fill", Default = "#3ED6E8", Transparency = 0.5, Flag = "ESPFill" })

LayoutTab:Space(6)
local Open = LayoutTab:Section({ Title = "Section", Desc = "Click the header to fold it", Icon = "box" })
Open:Toggle({ Title = "Inside a section", Flag = "InSection" })
local Closed = LayoutTab:Section({ Title = "Closed at the start", Opened = false, Icon = "folder" })
Closed:Paragraph({ Title = "Opened = false", Desc = "The search still finds what is in here and opens it." })
Closed:Slider({ Title = "Hidden slider", Min = 0, Max = 100, Default = 40, Flag = "HiddenSlider" })

-- Data and media ----------------------------------------------------
local DataTab = Elements:Tab({ Title = "Data & media", Icon = "table", IconColor = Color3.fromRGB(255, 196, 64) })
local Board = DataTab:Table({
	Title = "Leaderboard",
	Columns = { "Name", "Level", { Title = "Team", Width = 0.25 } },
	Rows = {
		{ "Nova", 42, "Red" }, { "Kai", 17, "Blue" }, { "Mira", 33, "Red" },
		{ "Juno", 8, "Blue" }, { "Ash", 25, "Green" },
	},
	MaxRows = 5,
	Sortable = true, -- click a column title to sort
	Callback = function(row) notify(tostring(row[1]), "Level " .. tostring(row[2]) .. ", team " .. tostring(row[3]), nil, "user") end,
})
local NAMES = { "Rio", "Sky", "Zed", "Lumi", "Taro", "Vex", "Iris", "Bo" }
local TEAMS = { "Red", "Blue", "Green" }
local bgrp = DataTab:Group()
bgrp:Button({ Title = "Add row", Icon = "plus", Center = true, Callback = function()
	Board:AddRow({ NAMES[math.random(#NAMES)], math.random(1, 60), TEAMS[math.random(#TEAMS)] })
end })
bgrp:Button({ Title = "Remove first", Icon = "minus", Center = true, Callback = function()
	if #Board:GetRows() > 0 then Board:RemoveRow(1) end
end })
bgrp:Button({ Title = "Top level first", Icon = "arrow-down-wide-narrow", Center = true, Callback = function()
	Board:Sort("Level", true)
end })

local Quest = DataTab:Progress({ Title = "Daily quest", Desc = "Progress bars animate on :Set()", Icon = "target", Value = 35 })
local qg = DataTab:Group()
qg:Button({ Title = "- 10", Center = true, Callback = function() Quest:Set(math.max(0, Quest:Get() - 10)) end })
qg:Button({ Title = "+ 10", Center = true, Variant = "Primary", Callback = function()
	Quest:Set(math.min(100, Quest:Get() + 10))
	Quest:SetColor(Quest:Get() >= 100 and "Success" or "Accent")
end })

-- a small model built from parts, for the 3D preview
local function makeSword()
	local model = Instance.new("Model")
	model.Name = "Sword"
	local function part(size, cf, color, material, shape)
		local p = Instance.new("Part")
		p.Size, p.CFrame, p.Color = size, cf, color
		p.Material = material or Enum.Material.SmoothPlastic
		if shape then p.Shape = shape end
		p.Anchored, p.CanCollide = true, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local steel, cyan, dark = Color3.fromRGB(200, 236, 242), Color3.fromRGB(62, 214, 232), Color3.fromRGB(46, 58, 72)
	part(Vector3.new(0.35, 4.2, 0.12), CFrame.new(0, 2.9, 0), steel, Enum.Material.Metal)                      -- blade
	part(Vector3.new(0.12, 4.2, 0.14), CFrame.new(0, 2.9, 0), cyan, Enum.Material.Neon)                        -- glowing edge
	part(Vector3.new(0.12, 0.35, 0.35), CFrame.new(0, 5.12, 0) * CFrame.Angles(math.rad(45), 0, 0)
		* CFrame.Angles(0, math.rad(90), 0), steel, Enum.Material.Metal)                                        -- tip
	part(Vector3.new(1.5, 0.22, 0.32), CFrame.new(0, 0.7, 0), dark, Enum.Material.Metal)                       -- guard
	part(Vector3.new(0.28, 0.28, 0.36), CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.rad(45)), cyan, Enum.Material.Neon)
	model.PrimaryPart = part(Vector3.new(0.22, 1.2, 0.22), CFrame.new(0, 0, 0), Color3.fromRGB(34, 40, 50))  -- grip
	part(Vector3.new(0.34, 0.34, 0.34), CFrame.new(0, -0.7, 0), dark, Enum.Material.Metal, Enum.PartType.Ball) -- pommel
	model:PivotTo(CFrame.Angles(0, 0, math.rad(-35))) -- tilted, so it shows its face while it turns
	return model
end

local Preview = DataTab:Viewport({ Title = "3D preview", Desc = "Drag to turn, scroll to zoom", Object = "Character",
	Height = 220, AutoRotate = 20 })
DataTab:Dropdown({ Title = "Show in the preview", Values = { "Your avatar", "Sword" }, Default = "Your avatar",
	Callback = function(v)
		if v == "Sword" then
			Preview:SetObject(makeSword())
			Preview:Zoom(0.7)
		else Preview:SetObject("Character") end
	end })
local vg = DataTab:Group()
vg:Button({ Title = "Turn", Icon = "rotate-cw", Center = true, Callback = function() Preview:Rotate(45, 0) end })
vg:Button({ Title = "Zoom in", Icon = "zoom-in", Center = true, Callback = function() Preview:Zoom(0.8) end })
vg:Button({ Title = "Reset", Icon = "scan", Center = true, Callback = function() Preview:Focus() end })

local Snippet = DataTab:Code({
	Title = "Code block",
	Code = [[
local VeltroxUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VeltroxUI/main/dist/main.min.lua"))()

local Window = VeltroxUI:CreateWindow({ Title = "My Hub", Icon = "zap" })
local Main = Window:Tab({ Title = "Main", Icon = "home" })
Main:Button({ Title = "Hello", Callback = function() print("hi") end })]],
})
DataTab:Button({ Title = "Show another snippet", Icon = "code", Callback = function()
	Snippet:SetCode([[Main:Toggle({ Title = "Fly", Keybind = "F", ScreenButton = true, Callback = function(on) end })]])
end })

DataTab:Image({ Title = "Animated GIF", Desc = "GIF links, Discord GIFs and files play anywhere. Click it.",
	Image = ASSETS .. "veltrox-banner.gif", Height = 140,
	Callback = function() notify("Image", "Images can run a callback when clicked.", nil, "image") end })
local bgg = DataTab:Group()
bgg:Button({ Title = "GIF as background", Icon = "film", Variant = "Primary", Center = true, Callback = function()
	Window:SetBackground(ASSETS .. "veltrox-banner.gif", 0.4)
end })
bgg:Button({ Title = "No background", Icon = "x", Center = true, Callback = function() Window:SetBackground(nil) end })
DataTab:Discord({ Invite = DISCORD })

----------------------------------------------------------------------
-- Hub tools
----------------------------------------------------------------------
local Tools = Window:Category({ Title = "Hub tools", Opened = true })

-- Notifications, dialogs and sounds ---------------------------------
local NotifyTab = Tools:Tab({ Title = "Notifications", Icon = "bell", IconColor = Color3.fromRGB(255, 196, 64) })
local ng = NotifyTab:Group()
for _, kind in ipairs({ "Info", "Success", "Warning", "Error" }) do
	ng:Button({ Title = kind, Center = true, Callback = function()
		VeltroxUI:Notify({ Title = kind, Content = "A notification of type " .. kind .. ". Hover it to pause the timer.", Type = kind })
	end })
end
NotifyTab:Button({ Title = "With a logo and buttons", Desc = "Image, buttons and a click callback", Icon = "image", Callback = function()
	VeltroxUI:Notify({
		Title = "VeltroxUI " .. VeltroxUI.Version,
		Content = "Search that jumps, screen buttons, tables and a 3D preview.",
		Image = EMBLEM,
		Duration = 10,
		Buttons = {
			{ Title = "Nice", Icon = "thumbs-up", Variant = "Primary", Callback = function()
				notify("Thanks", "Buttons run their own callback.", "Success")
			end },
			{ Title = "Later" },
		},
	})
end })
NotifyTab:Button({ Title = "Stays until closed", Desc = "Duration = 0", Icon = "pin", Callback = function()
	VeltroxUI:Notify({ Title = "Pinned", Content = "Close me with the X.", Duration = 0, Icon = "pin" })
end })
local sg = NotifyTab:Group()
sg:Button({ Title = "Silent", Icon = "volume-x", Center = true, Callback = function()
	VeltroxUI:Notify({ Title = "Shh", Content = "Sound = false", Sound = false, Duration = 3 })
end })
sg:Button({ Title = "Own sound", Icon = "music", Center = true, Callback = function()
	VeltroxUI:Notify({ Title = "Bubble", Content = 'Sound = "Bubble"', Sound = "Bubble", Duration = 3 })
end })
NotifyTab:Paragraph({ Title = "Position and sounds", Desc = "Settings > Notifications moves them to another corner; Settings > Sounds sets the volume and click sounds.", Icon = "settings" })

local Dialogs = NotifyTab:Section({ Title = "Dialogs", Icon = "message-square" })
Dialogs:Button({ Title = "Ask a question", Desc = "A dialog inside the window", Callback = function()
	Window:Dialog({
		Title = "Save your changes?",
		Content = "You changed some settings. Keep them for next time?",
		Icon = "save",
		Buttons = {
			{ Title = "No" },
			{ Title = "Save", Variant = "Primary", Icon = "check", Callback = function() notify("Saved", "Kept for next time.", "Success") end },
		},
	})
end })
Dialogs:Button({ Title = "Danger, with a wait", Desc = "The red button can be pressed after 3 seconds", Variant = "Danger", Callback = function()
	Window:Dialog({
		Title = "Delete everything?",
		Content = "This is only a demo, nothing is deleted.",
		Icon = "triangle-alert",
		Color = "Warning",
		Buttons = {
			{ Title = "Cancel" },
			{ Title = "Delete", Variant = "Danger", Icon = "trash-2", Wait = 3, Callback = function() notify("Deleted", "(not really)", "Warning") end },
		},
	})
end })
Dialogs:Button({ Title = "Click beside it to close", Desc = "OutsideClick = true", Callback = function()
	Window:Dialog({ Title = "Just so you know", Content = "Click anywhere beside this box to close it.", Icon = "info", OutsideClick = true,
		Buttons = { { Title = "OK", Variant = "Primary" } } })
end })

local SoundSec = NotifyTab:Section({ Title = "Sounds", Icon = "volume-2" })
SoundSec:Dropdown({ Title = "Play a sound", Desc = "Made for VeltroxUI; any asset ID, link or file works too", Values = VeltroxUI.Sounds.Presets,
	Callback = function(name) if name then VeltroxUI:PlaySound(name) end end })

-- Screen buttons, labels and the window -----------------------------
local ScreenTab = Tools:Tab({ Title = "Screen", Icon = "monitor", IconColor = Color3.fromRGB(62, 214, 232) })
ScreenTab:Paragraph({ Title = "Stays on screen", Desc = "These stay while the window is closed. Drag them anywhere: the spot is remembered.", Icon = "move" })
local Hud, Coins, JumpBtn
ScreenTab:Toggle({ Title = "FPS and ping", Desc = "{fps} {ping} {time} {players} fill in live", Icon = "activity", Flag = "ScreenInfo",
	Callback = function(on)
		if on and not Hud then
			Hud = Window:ScreenLabel({ Text = "{fps} fps  |  {ping} ms  |  {time}", Icon = "activity", Id = "ShowcaseInfo" })
		elseif not on and Hud then
			Hud:Destroy()
			Hud = nil
		end
	end })
local coins = 0
ScreenTab:Toggle({ Title = "Coin counter", Desc = "Text from a function, asked every second", Icon = "coins", Flag = "ScreenCoins",
	Callback = function(on)
		if on and not Coins then
			Coins = Window:ScreenLabel({ Icon = "coins", Interval = 1, Id = "ShowcaseCoins",
				Text = function() coins = coins + math.random(1, 9) return "Coins: " .. coins end })
		elseif not on and Coins then
			Coins:Destroy()
			Coins = nil
		end
	end })
ScreenTab:Toggle({ Title = "Jump button", Desc = "A button of your own on the screen", Icon = "arrow-up", Flag = "ScreenJump",
	Callback = function(on)
		if on and not JumpBtn then
			JumpBtn = Window:ScreenButton({ Title = "Jump", Icon = "arrow-up", Id = "ShowcaseJump", Callback = function()
				local hum = humanoid()
				if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
			end })
		elseif not on and JumpBtn then
			JumpBtn:Destroy()
			JumpBtn = nil
		end
	end })
ScreenTab:Paragraph({ Title = "Toggle buttons", Desc = "A toggle with ScreenButton = true gets a pin on phones that puts it on the screen. Try Fly in Game > Player.", Icon = "smartphone" })

local WinSec = ScreenTab:Section({ Title = "The window", Icon = "app-window" })
local wg2 = WinSec:Group()
wg2:Button({ Title = "Fold sidebar", Icon = "panel-left", Center = true, Callback = function()
	Window:SetCompact(not Window:IsCompact())
end })
wg2:Button({ Title = "Hide window", Icon = "eye-off", Center = true, Callback = function()
	Window:Close()
	notify("Hidden", "Press RightShift or the open button to bring it back.", nil, "eye-off")
end })
local renamed = false
WinSec:Button({ Title = "Change the title and status", Icon = "pencil", Callback = function()
	renamed = not renamed
	Window:SetTitle(renamed and "My Own Hub" or "Veltrox Hub")
	Window:SetStatus(renamed and "VIP" or "Premium", renamed and "Success" or "Accent")
end })
WinSec:Toggle({ Title = "Snap to edges", Desc = "Let go of the window near an edge or the middle", Default = true,
	Callback = function(on) Window:SetSnapping(on) end })

-- Holidays and languages --------------------------------------------
local FunTab = Tools:Tab({ Title = "Holidays & languages", Icon = "party-popper", IconColor = Color3.fromRGB(255, 90, 90) })
local season = VeltroxUI:Season()
FunTab:Paragraph({ Title = "Holidays", Icon = "snowflake",
	Desc = (season and ("Today is <b>" .. season .. "</b>, so the window is dressed up for it. ") or "No holiday today. ")
		.. "Try another one below; Settings > Holiday keeps your choice." })
local STYLES = {
	{ "Today (Auto)", "Auto" }, { "Christmas", "Christmas" }, { "New Year", "NewYear" }, { "Halloween", "Halloween" },
	{ "Valentine's Day", "Valentine" }, { "Easter", "Easter" }, { "Lunar New Year", "LunarNewYear" },
	{ "Eid al-Fitr", "EidFitr" }, { "Eid al-Adha", "EidAdha" }, { "Off", false },
}
local styleNames, styleOf = {}, {}
for _, s in ipairs(STYLES) do
	table.insert(styleNames, s[1])
	styleOf[s[1]] = s[2]
end
FunTab:Dropdown({ Title = "Try a holiday", Values = styleNames, Default = "Today (Auto)", Callback = function(name)
	if name then Window:SetDecorations(styleOf[name]) end
end })
local celebrating = false
FunTab:Button({ Title = "Fireworks show", Desc = "The New Year midnight show, any day (12 seconds)", Icon = "sparkles", Variant = "Primary",
	Callback = function()
		if celebrating then return end
		celebrating = true
		local before = Window:GetDecorations()
		Window:SetDecorations({ Style = "NewYear", Countdown = false })
		task.wait(0.3)
		Window:Celebrate(12)
		task.delay(12.5, function()
			celebrating = false
			if not VeltroxUI.Unloaded then Window:SetDecorations(before or false) end
		end)
	end })

local LangText = FunTab:Paragraph({ Title = "Languages", Icon = "languages", Desc = "" })
local function showLanguage(code)
	local name = code
	for _, l in ipairs(VeltroxUI:GetLanguages()) do
		if l.Code == code then name = l.Name end
	end
	LangText:SetDesc("Now: <b>" .. tostring(name) .. "</b>. " .. #VeltroxUI:GetLanguages() .. " languages built in. "
		.. "Pick Türkçe in Settings > Interface > Language: the tab names of this hub change too (AddTranslations).")
end
showLanguage(VeltroxUI:GetLanguage())
VeltroxUI:OnLanguageChanged(showLanguage)

----------------------------------------------------------------------
-- Game: things a real hub does, with everything put back on unload
----------------------------------------------------------------------
local Game = Window:Category({ Title = "Game", Opened = true })
local PlayerTab = Game:Tab({ Title = "Player", Icon = "user", IconColor = Color3.fromRGB(52, 211, 120) })

local camera = workspace.CurrentCamera
local original = { FOV = camera.FieldOfView }
do
	local hum = humanoid()
	if hum then
		original.WalkSpeed, original.JumpPower, original.UseJumpPower = hum.WalkSpeed, hum.JumpPower, hum.UseJumpPower
	end
end
local move = { speed = nil, jump = nil, infJump = false, noclip = false, fly = false, flySpeed = 60 }

local function applyMovement()
	local hum = humanoid()
	if not hum then return end
	if move.speed then hum.WalkSpeed = move.speed end
	if move.jump then
		hum.UseJumpPower = true
		hum.JumpPower = move.jump
	end
end
VeltroxUI:Connect(LocalPlayer.CharacterAdded, function(char)
	char:WaitForChild("Humanoid", 10)
	applyMovement()
end)

-- fly: a velocity on the root part that follows the camera (look up to rise; Space and Ctrl also go up and down)
local flyVelocity, flyGyro
local function stopFly()
	if flyVelocity then flyVelocity:Destroy() flyVelocity = nil end
	if flyGyro then flyGyro:Destroy() flyGyro = nil end
	local hum = humanoid()
	if hum then hum.PlatformStand = false end
end
VeltroxUI:Connect(RunService.RenderStepped, function()
	if not move.fly then return end
	local hrp, hum = rootPart(), humanoid()
	if not hrp or not hum or hum.Health <= 0 then return end
	if not flyVelocity or flyVelocity.Parent ~= hrp then
		stopFly()
		flyVelocity = Instance.new("BodyVelocity")
		flyVelocity.MaxForce = Vector3.new(1e9, 1e9, 1e9)
		flyVelocity.Velocity = Vector3.new()
		flyVelocity.Parent = hrp
		flyGyro = Instance.new("BodyGyro")
		flyGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
		flyGyro.P = 9e4
		flyGyro.CFrame = hrp.CFrame
		flyGyro.Parent = hrp
	end
	hum.PlatformStand = true
	local cf = workspace.CurrentCamera.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	local right = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
	local md = hum.MoveDirection
	local dir = Vector3.new()
	if md.Magnitude > 0.05 then
		local f = look.Magnitude > 0.01 and md:Dot(look.Unit) or 0
		local r = right.Magnitude > 0.01 and md:Dot(right.Unit) or 0
		dir = cf.LookVector * f + cf.RightVector * r
	end
	if not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end
	end
	flyVelocity.Velocity = dir.Magnitude > 0 and dir.Unit * move.flySpeed or Vector3.new()
	if look.Magnitude > 0.01 then flyGyro.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + look) end
end)

-- noclip: parts we switched off are switched back on afterwards
local noclipped = {}
VeltroxUI:Connect(RunService.Stepped, function()
	if not move.noclip then return end
	local char = LocalPlayer.Character
	if not char then return end
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then
			p.CanCollide = false
			noclipped[p] = true
		end
	end
end)
local function setNoclip(on)
	move.noclip = on
	if not on then
		for p in pairs(noclipped) do
			if p.Parent then p.CanCollide = true end
		end
		noclipped = {}
	end
end

VeltroxUI:Connect(UserInputService.JumpRequest, function()
	if not move.infJump then return end
	local hum = humanoid()
	if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

local Movement = PlayerTab:Section({ Title = "Movement", Icon = "move" })
Movement:Slider({ Title = "Walk speed", Icon = "zap", Min = 0, Max = 200,
	Default = math.clamp(math.floor((original.WalkSpeed or 16) + 0.5), 0, 200), Flag = "WalkSpeed",
	Callback = function(v) move.speed = v applyMovement() end })
Movement:Slider({ Title = "Jump power", Icon = "arrow-up", Min = 0, Max = 300,
	Default = math.clamp(math.floor((original.JumpPower or 50) + 0.5), 0, 300), Flag = "JumpPower",
	Callback = function(v) move.jump = v applyMovement() end })
Movement:Toggle({ Title = "Infinite jump", Desc = "Jump again in the air", Flag = "InfiniteJump",
	Callback = function(on) move.infJump = on end })
local FlyToggle = Movement:Toggle({ Title = "Fly", Desc = "Look where you want to go; Space up, Ctrl down", Keybind = "F",
	ScreenButton = true, Flag = "Fly",
	Callback = function(on)
		move.fly = on
		if not on then stopFly() end
	end })
Movement:Slider({ Title = "Fly speed", Min = 10, Max = 300, Default = 60, Flag = "FlySpeed", ShowWhen = FlyToggle,
	Callback = function(v) move.flySpeed = v end })
Movement:Toggle({ Title = "Noclip", Desc = "Walk through walls", Keybind = "N", Flag = "Noclip", Callback = setNoclip })

local CameraSec = PlayerTab:Section({ Title = "Camera", Icon = "camera" })
local fovChanged = false
CameraSec:Slider({ Title = "Field of view", Min = 30, Max = 120, Default = math.clamp(math.floor(original.FOV + 0.5), 30, 120),
	Suffix = "°", Flag = "FOV", Callback = function(v)
		fovChanged = true
		workspace.CurrentCamera.FieldOfView = v
	end })

local Others = PlayerTab:Section({ Title = "Other players", Icon = "users" })
local Target = Others:Dropdown({ Title = "Player", Values = "Players", Flag = "TargetPlayer" })
local function targetChosen()
	local v = Target:Get()
	return v ~= nil and v ~= ""
end
local function targetHumanoid()
	local plr = Target:GetPlayer()
	return plr and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid"), plr
end
Others:Button({ Title = "Teleport to them", Icon = "map-pin", ShowWhen = targetChosen, Callback = function()
	local hum, plr = targetHumanoid()
	local theirs = hum and hum.Parent:FindFirstChild("HumanoidRootPart")
	local mine = rootPart()
	if theirs and mine then
		mine.CFrame = theirs.CFrame * CFrame.new(0, 0, 3)
	else
		notify("Can't teleport", plr and (plr.DisplayName .. " has no character right now.") or "That player left.", "Warning")
	end
end })
local spectating = false
local function spectate(on)
	spectating = on
	local cam = workspace.CurrentCamera
	if on then
		local hum = targetHumanoid()
		if hum then cam.CameraSubject = hum end
	else
		local own = humanoid()
		if own then cam.CameraSubject = own end
	end
end
Others:Toggle({ Title = "Spectate", Desc = "Your camera follows them", ShowWhen = targetChosen, Callback = spectate })
Target:SetCallback(function() if spectating then spectate(true) end end)

VeltroxUI:OnUnload(function()
	move.fly, move.infJump = false, false
	stopFly()
	setNoclip(false)
	if spectating then spectate(false) end
	local hum = humanoid()
	if hum then
		if move.speed and original.WalkSpeed then hum.WalkSpeed = original.WalkSpeed end
		if move.jump then
			hum.JumpPower = original.JumpPower or 50
			if original.UseJumpPower ~= nil then hum.UseJumpPower = original.UseJumpPower end
		end
	end
	if fovChanged then workspace.CurrentCamera.FieldOfView = original.FOV end
end)

----------------------------------------------------------------------
-- Media
----------------------------------------------------------------------
local Media = Window:Category({ Title = "Media" })
local MusicTab = Media:Tab({ Title = "Music & video", Icon = "music", IconColor = Color3.fromRGB(232, 36, 120) })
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
		VeltroxUI:Notify({ Title = "Now playing", Content = track.Name .. " - " .. track.Artist, Icon = "music", Duration = 3 })
	end,
})
MusicTab:Paragraph({
	Title = "Your own audio",
	Desc = "Paste an audio ID, a Discord attachment link (right click the file > Copy Link), a direct .mp3/.ogg URL or a workspace file path in the player above, then press Load.",
	Icon = "music-2",
})
local Clip = MusicTab:Video({ Title = "Video", Desc = "Plays videos uploaded to Roblox", Height = 200, Volume = 0.4 })
Clip:SetVisible(false)
MusicTab:Input({ Title = "Video ID", Desc = "Paste the ID of a Roblox video and press Enter", Placeholder = "rbxassetid://... or a number",
	InputIcon = "video", Callback = function(text)
		local id = tostring(text):match("%d+")
		if id then
			Clip:SetVisible(true)
			Clip:SetVideo(id)
		end
	end })

----------------------------------------------------------------------
-- Settings: one line builds the whole page - theme, accent color, font, language, holidays, UI scale,
-- transparency, animations, toggle key, watermark, keybind list, sounds, notifications, background and configs.
-- Whatever the player changes there is saved and comes back the next time they run the script.
----------------------------------------------------------------------
local SettingsTab = Window:SettingsTab({
	Title = "Settings",
	Icon = "settings",
	IconColor = Color3.fromRGB(140, 92, 255),
	Watermark = { Text = "Veltrox Hub", Icon = EMBLEM },
})
-- it is a normal tab, so your own elements can go on it too
SettingsTab:Button({ Title = "Rejoin server", Desc = "Hold it 1.5 seconds", Icon = "refresh-cw", Hold = 1.5, Callback = function()
	game:GetService("TeleportService"):Teleport(game.PlaceId, LocalPlayer)
end })

----------------------------------------------------------------------
-- Home: jump to a feature (Window:Reveal opens the tab, the section or sub-tab, scrolls and marks it)
----------------------------------------------------------------------
local Jump = Home:Section({ Title = "Jump to a feature", Icon = "compass" })
local function jumpRow(list)
	local row = Jump:Group()
	for _, item in ipairs(list) do
		row:Button({ Title = item[1], Icon = item[2], Center = true, Callback = function() Window:Reveal(item[3]) end })
	end
end
jumpRow({ { "Fly", "plane", FlyToggle }, { "Hold button", "hand", HoldBtn }, { "Confirm", "shield-check", ResetBtn } })
jumpRow({ { "Table", "table", Board }, { "3D preview", "box", Preview }, { "Colors", "palette", Glow } })
jumpRow({ { "Show when", "eye", MoreOpts }, { "Tabbox", "panels-top-left", "ESPFill" }, { "Screen", "monitor", "ScreenInfo" } })

----------------------------------------------------------------------
-- Auto-load (after every flagged element exists)
----------------------------------------------------------------------
local CM = Window.ConfigManager
if CM:AutoLoad() then
	VeltroxUI:Notify({ Title = "Config loaded", Content = "Auto-loaded '" .. tostring(CM:GetAutoLoad()) .. "'", Type = "Success" })
end

VeltroxUI:Notify({
	Title = "Veltrox Hub",
	Content = "Loaded. Press " .. Window.ToggleKey.Name .. " to toggle, or search for anything.",
	Image = EMBLEM,
	Duration = 5,
})
