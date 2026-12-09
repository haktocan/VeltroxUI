-- VeltroxUI / Core / Assets
-- Turns any media source into something Roblox can display or play:
--   12345 / "12345" / "rbxassetid://12345"        -> rbxassetid://12345
--   "rbxasset://", "rbxthumb://"                   -> unchanged
--   "https://..." (Discord CDN, GitHub raw, ...)   -> downloaded, cached, getcustomasset()
--   "MyFolder/song.mp3" (executor workspace file)  -> getcustomasset()
--   animated .gif (link or file)                   -> decoded and played (see Core/Gif)
-- Remote and file sources need writefile + getcustomasset; without them Resolve returns nil.

local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Gif = require("Core/Gif")

local Assets = {}

Assets.Folder = "VeltroxUI/assets"

-- GIF playback quality. Lower these for weaker devices.
local mobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
Assets.GifSettings = {
	MaxSize = mobile and 300 or 420,    -- longest side of the decoded frames, in pixels
	MaxFrames = mobile and 60 or 100,   -- extra frames are merged (the GIF keeps its length)
	Budget = 0.006,                     -- seconds of decoding per game frame
	UseEditableImage = true,            -- false: always use PNG frames on disk
}

local cache = {}     -- source -> content id
local pending = {}   -- source -> true while downloading
local paths = {}     -- source -> local file path

local function fn(name)
	local ok, v = pcall(function() return getfenv(0)[name] end)
	if ok and type(v) == "function" then return v end
	local genv = type(getgenv) == "function" and getgenv() or nil
	if genv and type(genv[name]) == "function" then return genv[name] end
	return nil
end

function Assets.IsDirect(src)
	if type(src) == "number" then return true end
	if type(src) ~= "string" then return false end
	return src:match("^%d+$") ~= nil or src:match("^rbxassetid://") ~= nil or src:match("^rbxasset://") ~= nil
		or src:match("^rbxthumb://") ~= nil or src:match("^rbxhttp://") ~= nil
end

function Assets.IsRemote(src)
	return type(src) == "string" and src:match("^https?://") ~= nil
end

function Assets.Supported()
	return fn("getcustomasset") ~= nil and fn("writefile") ~= nil
end

local function direct(src)
	if type(src) == "number" then return "rbxassetid://" .. tostring(src) end
	if src:match("^%d+$") then return "rbxassetid://" .. src end
	return src
end

local function hash(s)
	local h = 5381
	for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
	return string.format("%08x", h)
end
Assets.Hash = hash

local ExtByType = {
	["image/png"] = ".png", ["image/jpeg"] = ".jpg", ["image/jpg"] = ".jpg", ["image/gif"] = ".gif",
	["image/webp"] = ".webp", ["audio/mpeg"] = ".mp3", ["audio/mp3"] = ".mp3", ["audio/ogg"] = ".ogg",
	["application/ogg"] = ".ogg", ["audio/wav"] = ".wav", ["audio/x-wav"] = ".wav",
}

local function extension(url, contentType, kind, body)
	if type(body) == "string" then
		local head = body:sub(1, 8)
		if head:sub(1, 4) == "GIF8" then return ".gif" end
		if head == "\137PNG\r\n\26\n" then return ".png" end
		if head:sub(1, 3) == "\255\216\255" then return ".jpg" end
		if head:sub(1, 4) == "OggS" then return ".ogg" end
		if head:sub(1, 3) == "ID3" then return ".mp3" end
	end
	local path = url:gsub("[?#].*$", "")
	local ext = path:match("(%.%w%w?%w?%w?)$")
	if ext then return ext:lower() end
	if contentType then
		local t = contentType:lower():match("^[^;]+")
		if t and ExtByType[t] then return ExtByType[t] end
	end
	return kind == "audio" and ".mp3" or ".png"
end

local function ensureFolder()
	pcall(function()
		local mk, isf = fn("makefolder"), fn("isfolder")
		if mk then
			if not (isf and isf("VeltroxUI")) then mk("VeltroxUI") end
			if not (isf and isf(Assets.Folder)) then mk(Assets.Folder) end
		end
	end)
end
Assets.EnsureFolder = ensureFolder

local function exists(path)
	local isfile = fn("isfile")
	return isfile ~= nil and select(2, pcall(isfile, path)) == true
end
Assets.Exists = exists

