<div align="center">

<img src="assets/veltrox-banner.gif" alt="VeltroxUI" width="100%">

# VeltroxUI

### A modern, fast and themeable UI library for Roblox script hubs

Key system built in · player settings page in one line · search that jumps to the setting · 11 languages<br>
25+ elements · screen buttons for phones · sounds · GIFs anywhere · holiday decorations all year

<a href="https://github.com/haktocan/VeltroxUI/releases/latest"><img src="https://img.shields.io/github/v/release/haktocan/VeltroxUI?style=for-the-badge&color=3ED6E8&label=version" alt="latest version"></a>
<img src="https://img.shields.io/badge/Luau-Roblox-00A2FF?style=for-the-badge&logo=roblox&logoColor=white" alt="Luau">
<img src="https://img.shields.io/badge/PC%20%C2%B7%20Mobile%20%C2%B7%20Tablet-ready-8B5CF6?style=for-the-badge" alt="PC, mobile and tablet">
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-34D399?style=for-the-badge" alt="MIT license"></a>
<a href="https://github.com/haktocan/VeltroxUI/stargazers"><img src="https://img.shields.io/github/stars/haktocan/VeltroxUI?style=for-the-badge&color=F5A623" alt="stars"></a>

[**Quick start**](#-quick-start) · [**Elements**](#-elements) · [**Key System**](#-key-system) · [**Settings page**](#-settings-page-one-line) · [**FAQ**](#-faq) · [**Releases**](https://github.com/haktocan/VeltroxUI/releases) · [**Changelog**](CHANGELOG.md)

</div>

```lua
local VeltroxUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VeltroxUI/main/dist/main.min.lua"))()
```

---

## 🚀 New in 1.8

<p align="center"><img src="assets/screenshots/search.gif" alt="Typing in the search box lists settings from every tab, and a click jumps to the one picked" width="760"></p>
<p align="center"><b>🔍 Search finds the setting itself, in any tab, section or sub-tab, and jumps to it</b></p>

<table>
  <tr>
    <td width="50%"><img src="assets/screenshots/compact.png" alt="Compact sidebar with a screen button and a live label"><p align="center"><b>Compact sidebar, screen buttons for phones and live labels</b></p></td>
    <td width="50%"><img src="assets/screenshots/layout.png" alt="Two columns and a Tabbox"><p align="center"><b>Columns and a Tabbox (a card with its own tabs)</b></p></td>
  </tr>
  <tr>
    <td width="50%"><img src="assets/screenshots/colorpicker.png" alt="Colour picker with a transparency slider"><p align="center"><b>See-through colours, saved in configs</b></p></td>
    <td width="50%"><img src="assets/screenshots/confirm.png" alt="Are you sure dialog with a countdown"><p align="center"><b>Buttons that ask first and make you wait</b></p></td>
  </tr>
  <tr>
    <td width="50%"><img src="assets/screenshots/table-preview.png" alt="Table and a 3D preview"><p align="center"><b>Tables and a 3D preview you can turn and zoom</b></p></td>
    <td width="50%">

**Also in 1.8**

- 🌍 11 languages, picked from the player's Roblox language
- 🐣 Easter, 🏮 Lunar New Year and 🌙 both Eids, with their own art
- 🖱 The mouse is free while the menu is open, even in first person
- 🧲 The window snaps to screen edges; the sidebar resizes
- ✋ `Hold` buttons, `Ghost` and `Outline` styles, `Video`
- ⚡ A small build (`main.min.lua`), about 20% smaller

[Release notes](https://github.com/haktocan/VeltroxUI/releases/tag/v1.8.0) · [Changelog](CHANGELOG.md)

</td>
  </tr>
</table>

---

## ✨ Screenshots

<table>
  <tr>
    <td colspan="2"><img src="assets/screenshots/christmas.png" alt="Christmas decorations"><p align="center"><b>🎄 Christmas: glowing string lights, a Santa hat, holly and snow on every screen</b></p></td>
  </tr>
  <tr>
    <td width="50%"><img src="assets/screenshots/home.png" alt="Home tab"><p align="center"><b>Banner, stat cards and sections</b></p></td>
    <td width="50%"><img src="assets/screenshots/hub-tools.png" alt="Hub tools"><p align="center"><b>A key on any toggle and the keybind list</b></p></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/settings.png" alt="Settings page"><p align="center"><b>Player settings page in one line</b></p></td>
    <td><img src="assets/screenshots/themes.png" alt="Themes"><p align="center"><b>Themes, live fonts and custom accents</b></p></td>
  </tr>
</table>

<details>
<summary><b>More screenshots</b> (key system, loading screen, sounds, music, holidays)</summary>
<br>

<table>
  <tr>
    <td width="50%"><img src="assets/screenshots/key-system.png" alt="Key system"><p align="center"><b>Key system</b></p></td>
    <td width="50%"><img src="assets/screenshots/loading.png" alt="Loading screen"><p align="center"><b>Loading screen</b></p></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/extras.png" alt="Extras"><p align="center"><b>Code blocks, GIFs, progress bars</b></p></td>
    <td><img src="assets/screenshots/sounds.png" alt="Sounds"><p align="center"><b>Notification and click sounds</b></p></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/music.png" alt="Music player"><p align="center"><b>Music player</b></p></td>
    <td><img src="assets/screenshots/halloween.png" alt="Halloween decorations"><p align="center"><b>🎃 Halloween: a pumpkin, a web, falling leaves and bats</b></p></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/new-year.png" alt="New Year decorations"><p align="center"><b>🎆 New Year: fireworks and a countdown to midnight</b></p></td>
    <td><img src="assets/screenshots/holiday-swing.gif" alt="Lights swinging while the window is dragged"><p align="center"><b>Drag the window and the lights swing</b></p></td>
  </tr>
</table>

</details>

---

## 💎 Why VeltroxUI

| | |
| --- | --- |
| 🎛 **Player settings in one line** | `Window:SettingsTab()` adds theme, accent color, font, scale, transparency, animations, sounds, notifications, background and configs. Every choice is saved per player. |
| 🔑 **Key system built in** | Fixed keys, a hosted key list, Work.ink, LootLabs / Linkvertise, or your own API with HWID. One option in `CreateWindow`. |
| 🎞 **Real GIF support** | GIFs are decoded in Luau and play anywhere an image goes: window background, banners, images, icons, notifications. Discord GIF links work too. |
| 📱 **Responsive** | The window scales to fit any screen, re-fits on rotation, snaps to edges, and has a draggable open button. The sidebar folds to icons or resizes. Sliders, tooltips and screen buttons are touch-friendly, and the mouse is freed in first-person games. |
| 🧩 **25+ elements** | Buttons (with confirm and hold), toggles, sliders, dropdowns, inputs, keybinds, color pickers with transparency, tables, 3D previews, videos, code blocks, images, progress bars, Discord cards, stat grids, music player, columns and sub-tabs. |
| 🔍 **Search that jumps** | The search lists matching settings from every tab; one click opens the tab, section or sub-tab and scrolls to it. |
| 🧰 **Hub tools** | Options that show only when needed, a key on any toggle, screen buttons for phones, an on-screen keybind list and labels, player and team lists that update themselves, and cleanup when the script unloads. |
| 🌍 **11 languages** | The library's own text follows the player's Roblox language (English, Türkçe, Español, Português, Français, Deutsch, Русский, Italiano, Polski, Bahasa Indonesia, Tiếng Việt), and your hub's text can too with `AddTranslations`. |
| 🎄 **Holiday decorations** | Christmas lights and snow, New Year fireworks with a countdown to midnight, Halloween pumpkins and bats, Valentine's hearts, Easter eggs, Lunar New Year lanterns, and a crescent and lantern for Ramazan and Kurban Bayramı. Picked by the date, no code needed. |
| 🎨 **Themes** | 13 built-in themes (including Christmas, Halloween, Valentine, Spring, Lunar and Eid), custom themes made in the theme builder (`docs/index.html`), theme background images, live switching. |
| 🔔 **Rich notifications** | Sounds per type, images, buttons, click callbacks, hover-to-pause, 4 screen positions, and dialogs. |
| 🔊 **Sounds** | 10 built-in sounds made for VeltroxUI, or any asset ID, link or file. Notification, click, toggle and tab sounds, with volume. |
| 🔤 **Fonts and feel** | 13 fonts that switch live, window transparency, animation speed (or none). |
| 💾 **Configs** | Add `Flag = "Name"` and the value is saved, loaded and auto-loaded. |
| ⚡ **Small and fast** | A small build (`dist/main.min.lua`, about 20% smaller) for faster loading, and Roblox's own soft shadows where the client has them. |
| 🛡 **Safe to re-run** | Executing the script again cleanly replaces the old copy, and `OnUnload` / `Loop` / `Connect` stop your own code with it. No duplicate GUIs, loops or listeners. |

---

## Contents

- [Quick start](#-quick-start)
- [Key System](#-key-system)
- [Window, tabs and categories](#-window-tabs-and-categories) (search, compact sidebar, screen buttons)
- [Settings page (one line)](#-settings-page-one-line)
- [Elements (buttons, toggles, menus…)](#-elements)
- [Hub tools (show when, keys, player lists, cleanup)](#-hub-tools)
- [Notifications and dialogs](#-notifications-and-dialogs)
- [Sounds](#-sounds)
- [Music player](#-music-player)
- [Themes, fonts and backgrounds](#-themes-fonts-and-backgrounds)
- [Languages](#-languages)
- [Holiday decorations](#-holiday-decorations)
- [Configs](#-configs)
- [GIFs, images and audio](#-gifs-images-and-audio)
- [PC, mobile and tablet](#-pc-mobile-and-tablet)
- [Executor support](#-executor-support)
- [Türkçe hızlı rehber](#-türkçe-hızlı-rehber)
- [FAQ](#-faq)
- [Building from source](#-building-from-source)
- [Contributing](#-contributing)

---

## 🚀 Quick start

```lua
local VeltroxUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VeltroxUI/main/dist/main.min.lua"))()

local Window = VeltroxUI:CreateWindow({
	Title = "My Hub",
	Icon = "zap",
	Theme = "Dark",
	ToggleKey = Enum.KeyCode.RightShift,
})

local Main = Window:Tab({ Title = "Main", Icon = "home" })

Main:Button({
	Title = "Say hi",
	Callback = function()
		VeltroxUI:Notify({ Title = "Hi!", Content = "The button works.", Type = "Success" })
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
loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VeltroxUI/main/Example.lua"))()
```

> Demo key for the showcase: `VELTROX-DEMO`

Every element and hub tool in it works, so you can try them before you use them:

- **Elements:** every button variant, confirm and hold buttons, toggles with keys, `ShowWhen`, sliders,
  inputs, keybinds, dropdowns (player and team lists too), colour pickers, columns, a Tabbox, a table you
  can sort and edit, progress bars, a 3D preview, code blocks, GIFs, a Discord card, music and video
- **Hub tools:** notifications, dialogs and sounds, screen labels and buttons, holidays with a fireworks
  show, and languages (pick Türkçe in Settings and the hub's own tab names change too)
- **Game › Player:** walk speed, jump power, infinite jump, fly, noclip, field of view, teleport to and
  spectate a player. Unloading the script puts all of it back
- **Home › Jump to a feature:** buttons that open the page, section or sub-tab of a feature and mark it

[`Example.lua`](Example.lua) is short and commented: copy any part of it into your own hub.

`dist/main.min.lua` is the small build: the same code with comments and spaces taken out, so it
downloads faster. `dist/main.lua` is the readable one, for reading or debugging. Both work the same.

---

## 🔑 Key System

Add `KeySystem` to `CreateWindow`. The key screen opens first. The window is built only after a valid
key. If the user closes the screen, the library shuts down and your script stops there, so nothing
after `CreateWindow` runs without a key.

```lua
local Window = VeltroxUI:CreateWindow({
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
local ok, key = VeltroxUI:KeySystem({ ... })   -- show the key screen alone; returns true/false
VeltroxUI:ClearSavedKey("MyHub")               -- forget the saved key (folder name)
VeltroxUI.Keys.GetHWID()                       -- the HWID that is sent as {hwid}
VeltroxUI.Keys.Check(opts, "KEY")              -- check a key without UI
```

Options: `OnSuccess(key)`, `OnFail(key, message)`, `Placeholder`, `Logo`, `Icon`, `Folder`. By default
the saved key goes to `<Config.Folder>/key.txt`.

> ⚠️ Anything inside a client script can be read by players. Fixed keys and `keys.txt` keep casual users
> out. For real protection, check keys on a server you control (option 5) and bind them to `{hwid}`.

---

## 🪟 Window, tabs and categories

```lua
local Window = VeltroxUI:CreateWindow({
	Title = "My Hub",
	Author = "by me",                       -- small text after the title
	Icon = "zap",                           -- icon name, asset ID, image or GIF link
	Logo = "https://.../logo.png",          -- used by the loading screen and key screen
	Version = "v1.0",                       -- optional badge
	Theme = "Dark",
	Size = UDim2.fromOffset(720, 480),      -- shrinks automatically on small screens
	Scale = 1,                              -- extra size multiplier (0.5 - 1.5)
	Transparency = 0,                       -- 0 = solid, up to 0.9 = see-through
	Font = "Builder Sans",                  -- see VeltroxUI:GetFonts()
	AnimationSpeed = 1,                     -- 0 = no animations, 2 = twice as fast
	Sounds = { Volume = 0.5, UI = false },  -- see Sounds below; false = silent
	ToggleKey = Enum.KeyCode.RightShift,    -- show / hide
	UnlockMouse = true,                     -- free a first-person / shift-lock mouse while open
	SidebarWidth = 214,                     -- 150 - 340; players can drag the edge too
	Compact = false,                        -- start with the sidebar folded to icons
	Snapping = true,                        -- let go near a screen edge or the middle: it lines up
	GlobalSearch = true,                    -- search lists matching settings from every tab
	Background = "https://.../bg.gif",      -- optional background (image or GIF)
	Profile = { Status = "Premium", StatusColor = "Accent", Anonymous = false },  -- false to hide
	Config = { Folder = "MyHub" },
	KeySystem = { ... },                    -- see above

	-- loading screen shown after the key (false or leave out to skip it)
	Intro = {
		Title = "My Hub",
		Steps = { "Connecting", "Loading assets", "Applying theme", "Ready" },
		Duration = 2.4,                     -- seconds
		Blur = true,                        -- blurs the game behind it
		Image = "https://.../logo.png",     -- defaults to Logo
	},
})

-- tabs
local Main = Window:Tab({ Title = "Main", Icon = "home", IconColor = Color3.fromRGB(62, 214, 232) })

-- collapsible sidebar categories
local Combat = Window:Category({ Title = "Combat", Opened = true })
local Aim = Combat:Tab({ Title = "Aimbot", Icon = "crosshair" })

Window:SelectTab(Main)
```

**Window methods:** `SelectTab`, `Open`, `Close`, `Toggle`, `Minimize`, `Maximize`, `SetTitle`, `SetVersion`,
`SetToggleKey`, `SetScale(multiplier)`, `SetTransparency(value)`, `SetBackground(src, transparency)`,
`SetBackgroundTransparency(value)`, `SetStatus`, `SetTheme`, `SettingsTab`, `Watermark`, `KeybindList`, `Dialog`, `Notify`,
`SetCompact(bool)`, `IsCompact`, `SetSidebarWidth(px)`, `SetSnapping(bool)`, `SetUnlockMouse(bool)`, `Search(text)`,
`Reveal(element or flag)`, `ScreenButton`, `ScreenLabel`, `Destroy`.

### Sidebar, search and the mouse

- **Search finds the setting itself.** Typing in the search box lists every matching setting from every tab
  (with where it lives: *Main › Player › Visuals*). Click one, or press Enter for the first, and the window
  opens its tab, opens the section or sub-tab it is in, scrolls to it and marks it. `Window:Reveal("Flag")`
  does the same from code.
- **Compact sidebar.** The button at the top right folds the sidebar to icons (names show on hover);
  players can also drag the line between the sidebar and the page to make it wider or narrower, and
  dragged far enough it folds. Both are remembered.
- **Snapping.** Let go of the window near a screen edge and it lines up with it; near the middle, it centres.
- **The mouse is free while the window is open**, also in first-person games and with shift lock. Holding
  the right mouse button to turn the camera still works.

### Screen buttons and labels

Things that stay on screen while the window is closed. Players drag them anywhere; the spot is remembered.

```lua
-- a button for a toggle: tap it to switch the toggle, it lights up while on (phones have no keys)
Tab:Toggle({ Title = "Fly", Keybind = "F", ScreenButton = true })   -- true: on phones and tablets, "Always": everywhere
Tab:Button({ Title = "Rejoin", ScreenButton = "Always", Callback = function() end })

local Btn = Window:ScreenButton({ Title = "Heal", Icon = "heart", Callback = function() end })
local Info = Window:ScreenLabel({ Text = "{fps} fps | {ping} ms", Icon = "activity" })   -- also {time} {players}
Info:SetText(function() return "Coins: " .. coins end)   -- a function is asked every Interval (0.5 s)
```

On phones, a toggle with a `Keybind` (or `ScreenButton`) shows a **pin** where PC players see the key;
tapping it puts the toggle's button on the screen, or takes it away.

### Watermark

A small draggable bar with your hub name, FPS, ping and time.

```lua
local Mark = Window:Watermark({
	Text = "My Hub",
	Icon = "zap",                 -- defaults to the window icon
	FPS = true, Ping = true, Time = true,
	Position = "TopLeft",         -- or "TopRight"
})
Mark:SetText("My Hub | Premium") ; Mark:SetVisible(false) ; Mark:Destroy()
```

---

## 🎛 Settings page (one line)

Give the people using your hub their own settings page. One call builds it:

```lua
local Settings = Window:SettingsTab()
```

| Section | What players can change |
| --- | --- |
| Appearance | Theme, accent color (builds a `Custom` theme), font |
| Holiday | Season (Auto, Christmas, New Year, Halloween, Valentine's Day, Easter, Lunar New Year, Eid al-Fitr, Eid al-Adha), decorations on/off, snowfall (off / in front / behind / whole screen), light effect |
| Interface | Language, UI scale, window transparency, animations (Off / Slow / Normal / Fast), toggle key, watermark, keybind list |
| Sounds | Sounds on/off, volume, notification sound, click sounds |
| Notifications | Position, preview buttons |
| Background | Image or GIF link, transparency |
| Configs | Save, load, delete, auto load |

Everything a player changes is saved to `<Config.Folder>/interface.json` and comes back the next time
they run your script. A **Reset settings** button at the bottom returns to the defaults you set in
`CreateWindow`, and **Unload script** closes the menu and stops your script (it asks first; your
`OnUnload` functions run). `Unload = false` leaves that button out.

```lua
local Settings = Window:SettingsTab({
	Title = "Settings", Icon = "settings",
	Category = MyCategory,                    -- optional: put it inside a sidebar category
	Watermark = { Text = "My Hub" },          -- options for the watermark switch
	Save = true,                              -- false = don't remember choices
	Background = false, Configs = false,      -- hide sections you don't want
})
Settings:Button({ Title = "Destroy UI", Callback = function() VeltroxUI:Destroy() end })  -- it is a normal tab
```

---

## 🧩 Elements

All elements work on tabs, sections and groups. Add `Flag = "Name"` to save the value in configs and
`Tooltip = "text"` to show a hint on hover (long press on mobile).
Every element also has `Set`, `Get`, `SetTitle`, `SetDesc`, `SetVisible`, `SetTooltip`, `Lock(message)`,
`Unlock` and `Destroy`.

### Button

```lua
Tab:Button({
	Title = "Teleport",
	Desc = "Go to spawn",
	Icon = "map-pin",
	Variant = "Primary",   -- Default | Primary | Highlight | Success | Danger | Warning | Lime | Ghost | Outline
	Tooltip = "Teleports you to the spawn point",
	Callback = function() print("clicked") end,
})

-- asks "Are you sure?" first; the confirm button can be pressed after Wait seconds
Tab:Button({ Title = "Reset stats", Variant = "Danger", Confirm = { Content = "This clears everything.", Wait = 3 } })
-- press and hold it 1.5 seconds to run it (a bar fills while held; good for phones)
Tab:Button({ Title = "Rejoin", Hold = 1.5, Callback = function() end })
```

### Toggle and checkbox

```lua
local Fly = Tab:Toggle({ Title = "Fly", Default = false, Flag = "Fly", Callback = function(v) end })
Tab:Checkbox({ Title = "Silent", Default = true, Callback = function(v) end })
Fly:Set(true)

-- a key that switches it without opening the menu (see Hub tools)
Tab:Toggle({ Title = "Noclip", Keybind = "N", Flag = "Noclip", Callback = function(v) end })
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
Weapon:Set("Axe", true)              -- select without firing the callback

-- the players in the server, kept up to date (see Hub tools)
local Target = Tab:Dropdown({ Title = "Player", Values = "Players" })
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

-- with a see-through slider (0 = solid, 1 = clear); configs keep both
local Glow = Tab:Colorpicker({ Title = "Glow", Default = "#FF5A5A", Transparency = 0.3,
	Callback = function(color, transparency) end })
Glow:SetTransparency(0.5) ; Glow:GetTransparency() ; Glow:Set("#00FF0080")   -- 8 digits: the last two are the transparency
```

### Table

```lua
local Players = Tab:Table({
	Title = "Players",
	Columns = { "Name", "Level", { Title = "Team", Width = 0.25 } },
	Rows = { { "Alex", 12, "Red" }, { Name = "Sam", Level = 40, Team = "Blue" } },
	MaxRows = 8,                         -- more rows scroll
	Sortable = true,                     -- click a column title to sort
	Callback = function(row, index) end, -- a row was clicked
})
Players:AddRow({ "Kai", 7, "Red" }) ; Players:RemoveRow(1) ; Players:SetRows({ ... }) ; Players:Sort("Level", true)
```

### 3D preview

```lua
local Preview = Tab:Viewport({
	Title = "Your avatar",
	Object = "Character",      -- or any Model / part (a copy is shown)
	Height = 220,
	AutoRotate = 20,           -- degrees a second, false = still
	Interactive = true,        -- drag to turn, mouse wheel to zoom
})
Preview:SetObject(workspace.Pets.Dragon) ; Preview:Rotate(45, 0) ; Preview:Zoom(0.8) ; Preview:Focus()
```

### Video

```lua
local Clip = Tab:Video({ Title = "Trailer", Video = "rbxassetid://123456", Height = 200, Looped = true, Volume = 0.5 })
Clip:Pause() ; Clip:Play() ; Clip:SetVideo(654321)
```

Roblox plays only videos uploaded to Roblox.

### Code block

Luau syntax highlighting, scrolling and a copy button.

```lua
local Snippet = Tab:Code({
	Title = "Loader",
	Code = [[print("Hello from VeltroxUI")]],
	MaxHeight = 220,
})
Snippet:SetCode("print('updated')")
```

### Image

Any image source works here, GIF links included.

```lua
local Pic = Tab:Image({
	Title = "Preview", Desc = "Animated",
	Image = "https://raw.githubusercontent.com/you/repo/main/preview.gif",
	Height = 160, ScaleType = "Crop",          -- Crop | Fit | Stretch
	Callback = function() print("clicked") end,
})
Pic:SetImage("rbxassetid://1234567") ; Pic:SetHeight(200)
```

### Progress bar

```lua
local Quest = Tab:Progress({ Title = "Daily quest", Icon = "target", Value = 35, Min = 0, Max = 100,
	Suffix = "%", Color = "Accent" })
Quest:Set(80) ; Quest:SetColor("Success")
```

### Discord invite card

Shows the server's name, icon (animated icons too), online and member counts, and a Join button that
copies the invite.

```lua
Tab:Discord({ Invite = "discord.gg/your-invite" })
```

### Text, layout and cards

```lua
Tab:Paragraph({ Title = "Info", Desc = "Some text", Icon = "info", Color = "Success" })
Tab:Banner({ Title = "Welcome", Desc = "Have fun", Image = "https://.../banner.png", Buttons = { ... } })
local Stats = Tab:StatGrid({ Columns = 3, Stats = { { Title = "Kills", Value = 0, Icon = "sword" } } })
Stats:Set("Kills", 12)

local Sec = Tab:Section({ Title = "Movement", Icon = "move", Opened = true })  -- collapsible box
Sec:Toggle({ Title = "Noclip" })

local Row = Tab:Group()                -- side-by-side elements
Row:Button({ Title = "Left" })
Row:Button({ Title = "Right" })

local Left, Right = Tab:Columns()      -- two columns (or Columns(3)); they stack when narrower than MinWidth (200)
Left:Toggle({ Title = "Aimbot" })
Right:Slider({ Title = "FOV", Min = 30, Max = 120, Default = 70 })

local Box = Tab:Tabbox({ Title = "Player" })   -- a card with its own small tabs
local Combat = Box:Tab({ Title = "Combat", Icon = "swords" })
local Visuals = Box:Tab({ Title = "Visuals", Icon = "eye" })
Combat:Toggle({ Title = "Auto parry" })
Visuals:Toggle({ Title = "Box ESP" })

Tab:Label("Plain text") ; Tab:Divider() ; Tab:Space(12)
```

### Lock an element

```lua
local Btn = Tab:Button({ Title = "VIP only" })
Btn:Lock("Premium required")
Btn:Unlock()
```

---

## 🧰 Hub tools

Things almost every hub needs, built in.

### Show options only when they matter

`ShowWhen` hides an element (or a whole section) until a condition is met, so big hubs stay tidy:

```lua
local Fly = Tab:Toggle({ Title = "Fly", Flag = "Fly" })
local FlySpeed = Tab:Slider({ Title = "Fly speed", Min = 1, Max = 200, ShowWhen = Fly })  -- while Fly is on

local Mode = Tab:Dropdown({ Title = "Mode", Values = { "Walk", "Teleport", "Spectate" } })
Tab:Button({ Title = "Teleport now", ShowWhen = { Mode, "Teleport" } })             -- while Mode is "Teleport"
Tab:Dropdown({ Title = "Player", Values = "Players", ShowWhen = { Mode, { "Teleport", "Spectate" } } })

local Extras = Tab:Section({ Title = "Fly extras", ShowWhen = "Fly" })              -- by flag name
Tab:Label({ Title = "Fast!", ShowWhen = function() return FlySpeed:Get() > 100 end })  -- any test
```

`{ Toggle, false }` shows it while the toggle is off; `{ Slider, function(v) return v > 50 end }`
tests the value. Conditions are checked again whenever any element changes. `Element:ShowWhen(cond)`
sets one later, `Element:ShowWhen(nil)` removes it.

### A key on any toggle

```lua
Tab:Toggle({ Title = "Fly", Keybind = "F", Flag = "Fly", Callback = function(on) end })
Tab:Toggle({ Title = "Sprint", Keybind = "LeftShift", KeybindMode = "Hold" })  -- on only while held
Tab:Toggle({ Title = "Noclip", Keybind = true })                                 -- the player picks the key
```

The key shows in a small pill next to the switch. Players click it and press a key to change it
(Esc or Backspace clears it), and configs save it with the toggle (as `"Fly/Key"`). On touch
screens the pill is hidden. `Toggle:SetKeybind("G")`, `Toggle:GetKeybind()`, `KeybindChanged = function(key) end`.

### Keybind list

A small panel on screen with every bound key and whether it is on. Players can drag it anywhere and
switch it in the settings page:

```lua
VeltroxUI:CreateWindow({ ..., KeybindList = true })
-- or
local List = Window:KeybindList({ Title = "Keybinds", Position = UDim2.new(0, 12, 0.36, 0) })
Window:KeybindList(false)   -- remove it
```

Toggles with a `Keybind` and `Keybind` elements are listed (`KeyList = false` leaves one out).
The spot a player drags it to (like the open button and the watermark) is remembered for the next
run. On phones and tablets there is no keyboard, so the list stays hidden unless you pass `Mobile = true`.

### Player and team lists

```lua
local Target = Tab:Dropdown({ Title = "Player", Values = "Players", Callback = function(name) end })
Target:GetPlayer()   -- the Player (nil if they left)

Tab:Dropdown({ Title = "Players", Values = "Players", Multi = true, IncludeSelf = true })
local Team = Tab:Dropdown({ Title = "Team", Values = "Teams" })
Team:GetTeam()
```

The list follows players joining and leaving, with their avatar, display name and user name, and a
search box in bigger servers. The value is the user name; someone who leaves drops out of the
selection and the callback runs. You are left out unless `IncludeSelf = true`.

### Cleanup when the script unloads

The library unloads when the script runs again, when a player presses **Unload script** on the
settings page, or on `VeltroxUI:Unload()`. Hand it your own loops and connections and they stop too,
so nothing runs twice after a re-run:

```lua
VeltroxUI:OnUnload(function()
	Humanoid.WalkSpeed = 16   -- put things back
end)
VeltroxUI:Connect(RunService.Heartbeat, function() ... end)   -- disconnected on unload
VeltroxUI:Loop(0.5, function() ... end)                       -- every 0.5 s until unload
VeltroxUI:Spawn(function() ... end)                           -- a thread that is stopped on unload
if VeltroxUI.Unloaded then return end                         -- for loops of your own
```

---

## 🔔 Notifications and dialogs

```lua
VeltroxUI:Notify({
	Title = "Update",
	Content = "A new version is out.",
	Type = "Info",                     -- Info | Success | Warning | Error
	Image = "https://.../logo.gif",    -- or Icon = "bell"
	Duration = 6,                      -- 0 = stays until closed
	Buttons = {
		{ Title = "Open", Variant = "Primary", Callback = function() end },
		{ Title = "Later" },
	},
})

VeltroxUI:SetNotifyPosition("TopRight")   -- BottomRight | TopRight | BottomLeft | TopLeft

Window:Dialog({
	Title = "Reset settings?",
	Content = "This cannot be undone.",
	Icon = "triangle-alert",
	OutsideClick = true,               -- a click beside it closes it
	Buttons = {
		{ Title = "Cancel" },          -- Variant: Primary | Danger | Success | Warning | Ghost | Outline
		{ Title = "Reset", Variant = "Danger", Wait = 3, Callback = function() end },  -- can be pressed after 3 s
	},
})
```

Notifications sent while the loading screen is running wait until it is done.

---

## 🔊 Sounds

Every notification type has its own sound by default. A sound can be a **preset name**, a Roblox asset ID,
a link (`.mp3` / `.ogg`, Discord too) or a workspace file.

Presets: `Pop`, `Chime`, `Ding`, `Bubble`, `Soft`, `Success`, `Warning`, `Error`, `Click`, `Toggle`, `Tick`, `None`.
They were made for VeltroxUI with `tools/make_sounds.py`.

```lua
VeltroxUI:SetNotifySound("Chime")             -- one sound for every notification
VeltroxUI:SetNotifySound("Error", "Ding")     -- one type only: Info | Success | Warning | Error
VeltroxUI:SetNotifySound(false)               -- notification sounds off (true = on again)
VeltroxUI:SetSoundVolume(0.4)                 -- master volume, 0 - 1

VeltroxUI:Notify({ Title = "Hi", Sound = "Bubble" })   -- this notification only; Sound = false = silent

VeltroxUI:SetUISounds(true)                   -- click / toggle / tab sounds (off by default)
VeltroxUI:SetUISounds({ Click = "Pop", Toggle = "Bubble", Tab = "Click", Volume = 0.6 })

Tab:Button({ Title = "Claim", Sound = "Success", Callback = function() end })  -- per element
VeltroxUI:PlaySound("Ding")                   -- play any sound yourself
```

Or set everything at once in `CreateWindow`:

```lua
Sounds = {
	Volume = 0.5,
	Notify = { Info = "Pop", Success = "Chime", Warning = "Warning", Error = "Error" },
	UI = { Click = "Click", Toggle = "Toggle" },   -- or UI = true / false
},
```

> The presets are downloaded from this repo once and cached. Executors without `getcustomasset` play
> `Tick`, a sound that ships with Roblox, instead.

---

## 🎵 Music player

```lua
local Player = Tab:MusicPlayer({
	Title = "Music",
	Tracks = {
		{ Name = "Track 1", Artist = "Someone", Id = 1837849285 },
		{ Name = "My song", Id = "https://raw.githubusercontent.com/you/repo/main/song.mp3" },
	},
	Volume = 50,
})
Player:Play() ; Player:Next() ; Player:SetVolume(80) ; Player:LoadId("https://.../song.mp3", "Name")
```

`Id` can be an asset ID, a direct `.mp3` / `.ogg` link, or a workspace file. Discord links expire after
about a day, so use GitHub raw links for tracks that should stay.

---

## 🎨 Themes, fonts and backgrounds

Built-in themes: `Dark`, `Midnight`, `Vanta Red`, `Emerald`, `Violet`, `Christmas`, `Frost`, `Halloween`, `Valentine`,
`Spring`, `Lunar`, `Eid`, `Light`.

> 🎨 **Theme builder:** download the repo (**Code → Download ZIP**) and open `docs/index.html` in your
> browser. Pick colours (or make a whole palette from one), see a live preview and copy the `AddTheme` code.

```lua
VeltroxUI:AddTheme("Mine", {
	Accent = "#3ED6E8", Background = "#0B0E12", Content = "#11161C", Element = "#18202A",
	BackgroundImage = "rbxassetid://123",   -- optional, GIF links work too
	BackgroundImageTransparency = 0.5,
})
VeltroxUI:SetTheme("Mine")
VeltroxUI:OnThemeChanged(function(name) print("theme is now", name) end)

Window:SetBackground("https://.../wallpaper.gif", 0.4)  -- or nil to remove
Window:SetBackgroundTransparency(0.6)                   -- change it without reloading the image

VeltroxUI:SetFont("Montserrat")       -- live; text already on screen changes too
VeltroxUI:GetFonts()                  -- Builder Sans, Montserrat, Nunito, Roboto, Ubuntu, Source Sans Pro,
                                      -- Titillium Web, Josefin Sans, Oswald, Fredoka One, Michroma, Jura, Press Start 2P
Window:SetTransparency(0.3)           -- see the game through the window
VeltroxUI:SetAnimationSpeed(0)        -- 0 = no animations, 0.5 = slow, 2 = fast
```

Theme keys: `Accent, AccentText, Background, Topbar, Sidebar, Content, Element, ElementHover, Section,
Stroke, Text, SubText, Placeholder, Toggle, Knob, Icon, Success, Warning, Danger, Highlight, Overlay,
Shadow, Notification`. Keys you leave out are taken from `Dark`.

---

## 🌍 Languages

The library's own text (the settings page, key screen, dialogs, notices, the keybind list, empty
dropdowns, the New Year countdown) shows in the player's Roblox language and switches live from the
settings page. Built in: English, Türkçe, Español, Português, Français, Deutsch, Русский, Italiano,
Polski, Bahasa Indonesia and Tiếng Việt.

```lua
VeltroxUI:CreateWindow({ ..., Language = "Auto" })   -- the default; or "tr", "es", ...
VeltroxUI:SetLanguage("de")                          -- any time; the text on screen follows
VeltroxUI:GetLanguage()                              -- "de"
VeltroxUI:GetLanguages()                             -- { { Code = "en", Name = "English" }, ... }

-- your own titles and descriptions, in any language
VeltroxUI:AddTranslations("tr", {
	["Main"] = "Ana Sayfa",
	["Auto Farm"] = "Otomatik Kasma",
	["Farms for you"] = "Senin yerine kasar",
})
VeltroxUI:AddTranslations("nl", { ["Main"] = "Hoofdmenu" }, "Nederlands")  -- a new code adds a language
VeltroxUI:T("Auto Farm")                             -- the text in the current language
VeltroxUI:OnLanguageChanged(function(code) print("language:", code) end)
```

Text you don't translate stays exactly as you wrote it. Dropdown values never change, only the text
shown for them, so callbacks and configs work the same in every language. The library's phrases are in
`locales/*.json`: a pull request with a new file adds a language for everyone.

---

## 🎄 Holiday decorations

Every VeltroxUI hub dresses up for the holidays by itself, including scripts written before this
version (nothing to change). The date picks the style:

| Holiday | Dates | What shows |
|---|---|---|
| 🎄 **Christmas** | 1 December - 6 January | glass bulbs, a Santa hat, holly, snow falling and snow piled on top |
| 🎆 **New Year** | 31 December - 1 January | Christmas, plus fireworks around the window and a countdown to midnight in the title bar that turns into "Happy New Year 2027!" |
| 🎃 **Halloween** | 24 October - 1 November | orange, purple and green bulbs, a jack-o'-lantern, a spider web, falling leaves and bats flying past |
| 💝 **Valentine's Day** | 10 - 15 February | red and pink bulbs, a heart with a bow, hearts floating up |
| 🐣 **Easter** | Thursday before Easter - Easter Monday (worked out for every year) | pastel bulbs, painted eggs in the grass, a bunny peeking in, falling petals |
| 🏮 **Lunar New Year** | the day before - 6 days after (dates to 2035) | a red paper lantern, plum blossom, falling petals and fireworks |
| 🌙 **Eid al-Fitr** (Ramazan Bayramı) | the day before and its 3 days (dates to 2035) | gold and green bulbs, a crescent and star, a lantern, falling stars |
| 🐑 **Eid al-Adha** (Kurban Bayramı) | the day before and its 4 days (dates to 2035) | the same as Eid al-Fitr |

<p align="center"><img src="assets/screenshots/holiday-swing.gif" alt="The lights swing when the window is dragged" width="760"></p>

- the bulbs twinkle and their light falls on the window; they swing like real ones when you drag the
  window and settle again, and sway when the mouse brushes past them
- the same decorations on the **key screen**, the **loading screen**, **notifications**, the **open
  button** and the watermark
- the holiday's theme (`Christmas`, `Halloween`, `Valentine`, `Spring`, `Lunar`, `Eid`) if your script
  doesn't pick a `Theme`
- the countdown speaks the player's [language](#-languages) and counts to the player's own midnight
- the lights hang on snow at Christmas, and on a garland of their own the rest of the year: grass and
  little flowers at Easter, red silk with gold coins at Lunar New Year, green and gold with stars for
  the Eids, a pink ribbon with hearts on Valentine's Day, a dark purple band at Halloween
- when two holidays meet, the shorter one wins (the Eids and Lunar New Year before the weeks of Christmas)

All of the artwork is original and drawn by `tools/make_seasonal.py` (MIT, like the rest of the repo).

```lua
VeltroxUI:CreateWindow({
	Decorations = "Auto",          -- the default: the holiday of the day, nothing the rest of the year
	-- Decorations = "Halloween",  -- always this style: "Christmas" | "NewYear" | "Halloween" | "Valentine"
	--                             -- | "Easter" | "LunarNewYear" | "EidFitr" | "EidAdha"
	-- Decorations = false,        -- never
})

-- or choose every part
Window:SetDecorations({
	Style = "Christmas",         -- the base the other options change
	Lights = true,
	Hat = true, Holly = true,    -- the left and right corner pictures
	Snow = "Front",              -- snow, leaves or hearts: "Front" | "Back" | "Screen" | false
	SnowAmount = 26,
	Mode = "Twinkle",            -- "Twinkle" | "Chase" | "Fade" | "Steady"
	Glow = true,                 -- the bulbs light up the window
	Sparkles = true,
	SnowCap = true,              -- snow along the top edge
	Garland = "grass",           -- without snow, the band the lights hang on: "grass" | "silk" | "gold"
	                             -- | "ribbon" | "night" | false (each holiday has its own)
	Swing = true,                -- bulbs and hat swing when the window moves or the mouse brushes them
	Fireworks = true,            -- (NewYear, LunarNewYear) fireworks behind the window
	Countdown = true,            -- (NewYear) time left to midnight in the title bar
	Bats = true,                 -- (Halloween) bats fly past now and then
	Colors = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(80, 255, 140) },  -- your own bulb colors
})
Window:GetDecorations()          -- the settings that are showing, or nil
Window:Celebrate(10)             -- the midnight fireworks show, any time (New Year style)
VeltroxUI:Season()               -- "Christmas", "NewYear", "Halloween", "Valentine", "Easter",
                                 -- "LunarNewYear", "EidFitr", "EidAdha" or nil
VeltroxUI.Seasonal.Default = false   -- before CreateWindow: no decorations unless a window asks for them
VeltroxUI.Seasonal.Lite = true       -- fewer snowflakes and light updates (the default on phones and tablets)
VeltroxUI.Seasonal.Calendar          -- the dates; remove an entry to skip that holiday
VeltroxUI.Seasonal.Dates             -- the first day of the holidays that move, by year (add years here)
VeltroxUI.Seasonal.Text = { Countdown = "New Year in %s", Greeting = "Happy New Year %d!" }  -- your own words
VeltroxUI.Seasonal.TimeOffset = 3600 -- seconds added to the clock, to try a holiday or the countdown today
```

Players can pick the holiday (or Auto), switch the decorations, the snowfall and the light effect in
`Window:SettingsTab()` (Holiday section), and their choice is saved. Animations off
(`SetAnimationSpeed(0)`) keeps the lights on but still and hides the snow and fireworks. All the pictures
are in one file (270 KB) that starts downloading as soon as the library loads and is kept on disk for the
next run. It needs `getcustomasset`; without it the bulbs are drawn with frames and the snowflakes are
round. A decoration that fails only prints a warning: the window, key screen and notifications always open.

---

## 💾 Configs

```lua
local CM = Window.ConfigManager
CM:Save("main") ; CM:Load("main") ; CM:Delete("main") ; CM:List()
CM:SetAutoLoad("main") ; CM:AutoLoad()   -- call AutoLoad after all flagged elements exist
```

Configs are JSON files in `<Folder>/configs`. Without file functions they are kept in memory.

---

## 🎞 GIFs, images and audio

Wherever an image or sound is accepted, you can use:

| Source | Example |
| --- | --- |
| Roblox asset ID | `1234567`, `"rbxassetid://1234567"` |
| Icon name (icons only) | `"home"`, `"lucide:settings"`, `"solar:music"` |
| Web link (PNG, JPG, **GIF**, MP3, OGG) | `"https://raw.githubusercontent.com/you/repo/main/logo.gif"` |
| Discord attachment link | `"https://cdn.discordapp.com/attachments/.../banner.gif?ex=..."` |
| Workspace file | `"MyHub/logo.png"`, `"MyHub/background.gif"`, `"MyHub/song.mp3"` |

Links are downloaded once and cached in `VeltroxUI/assets`. Downloads retry automatically, and Discord
links switch between `cdn.discordapp.com` and `media.discordapp.net` when one of them can't be reached.

**GIFs** are decoded in Luau a few rows per frame, so the game never freezes. The first frame shows right
away and the rest stream in. On executors with `EditableImage`, frames stay in memory. Otherwise they are
saved once as PNG files and reused on the next run. Lower the quality for weak devices:

```lua
VeltroxUI.Assets.GifSettings.MaxSize = 300     -- longest side in pixels (default 420, 300 on phones)
VeltroxUI.Assets.GifSettings.MaxFrames = 60    -- extra frames are merged, the GIF keeps its speed
```

> Discord attachment links expire after about a day. For anything permanent, upload the file to your
> GitHub repo and use the raw link.

You can also turn a GIF into a spritesheet for the Banner `Animation` option with
`python tools/gif2sheet.py my.gif`.

---

## 📱 PC, mobile and tablet

- The window measures the screen and scales itself down to fit, then re-fits when the screen rotates or
  resizes. Players can make it bigger or smaller with `Window:SetScale(0.8)`.
- When the window is hidden, a draggable **open button** stays on screen, so touch players can always
  bring it back.
- Sliders lock page scrolling while you drag them, so a swipe never moves the wrong thing.
- Tooltips open with a long press on touch screens.
- GIF quality drops automatically on phones (smaller frames, fewer frames).
- The keybind list stays hidden on phones and tablets (no keyboard), and spots players drag things to
  (the open button, the watermark, the keybind list, screen buttons) are remembered; if the screen is
  smaller next time and a spot is off screen, it goes back to its usual place.
- Toggle keys become **screen buttons** on phones: a pin next to the toggle puts a button for it on the
  screen. `Hold` buttons and the compact sidebar suit small screens too, and columns stack when the
  page is too narrow for them.

---

## 🧪 Executor support

| Feature | Needs |
| --- | --- |
| Library | `loadstring`, `game:HttpGet` |
| Image, GIF and audio links, workspace files | `writefile`, `isfile`, `getcustomasset` |
| GIFs in memory (faster) | `EditableImage` support; falls back to PNG frames |
| Key system API / Work.ink | `request` (or `http_request`); falls back to `HttpGet` for GET |
| Saved keys, configs | `writefile`, `readfile`, `makefolder` |
| Copy buttons | `setclipboard` |

If a function is missing, that feature turns itself off. The rest of the library keeps working.

---

## 🇹🇷 Türkçe hızlı rehber

1. Kütüphaneyi yükle: `local VeltroxUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VeltroxUI/main/dist/main.min.lua"))()`
   (`main.min.lua` daha hızlı iner; okunabilir hali `main.lua`, ikisi de aynı çalışır)
2. Pencere aç: `local Window = VeltroxUI:CreateWindow({ Title = "Hub'ım", Icon = "zap" })`
3. Sekme ekle: `local Main = Window:Tab({ Title = "Ana Sayfa", Icon = "home" })`
4. Buton: `Main:Button({ Title = "Tıkla", Callback = function() print("oldu") end })`
5. Aç/kapa: `Main:Toggle({ Title = "Auto Farm", Callback = function(acik) end })`
6. Menü (seçim listesi): `Main:Dropdown({ Title = "Silah", Values = { "Kılıç", "Yay" }, Callback = function(v) end })`
7. Key girişi: `CreateWindow`'a `KeySystem = { Key = "ANAHTAR", Link = "key linkin" }` ekle.
   - Work.ink için `Provider = "workink"` yaz.
   - LootLabs için linkini `Link`'e koy, anahtarları `KeyURL` dosyasında tut.
   - Kendi sitenin API'si için `API = { URL = "https://site.com/check?key={key}" }` kullan.
8. Bildirim: `VeltroxUI:Notify({ Title = "Merhaba", Content = "Yüklendi", Type = "Success" })`
9. GIF arka plan: `Window:SetBackground("https://.../arkaplan.gif", 0.4)`. Discord GIF linkleri de çalışır.
   Discord linkleri yaklaşık bir gün sonra geçersiz olur; kalıcı olması için dosyayı GitHub'a yükle.
10. Yükleme ekranı: `CreateWindow`'a `Intro = { Title = "Hub'ım", Steps = { "Bağlanıyor", "Yükleniyor" } }` ekle.
11. İpucu: her elemente `Tooltip = "açıklama"` ekleyebilirsin (mobilde basılı tut).
12. Boyut: `Window:SetScale(0.8)` pencereyi küçültür. Telefonda pencere ekrana kendiliğinden sığar.
13. Ayarlar sayfası: `Window:SettingsTab()` tek satırla tema, renk, yazı tipi, boyut, şeffaflık, sesler,
    bildirimler, arka plan ve config ayarlarını ekler. Oyuncunun seçtikleri kaydedilir.
14. Bildirim sesi: `VeltroxUI:SetNotifySound("Chime")`. Hazır sesler: Pop, Chime, Ding, Bubble, Soft,
    Success, Warning, Error, Click, Toggle, Tick, None. Kapatmak için `VeltroxUI:SetNotifySound(false)`.
15. Tıklama sesleri: `VeltroxUI:SetUISounds(true)`. Ses seviyesi: `VeltroxUI:SetSoundVolume(0.5)`.
16. Yazı tipi: `VeltroxUI:SetFont("Montserrat")`. Şeffaflık: `Window:SetTransparency(0.3)`.
17. Bayram süsleri tarihe göre kendiliğinden çıkar, eski scriptler de değiştirmeden çalışır:
    Yılbaşı (1 Aralık - 6 Ocak: ışıklar, Noel Baba şapkası, kar), yılbaşı gecesi (31 Aralık - 1 Ocak:
    havai fişekler ve başlıkta gece yarısına geri sayım, sonra "Mutlu Yıllar 2027!"), Cadılar Bayramı
    (24 Ekim - 1 Kasım: balkabağı, örümcek ağı, yapraklar, yarasalar), Sevgililer Günü (10 - 15 Şubat:
    kalpler), Paskalya (yumurtalar, tavşan), Çin Yeni Yılı (fener, erik çiçeği), Ramazan Bayramı ve
    Kurban Bayramı (hilal ve yıldız, fener, düşen yıldızlar; tarihleri her yıl kendisi bulur).
    Kapatmak için `Decorations = false`, hep aynı süs için `Decorations = "Halloween"` gibi.
    Işık efekti: `Window:SetDecorations({ Mode = "Chase" })`.
18. Bir ayar sadece gerektiğinde görünsün: `ShowWhen = Fly` (Fly açıkken), `ShowWhen = { Mod, "Teleport" }`.
19. Toggle'a tuş: `Keybind = "F"` (basılı tutunca açık için `KeybindMode = "Hold"`). Ekranda tuş listesi:
    `KeybindList = true`. Sunucudaki oyuncular listesi: `Values = "Players"`, seçili oyuncu: `:GetPlayer()`.
20. Script kapanınca temizlik: `VeltroxUI:OnUnload(function() ... end)`, `VeltroxUI:Loop(0.5, fn)`,
    `VeltroxUI:Connect(sinyal, fn)`. Script tekrar çalıştırılınca hiçbir döngü iki kez çalışmaz.
21. Dil: kütüphanenin kendi yazıları oyuncunun Roblox diline göre çıkar (Türkçe dahil 11 dil), ayarlar
    sayfasından değişir. Kendi yazıların için: `VeltroxUI:AddTranslations("tr", { ["Main"] = "Ana Sayfa" })`.
    Hep aynı dil için: `CreateWindow({ Language = "tr" })` ya da `VeltroxUI:SetLanguage("tr")`.
22. Kendi temanı yap: repoyu indir (**Code → Download ZIP**), `docs/index.html` dosyasını tarayıcıda aç,
    renkleri seç, önizlemeye bak, çıkan `AddTheme` kodunu kopyala.
23. Arama: arama kutusuna yazınca bütün sekmelerdeki ayarlar listelenir; birine tıkla (ya da Enter),
    pencere o ayara gider. Koddan: `Window:Reveal("FlagAdı")`.
24. Kenar çubuğu: sağ üstteki düğme onu simgelere küçültür; kenarını sürükleyerek genişlet ya da daralt.
    Pencereyi ekran kenarına bırakınca kenara oturur. Birinci şahıs oyunlarda menü açıkken fare serbesttir.
25. Telefonda tuş yok: toggle'a `ScreenButton = true` yaz, ekrana sürüklenebilir bir düğme gelir
    (telefonda toggle'ın yanındaki iğneyle oyuncu da ekler). Ekranda yazı: `Window:ScreenLabel({ Text = "{fps} fps" })`.
26. Emin misin sorusu: `Button({ Confirm = { Wait = 3 } })`; basılı tut: `Hold = 1.5`; yeni stiller `Ghost`, `Outline`.
27. Yeni elemanlar: `Tab:Columns()` (yan yana sütunlar), `Tab:Tabbox()` (kart içinde sekmeler), `Tab:Table({...})`,
    `Tab:Viewport({ Object = "Character" })` (3D önizleme), `Tab:Video({...})`, şeffaf renk için `Colorpicker({ Transparency = 0.3 })`.

Pencere varsayılan olarak **RightShift** ile gizlenip açılır. Mobilde ekrandaki butonla açılır.

---

## ❓ FAQ

<details>
<summary><b>How do I get updates?</b></summary>

The `main` link always loads the newest release. To stay on one version, load it from its tag instead:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VeltroxUI/v1.8.0/dist/main.min.lua"))()
```
</details>

<details>
<summary><b>Which build should I use?</b></summary>

`dist/main.min.lua` for your hub: it is the same code without comments and spaces, so it downloads and
compiles faster. `dist/main.lua` is the readable one, for reading the code or debugging.
</details>

<details>
<summary><b>Does it work on phones and tablets?</b></summary>

Yes. The window scales to fit the screen, there is an open button when it is hidden, tooltips open with a
long press, and toggles with a key get a pin that puts a button for them on the screen. See
[PC, mobile and tablet](#-pc-mobile-and-tablet).
</details>

<details>
<summary><b>Where are settings, keys and configs saved?</b></summary>

In the executor's workspace folder, under `Config.Folder` (for example `MyHub/`): the player's settings,
the saved key, `positions.json` for things they dragged, and `configs/` for configs.
</details>

<details>
<summary><b>How do I turn off the holiday decorations?</b></summary>

`Decorations = false` in `CreateWindow`, or `Decorations = "Halloween"` to always use one. Players can also
switch them on the settings page. See [Holiday decorations](#-holiday-decorations).
</details>

<details>
<summary><b>My executor is missing a function. Will the library break?</b></summary>

No. A feature that needs a missing function turns itself off and the rest keeps working. The table under
[Executor support](#-executor-support) lists what each feature needs.
</details>

<details>
<summary><b>I ran my script twice. Do I get two windows?</b></summary>

No. Running the script again unloads the old copy first, and whatever you started with `VeltroxUI:Loop`,
`VeltroxUI:Connect` or `VeltroxUI:OnUnload` stops with it.
</details>

<details>
<summary><b>Can I use it in my paid hub?</b></summary>

Yes. VeltroxUI is MIT licensed: use it, change it and ship it, also in paid hubs. Keep the license notice.
</details>

---

## 🛠 Building from source

```
npm install
node build.js          # bundles src/ into dist/main.lua and dist/main.min.lua, syntax-checks them and
                       # Example.lua, and writes docs/data.js (themes, languages) for the theme builder
node build.js --check  # check only
```

Before a release, run the smoke test in an executor. It opens a test window and goes through the key
screen (in its own folder, so your saved keys stay as they are), every element, the hub tools,
notifications, minimize, the settings page, languages, saved positions, all eight holidays, the dates
and unloading, then prints PASS or FAIL for each check (195 checks). Run it on both builds:

```lua
getgenv().VeltroxSmoke = { Source = "dist/main.min.lua" }  -- a file in the workspace, or a link
loadstring(readfile("tests/smoke.lua"))()
```

```
src/
  init.lua            library entry
  Core/               Util, Theme, Icons, Assets, Gif, Sounds, Config, Notify, KeySystem, Locale
  Window/Window.lua   window, sidebar, search, loading screen, watermark, dialogs
  Window/Settings.lua the one-line settings page
  Window/Screen.lua   screen buttons and labels
  Elements/           every element
locales/              the library's phrases in each language (one JSON file per language)
docs/                 the theme builder (open docs/index.html in a browser)
assets/               Veltrox brand images and screenshots
assets/sounds/       built-in sounds (made by tools/make_sounds.py)
tools/gif2sheet.py    GIF → spritesheet converter
tools/make_sounds.py  generates the built-in sounds (numpy + ffmpeg)
tools/make_seasonal.py draws the holiday pictures and packs them into assets/seasonal/atlas-5.png
tests/smoke.lua       the release smoke test (run it in an executor)
```

---

## 🤝 Contributing

Bug reports, ideas and pull requests are welcome.

- Found a bug or want a feature? [Open an issue](https://github.com/haktocan/VeltroxUI/issues/new/choose).
- Want to add something yourself? Read [CONTRIBUTING.md](CONTRIBUTING.md) first: it covers the build,
  the smoke test and how new text gets translated.
- Made a hub with VeltroxUI? Open an issue with a screenshot and it may get a spot here.

---

<div align="center">

**If VeltroxUI helps you, leave a ⭐. It helps other people find it.**

[Releases](https://github.com/haktocan/VeltroxUI/releases) · [Changelog](CHANGELOG.md) · [MIT License](LICENSE)

<sub>Made for the Roblox scripting community · <a href="#veltroxui">Back to top ↑</a></sub>

</div>
