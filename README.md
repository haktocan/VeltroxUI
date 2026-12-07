<div align="center">

<img src="assets/veltrox-banner.png" alt="VertoxUI" width="100%">

# VertoxUI

**A modern, themeable UI library for Roblox script hubs.**

Window with sidebar and profile card · every common element · key system (Work.ink, LootLabs, your own API) ·
themes with background images · rich notifications · dialogs · intro splash · music player · configs

`v1.2.0` · Luau · works on any executor with `loadstring` + `HttpGet`

</div>

---

## Contents

- [Quick start](#-quick-start)
- [Key System](#-key-system)
- [Window, tabs and categories](#-window-tabs-and-categories)
- [Elements (how to make buttons, toggles, menus…)](#-elements)
- [Notifications and dialogs](#-notifications-and-dialogs)
- [Music player](#-music-player)
- [Themes and backgrounds](#-themes-and-backgrounds)
- [Configs](#-configs)
- [Images, audio and GIFs](#-images-audio-and-gifs)
- [Türkçe hızlı rehber](#-türkçe-hızlı-rehber)
- [Building from source](#-building-from-source)

---

## 🚀 Quick start

```lua
local VertoxUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VertoxUI/main/dist/main.lua"))()

local Window = VertoxUI:CreateWindow({
	Title = "My Hub",
	Icon = "zap",
	Theme = "Dark",
	ToggleKey = Enum.KeyCode.RightShift,
})

local Main = Window:Tab({ Title = "Main", Icon = "home" })

Main:Button({
	Title = "Say hi",
	Callback = function()
		VertoxUI:Notify({ Title = "Hi!", Content = "The button works.", Type = "Success" })
	end,
})

Main:Toggle({
	Title = "Auto Farm",
	Default = false,
	Callback = function(on)
		print("Auto farm:", on)
	end,
})
```

Want to see everything at once? Run the showcase hub:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VertoxUI/main/Example.lua"))()
```

> Demo key for the showcase: `VELTROX-DEMO`

---

## 🔑 Key System

Add `KeySystem` to `CreateWindow`. The key screen opens first. The window is built only after a valid
key. If the user closes the screen, the library shuts down and your script stops there, so nothing
after `CreateWindow` runs without a key.

```lua
local Window = VertoxUI:CreateWindow({
	Title = "My Hub",
	KeySystem = {
		Title = "My Hub",                       -- defaults to the window title
		Subtitle = "Key required to continue",
		Note = "Press Get Key, finish the steps and paste your key.",
		Link = "https://your-key-link",         -- "Get Key" copies this
		Discord = "https://discord.gg/invite",  -- optional "Discord" button
		SaveKey = true,                         -- remember the key (re-checked every run)
		MaxAttempts = 5,                        -- optional: close after 5 wrong keys

		-- pick one or more ways to check the key ↓
		Key = { "KEY-1", "KEY-2" },
	},
})
```

The key is checked in this order, and any match passes: `Validate` → `API` / `Provider` → `Key` → `KeyURL`.

### 1. Fixed keys

```lua
KeySystem = { Key = "MY-SECRET-KEY" }          -- or Key = { "KEY-A", "KEY-B" }
```

### 2. Keys from a file you host (change keys without updating the script)

Put a text file on GitHub or Pastebin with one key per line. Lines starting with `#` are ignored.

```lua
KeySystem = { KeyURL = "https://raw.githubusercontent.com/you/repo/main/keys.txt" }
```

### 3. Work.ink

Create a key system link on Work.ink and use it as the Get Key link. The token the user gets is
checked against Work.ink's API (`https://work.ink/_api/v2/token/isValid/<key>`).

```lua
KeySystem = {
	Provider = "workink",
	Link = "https://work.ink/XXXX/your-link",
	SaveKey = true,
}
```

### 4. LootLabs / Linkvertise (link lockers)

These services lock a link. They do not issue keys you can check. Lock a page that shows the key,
for example your `keys.txt` or a paste, and check the key with `Key` or `KeyURL`:

```lua
KeySystem = {
	Provider = "lootlabs",                      -- label only
	Link = "https://loot-link.com/s?XXXX",      -- your LootLabs link
	KeyURL = "https://raw.githubusercontent.com/you/repo/main/keys.txt",
}
```

Change the key in `keys.txt` from time to time (daily or weekly), so old keys stop working.

### 5. Your own API

`{key}`, `{hwid}`, `{userid}`, `{username}` and `{placeid}` are filled in for you (URL-encoded in the URL).

```lua
KeySystem = {
	API = {
		URL = "https://my-api.com/verify?key={key}&hwid={hwid}",
		Method = "GET",                         -- or "POST"
		Headers = { ["Authorization"] = "Bearer public-token" },
		-- Body = { key = "{key}", hwid = "{hwid}" },  -- POST: tables are sent as JSON
	},
}
```

The response counts as valid when the JSON has `valid`, `success`, `ok`, `authorized` or `isValid`
set to `true`, or `status` set to `"valid"`, `"success"`, `"ok"` or `"active"` (a nested `data` table is
also checked), or the body is just `true` / `valid` / `ok`. A `message` field is shown to the user.
For any other format, write your own check:

```lua
API = {
	URL = "https://my-api.com/check/{key}",
	Check = function(response, json)        -- response.StatusCode, response.Body
		return json and json.state == "active", json and json.reason
	end,
}
```

### 6. Any logic you want

```lua
KeySystem = {
	Validate = function(key)
		local ok = key:sub(1, 4) == "VLT-" and #key == 16
		return ok, ok and "Welcome!" or "Wrong format"
	end,
}
```

### Extras

```lua
local ok, key = VertoxUI:KeySystem({ ... })   -- show the key screen alone; returns true/false
VertoxUI:ClearSavedKey("MyHub")               -- forget the saved key (folder name)
VertoxUI.Keys.GetHWID()                       -- the HWID that is sent as {hwid}
VertoxUI.Keys.Check(opts, "KEY")              -- check a key without UI
```

Options: `OnSuccess(key)`, `OnFail(key, message)`, `Placeholder`, `Logo`, `Icon`, `Folder`. By default
the saved key goes to `<Config.Folder>/key.txt`.

> ⚠️ Anything inside a client script can be read by players. Fixed keys and `keys.txt` keep casual users
> out. For real protection, check keys on a server you control (option 5) and bind them to `{hwid}`.

---

## 🪟 Window, tabs and categories

```lua
local Window = VertoxUI:CreateWindow({
	Title = "My Hub",
	Author = "by me",                       -- small text after the title
	Icon = "zap",                           -- icon name, asset ID or image link
	Logo = "https://.../logo.png",          -- used by the intro and key screen
	Version = "v1.0",                       -- optional badge
	Theme = "Dark",
	Size = UDim2.fromOffset(720, 480),
	ToggleKey = Enum.KeyCode.RightShift,    -- show / hide
	Intro = { Title = "My Hub", Subtitle = "Loading...", Duration = 2 },
	Background = "rbxassetid://...",        -- optional background image
	Profile = { Status = "Premium", StatusColor = "Accent" },  -- false to hide
	Config = { Folder = "MyHub" },
	KeySystem = { ... },                    -- see above
})

-- tabs
local Main = Window:Tab({ Title = "Main", Icon = "home", IconColor = Color3.fromRGB(62, 214, 232) })

-- collapsible sidebar categories
local Combat = Window:Category({ Title = "Combat", Opened = true })
local Aim = Combat:Tab({ Title = "Aimbot", Icon = "crosshair" })

Window:SelectTab(Main)
```

**Window methods:** `SelectTab`, `Open`, `Close`, `Toggle`, `Minimize`, `Maximize`, `SetTitle`, `SetVersion`,
`SetToggleKey`, `SetBackground(src, transparency)`, `SetStatus`, `SetTheme`, `Dialog`, `Notify`, `Destroy`.

---

## 🧩 Elements

All elements work on tabs, sections and groups. Add `Flag = "Name"` to save the value in configs.
Every element also has `Set`, `Get`, `SetTitle`, `SetDesc`, `SetVisible`, `Lock(message)`, `Unlock`
and `Destroy`.

### Button

```lua
Tab:Button({
	Title = "Teleport",
	Desc = "Go to spawn",
	Icon = "map-pin",
	Variant = "Primary",   -- Default | Primary | Highlight | Success | Danger | Warning | Lime
	Callback = function() print("clicked") end,
})
```

### Toggle and checkbox

```lua
local Fly = Tab:Toggle({ Title = "Fly", Default = false, Flag = "Fly", Callback = function(v) end })
Tab:Checkbox({ Title = "Silent", Default = true, Callback = function(v) end })
Fly:Set(true)
```

### Slider

```lua
Tab:Slider({ Title = "WalkSpeed", Min = 16, Max = 200, Default = 16, Step = 1, Suffix = " studs",
	Flag = "Speed", Callback = function(v) LocalPlayer.Character.Humanoid.WalkSpeed = v end })
```

### Dropdown (menus)

```lua
-- single choice
local Weapon = Tab:Dropdown({ Title = "Weapon", Values = { "Sword", "Bow", "Staff" }, Default = "Sword",
	Callback = function(v) print(v) end })

-- multiple choice with search
Tab:Dropdown({ Title = "Targets", Values = { "Players", "NPCs", "Bosses" }, Multi = true, Search = true,
	Default = { "Players" }, Callback = function(list) print(table.concat(list, ", ")) end })

Weapon:Refresh({ "Axe", "Spear" })   -- replace the options
```

### Input

```lua
Tab:Input({ Title = "Player name", Placeholder = "Type a name...", Callback = function(text) end })
Tab:Input({ Title = "Amount", Numeric = true, Default = "10", Callback = function(text) local n = tonumber(text) end })
```

### Keybind

```lua
Tab:Keybind({ Title = "Toggle fly", Default = "F", Mode = "Toggle",  -- Press | Toggle | Hold
	Callback = function(active) end })
```

### Color picker

```lua
Tab:Colorpicker({ Title = "ESP color", Default = "#3ED6E8", Callback = function(color) end })
```

### Text, layout and cards

```lua
Tab:Paragraph({ Title = "Info", Desc = "Some text", Icon = "info", Color = "Success" })
Tab:Banner({ Title = "Welcome", Desc = "Have fun", Image = "https://.../banner.png", Buttons = { ... } })
Tab:StatGrid({ Columns = 3, Stats = { { Title = "Kills", Value = 0, Icon = "sword" } } })

local Sec = Tab:Section({ Title = "Movement", Icon = "move", Opened = true })  -- collapsible box
Sec:Toggle({ Title = "Noclip" })

local Row = Tab:Group()                -- side-by-side elements
Row:Button({ Title = "Left" })
Row:Button({ Title = "Right" })

Tab:Label("Plain text") ; Tab:Divider() ; Tab:Space(12)
```

### Lock an element

```lua
local Btn = Tab:Button({ Title = "VIP only" })
Btn:Lock("Premium required")
Btn:Unlock()
```

---

## 🔔 Notifications and dialogs

```lua
VertoxUI:Notify({
	Title = "Update",
	Content = "A new version is out.",
	Type = "Info",                     -- Info | Success | Warning | Error
	Image = "https://.../logo.png",    -- or Icon = "bell"
	Duration = 6,                      -- 0 = stays until closed
	Buttons = {
		{ Title = "Open", Variant = "Primary", Callback = function() end },
		{ Title = "Later" },
	},
})

VertoxUI:SetNotifyPosition("TopRight")   -- BottomRight | TopRight | BottomLeft | TopLeft

Window:Dialog({
	Title = "Reset settings?",
	Content = "This cannot be undone.",
	Icon = "triangle-alert",
	Buttons = {
		{ Title = "Cancel" },
		{ Title = "Reset", Variant = "Danger", Callback = function() end },
	},
})
```

---

## 🎵 Music player

```lua
local Player = Tab:MusicPlayer({
	Title = "Music",
	Tracks = {
		{ Name = "Track 1", Artist = "Someone", Id = 1837849285 },
		{ Name = "My song", Id = "https://cdn.discordapp.com/attachments/.../song.mp3" },
	},
	Volume = 50,
})
Player:Play() ; Player:Next() ; Player:SetVolume(80) ; Player:LoadId("https://.../song.mp3", "Name")
```

`Id` can be an asset ID, a direct `.mp3` / `.ogg` link, or a workspace file. Discord links expire after
about a day, so use GitHub raw links for tracks that should stay.

---

## 🎨 Themes and backgrounds

Built-in themes: `Dark`, `Midnight`, `Vanta Red`, `Emerald`, `Violet`, `Light`.

```lua
VertoxUI:AddTheme("Mine", {
	Accent = "#3ED6E8", Background = "#0B0E12", Content = "#11161C", Element = "#18202A",
	BackgroundImage = "rbxassetid://123",   -- optional
	BackgroundImageTransparency = 0.5,
})
VertoxUI:SetTheme("Mine")
Window:SetBackground("https://.../wallpaper.png", 0.4)  -- or nil to remove
```

Theme keys: `Accent, AccentText, Background, Topbar, Sidebar, Content, Element, ElementHover, Section,
Stroke, Text, SubText, Placeholder, Toggle, Knob, Icon, Success, Warning, Danger, Highlight, Overlay,
Notification`. Keys you leave out are taken from `Dark`.

---

## 💾 Configs

```lua
local CM = Window.ConfigManager
CM:Save("main") ; CM:Load("main") ; CM:Delete("main") ; CM:List()
CM:SetAutoLoad("main") ; CM:AutoLoad()   -- call AutoLoad after all flagged elements exist
```

Configs are JSON files in `<Folder>/configs`. Without file functions they are kept in memory.

---

## 🖼 Images, audio and GIFs

Wherever an image or sound is accepted, you can use:

| Source | Example |
| --- | --- |
| Roblox asset ID | `1234567`, `"rbxassetid://1234567"` |
| Icon name (icons only) | `"home"`, `"lucide:settings"`, `"solar:music"` |
| Web or Discord link | `"https://raw.githubusercontent.com/you/repo/main/logo.png"` |
| Workspace file | `"MyHub/logo.png"`, `"MyHub/song.mp3"` |

Links are downloaded once and cached in `VertoxUI/assets`. This needs `writefile` and `getcustomasset`.
Roblox cannot play GIFs. Convert one with `python tools/gif2sheet.py my.gif`, then pass the printed
table as `Animation` to a Banner.

---

## 🇹🇷 Türkçe hızlı rehber

1. Kütüphaneyi yükle: `local VertoxUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VertoxUI/main/dist/main.lua"))()`
2. Pencere aç: `local Window = VertoxUI:CreateWindow({ Title = "Hub'ım", Icon = "zap" })`
3. Sekme ekle: `local Main = Window:Tab({ Title = "Ana Sayfa", Icon = "home" })`
4. Buton: `Main:Button({ Title = "Tıkla", Callback = function() print("oldu") end })`
5. Aç/kapa: `Main:Toggle({ Title = "Auto Farm", Callback = function(acik) end })`
6. Menü (seçim listesi): `Main:Dropdown({ Title = "Silah", Values = { "Kılıç", "Yay" }, Callback = function(v) end })`
7. Key girişi: `CreateWindow`'a `KeySystem = { Key = "ANAHTAR", Link = "key linkin" }` ekle.
   - Work.ink için `Provider = "workink"` yaz.
   - LootLabs için linkini `Link`'e koy, anahtarları `KeyURL` dosyasında tut.
   - Kendi sitenin API'si için `API = { URL = "https://site.com/check?key={key}" }` kullan.
8. Bildirim: `VertoxUI:Notify({ Title = "Merhaba", Content = "Yüklendi", Type = "Success" })`

Pencere varsayılan olarak **RightShift** ile gizlenip açılır.

---

## 🛠 Building from source

```
npm install
node build.js          # bundles src/ into dist/main.lua and syntax-checks it
node build.js --check  # check only
```

```
src/
  init.lua            library entry
  Core/               Util, Theme, Icons, Assets, Config, Notify, KeySystem
  Window/Window.lua   window, sidebar, intro, dialogs
  Elements/           every element
assets/               Veltrox brand images
tools/gif2sheet.py    GIF → spritesheet converter
```