-- Discord serves every attachment from two hosts. When one of them does not resolve
-- (DNS blocks, ISP filtering, outages) the other one often still works.
local function mirrors(url)
	local list = { url }
	local host, rest = url:match("^https?://([^/]+)(/.*)$")
	if host == "cdn.discordapp.com" then
		table.insert(list, "https://media.discordapp.net" .. rest)
	elseif host == "media.discordapp.net" then
		table.insert(list, "https://cdn.discordapp.com" .. rest)
	end
	return list
end

local function friendlyError(url, err)
	err = tostring(err or "download failed")
	if err:find("resolve", 1, true) then
		local host = url:match("^https?://([^/]+)") or "the server"
		return "can't reach " .. host .. " (no internet, or your network/DNS blocks it - try another DNS or a VPN)"
	end
	return err
end

-- one GET: body, contentType | nil, nil, error, final (true = retrying will not help)
local function getOnce(url, req)
	local err = "download failed"
	if req then
		local ok, res = pcall(req, { Url = url, Method = "GET" })
		if ok and type(res) == "table" then
			local code = tonumber(res.StatusCode) or 0
			if code >= 200 and code < 300 and type(res.Body) == "string" and #res.Body > 0 then
				local headers = res.Headers or {}
				return res.Body, headers["Content-Type"] or headers["content-type"]
			end
			if code == 401 or code == 403 or code == 404 or code == 410 then
				err = "HTTP " .. code
				if url:find("discord", 1, true) then
					err = err .. " - this Discord link expired, copy the link again (they last about a day)"
				end
				return nil, nil, err, true
			end
			err = "HTTP " .. code .. (code == 0 and " (request failed)" or "")
		elseif not ok then
			err = tostring(res)
		end
	end
	-- request() failed or is missing: game:HttpGet goes through a different code path on most executors
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if ok and type(body) == "string" and #body > 0 then return body end
	if not ok then err = tostring(body) end
	return nil, nil, err, false
end

-- download(url) -> body, contentType | nil, nil, error
-- Tries every mirror, three rounds with a short back-off.
local function download(url)
	local req = fn("request") or fn("http_request") or (syn and syn.request) or (http and http.request)
	local lastErr = "download failed"
	for round = 1, 3 do
		for _, u in ipairs(mirrors(url)) do
			local body, ctype, err, final = getOnce(u, req)
			if body then return body, ctype end
			lastErr = friendlyError(u, err)
			if final then return nil, nil, lastErr end
		end
		if round < 3 then task.wait(round * 0.6) end
	end
	return nil, nil, lastErr
end
Assets.HttpGet = download

-- an HTML / JSON / plain-text error page saved as a ".png" would show up as a blank image
local function looksLikeFile(body)
	local head = body:sub(1, 64)
	if head:find("^GIF8") or head:find("^\137PNG") or head:find("^\255\216") or head:find("^RIFF")
		or head:find("^OggS") or head:find("^ID3") or head:find("^\255[\224-\255]") or head:find("^fLaC") then
		return true
	end
	local trimmed = head:gsub("^%s+", ""):lower()
	if trimmed:sub(1, 1) == "<" or trimmed:sub(1, 1) == "{" or trimmed:find("^this content is no longer available") then
		return false
	end
	return true
end

-- Fetch(src, kind) -> local file path | nil, err   (downloads remote sources once)
function Assets.Fetch(src, kind)
	if type(src) ~= "string" then return nil, "unsupported source" end
	src = src:gsub("^%s+", ""):gsub("%s+$", "")
	if paths[src] then return paths[src] end
	if not Assets.IsRemote(src) then
		if exists(src) then
			paths[src] = src
			return src
		end
		return nil, "not a link and no such file: " .. src:sub(1, 60)
	end
	local writefile = fn("writefile")
	if not writefile then return nil, "this executor has no writefile" end
	if pending[src] then
		local t = os.clock()
		while pending[src] and os.clock() - t < 60 do task.wait(0.05) end
		if paths[src] then return paths[src] end
		return nil, "download failed"
	end
	pending[src] = true
	-- signed links (Discord) change their query string, not their path: key on the path
	local key = hash((src:gsub("[?#].*$", "")))
	for _, ext in ipairs({ ".gif", ".png", ".jpg", ".mp3", ".ogg", ".wav", ".webp" }) do
		local p = Assets.Folder .. "/" .. key .. ext
		if exists(p) then
			pending[src] = nil
			paths[src] = p
			return p
		end
	end
	local body, ctype, err = download(src)
	if body and not looksLikeFile(body) then
		body, err = nil, "the link returned a web page instead of a file (expired, private or not a direct link)"
	end
	if not body then
		pending[src] = nil
		return nil, err or "download failed"
	end
	local path = Assets.Folder .. "/" .. key .. extension(src, ctype, kind, body)
	ensureFolder()
	local okW, errW = pcall(writefile, path, body)
	pending[src] = nil
	if not okW then return nil, "writefile failed: " .. tostring(errW) end
	paths[src] = path
	return path
