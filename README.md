# VertoxUI

Modern Roblox UI library for script hubs: window with sidebar, search and profile card, every common
element, themes with background images, rich notifications, dialogs, an intro splash, a music player
that also plays web/Discord links, and a JSON config system.

```lua
local VertoxUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VertoxUI/main/dist/main.lua"))()
```

Full showcase: [`Example.lua`](Example.lua)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/haktocan/VertoxUI/main/Example.lua"))()
```

## Media sources

Anywhere an image or audio is accepted (window icon/logo, tab icons, banner, notification image,
window/theme background, music tracks) you can pass:

| Source | Example |
| --- | --- |
| Roblox asset ID | `1234567`, `"rbxassetid://1234567"` |
| Icon name | `"home"`, `"lucide:settings"`, `"solar:music"` (icons only) |
| Web link | `"https://raw.githubusercontent.com/you/repo/main/logo.png"`, Discord attachment links |
| Workspace file | `"MyHub/logo.png"`, `"MyHub/song.mp3"` |

Links and files are downloaded once and cached in `VertoxUI/assets` (needs `writefile` + `getcustomasset`).
Images: PNG/JPG. Audio: MP3/OGG. Roblox cannot play GIFs: convert them with
`python tools/gif2sheet.py my.gif` and use the printed `Animation` table.

## Window

```lua
local Window = VertoxUI:CreateWindow({
	Title = "My Hub",
	Author = "by me",                 -- text after the title
	Icon = "zap",                     -- any image source
	Logo = "https://.../logo.png",    -- used by the intro
	Version = "v1.0",                 -- optional badge
	Theme = "Dark",
	Size = UDim2.fromOffset(720, 480),
	ToggleKey = Enum.KeyCode.RightShift,
	Intro = { Title = "My Hub", Subtitle = "Loading...", Duration = 2 }, -- or true / nil
	Background = "rbxassetid://...",  -- optional window background image
	BackgroundImageTransparency = 0.35,
	Profile = { Status = "Premium", StatusColor = "Accent", Anonymous = false }, -- or false
	Config = { Folder = "MyHub" },
})

local Main = Window:Tab({ Title = "Main", Icon = "home", IconColor = Color3.fromRGB(62, 214, 232) })
local Cat = Window:Category({ Title = "Combat", Opened = true })
local Aim = Cat:Tab({ Title = "Aim", Icon = "crosshair" })
```

Window methods: `SelectTab(tab|index)`, `Open()`, `Close()`, `Toggle()`, `Minimize()`, `Maximize()`,
`SetTitle(text)`, `SetVersion(text)`, `SetToggleKey(key)`, `SetBackground(src|nil, transparency)`,
`SetStatus(text, colorKey)`, `Dialog(opts)`, `Notify(opts)`, `Destroy()`.

## Elements

Every element works on tabs, sections and groups. Pass `Flag = "Name"` to include it in configs.

```lua
Tab:Banner({ Title, Desc, Icon, Tag, Image, Background, Animation, Height, Buttons })
Tab:StatGrid({ Columns = 3, Stats = { { Title, Value, Icon, Color } } })        -- :Set(title|index, value)
Tab:Paragraph({ Title, Desc, Icon, Image, Color = "Success", Buttons })
Tab:Button({ Title, Desc, Icon, Variant = "Primary" | "Highlight" | "Success" | "Danger" | "Warning", Center, Callback })
Tab:Toggle({ Title, Desc, Default, Flag, Callback })
Tab:Checkbox({ Title, Desc, Default, Flag, Callback })
Tab:Slider({ Title, Min, Max, Default, Step, Suffix, Flag, Callback })
Tab:Dropdown({ Title, Values, Default, Multi, AllowNone, Search, Flag, Callback })   -- :Refresh(values)
Tab:Input({ Title, Placeholder, Default, Numeric, MultiLine, Live, Flag, Callback })
Tab:Keybind({ Title, Default = "F", Mode = "Press" | "Toggle" | "Hold", Flag, Callback, ChangedCallback })
Tab:Colorpicker({ Title, Default = Color3 | "#hex", Flag, Callback })
Tab:MusicPlayer({ Title, Tracks = { { Name, Artist, Id } }, Volume, Loop, ShowList, Flag, OnTrackChanged })
Tab:Section({ Title, Desc, Icon, Opened })   -- container
Tab:Group()                                  -- horizontal row container
Tab:Label("text") / Tab:Divider() / Tab:Space(12)
```

Shared element methods: `Set(value)`, `Get()`, `SetTitle`, `SetDesc`, `SetVisible`, `Lock(message)`,
`Unlock()`, `Destroy()`.

### Music player

`Id` and the player's input box accept asset IDs, direct `.mp3`/`.ogg` links (Discord: right click the
uploaded file > Copy Link) and workspace files. Methods: `Play`, `Pause`, `TogglePlay`, `Next`, `Prev`,
`PlayIndex(i)`, `LoadId(src, name, artist)`, `AddTrack(t)`, `SetTracks(list)`, `SetVolume(0-100)`,
`SetLoop(bool)`, `Seek(seconds)`, `Stop`.

## Notifications & dialogs

```lua
VertoxUI:Notify({
	Title = "Update", Content = "New version available",
	Type = "Info" | "Success" | "Warning" | "Error",
	Icon = "bell", Image = "https://.../logo.png", Duration = 6,  -- 0 = until closed
	Buttons = { { Title = "Open", Variant = "Primary", Callback = fn }, { Title = "Later" } },
	Callback = fn, Sound = "rbxassetid://...",
})
VertoxUI:SetNotifyPosition("TopRight")    -- BottomRight | TopRight | BottomLeft | TopLeft
VertoxUI.NotifyConfig.Max = 5

Window:Dialog({ Title, Content, Icon, Color = "Warning", Buttons = { { Title = "Cancel" }, { Title = "Delete", Variant = "Danger", Callback = fn } } })
```

Hovering a notification pauses its timer.

## Themes

Built in: `Dark`, `Midnight`, `Vanta Red`, `Emerald`, `Violet`, `Light`.

```lua
VertoxUI:AddTheme("Mine", {
	Accent = "#3ED6E8", Background = "#0B0E12", Content = "#11161C", Element = "#18202A",
	BackgroundImage = "rbxassetid://...", BackgroundImageTransparency = 0.5, -- optional
})
VertoxUI:SetTheme("Mine")
```

Keys: `Accent, AccentText, Background, Topbar, Sidebar, Content, Element, ElementHover, Section, Stroke,
Text, SubText, Placeholder, Toggle, Knob, Icon, Success, Warning, Danger, Highlight, Overlay, Notification`.
Missing keys inherit from `Dark`.

## Configs

```lua
local CM = Window.ConfigManager
CM:Save("main")  CM:Load("main")  CM:Delete("main")  CM:List()
CM:SetAutoLoad("main")  CM:AutoLoad()  -- call AutoLoad after creating every flagged element
```

Uses `writefile/readfile` (JSON in `<Folder>/configs`); falls back to memory when they are missing.

## Building

```
npm install
node build.js        # bundles src/ into dist/main.lua and syntax-checks it
```
