# Changelog

## 1.3.0

### Added
- **GIF support everywhere.** GIFs are decoded in Luau and play in window backgrounds, banners, images,
  icons and notifications. Discord GIF links work. Decoding is spread over frames, so the game never
  freezes. Uses `EditableImage` when the executor has it, and PNG frames cached on disk otherwise.
  Quality is set in `VertoxUI.Assets.GifSettings`.
- **New loading screen** after the key: blurred backdrop, spinning ring, logo, step text, progress bar
  and percentage. Options: `Intro = { Title, Steps, Duration, Blur, Image }`.
- **New elements:** `Code` (Luau highlighting + copy button), `Image`, `Progress`, `Discord` invite card.
- **Tooltips:** `Tooltip = "text"` on any element, or `element:SetTooltip(text)`. Long press on mobile.
- **Watermark:** `Window:Watermark({ Text, Icon, FPS, Ping, Time, Position })`.
- **Responsive scaling:** the window fits any screen and re-fits on rotation and resize.
  `Scale` option and `Window:SetScale(multiplier)`.
- `Window:SetBackgroundTransparency(value)` changes the background without reloading it.
- `VertoxUI:OnThemeChanged(fn)`.
- `VertoxUI.Gif` (GIF decoder and PNG encoder) and `VertoxUI.Assets.HttpGet`.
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