end

-- Resolve(src, kind?) -> contentId | nil, error. May yield for remote sources.
function Assets.Resolve(src, kind)
	if src == nil or src == "" then return nil, "empty source" end
	if Assets.IsDirect(src) then return direct(src) end
	if type(src) ~= "string" then return nil, "unsupported source" end
	src = src:gsub("^%s+", ""):gsub("%s+$", "")
	if cache[src] then return cache[src] end
	local getcustomasset = fn("getcustomasset")
	if not getcustomasset then return nil, "this executor has no getcustomasset" end
	local path, err = Assets.Fetch(src, kind)
	if not path then return nil, err end
	local okA, id = pcall(getcustomasset, path)
	if okA and type(id) == "string" and id ~= "" then
		cache[src] = id
		return id
	end
	return nil, "getcustomasset failed: " .. tostring(id)
end

-- GIF playback ------------------------------------------------------------------
-- Frames are decoded once per (file, size) and shared by every image showing that GIF.
local gifs = {}                                -- key -> entry
local players = {} -- inst -> player (strong: removed by the Destroying hook in stopPlayer)
local tokens = setmetatable({}, { __mode = "k" })  -- inst -> apply counter
local driver = nil

local function setFrame(inst, frame)
	if type(frame) == "string" then
		inst.Image = frame
	else
		inst.ImageContent = Content.fromObject(frame) -- EditableImage
	end
end

local function freeEntry(entry)
	if entry.Refs > 0 or not entry.Ready then return end
	gifs[entry.Key] = nil
	for _, f in ipairs(entry.Frames) do
		if type(f) ~= "string" then pcall(function() f:Destroy() end) end
	end
	table.clear(entry.Frames)
end

local function stopPlayer(inst)
	local p = players[inst]
	if not p then return end
	players[inst] = nil
	if p.DestroyConn then p.DestroyConn:Disconnect() end
	local entry = p.Entry
	entry.Refs = entry.Refs - 1
	if entry.Refs <= 0 then
		task.delay(15, freeEntry, entry) -- keep briefly in case the same GIF comes back
	end
end

local function ensureDriver()
	if driver then return end
	driver = RunService.Heartbeat:Connect(function(dt)
		local any = false
		for inst, p in pairs(players) do
			any = true
			if inst.Parent ~= nil and p.Entry.Ready and #p.Entry.Frames > 1 then
				local entry = p.Entry
				p.Acc = p.Acc + dt
				local changed = false
				local guard = 0
				while p.Acc >= entry.Delays[p.Index] and guard < 8 do
					p.Acc = p.Acc - entry.Delays[p.Index]
					p.Index = p.Index % #entry.Frames + 1
					changed = true
					guard = guard + 1
				end
				if guard >= 8 then p.Acc = 0 end
				if changed and inst.Visible then setFrame(inst, entry.Frames[p.Index]) end
			end
		end
		if not any then
			driver:Disconnect()
			driver = nil
		end
	end)
end

local editableOk = nil -- nil = untested, true/false after the first try
local function newEditable(w, h)
	if editableOk == false or Assets.GifSettings.UseEditableImage == false then return nil end
	local ok, img = pcall(function()
		return game:GetService("AssetService"):CreateEditableImage({ Size = Vector2.new(w, h) })
	end)
	if ok and img then
		editableOk = true
		return img
	end
	if editableOk == nil then editableOk = false end
	return nil
end

