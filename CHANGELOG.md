# Changelog

## Unreleased

### Changed
- **The showcase (`Example.lua`) is rebuilt** so every element and hub tool can be tried: all button
  variants, keys on toggles, `ShowWhen`, player and team lists, colour pickers, columns, a Tabbox, an
  editable table, a 3D preview (your avatar or a sword), video, notifications, dialogs, screen labels and
  buttons, holidays with a fireworks show, translated tab names, and a Player tab (walk speed, jump
  power, infinite jump, fly, noclip, field of view, teleport, spectate) that puts everything back on unload.
  Home has buttons that jump to a feature.

### Fixed
- The showcase ran an old copy of the library when `VeltroxUI/main.lua` was in the executor folder, and
  stopped with errors on everything newer. It now always loads the newest library from GitHub
  (`getgenv().VeltroxSource = "path"` still runs a build of your own) and says so if a copy is too old.
- Sidebar category titles follow the language too (`VeltroxUI:AddTranslations`), like tab titles.

## 1.8.0

### Added
- **Search that jumps to the setting:** typing in the search box lists the matching settings from every
  tab with where each lives (*Main › Player › Visuals*); a click (or Enter) opens the tab, the section or
  sub-tab, scrolls to it and marks it. `Window:Search(text)`, `Window:Reveal(element or flag)`,
  `GlobalSearch = false` keeps the old tab filter only.
- **Compact and resizable sidebar:** a button folds the sidebar to icons (tab names on hover); dragging the
  line between the sidebar and the page makes it wider or narrower, and folds it when dragged far enough.
  Remembered per player. `SidebarWidth`, `Compact`, `SidebarResize = false`, `CompactButton = false`,
  `Window:SetCompact`, `:SetSidebarWidth`.
- **Window snapping:** let go near a screen edge and the window lines up with it; near the middle, it
  centres (`Snapping = false` turns it off).
- **The mouse is free while the window is open,** also in first-person games and with shift lock
  (`UnlockMouse = false` leaves it to the game). Turning the camera with the right mouse button still works.
- **Screen buttons and labels:** `ScreenButton = true` on a toggle or button puts a draggable button for it
  on the screen (on phones; `"Always"` everywhere). On phones a toggle with a key gets a pin that adds or
  removes it. `Window:ScreenButton({...})` and `Window:ScreenLabel({ Text = "{fps} fps | {ping} ms" })`
  (also `{time}`, `{players}`, or a function). Spots are remembered.
- **Buttons:** `Confirm = true | { Content, Wait }` asks "Are you sure?" first, `Hold = seconds` runs it
  only after holding, and two new styles, `Ghost` and `Outline`.
- **Dialogs:** buttons can `Wait` a few seconds before they can be pressed (a bar fills meanwhile), every
  button style works in them, and `OutsideClick = true` closes them with a click beside.
- **See-through colours:** `Transparency = 0.3` on a colour picker adds a slider over a checkerboard; the
  callback gets the transparency second, and configs save it (`#RRGGBBTT`).
- **New elements:** `Table` (columns, sorting, row clicks, `AddRow` / `RemoveRow`), `Viewport` (a 3D preview
  of a model or the player's own avatar that turns and zooms), `Video`.
- **Layout:** `Tab:Columns()` puts elements side by side in 2 to 4 columns (they stack on narrow screens),
  and `Tab:Tabbox()` is a card with its own small tabs.
- **11 languages:** the library's own text (settings page, key screen, dialogs, notices, the keybind
  list, dropdowns, the music player, the Discord card, the New Year countdown) follows the player's
  Roblox language: English, Türkçe, Español, Português, Français, Deutsch, Русский, Italiano, Polski,
  Bahasa Indonesia, Tiếng Việt. A **Language** dropdown on the settings page switches it live and is saved.
  - `Language = "Auto"` in `CreateWindow`, `VeltroxUI:SetLanguage(code)`, `:GetLanguage()`,
    `:GetLanguages()`, `:OnLanguageChanged(fn)`.
  - `VeltroxUI:AddTranslations(code, map, name)` translates a hub's own titles and descriptions (or
    adds a language), `VeltroxUI:T(text, ...)` reads one. Text without a translation stays as written,
    and dropdown values never change, so callbacks and configs work the same in every language.
  - The phrases are in `locales/*.json`; the build checks every `%s` and lists anything untranslated.
