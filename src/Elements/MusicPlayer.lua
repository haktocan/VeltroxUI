-- VeltroxUI / Elements / MusicPlayer
-- A media card driving a local Sound in SoundService.
-- opts: Title, Tracks = { { Name, Id, Artist } }, Volume (0-100), Loop, AutoNext, AllowCustom, Flag, OnTrackChanged

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")
local Assets = require("Core/Assets")

local RunService = game:GetService("RunService")

-- Accepts asset ids (123, "rbxassetid://123"), web links (Discord CDN, GitHub raw, any direct
-- .mp3/.ogg URL) and executor workspace files ("MyHub/song.mp3"). Returns the normalized source.
local function normalizeId(id)
	if type(id) == "number" then return "rbxassetid://" .. tostring(id) end
	if type(id) ~= "string" then return nil end
	id = id:gsub("^%s+", ""):gsub("%s+$", "")
	if id == "" then return nil end
	if id:match("^https?://") then return id end
	if id:match("%.mp3$") or id:match("%.ogg$") or id:match("%.wav$") then return id end
	id = id:gsub("%s", "")
	if id:match("^%d+$") then return "rbxassetid://" .. id end
	if id:match("^rbxassetid://%d+$") or id:match("^rbxasset://") then return id end
	local digits = id:match("(%d+)")
	if digits and #digits >= 5 then return "rbxassetid://" .. digits end
	return nil
end

local function isAssetId(src)
	return src:match("^rbxassetid://") ~= nil or src:match("^rbxasset://") ~= nil
end

-- "https://cdn.discordapp.com/.../My%20Song.mp3?ex=..." -> "My Song"
local function nameFromSource(src)
	if isAssetId(src) then return "Audio " .. (src:match("%d+") or "") end
	local file = src:gsub("[?#].*$", ""):match("([^/\\]+)$") or "Audio"
	file = file:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
	file = file:gsub("%.%w+$", ""):gsub("[_%-]+", " ")
	return file ~= "" and file or "Audio"
end

local function sourceLabel(src)
	if isAssetId(src) then return src:gsub("rbxassetid://", "#") end
	if src:find("discord", 1, true) then return "Discord" end
	if src:match("^https?://") then return src:match("^https?://([^/]+)") or "Link" end
	return "File"
end

local function iconButton(parent, icon, size, colorKey, bgKey)
	local btn = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = bgKey and 0 or 1, ThemeTag = bgKey and { BackgroundColor3 = bgKey } or nil, Parent = parent,
	})
	Util.Round(btn)
	local ic = Icons.Create(icon, {
		Size = math.floor(size * 0.46), Color = colorKey, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Parent = btn,
	})
	local scale = Util.New("UIScale", { Parent = btn })
	btn.MouseButton1Down:Connect(function() Util.Tween(scale, 0.1, { Scale = 0.9 }) end)
	btn.MouseButton1Up:Connect(function() Util.Tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back) end)
	btn.MouseLeave:Connect(function() Util.Tween(scale, 0.18, { Scale = 1 }) end)
	return btn, ic
end

local function swapIcon(btn, old, icon, size, colorKey)
	if old then old:Destroy() end
	return Icons.Create(icon, {
		Size = math.floor(size * 0.46), Color = colorKey, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Parent = btn,
	})
end