-- decode into EditableImages, or PNG files when EditableImage is not available
local function decodeEntry(entry, data, path, onFirst)
	local settings = Assets.GifSettings
	local opts = { MaxSize = entry.MaxSize, MaxFrames = settings.MaxFrames, Budget = settings.Budget }
	local probe = newEditable(1, 1)
	local useFiles = probe == nil
	if probe then probe:Destroy() end
	local getcustomasset, writefile = fn("getcustomasset"), fn("writefile")
	local folder = Assets.Folder .. "/gif_" .. hash(path) .. "_" .. entry.MaxSize
	local metaPath = folder .. "/frames.txt"

	if useFiles then
		if not (getcustomasset and writefile) then return false, "no EditableImage and no getcustomasset" end
		-- decoded before: reuse the PNG frames
		local readfile = fn("readfile")
		if readfile and exists(metaPath) then
			local meta = readfile(metaPath)
			local delays = {}
			for d in meta:gmatch("[^,]+") do table.insert(delays, tonumber(d) or 0.1) end
			for i = 1, #delays do
				local ok, id = pcall(getcustomasset, folder .. "/" .. i .. ".png")
				if not ok then delays = nil break end
				entry.Frames[i] = id
				if i == 1 then onFirst(id) end
			end
			if delays then
				entry.Delays = delays
				return true
			end
			table.clear(entry.Frames)
		end
		ensureFolder()
		pcall(fn("makefolder"), folder)
	end

	local failed = false
	local sliceStart = os.clock()
	local function yield()
		if os.clock() - sliceStart > settings.Budget then
			task.wait()
			sliceStart = os.clock()
		end
	end
	local info, err = Gif.Decode(data, opts, function(canvas, w, h, delay, index)
		if failed then return end
		entry.Delays[index] = delay
		if not useFiles then
			local img = newEditable(w, h)
			if not img then failed = true return end -- memory budget reached: play what we have
			img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), canvas)
			entry.Frames[index] = img
		else
			local png = Gif.EncodePNG(canvas, w, h, yield)
			local file = folder .. "/" .. index .. ".png"
			local ok = pcall(writefile, file, png)
			local okA, id = false, nil
			if ok then okA, id = pcall(getcustomasset, file) end
			if not okA then failed = true return end
			entry.Frames[index] = id
		end
		if index == 1 then onFirst(entry.Frames[1]) end
	end)
	if not info then return false, err end
	-- drop delays of frames that could not be stored
	for i = #entry.Delays, #entry.Frames + 1, -1 do table.remove(entry.Delays, i) end
	if useFiles and #entry.Frames > 0 then
		local parts = {}
		for i, d in ipairs(entry.Delays) do parts[i] = tostring(d) end
		pcall(writefile, metaPath, table.concat(parts, ","))
		-- make sure every frame is loaded before swapping between them
		pcall(function()
			local probes = {}
			for _, id in ipairs(entry.Frames) do
				local l = Instance.new("ImageLabel")
				l.Image = id
				table.insert(probes, l)
			end
			game:GetService("ContentProvider"):PreloadAsync(probes)
		end)
	end
	entry.Info = info
	return #entry.Frames > 0, "no frames decoded"
end

-- Plays a GIF (local file path) on an ImageLabel/ImageButton. Yields while decoding.
function Assets.PlayGif(inst, path, token)
	local size = Assets.GifSettings.MaxSize
	local key = path .. "#" .. size
	local entry = gifs[key]
	if not entry then
		entry = { Key = key, Frames = {}, Delays = {}, Refs = 0, Ready = false, MaxSize = size }
		gifs[key] = entry
		local readfile = fn("readfile")
		local okR, data = pcall(readfile, path)
		if not okR or type(data) ~= "string" then
			gifs[key] = nil
			return false, "could not read " .. path
		end
		local ok, err = decodeEntry(entry, data, path, function(first)
			if tokens[inst] == token then setFrame(inst, first) end
		end)
		entry.Ready = true
		if not ok then
			gifs[key] = nil
			return false, err
		end
	else
		local t = os.clock()
		while not entry.Ready and os.clock() - t < 120 do task.wait(0.1) end
		if not entry.Ready or #entry.Frames == 0 then return false, "GIF failed to load" end
	end
	if tokens[inst] ~= token then return true end
	stopPlayer(inst)
	entry.Refs = entry.Refs + 1
	local player = { Entry = entry, Index = 1, Acc = 0 }
	-- free the frames when the image is destroyed (directly or with an ancestor)
	player.DestroyConn = inst.Destroying:Connect(function() stopPlayer(inst) end)
	players[inst] = player
	setFrame(inst, entry.Frames[1])
	ensureDriver()
	return true
end