- **New holidays,** picked by the date like the others, each with its own original artwork and theme:
  - **Easter** (worked out for every year): painted eggs, a bunny, pastel lights, falling petals (`Spring` theme).
  - **Lunar New Year:** a red paper lantern, plum blossom, falling petals and fireworks (`Lunar` theme).
  - **Eid al-Fitr** and **Eid al-Adha** (Ramazan and Kurban Bayramı): a crescent and star, a lantern,
    gold and green lights and falling stars (`Eid` theme).
  - `Seasonal.Dates` holds the dates of the holidays that move, to 2035. When two holidays meet the
    shorter one wins.
- **Garlands:** without snow, the light wire now lies on a band along the top edge instead of over the
  game behind the window: grass with flowers (Easter), red silk with gold coins (Lunar New Year), green
  and gold with stars (the Eids), a pink ribbon with hearts (Valentine's Day), dark purple (Halloween).
  `Garland = false` (or another name) in `SetDecorations` changes it.
- **Small build:** `dist/main.min.lua`, the same code without comments and spaces (about 20% smaller,
  faster to download and compile). `dist/main.lua` stays the readable one.
- **Theme builder** (`docs/index.html`, opens in any browser): pick colours or make a palette from one,
  see a live preview and copy the `AddTheme` code. The page also lists the elements, languages and holiday dates.
- **Roblox's own soft shadow** (`UIShadow`) under the window, dialogs, the key screen and notifications
  where the client has it (it follows the rounded corners and fades with them); the picture shadow
  stays for older clients. `Util.NativeEffects = false` turns it off.
- The smoke test covers languages, saved positions, the shadow, the new holidays, what the light wire
  lies on, search, the sidebar, snapping, the mouse, screen buttons, dialogs and the new elements
  (195 checks), and runs on both builds. Everything it saves goes into its own folder, deleted at the end.

### Changed
- The keybind list stays hidden on phones and tablets (no keyboard to press); `Mobile = true` shows it.
- Spots players drag the open button, the watermark and the keybind list to are remembered in
  `<Config.Folder>/positions.json`; a spot that would be off screen on a smaller screen goes back to the usual place.
- The keybind list shows a hub's translated titles and its own text in the player's language.
- The holiday pictures moved to `assets/seasonal/atlas-5.png` (270 KB).

## 1.7.0

### Added
- **Hub tools:**
  - `ShowWhen` on any element or section: shown only while a toggle is on, a dropdown has a given
    value, a flag is set, or a function of your own returns true. Checked again whenever an element changes.
  - **A key on any toggle:** `Keybind = "F"` switches it from the keyboard, `KeybindMode = "Hold"`
    keeps it on only while held, `Keybind = true` lets the player pick the key. The key shows in a
    pill next to the switch (click it to change the key) and configs save it.
  - **Keybind list:** `Window:KeybindList()` or `KeybindList = true` shows the bound keys and
    whether each is on, in a small panel players can drag; also a switch on the settings page.
  - **Player and team lists:** `Values = "Players"` / `"Teams"` in a dropdown, kept up to date as
    players join and leave, with avatars and display names. `:GetPlayer()` / `:GetTeam()`.
  - **Cleanup:** `VeltroxUI:OnUnload(fn)`, `:Connect(signal, fn)`, `:Loop(seconds, fn)`, `:Spawn(fn)`
    and `VeltroxUI.Unloaded`, so a hub's own loops and connections stop when it unloads or runs
    again. `VeltroxUI:Unload()` (same as `Destroy`).
  - Settings page: **Unload script** button (asks first; `Unload = false` hides it).
- The smoke test covers the hub tools and unloading (105 checks).

### Changed
- Keybinds show short key names (`LShift`, `LCtrl`, `1`).
- A group (a row of buttons) shares its width among the visible elements only.

## 1.6.0

### Added
- **Holidays all year:** the decorations now follow the calendar. `Decorations = "Auto"` (the default)
  picks the style of the day, so existing scripts get them without changes:
  - **New Year** (31 December - 1 January): the Christmas decorations plus small fireworks around the
    window and a countdown to midnight in the title bar that turns into "Happy New Year 2027!" with a
    bigger fireworks show when the clock passes midnight. The text follows the player's language
    (English, Turkish, Spanish, Portuguese, German, French, Russian; `Seasonal.Text` sets your own).
  - **Halloween** (24 October - 1 November): orange, purple and green bulbs, a jack-o'-lantern, a spider
    web, falling leaves and bats flying past.
  - **Valentine's Day** (10 - 15 February): red and pink bulbs, a heart with a bow, hearts floating up.
- `Halloween` and `Valentine` themes, used in their season when the script picks no theme.
- Settings page: a **Season** choice (Auto, Christmas, New Year, Halloween, Valentine's Day).
- `VeltroxUI:Season()`, `Window:Celebrate(seconds)`, `Seasonal.Calendar`, `Seasonal.TimeOffset` (try a
  holiday on any day) and `Seasonal.Speed` (slow motion, for recording).
- `tests/smoke.lua`: a release test that runs in an executor and checks the key screen, every element,
  notifications, minimize, the settings page, the holidays and the dates (76 checks).
- An animated GIF in the README: the lights swinging while the window is dragged.

### Changed
- All the holiday pictures are in `assets/seasonal/atlas-3.png` (140 KB, with three new bulb colours);
  `atlas.png` and `atlas-2.png` stay for 1.5.1 and 1.5.2.
- Cards with a close button in the corner (key screen) leave out pictures that would hang over it.

### Fixed
- The New Year countdown counts to the player's own midnight (Roblox reads `os.time{...}` as UTC, which
  would have put midnight hours off).

## 1.5.2

### Added
- **Swinging lights:** the bulbs hang like real ones. Drag the window (or the key screen, or the open
  button) and they lag behind, swing back and settle; a notification sliding in sets them swinging too.
  The mouse brushing past the bulbs pushes them, and the Santa hat tips back when the window moves.
  `Swing = false` in `SetDecorations` keeps them still.
- `Seasonal.Lite`: fewer snowflakes and 20 light updates a second instead of 30. On by default on phones
  and tablets.

### Changed
- The snow cap is about 60% thicker, so it reads as piled snow with the wire half buried in it
  (new picture file `assets/seasonal/atlas-2.png`; `atlas.png` stays for 1.5.1).

### Fixed
- **Minimize:** the profile card and the page no longer slide up over the title bar of a minimized
  window. The window now closes over them like a curtain and opens the same way; the resize grip is
  hidden while minimized, and pressing minimize again mid-animation keeps the full size.
- **Resize grip:** the small ring in the bottom-right corner is now two faint diagonal lines inside the
  rounded corner that brighten on hover, with a larger area to grab.

## 1.5.1

### Added
- **Snow cap:** snow piled up along the top edge of the window, the key screen and notifications,
  following their rounded corners (`SnowCap` in `SetDecorations`; it comes with the lights, hat and holly).

### Changed
- **Faster:** all the Christmas pictures are in one file (`assets/seasonal/atlas.png`, 58 KB, was six),
  and it starts downloading while the library loads, so the decorations show at once with the window
  instead of appearing a moment later. The lights are built once instead of up to three times.
- Decorations on the key screen, notifications and the open button follow them right before each frame
  is drawn: they no longer trail behind while the card is dragged or slides in.
- A decoration that fails only prints a warning; the window, key screen and notifications always open.

## 1.5.0

### Added
- **Christmas decorations**, on by default from 1 December to 6 January (`Seasonal.Default = "Auto"`),
  so hubs made with older versions get them without any change:
  - a string of glass C9 bulbs along the top of the window that twinkle, sway and light up the window,
    with tiny sparkles; light effects `Twinkle`, `Chase`, `Fade` and `Steady`
  - a Santa hat on the top-left corner, holly on the top-right corner and falling snow
    (in front of the menu, behind it or over the whole screen)
  - the same lights, hat, holly and snow on the key screen; a hat and snow on the loading screen;
    lights and a hat on notifications; a hat on the open button and the watermark
  - `Decorations` option in `CreateWindow` (`"Auto"`, `"Christmas"`, a table or `false`),
    `Window:SetDecorations()`, `Window:GetDecorations()`, `VeltroxUI:IsChristmas()`, `VeltroxUI.Seasonal`
  - a Holiday section in `Window:SettingsTab()`: decorations on/off, snow and light effect, saved per player
  - original artwork in `assets/seasonal`, drawn by `tools/make_seasonal.py`
- **Themes:** `Christmas` (used in season when a script picks no theme) and `Frost`.
- `snowflake` icon.

### Changed
- The example hub uses the Christmas theme in season.

## 1.4.0

### Changed
- **Renamed VertoxUI → VeltroxUI.** The repo is now `haktocan/VeltroxUI`; old links redirect.
  Running the new version also shuts down an old VertoxUI copy that is still open.
  The asset cache moved to `VeltroxUI/assets`.

### Added
- **Settings page in one line:** `Window:SettingsTab()` adds theme, accent color, font, UI scale,
  window transparency, animations, toggle key, watermark, sounds, notification position, background
  and configs. Each player's choices are saved to `<Config.Folder>/interface.json` and restored on the
  next run. A Reset button restores the script's defaults.
- **Sounds:** 10 original built-in sounds (`assets/sounds`, made by `tools/make_sounds.py`) plus Roblox's own `Tick`. Each
  notification type has its own sound. `SetNotifySound`, `SetSoundVolume`, `SetUISounds`, `PlaySound`,
  per-notification `Sound` / `SoundVolume`, per-button and per-toggle `Sound`, and a `Sounds` option
  in `CreateWindow`.
- **Fonts:** `VeltroxUI:SetFont(name)` switches live (text already on screen changes too).
  13 font presets, see `VeltroxUI:GetFonts()`. `Font` option in `CreateWindow`.
- **Window transparency:** `Window:SetTransparency(value)` and the `Transparency` option.
- **Animation speed:** `VeltroxUI:SetAnimationSpeed(speed)`, 0 turns animations off.

### Fixed
- `Window:Watermark():Destroy()` now clears the window's watermark reference.
- Some elements stopped following theme changes after a while (for example the profile status dot):
  theme bindings were kept in a weak table, which Roblox can empty while the elements are still on screen.
- A window scale chosen in the settings page is now used by the intro's open animation.
- The accent color picker follows the theme, and theme changes made from code are remembered.

## 1.3.0

### Added
- **GIF support everywhere.** GIFs are decoded in Luau and play in window backgrounds, banners, images,
  icons and notifications. Discord GIF links work. Decoding is spread over frames, so the game never
  freezes. Uses `EditableImage` when the executor has it, and PNG frames cached on disk otherwise.
  Quality is set in `VeltroxUI.Assets.GifSettings`.
- **New loading screen** after the key: blurred backdrop, spinning ring, logo, step text, progress bar
  and percentage. Options: `Intro = { Title, Steps, Duration, Blur, Image }`.
- **New elements:** `Code` (Luau highlighting + copy button), `Image`, `Progress`, `Discord` invite card.
- **Tooltips:** `Tooltip = "text"` on any element, or `element:SetTooltip(text)`. Long press on mobile.
- **Watermark:** `Window:Watermark({ Text, Icon, FPS, Ping, Time, Position })`.
- **Responsive scaling:** the window fits any screen and re-fits on rotation and resize.
  `Scale` option and `Window:SetScale(multiplier)`.
- `Window:SetBackgroundTransparency(value)` changes the background without reloading it.
- `VeltroxUI:OnThemeChanged(fn)`.
- `VeltroxUI.Gif` (GIF decoder and PNG encoder) and `VeltroxUI.Assets.HttpGet`.
- Anonymous profile card (`Profile = { Anonymous = true }`) for screenshots and videos.

### Fixed
- Discord links failing with `HTTP 0`: downloads now retry and switch between `cdn.discordapp.com` and
  `media.discordapp.net` when one host can't be reached. Errors explain expired links and blocked hosts.
- Error pages (HTML/JSON) are no longer saved as broken images.
- Images loaded from the disk cache were sometimes never shown.
- `StatGrid` could wrap the last card onto a new row.
- Notifications sent during the loading screen now wait until it ends.
- Sliders inside scrolling pages no longer scroll the page while dragged on touch screens.
- The theme dropdown in the example stays in sync when the theme changes from code.

## 1.2.0

### Added
- Key system: fixed keys, hosted key lists (`KeyURL`), Work.ink, LootLabs / Linkvertise, custom APIs
  with `{key}` / `{hwid}` placeholders, custom `Validate` functions, saved keys.
- README guides for every element.

## 1.1.0

### Added
- Images and audio from asset IDs, web links, Discord links and workspace files.
- Music player plays links and files.
- Rich notifications: images, buttons, click callbacks, hover-to-pause, positions.
- `Window:Dialog`, loading screen, window and theme background images.
- Banner background images and spritesheet animations (`tools/gif2sheet.py`).

## 1.0.0

- First release: window with sidebar, categories, profile card, and all core elements.