return function(container, opts)
	opts = opts or {}
	local self = Base.new(container, {
		Title = opts.Title or "Music Player",
		Desc = opts.Desc,
		PaddingY = 14,
	}, "MusicPlayer")
	self.Header.Visible = false
	self.Tracks = {}
	for _, t in ipairs(opts.Tracks or {}) do
		local id = normalizeId(t.Id or t.SoundId)
		if id then table.insert(self.Tracks, { Name = t.Name or t.Title or Locale.T("Track"), Artist = t.Artist or Locale.T("Unknown"), Id = id }) end
	end
	self.Index = 0
	self.Volume = math.clamp(tonumber(opts.Volume) or 50, 0, 100)
	self.Loop = opts.Loop == true
	self.AutoNext = opts.AutoNext ~= false
	self.Playing = false

	-- Sound -----------------------------------------------------------------
	local sound = Instance.new("Sound")
	sound.Name = "VeltroxAudio_" .. Util.RandomName()
	sound.Volume = self.Volume / 100 * 2
	sound.Looped = self.Loop
	local okParent = pcall(function() sound.Parent = game:GetService("SoundService") end)
	if not okParent then pcall(function() sound.Parent = workspace end) end
	self.Sound = sound

	-- Layout ----------------------------------------------------------------
	local top = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 1, Parent = self.Inner })
	local cover = Util.New("Frame", { Size = UDim2.fromOffset(64, 64), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = top })
	Util.Corner(14, cover)
	Util.New("UIGradient", {
		Rotation = 45,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(80, 80, 95)),
		Parent = cover,
	})
	local coverIcon = Icons.Create(opts.Icon or "music", {
		Size = 28, Color = "AccentText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = cover,
	})
	local coverScale = Util.New("UIScale", { Parent = coverIcon })

	local info = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(78, 0), Size = UDim2.new(1, -170, 1, 0), Parent = top,
	})
	Util.List(info, 2, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	Util.Label({
		Text = opts.Title and string.upper(tostring(opts.Title)) or Locale.T("NOW PLAYING"), TextSize = 11, Weight = Enum.FontWeight.Bold,
		Color = "Accent", Size = UDim2.new(1, 0, 0, 14), Parent = info,
	})
	local trackLabel = Util.Label({
		Text = Locale.T("No track loaded"), TextSize = 17, Weight = Enum.FontWeight.Bold, Size = UDim2.new(1, 0, 0, 22),
		TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 2, Parent = info,
	})
	local artistLabel = Util.Label({
		Text = Locale.T("Pick a track or paste an audio ID"), TextSize = 13, Color = "SubText", Size = UDim2.new(1, 0, 0, 16),
		TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 3, Parent = info,
	})

	local topRight = Util.New("Frame", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(84, 36), Parent = top,
	})
	Util.List(topRight, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	local loopBtn, loopIcon = iconButton(topRight, "repeat", 36, "SubText", "Content")
	local listBtn = iconButton(topRight, "list-music", 36, "SubText", "Content")

	-- Progress
	local progressRow = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 2, Parent = self.Inner })
	local curLabel = Util.Label({ Text = "0:00", TextSize = 12, Color = "SubText", Size = UDim2.fromOffset(40, 18), Parent = progressRow })
	local lenLabel = Util.Label({
		Text = "0:00", TextSize = 12, Color = "SubText", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(40, 18), TextXAlignment = Enum.TextXAlignment.Right, Parent = progressRow,
	})
	local seekHit = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(46, 0),
		Size = UDim2.new(1, -92, 1, 0), Parent = progressRow,
	})
	local seekTrack = Util.New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, 0, 0, 5),
		ThemeTag = { BackgroundColor3 = "Toggle" }, Parent = seekHit,
	})
	Util.Round(seekTrack)
	local seekFill = Util.New("Frame", { Size = UDim2.fromScale(0, 1), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = seekTrack })
	Util.Round(seekFill)
	local seekKnob = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(12, 12),
		ThemeTag = { BackgroundColor3 = "Knob" }, Parent = seekTrack,
	})
	Util.Round(seekKnob)

	-- Controls
	local controls = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46), LayoutOrder = 3, Parent = self.Inner })
	local center = Util.New("Frame", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(150, 46), Parent = controls,
	})
	Util.List(center, 12, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local prevBtn = iconButton(center, "skip-back", 36, "Text", "Content")
	local playBtn, playIcon = iconButton(center, "play", 46, "AccentText", "Accent")
	playBtn.LayoutOrder = 2
	local nextBtn = iconButton(center, "skip-forward", 36, "Text", "Content")
	nextBtn.LayoutOrder = 3

	-- Volume (right side of controls)
	local volWrap = Util.New("Frame", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(130, 30), Parent = controls,
	})
	local volIcon = Icons.Create("volume-2", { Size = 16, Color = "SubText", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Parent = volWrap })
	local volHit = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 0),
		Size = UDim2.new(1, -60, 1, 0), Parent = volWrap,
	})
	local volTrack = Util.New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, 0, 0, 5),
		ThemeTag = { BackgroundColor3 = "Toggle" }, Parent = volHit,
	})
	Util.Round(volTrack)
	local volFill = Util.New("Frame", { Size = UDim2.fromScale(0, 1), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = volTrack })
	Util.Round(volFill)
	local volLabel = Util.Label({
		Text = "50", TextSize = 12, Color = "SubText", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(30, 16), TextXAlignment = Enum.TextXAlignment.Right, Parent = volWrap,
	})

	-- Custom ID row
	local idRow = Util.New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 4,
		Visible = opts.AllowCustom ~= false, Parent = self.Inner,
	})
	local idPill = Base.Pill(idRow, { Color = "Content", Size = UDim2.new(1, -96, 1, 0) })
	Icons.Create("music-2", { Size = 14, Color = "Placeholder", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = idPill })
	local idBox = Util.New("TextBox", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -42, 1, 0), Text = "",
		PlaceholderText = Locale.T("Audio ID, Discord / web link or file"), ClearTextOnFocus = false, FontFace = Util.Font(), TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, ThemeTag = { TextColor3 = "Text", PlaceholderColor3 = "Placeholder" }, Parent = idPill,
	})
	local loadBtn = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 88, 1, 0), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = idRow,
	})
	Util.Corner(9, loadBtn)
	local loadInner = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = loadBtn })
	Util.List(loadInner, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	Icons.Create("play", { Size = 13, Color = "AccentText", Parent = loadInner })
	Util.Label({
		Text = Locale.T("Load"), TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = "AccentText",
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = loadInner,
	})

	-- Track list
	local listFrame = Util.New("Frame", {
		BackgroundTransparency = 0, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 5, Visible = opts.ShowList == true, ThemeTag = { BackgroundColor3 = "Content" }, Parent = self.Inner,
	})
	Util.Corner(12, listFrame)
	Util.Padding(listFrame, 6)
	Util.List(listFrame, 3)
	local rows = {}

	-- Rendering -------------------------------------------------------------
	local function renderPlay()
		playIcon = swapIcon(playBtn, playIcon, self.Playing and "pause" or "play", 46, "AccentText")
		Util.Tween(coverScale, 0.3, { Scale = self.Playing and 1.12 or 1 }, Enum.EasingStyle.Back)
	end
	local function renderLoop()
		loopIcon = swapIcon(loopBtn, loopIcon, "repeat", 36, self.Loop and "AccentText" or "SubText")
		Util.Tween(loopBtn, 0.2, { BackgroundColor3 = self.Loop and Theme.Get("Accent") or Theme.Get("Content") })
	end
	local function renderVolume()
		local a = self.Volume / 100
		volFill.Size = UDim2.fromScale(a, 1)
		volLabel.Text = tostring(math.floor(self.Volume + 0.5))
		sound.Volume = a * 2
		local name = self.Volume <= 0 and "volume-x" or (self.Volume < 50 and "volume-1" or "volume-2")
		if name ~= self._volIconName then
			self._volIconName = name
			local old = volIcon
			volIcon = Icons.Create(name, {
				Size = 16, Color = "SubText", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Parent = volWrap,
			})
			old:Destroy()
		end
	end
	local function renderRows()
		for i, row in ipairs(rows) do
			local active = i == self.Index
			row.Frame.BackgroundTransparency = active and 0 or 1
			row.Name.TextColor3 = active and Theme.Get("Accent") or Theme.Get("Text")
			row.Num.Text = active and (self.Playing and "♪" or "❚❚") or tostring(i)
		end
	end
	local function renderTrack()
		local t = self.Tracks[self.Index]
		if t then
			trackLabel.Text = t.Name
			artistLabel.Text = t.Artist .. "  ·  " .. sourceLabel(t.Id)
		end
		renderRows()
	end

	local function buildRows()
		for _, r in ipairs(rows) do r.Frame:Destroy() end
		rows = {}
		for i, t in ipairs(self.Tracks) do
			local row = Util.New("TextButton", {
				Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34),
				LayoutOrder = i, ThemeTag = { BackgroundColor3 = "Element" }, Parent = listFrame,
			})
			Util.Corner(8, row)
			local num = Util.Label({
				Text = tostring(i), TextSize = 13, Color = "SubText", Size = UDim2.fromOffset(30, 34),
				TextXAlignment = Enum.TextXAlignment.Center, Parent = row,
			})
			local name = Util.Label({
				Text = t.Name, TextSize = 14, Weight = Enum.FontWeight.SemiBold, Position = UDim2.fromOffset(34, 0),
				Size = UDim2.new(0.6, -34, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
			})
			Util.Label({
				Text = t.Artist, TextSize = 12, Color = "SubText", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0),
				Size = UDim2.new(0.4, -10, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
			})
			row.MouseButton1Click:Connect(function()
				if not self.Locked then self:PlayIndex(i) end
			end)
			rows[i] = { Frame = row, Name = name, Num = num }
		end
		renderRows()
	end

	-- API -------------------------------------------------------------------
	function self:LoadId(id, name, artist, autoplay)
		local clean = normalizeId(id)
		if not clean then
			if self.Library and self.Library.Notify then
				self.Library:Notify({ Title = Locale.T("Invalid audio ID"), Content = tostring(id), Type = "Error", Duration = 3 })
			end
			return false
		end
		local found
		for i, t in ipairs(self.Tracks) do if t.Id == clean then found = i end end
		if not found then
			table.insert(self.Tracks, { Name = name or nameFromSource(clean), Artist = artist or Locale.T("Custom"), Id = clean })
			found = #self.Tracks
			buildRows()
		end
		if autoplay ~= false then self:PlayIndex(found) end
		return true
	end

	function self:PlayIndex(i)
		local t = self.Tracks[i]
		if not t then return end
		self.Index = i
		self._loadToken = (self._loadToken or 0) + 1
		local token = self._loadToken
		sound:Stop()
		renderTrack()
		local function start(contentId)
			if token ~= self._loadToken then return end
			sound.SoundId = contentId
			sound.TimePosition = 0
			sound:Play()
			self.Playing = true
			renderTrack()
			renderPlay()
			if opts.OnTrackChanged then Util.SafeCall(opts.OnTrackChanged, t, i) end
		end
		if isAssetId(t.Id) then
			start(t.Id)
			return
		end
		-- web link / file: download through Assets first
		artistLabel.Text = Locale.T("Loading audio...")
		task.spawn(function()
			local contentId, err = Assets.Resolve(t.Id, "audio")
			if token ~= self._loadToken then return end
			if contentId then
				start(contentId)
			else
				self.Playing = false
				renderTrack()
				renderPlay()
				if self.Library then
					self.Library:Notify({ Title = Locale.T("Could not load audio"), Content = tostring(err), Type = "Error", Duration = 5 })
				end
			end
		end)
	end

	function self:Play()
		if self.Index == 0 then
			if #self.Tracks > 0 then self:PlayIndex(1) end
			return
		end
		if sound.TimePosition > 0 and not sound.IsPlaying then sound:Resume() else sound:Play() end
		self.Playing = true
		renderPlay()
		renderRows()
	end
	function self:Pause()
		sound:Pause()
		self.Playing = false
		renderPlay()
		renderRows()
	end
	function self:Stop()
		sound:Stop()
		self.Playing = false
		renderPlay()
		renderRows()
	end
	function self:TogglePlay()
		if self.Playing then self:Pause() else self:Play() end
	end
	function self:Next()
		if #self.Tracks == 0 then return end
		self:PlayIndex(self.Index % #self.Tracks + 1)
	end
	function self:Prev()
		if #self.Tracks == 0 then return end
		if sound.TimePosition > 3 then sound.TimePosition = 0 return end
		self:PlayIndex((self.Index - 2) % #self.Tracks + 1)
	end
	function self:SetVolume(v)
		self.Volume = math.clamp(tonumber(v) or self.Volume, 0, 100)
		renderVolume()
	end
	function self:SetLoop(b)
		self.Loop = b and true or false
		sound.Looped = self.Loop
		renderLoop()
	end
	function self:Seek(seconds)
		if sound.TimeLength > 0 then sound.TimePosition = math.clamp(seconds, 0, sound.TimeLength) end
	end
	function self:SetTracks(list)
		self.Tracks = {}
		for _, t in ipairs(list or {}) do
			local id = normalizeId(t.Id or t.SoundId)
			if id then table.insert(self.Tracks, { Name = t.Name or Locale.T("Track"), Artist = t.Artist or Locale.T("Unknown"), Id = id }) end
		end
		self.Index = 0
		buildRows()
	end
	function self:AddTrack(t) return self:LoadId(t.Id, t.Name, t.Artist, false) end
	-- config: persist volume + loop
	function self:Get() return { Volume = self.Volume, Loop = self.Loop } end
	function self:Set(v)
		if type(v) ~= "table" then return end
		if v.Volume then self:SetVolume(v.Volume) end
		if v.Loop ~= nil then self:SetLoop(v.Loop) end
	end
	self.OnDestroy = function()
		pcall(function() sound:Stop() sound:Destroy() end)
	end

	-- Wiring ----------------------------------------------------------------
	local function guard(fn) return function() if not self.Locked then fn() end end end
	table.insert(self.Connections, playBtn.MouseButton1Click:Connect(guard(function() self:TogglePlay() end)))
	table.insert(self.Connections, nextBtn.MouseButton1Click:Connect(guard(function() self:Next() end)))
	table.insert(self.Connections, prevBtn.MouseButton1Click:Connect(guard(function() self:Prev() end)))
	table.insert(self.Connections, loopBtn.MouseButton1Click:Connect(guard(function() self:SetLoop(not self.Loop) end)))
	table.insert(self.Connections, listBtn.MouseButton1Click:Connect(function()
		listFrame.Visible = not listFrame.Visible
	end))
	table.insert(self.Connections, loadBtn.MouseButton1Click:Connect(guard(function()
		if idBox.Text ~= "" then
			if self:LoadId(idBox.Text) then idBox.Text = "" end
		end
	end)))
	table.insert(self.Connections, idBox.FocusLost:Connect(function(enter)
		if enter and idBox.Text ~= "" and not self.Locked then
			if self:LoadId(idBox.Text) then idBox.Text = "" end
		end
	end))
	for _, c in ipairs(Util.MakeSlider(volHit, function(a)
		if not self.Locked then self:SetVolume(a * 100) end
	end)) do table.insert(self.Connections, c) end
	-- Seeking: while dragging only the bar moves; the sound is repositioned once on release.
	-- (Setting TimePosition on every mouse move makes the audio stutter.)
	local seeking, seekAlpha = false, 0
	local function showSeek(a, len)
		seekFill.Size = UDim2.fromScale(a, 1)
		seekKnob.Position = UDim2.new(a, 0, 0.5, 0)
		curLabel.Text = Util.FormatTime(a * len)
	end
	for _, c in ipairs(Util.MakeSlider(seekHit, function(a)
		if self.Locked or sound.TimeLength <= 0 then return end
		seeking, seekAlpha = true, a
		showSeek(a, sound.TimeLength)
	end, function()
		if seeking then
			seeking = false
			self:Seek(seekAlpha * sound.TimeLength)
		end
	end)) do table.insert(self.Connections, c) end

	table.insert(self.Connections, sound.Ended:Connect(function()
		if self.Loop then return end
		if self.AutoNext and #self.Tracks > 1 then
			self:Next()
		else
			self.Playing = false
			renderPlay()
			renderRows()
		end
	end))

	local acc = 0
	table.insert(self.Connections, RunService.Heartbeat:Connect(function(dt)
		acc = acc + dt
		if acc < 0.1 then return end
		acc = 0
		local len = sound.TimeLength
		lenLabel.Text = Util.FormatTime(len)
		if seeking then return end
		local pos = sound.TimePosition
		showSeek(len > 0 and math.clamp(pos / len, 0, 1) or 0, len)
	end))

	self:OnTheme(function()
		renderLoop()
		renderRows()
	end)

	buildRows()
	renderVolume()
	renderLoop()
	renderPlay()
	if opts.Default and self.Tracks[opts.Default] then
		self.Index = opts.Default
		sound.SoundId = self.Tracks[opts.Default].Id
		renderTrack()
	end

	self:_flag(opts)
	return self
end