-- Stop GIF playback on an instance (does not clear its image)
function Assets.Stop(inst)
	tokens[inst] = (tokens[inst] or 0) + 1
	stopPlayer(inst)
end

local function isGifPath(path)
	return type(path) == "string" and path:lower():sub(-4) == ".gif"
end

-- Apply a source to an ImageLabel/ImageButton property without blocking the caller.
-- Animated GIFs play automatically. onDone(ok, err) runs once the image (or first GIF frame) is set.
function Assets.Apply(inst, src, prop, onDone)
	prop = prop or "Image"
	local token = (tokens[inst] or 0) + 1
	tokens[inst] = token
	stopPlayer(inst)
	if src == nil or src == "" then
		inst[prop] = ""
		if onDone then onDone(false, "empty source") end
		return
	end
	if Assets.IsDirect(src) then
		inst[prop] = direct(src)
		if onDone then onDone(true) end
		return
	end
	task.spawn(function()
		local path, err = Assets.Fetch(src, "image")
		if tokens[inst] ~= token then return end
		local ok = false
		if path and isGifPath(path) then
			ok, err = Assets.PlayGif(inst, path, token)
		elseif path then
			local id
			id, err = Assets.Resolve(src, "image")
			if id and tokens[inst] == token then inst[prop] = id end
			ok = id ~= nil
		end
		if not ok then warn("[VeltroxUI] image '" .. tostring(src):sub(1, 90) .. "': " .. tostring(err)) end
		if onDone and tokens[inst] == token then onDone(ok, err) end
	end)
end

-- Animated image inside `frame` from separate images or a spritesheet:
--   { Frames = { src1, src2, ... }, FPS = 12 }                         -- separate images
--   { Sheet = src, Columns = 5, Rows = 4, Count = 20, FPS = 15 }       -- one spritesheet
-- (A plain .gif source works anywhere an image does; this is for hand-made animations.)
-- Returns a controller with :Stop().
function Assets.Animate(frame, anim, props)
	props = props or {}
	local controller = { Running = true }
	local fps = math.max(tonumber(anim.FPS) or 12, 1)
	local holder = Instance.new("Frame")
	holder.Name = "Animation"
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = true
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = props.ZIndex or 1
	holder.Parent = frame
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.ImageTransparency = props.ImageTransparency or 0
	img.ZIndex = props.ZIndex or 1
	img.Parent = holder
	controller.Holder, controller.Image = holder, img

	if anim.Sheet then
		local cols = math.max(tonumber(anim.Columns) or 1, 1)
		local rows = math.max(tonumber(anim.Rows) or 1, 1)
		local count = math.min(tonumber(anim.Count) or cols * rows, cols * rows)
		img.ScaleType = Enum.ScaleType.Stretch
		img.Size = UDim2.fromScale(cols, rows)
		Assets.Apply(img, anim.Sheet)
		task.spawn(function()
			local i = 0
			while controller.Running and holder.Parent do
				local c, r = i % cols, math.floor(i / cols)
				img.Position = UDim2.fromScale(-c, -r)
				i = (i + 1) % count
				task.wait(1 / fps)
			end
		end)
	elseif type(anim.Frames) == "table" and #anim.Frames > 0 then
		img.ScaleType = props.ScaleType or Enum.ScaleType.Crop
		img.Size = UDim2.fromScale(1, 1)
		task.spawn(function()
			local ids = {}
			for i, src in ipairs(anim.Frames) do
				ids[i] = Assets.Resolve(src, "image")
			end
			pcall(function()
				local list = {}
				for _, id in pairs(ids) do
					local probe = Instance.new("ImageLabel")
					probe.Image = id
					table.insert(list, probe)
				end
				game:GetService("ContentProvider"):PreloadAsync(list)
			end)
			local i = 1
			while controller.Running and holder.Parent do
				if ids[i] then img.Image = ids[i] end
				i = i % #anim.Frames + 1
				task.wait(1 / fps)
			end
		end)
	end

	function controller:Stop()
		self.Running = false
		holder:Destroy()
	end
	return controller
end

-- Free everything (library shutdown)
function Assets.Shutdown()
	for inst in pairs(players) do stopPlayer(inst) end
	if driver then driver:Disconnect() driver = nil end
	for _, entry in pairs(gifs) do
		entry.Refs = 0
		entry.Ready = true
		freeEntry(entry)
	end
end

return Assets
