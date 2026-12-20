--[[
  VeltroxUI v1.8.0 — modern Roblox UI library
  Bundled 2026-12-20 from 33 modules. Do not edit; edit src/ and run `node build.js`.
]]
local __VMODULES, __VCACHE, __VLOADING = {}, {}, {}
local function __vrequire(name)
	local cached = __VCACHE[name]
	if cached ~= nil then return cached end
	local loader = __VMODULES[name]
	if not loader then error("[VeltroxUI] module not found: " .. tostring(name), 2) end
	if __VLOADING[name] then error("[VeltroxUI] circular require: " .. tostring(name), 2) end
	__VLOADING[name] = true
	local result = loader(__vrequire)
	__VLOADING[name] = nil
	if result == nil then result = true end
	__VCACHE[name] = result
	return result
end

__VMODULES["Core/Assets"] = function(require)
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
end

__VMODULES["Core/Config"] = function(require)
-- VeltroxUI / Core / Config
-- Profile-based JSON settings. Uses executor file APIs when present
-- (writefile/readfile/isfile/makefolder/listfiles/delfile), otherwise an in-memory store.

local HttpService = game:GetService("HttpService")

local Config = {}
Config.__index = Config

local memoryStore = {} -- path -> contents (fallback)

local function has(fnName)
	local ok, v = pcall(function() return getfenv(0)[fnName] end)
	return ok and type(v) == "function"
end

local FS = {}

function FS.Available()
	return has("writefile") and has("readfile") and has("isfile")
end

function FS.MakeFolder(path)
	if not FS.Available() then return end
	pcall(function()
		local isfolderFn = has("isfolder") and isfolder or nil
		if has("makefolder") and not (isfolderFn and isfolderFn(path)) then makefolder(path) end
	end)
end

function FS.Write(path, contents)
	if FS.Available() then
		local ok, err = pcall(writefile, path, contents)
		if ok then return true end
		warn("[VeltroxUI] writefile failed, using memory: " .. tostring(err))
	end
	memoryStore[path] = contents
	return true
end

function FS.Read(path)
	if FS.Available() then
		local ok, exists = pcall(isfile, path)
		if ok and exists then
			local ok2, data = pcall(readfile, path)
			if ok2 then return data end
		end
	end
	return memoryStore[path]
end

function FS.Exists(path)
	if FS.Available() then
		local ok, exists = pcall(isfile, path)
		if ok and exists then return true end
	end
	return memoryStore[path] ~= nil
end

function FS.Delete(path)
	local removed = false
	if FS.Available() and has("delfile") then
		local ok, exists = pcall(isfile, path)
		if ok and exists then removed = pcall(delfile, path) end
	end
	if memoryStore[path] then
		memoryStore[path] = nil
		removed = true
	end
	return removed
end

function FS.List(folder)
	local out, seen = {}, {}
	if FS.Available() and has("listfiles") then
		local ok, files = pcall(listfiles, folder)
		if ok and type(files) == "table" then
			for _, f in ipairs(files) do
				local name = tostring(f):gsub("\\", "/"):match("([^/]+)%.json$")
				if name and not seen[name] then
					seen[name] = true
					table.insert(out, name)
				end
			end
		end
	end
	local prefix = folder .. "/"
	for path in pairs(memoryStore) do
		if path:sub(1, #prefix) == prefix then
			local name = path:sub(#prefix + 1):match("^([^/]+)%.json$")
			if name and not seen[name] then
				seen[name] = true
				table.insert(out, name)
			end
		end
	end
	table.sort(out)
	return out
end

Config.FS = FS

-- Serializers per element type ------------------------------------------------
local Serializers = {
	-- "#RRGGBB", or "#RRGGBBTT" with how see-through it is (00 solid - FF clear)
	Colorpicker = {
		Encode = function(v)
			local t
			if type(v) == "table" then v, t = v.Color, v.Transparency end
			if typeof(v) ~= "Color3" then return nil end
			local hex = string.format("#%02X%02X%02X", math.floor(v.R * 255 + 0.5), math.floor(v.G * 255 + 0.5), math.floor(v.B * 255 + 0.5))
			if tonumber(t) then hex = hex .. string.format("%02X", math.floor(math.clamp(t, 0, 1) * 255 + 0.5)) end
			return hex
		end,
		Decode = function(v)
			if type(v) ~= "string" then return nil end
			local hex = v:gsub("#", "")
			if #hex ~= 6 and #hex ~= 8 then return nil end
			local c = Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
			if #hex == 8 then return { Color = c, Transparency = (tonumber(hex:sub(7, 8), 16) or 0) / 255 } end
			return c
		end,
	},
	Keybind = {
		Encode = function(v)
			if typeof(v) == "EnumItem" then return v.Name end
			return v
		end,
		Decode = function(v) return v end,
	},
}

local function encode(kind, value)
	local s = Serializers[kind]
	if s then return s.Encode(value) end
	return value
end

local function decode(kind, value)
	local s = Serializers[kind]
	if s then return s.Decode(value) end
	return value
end

-- Manager ---------------------------------------------------------------------
-- library: VeltroxUI library (for Flags); folder: root folder name
function Config.new(library, folder)
	local self = setmetatable({}, Config)
	self.Library = library
	self.Folder = folder or "VeltroxUI"
	self.ConfigFolder = self.Folder .. "/configs"
	self.Persistent = FS.Available()
	FS.MakeFolder(self.Folder)
	FS.MakeFolder(self.ConfigFolder)
	return self
end

function Config:_path(name)
	name = tostring(name or "default"):gsub("[^%w%-%_ ]", "")
	if name == "" then name = "default" end
	return self.ConfigFolder .. "/" .. name .. ".json", name
end

function Config:Serialize()
	local data = { __veltrox = 1, flags = {} }
	for flag, element in pairs(self.Library.Flags) do
		if element.Get and element.Save ~= false then
			local ok, value = pcall(function()
				if element.SaveValue then return element:SaveValue() end
				return element:Get()
			end)
			if ok and value ~= nil then
				data.flags[flag] = { type = element.Type, value = encode(element.Type, value) }
			end
		end
	end
	return HttpService:JSONEncode(data)
end

function Config:Apply(json)
	local ok, data = pcall(function() return HttpService:JSONDecode(json) end)
	if not ok or type(data) ~= "table" or type(data.flags) ~= "table" then return false, "invalid config" end
	local applied = 0
	for flag, entry in pairs(data.flags) do
		local element = self.Library.Flags[flag]
		if element and element.Set and type(entry) == "table" then
			local value = decode(entry.type or element.Type, entry.value)
			if value ~= nil then
				local okSet = pcall(function() element:Set(value) end)
				if okSet then applied = applied + 1 end
			end
		end
	end
	return true, applied
end

function Config:Save(name)
	local path, clean = self:_path(name)
	local ok, json = pcall(function() return self:Serialize() end)
	if not ok then return false, tostring(json) end
	FS.Write(path, json)
	return true, clean
end

function Config:Load(name)
	local path, clean = self:_path(name)
	local json = FS.Read(path)
	if not json then return false, "config '" .. clean .. "' not found" end
	return self:Apply(json)
end

function Config:Delete(name)
	local path = self:_path(name)
	local removed = FS.Delete(path)
	if self:GetAutoLoad() == select(2, self:_path(name)) then self:SetAutoLoad(nil) end
	return removed
end

function Config:Exists(name)
	return FS.Exists((self:_path(name)))
end

function Config:List()
	return FS.List(self.ConfigFolder)
end

function Config:SetAutoLoad(name)
	local path = self.Folder .. "/autoload.txt"
	if name == nil or name == "" then
		FS.Delete(path)
		return true
	end
	local _, clean = self:_path(name)
	FS.Write(path, clean)
	return true
end

function Config:GetAutoLoad()
	local v = FS.Read(self.Folder .. "/autoload.txt")
	if type(v) == "string" and v ~= "" then return v end
	return nil
end

function Config:AutoLoad()
	local name = self:GetAutoLoad()
	if name and self:Exists(name) then
		return self:Load(name)
	end
	return false, "no autoload config"
end

return Config
end

__VMODULES["Core/Gif"] = function(require)
-- VeltroxUI / Core / Gif
-- Pure Luau GIF decoder (GIF87a/89a: global/local palettes, transparency, interlace, disposal 0-3)
-- plus a minimal PNG writer, used to play animated GIFs where Roblox cannot.
-- Frames are composited straight at the output size (nearest neighbour) to keep it cheap,
-- and the decoder yields on a time budget so the game keeps running smoothly.

local Gif = {}

local readu8, writeu8 = buffer.readu8, buffer.writeu8
local readu16, writeu16 = buffer.readu16, buffer.writeu16
local writeu32 = buffer.writeu32
local band, bor, bxor = bit32.band, bit32.bor, bit32.bxor
local lshift, rshift = bit32.lshift, bit32.rshift

function Gif.IsGif(data)
	return type(data) == "string" and data:sub(1, 4) == "GIF8"
end

local function skipBlocks(buf, pos, size)
	while pos < size do
		local len = readu8(buf, pos)
		pos = pos + 1
		if len == 0 then break end
		pos = pos + len
	end
	return pos
end

-- palette as 1-based array of packed little-endian RGBA u32 values
local function readPalette(buf, pos, count)
	local pal = table.create(256, 0xFF000000)
	for i = 1, count do
		local o = pos + (i - 1) * 3
		pal[i] = readu8(buf, o) + readu8(buf, o + 1) * 256 + readu8(buf, o + 2) * 65536 + 0xFF000000
	end
	return pal
end

-- Walk the file once: frame offsets, delays, disposal and transparency.
local function scan(buf, size)
	if size < 13 or buffer.readstring(buf, 0, 4) ~= "GIF8" then return nil, "not a GIF" end
	local info = { Width = readu16(buf, 6), Height = readu16(buf, 8), Frames = {} }
	local packed = readu8(buf, 10)
	local pos = 13
	if band(packed, 0x80) ~= 0 then
		local n = lshift(1, band(packed, 7) + 1)
		info.Palette = readPalette(buf, pos, n)
		pos = pos + n * 3
	end
	local gce = nil
	while pos < size do
		local b = readu8(buf, pos)
		if b == 0x21 then
			local label = readu8(buf, pos + 1)
			if label == 0xF9 and pos + 7 < size then
				local p = readu8(buf, pos + 3)
				gce = {
					Disposal = band(rshift(p, 2), 7),
					Transparent = band(p, 1) ~= 0 and readu8(buf, pos + 6) or nil,
					Delay = readu16(buf, pos + 4),
				}
			end
			pos = skipBlocks(buf, pos + 2, size)
		elseif b == 0x2C then
			if pos + 10 > size then break end
			local frame = {
				Offset = pos,
				Delay = gce and gce.Delay or 0,
				Disposal = gce and gce.Disposal or 0,
				Transparent = gce and gce.Transparent or nil,
			}
			local fp = readu8(buf, pos + 9)
			local p = pos + 10
			if band(fp, 0x80) ~= 0 then p = p + lshift(1, band(fp, 7) + 1) * 3 end
			p = p + 1 -- LZW minimum code size
			pos = skipBlocks(buf, p, size)
			table.insert(info.Frames, frame)
			gce = nil
		elseif b == 0x3B then
			break
		else
			break -- unknown block: stop at what we have
		end
	end
	if #info.Frames == 0 then return nil, "GIF has no frames" end
	return info
end
Gif.Scan = function(data)
	local buf = buffer.fromstring(data)
	return scan(buf, buffer.len(buf))
end

-- shared work buffers
local prefix = buffer.create(4096 * 2)
local suffix = buffer.create(4096)
local stack = buffer.create(4097)

-- LZW decode `srcLen` bytes of `src` into `out` (palette indices). Returns pixels written.
local function lzw(src, srcLen, minCode, out, npix, yield)
	if minCode < 2 or minCode > 11 then return 0 end
	local clear = lshift(1, minCode)
	local eoi = clear + 1
	local codeSize = minCode + 1
	local codeMask = lshift(1, codeSize) - 1
	local nextCode = eoi + 1
	local prev = -1
	local first = 0
	local bits, nbits, ip, op = 0, 0, 0, 0
	local check = 16384
	for i = 0, clear - 1 do writeu8(suffix, i, i) end
	while op < npix do
		while nbits < codeSize do
			if ip >= srcLen then return op end
			bits = bits + lshift(readu8(src, ip), nbits)
			ip = ip + 1
			nbits = nbits + 8
		end
		local code = band(bits, codeMask)
		bits = rshift(bits, codeSize)
		nbits = nbits - codeSize
		if code == clear then
			codeSize = minCode + 1
			codeMask = lshift(1, codeSize) - 1
			nextCode = eoi + 1
			prev = -1
		elseif code == eoi then
			break
		elseif prev == -1 then
			if code >= clear then return op end
			writeu8(out, op, code)
			op = op + 1
			first = code
			prev = code
		else
			if code > nextCode then return op end -- corrupt stream
			local inCode = code
			local sp = 0
			if code == nextCode then
				writeu8(stack, 0, first)
				sp = 1
				code = prev
			end
			while code >= clear do
				if sp >= 4096 then return op end
				writeu8(stack, sp, readu8(suffix, code))
				sp = sp + 1
				code = readu16(prefix, code * 2)
			end
			first = code
			writeu8(stack, sp, first)
			sp = sp + 1
			if op + sp > npix then sp = sp - (op + sp - npix) end
			while sp > 0 do
				sp = sp - 1
				writeu8(out, op, readu8(stack, sp))
				op = op + 1
			end
			if nextCode < 4096 then
				writeu16(prefix, nextCode * 2, prev)
				writeu8(suffix, nextCode, first)
				nextCode = nextCode + 1
				if nextCode > codeMask and codeSize < 12 then
					codeSize = codeSize + 1
					codeMask = lshift(1, codeSize) - 1
				end
			end
			prev = inCode
		end
		if op >= check then
			check = op + 16384
			yield()
		end
	end
	return op
end

-- Decode(data, opts, onFrame) -> info | nil, err
--   opts.MaxSize   longest output side in pixels (default 400)
--   opts.MaxFrames frames kept; extra frames are merged into the kept ones (default 100)
--   opts.Budget    seconds of work per game frame before yielding (default 0.006)
--   onFrame(canvas, width, height, delaySeconds, index, count): canvas is RGBA, reused, copy it
function Gif.Decode(data, opts, onFrame)
	opts = opts or {}
	local buf = buffer.fromstring(data)
	local size = buffer.len(buf)
	local info, err = scan(buf, size)
	if not info then return nil, err end

	local W, H = info.Width, info.Height
	if W < 1 or H < 1 then return nil, "bad GIF size" end
	local maxSize = math.max(tonumber(opts.MaxSize) or 400, 16)
	local scale = math.min(1, maxSize / math.max(W, H))
	local ow, oh = math.max(1, math.floor(W * scale + 0.5)), math.max(1, math.floor(H * scale + 0.5))
	info.OutWidth, info.OutHeight = ow, oh

	-- which frames to keep and how long each one stays up
	local total = #info.Frames
	local maxFrames = math.max(tonumber(opts.MaxFrames) or 100, 1)
	local step = math.max(1, math.ceil(total / maxFrames))
	local kept, delays = {}, {}
	for i = 1, total, step do
		local d = 0
		for j = i, math.min(i + step - 1, total) do
			local fd = info.Frames[j].Delay
			d = d + ((fd and fd >= 2) and fd or 10) -- browsers treat 0-1 as 10 (100 ms)
		end
		kept[i] = #delays + 1
		table.insert(delays, d / 100)
	end
	info.Delays = delays
	info.Count = #delays

	-- output -> source pixel maps
	local srcX, srcY = table.create(ow, 0), table.create(oh, 0)
	for x = 0, ow - 1 do srcX[x + 1] = math.min(W - 1, math.floor((x + 0.5) * W / ow)) end
	for y = 0, oh - 1 do srcY[y + 1] = math.min(H - 1, math.floor((y + 0.5) * H / oh)) end

	local canvas = buffer.create(ow * oh * 4)
	local saved = nil
	local indices = buffer.create(math.max(W * H, 1))
	local lzwData = buffer.create(65536)

	local budget = tonumber(opts.Budget) or 0.006
	local sliceStart = os.clock()
	local function yield()
		if os.clock() - sliceStart > budget then
			task.wait()
			sliceStart = os.clock()
		end
	end

	local function outRange(f0, f1, map, n)
		-- first/last output coordinate whose source lies in [f0, f1)
		local a, b = nil, nil
		for i = 1, n do
			local s = map[i]
			if s >= f0 and s < f1 then
				if not a then a = i end
				b = i
			elseif a then
				break
			end
		end
		return a, b
	end

	local function clearRect(fx, fy, fw, fh)
		local x0, x1 = outRange(fx, fx + fw, srcX, ow)
		local y0, y1 = outRange(fy, fy + fh, srcY, oh)
		if not x0 or not y0 then return end
		for oy = y0, y1 do
			buffer.fill(canvas, ((oy - 1) * ow + (x0 - 1)) * 4, 0, (x1 - x0 + 1) * 4)
		end
	end

	local prevFrame = nil
	for i, frame in ipairs(info.Frames) do
		-- dispose the previous frame
		if prevFrame then
			if prevFrame.Disposal == 2 then
				clearRect(prevFrame.X, prevFrame.Y, prevFrame.W, prevFrame.H)
			elseif prevFrame.Disposal == 3 and saved then
				buffer.copy(canvas, 0, saved)
			end
		end

		local pos = frame.Offset
		local fx, fy = readu16(buf, pos + 1), readu16(buf, pos + 3)
		local fw, fh = readu16(buf, pos + 5), readu16(buf, pos + 7)
		local fp = readu8(buf, pos + 9)
		frame.X, frame.Y, frame.W, frame.H = fx, fy, fw, fh
		pos = pos + 10
		local palette = info.Palette
		if band(fp, 0x80) ~= 0 then
			local n = lshift(1, band(fp, 7) + 1)
			palette = readPalette(buf, pos, n)
			pos = pos + n * 3
		end
		palette = palette or readPalette(buf, 0, 0)
		local interlaced = band(fp, 0x40) ~= 0
		local minCode = readu8(buf, pos)
		pos = pos + 1

		-- gather the data sub-blocks into one buffer
		local len, p = 0, pos
		while p < size do
			local l = readu8(buf, p)
			if l == 0 then break end
			len = len + l
			p = p + l + 1
		end
		if len > buffer.len(lzwData) then lzwData = buffer.create(len) end
		local w = 0
		p = pos
		while p < size do
			local l = readu8(buf, p)
			if l == 0 then break end
			buffer.copy(lzwData, w, buf, p + 1, math.min(l, size - p - 1))
			w = w + l
			p = p + l + 1
		end

		local npix = fw * fh
		if frame.Disposal == 3 then
			saved = saved or buffer.create(ow * oh * 4)
			buffer.copy(saved, 0, canvas)
		end

		if npix > 0 then
			if npix > buffer.len(indices) then indices = buffer.create(npix) end
			local got = lzw(lzwData, len, minCode, indices, npix, yield)
			local transparent = frame.Transparent
			if got < npix then buffer.fill(indices, got, transparent or 0, npix - got) end

			-- decoded row -> image row (interlace)
			local rowOf = nil
			if interlaced then
				rowOf = table.create(fh, 0)
				local r = 0
				for _, pass in ipairs({ { 0, 8 }, { 4, 8 }, { 2, 4 }, { 1, 2 } }) do
					for y = pass[1], fh - 1, pass[2] do
						rowOf[y + 1] = r
						r = r + 1
					end
				end
			end

			local x0, x1 = outRange(fx, fx + fw, srcX, ow)
			local y0, y1 = outRange(fy, fy + fh, srcY, oh)
			if x0 and y0 then
				local tIndex = transparent or -1
				for oy = y0, y1 do
					local row = srcY[oy] - fy
					if rowOf then row = rowOf[row + 1] end
					local base = row * fw - fx
					local out = ((oy - 1) * ow) * 4
					if oy % 32 == 0 then yield() end
					for ox = x0, x1 do
						local idx = readu8(indices, base + srcX[ox])
						if idx ~= tIndex then
							writeu32(canvas, out + (ox - 1) * 4, palette[idx + 1])
						end
					end
				end
			end
		end

		local k = kept[i]
		if k then onFrame(canvas, ow, oh, delays[k], k, info.Count) end
		prevFrame = frame
		yield()
	end
	return info
end

-- PNG writer (stored deflate: no compression, but tiny and fast) ----------------
local crcTable = table.create(256, 0)
for n = 0, 255 do
	local c = n
	for _ = 1, 8 do
		if band(c, 1) == 1 then c = bxor(0xEDB88320, rshift(c, 1)) else c = rshift(c, 1) end
	end
	crcTable[n + 1] = c
end

local function crc32(buf, off, len, yield)
	local c = 0xFFFFFFFF
	local i, last = off, off + len - 1
	while i <= last do
		local stop = math.min(last, i + 32767)
		for j = i, stop do
			c = bxor(crcTable[band(bxor(c, readu8(buf, j)), 255) + 1], rshift(c, 8))
		end
		i = stop + 1
		if yield then yield() end
	end
	return bxor(c, 0xFFFFFFFF)
end

local function be32(buf, off, v)
	writeu8(buf, off, band(rshift(v, 24), 255))
	writeu8(buf, off + 1, band(rshift(v, 16), 255))
	writeu8(buf, off + 2, band(rshift(v, 8), 255))
	writeu8(buf, off + 3, band(v, 255))
end

function Gif.EncodePNG(canvas, w, h, yield)
	local stride = w * 4 + 1
	local rawLen = stride * h
	local raw = buffer.create(rawLen)
	for y = 0, h - 1 do
		buffer.copy(raw, y * stride + 1, canvas, y * w * 4, w * 4)
	end
	-- adler32
	local a, b = 1, 0
	local i = 0
	while i < rawLen do
		local n = math.min(5552, rawLen - i)
		for j = i, i + n - 1 do
			a = a + readu8(raw, j)
			b = b + a
		end
		a = a % 65521
		b = b % 65521
		i = i + n
		if yield then yield() end
	end
	local blocks = math.max(1, math.ceil(rawLen / 65535))
	local zlen = 2 + rawLen + blocks * 5 + 4
	local total = 8 + 25 + (12 + zlen) + 12
	local out = buffer.create(total)
	buffer.writestring(out, 0, "\137PNG\r\n\26\n")
	-- IHDR
	be32(out, 8, 13)
	buffer.writestring(out, 12, "IHDR")
	be32(out, 16, w)
	be32(out, 20, h)
	writeu8(out, 24, 8) -- bit depth
	writeu8(out, 25, 6) -- RGBA
	writeu8(out, 26, 0)
	writeu8(out, 27, 0)
	writeu8(out, 28, 0)
	be32(out, 29, crc32(out, 12, 17))
	-- IDAT
	local p = 33
	be32(out, p, zlen)
	buffer.writestring(out, p + 4, "IDAT")
	local d = p + 8
	writeu8(out, d, 0x78)
	writeu8(out, d + 1, 0x01)
	d = d + 2
	local src = 0
	for blk = 1, blocks do
		local n = math.min(65535, rawLen - src)
		writeu8(out, d, blk == blocks and 1 or 0)
		writeu16(out, d + 1, n)
		writeu16(out, d + 3, bxor(n, 0xFFFF))
		buffer.copy(out, d + 5, raw, src, n)
		d = d + 5 + n
		src = src + n
	end
	be32(out, d, bor(lshift(b, 16), a))
	d = d + 4
	be32(out, d, crc32(out, p + 4, zlen + 4, yield))
	if yield then yield() end
	d = d + 4
	-- IEND
	be32(out, d, 0)
	buffer.writestring(out, d + 4, "IEND")
	be32(out, d + 8, crc32(out, d + 4, 4))
	return buffer.tostring(out)
end

return Gif
end

__VMODULES["Core/Icons"] = function(require)
-- VeltroxUI / Core / Icons
-- Resolves icon names ("home", "lucide:settings", "solar:music", ...), asset ids
-- (12345, "rbxassetid://12345") and URLs into image data. Unknown icons never
-- render as a broken image: they fall back to a themed glyph.

local Theme = require("Core/Theme")
local Assets = require("Core/Assets")

local Icons = {}

Icons.DefaultType = "lucide"
Icons.Types = { lucide = true, craft = true, geist = true, solar = true }
Icons.RemoteEnabled = true
Icons.RemoteSource = "https://raw.githubusercontent.com/Footagesus/Icons/main/Main-v2.lua"
Icons.Custom = {} -- [ "type:name" or "name" ] = "rbxassetid://..." or { Image, ImageRectSize, ImageRectOffset }

-- Monochrome glyph fallbacks for common names (used when no image source resolves).
Icons.Glyphs = {
	home = "⌂", house = "⌂", settings = "⚙", cog = "⚙", gear = "⚙", music = "♪", ["music-2"] = "♫",
	["list-music"] = "♫", palette = "◐", save = "▣", folder = "▤", ["folder-open"] = "▤",
	play = "▶", pause = "❚❚", ["skip-forward"] = "»", ["skip-back"] = "«", ["fast-forward"] = "»",
	rewind = "«", ["repeat"] = "↻", ["repeat-1"] = "↻", shuffle = "⇄", volume = "♪", ["volume-1"] = "♪",
	["volume-2"] = "♪", ["volume-x"] = "×", check = "✓", ["check-circle"] = "✓", x = "✕", close = "✕",
	plus = "+", minus = "−", lock = "⊘", unlock = "○", search = "⌕", info = "i", user = "☺",
	users = "☺", star = "★", heart = "♥", bell = "◔", zap = "ϟ", bolt = "ϟ", sword = "⚔", swords = "⚔",
	shield = "⛨", eye = "◉", ["eye-off"] = "◎", trash = "✕", ["trash-2"] = "✕", copy = "❐",
	download = "↓", upload = "↑", refresh = "↻", ["refresh-cw"] = "↻", ["rotate-ccw"] = "↺",
	["chevron-down"] = "⌄", ["chevron-up"] = "⌃", ["chevron-right"] = "›", ["chevron-left"] = "‹",
	["arrow-right"] = "→", ["arrow-left"] = "←", sun = "☼", moon = "☾", keyboard = "⌨", link = "∞",
	["mouse-pointer-click"] = "➚", pointer = "➚", sparkles = "✦", crown = "♛", flag = "⚑", snowflake = "✻",
	["sliders-horizontal"] = "≡", sliders = "≡", ["toggle-right"] = "◑", ["list"] = "≡", menu = "≡",
	["layout-grid"] = "▦", grid = "▦", box = "▢", package = "▢", code = "‹›", terminal = ">_",
	globe = "◍", map = "◫", ["map-pin"] = "⌖", target = "◎", crosshair = "⌖", activity = "∿",
	["bar-chart"] = "▥", ["chart-bar"] = "▥", clock = "◷", timer = "◷", gamepad = "◈", ["gamepad-2"] = "◈",
	coins = "◎", gift = "▣", ["message-circle"] = "◌", discord = "◌", github = "◌", ["text-cursor-input"] = "I",
	type = "T", pipette = "◢", brush = "◢", droplet = "◖", image = "▨", disc = "◉", ["disc-3"] = "◉",
	headphones = "◠", radio = "◉", ["log-out"] = "⇥", power = "⏻", ["alert-triangle"] = "!", ["triangle-alert"] = "!",
	["circle-alert"] = "!", ["alert-circle"] = "!", ["circle-check"] = "✓", ["circle-x"] = "✕", ["badge-check"] = "✓",
}

-- Common names that the icon packs spell differently.
Icons.Aliases = {
	home = "house", gear = "settings", cog = "settings", close = "x", ["check-circle"] = "circle-check",
	["alert-triangle"] = "triangle-alert", ["alert-circle"] = "circle-alert", ["x-circle"] = "circle-x",
	["bar-chart"] = "chart-bar", ["refresh"] = "refresh-cw", ["trash"] = "trash-2", ["gamepad"] = "gamepad-2",
}

local remote = nil
local remoteTried = false
local remoteLoading = false

local function tryLoadRemote()
	if remoteLoading then
		local t = os.clock()
		while remoteLoading and os.clock() - t < 6 do task.wait() end
		return remote
	end
	if remoteTried then return remote end
	remoteTried = true
	if not Icons.RemoteEnabled or type(loadstring) ~= "function" then return nil end
	remoteLoading = true
	local ok, mod = pcall(function()
		local src = game:HttpGet(Icons.RemoteSource)
		local fn = loadstring(src)
		return fn and fn()
	end)
	if ok and type(mod) == "table" then
		remote = mod
		pcall(function()
			if type(mod.SetIconsType) == "function" then mod.SetIconsType(Icons.DefaultType) end
		end)
	end
	remoteLoading = false
	return remote
end

-- Normalize whatever a provider returns into { Image, ImageRectSize, ImageRectOffset }.
local function normalize(data)
	if data == nil then return nil end
	if type(data) == "string" then
		if data == "" then return nil end
		return { Image = data }
	end
	if type(data) == "number" then
		return { Image = "rbxassetid://" .. tostring(data) }
	end
	if type(data) ~= "table" then return nil end
	local image = data.Image or data.image or data.Id or data[1]
	local rect = (type(data[2]) == "table" and data[2]) or data
	if type(image) == "number" then image = "rbxassetid://" .. image end
	if type(image) ~= "string" or image == "" then return nil end
	return {
		Image = image,
		ImageRectSize = rect.ImageRectSize or rect.RectSize,
		ImageRectOffset = rect.ImageRectOffset or rect.ImageRectPosition or rect.RectOffset,
	}
end

local function fromRemote(name, iconType)
	local mod = tryLoadRemote()
	if not mod then return nil end
	local attempts = {
		function() return mod.Icon2 and mod.Icon2(name, iconType, true) end,
		function() return mod.Icon and mod.Icon(name, iconType) end,
		function() return mod.GetIcon and mod.GetIcon(name, iconType) end,
		function() return mod.Icons and mod.Icons[iconType] and mod.Icons[iconType][name] end,
		function() return mod[iconType] and mod[iconType][name] end,
	}
	for _, attempt in ipairs(attempts) do
		local ok, res = pcall(attempt)
		if ok and res then
			local n = normalize(res)
			if n then return n end
		end
	end
	return nil
end

-- Parse into (kind, value, type, name). kind: "asset" | "named"
function Icons.Parse(icon)
	if icon == nil or icon == "" then return nil end
	if type(icon) == "number" then return "asset", "rbxassetid://" .. tostring(icon) end
	if type(icon) ~= "string" then return nil end
	if icon:match("^%d+$") then return "asset", "rbxassetid://" .. icon end
	if icon:match("^rbxassetid://") or icon:match("^rbxasset://") or icon:match("^rbxthumb://") or icon:match("^rbxhttp://") then
		return "asset", icon
	end
	-- web URL or executor workspace file (e.g. "MyHub/logo.png"): resolved through Assets
	if icon:match("^https?://") or icon:match("%.png$") or icon:match("%.jpe?g$") then
		return "remote", icon
	end
	local prefix, rest = icon:match("^(%w+):(.+)$")
	if prefix and Icons.Types[prefix:lower()] then
		return "named", nil, prefix:lower(), rest
	end
	return "named", nil, Icons.DefaultType, icon
end

-- Returns image data table or nil (never errors).
function Icons.Get(icon)
	local kind, value, iconType, name = Icons.Parse(icon)
	if not kind then return nil end
	if kind == "asset" then return { Image = value } end
	if kind == "remote" then return nil end
	local custom = Icons.Custom[iconType .. ":" .. name] or Icons.Custom[name]
	if custom then return normalize(custom) end
	local res = fromRemote(name, iconType)
	if not res and Icons.Aliases[name] then res = fromRemote(Icons.Aliases[name], iconType) end
	if not res and iconType ~= Icons.DefaultType then
		res = fromRemote(name, Icons.DefaultType)
	end
	return res
end

function Icons.Register(name, data)
	Icons.Custom[name] = data
end

function Icons.SetType(iconType)
	if Icons.Types[iconType] then
		Icons.DefaultType = iconType
		if remote and type(remote.SetIconsType) == "function" then pcall(remote.SetIconsType, iconType) end
	end
end

function Icons.Glyph(icon)
	if type(icon) ~= "string" then return "•" end
	local _, _, _, name = Icons.Parse(icon)
	name = (name or icon):lower()
	return Icons.Glyphs[name] or Icons.Glyphs[name:gsub("^lucide%-", "")] or name:sub(1, 1):upper()
end

-- Create an icon instance. Always returns a GuiObject (ImageLabel or glyph TextLabel).
-- opts: Size (number|UDim2), Color (theme key or Color3), Parent, Position, AnchorPoint, LayoutOrder, ZIndex
function Icons.Create(icon, opts)
	opts = opts or {}
	local size = opts.Size or 18
	local sizeUDim = typeof(size) == "UDim2" and size or UDim2.fromOffset(size, size)
	local color = opts.Color or "Icon"
	local data = Icons.Get(icon)
	local inst
	if Icons.Parse(icon) == "remote" then
		-- downloaded image: shown untinted once it arrives
		inst = Instance.new("ImageLabel")
		inst.BackgroundTransparency = 1
		inst.ScaleType = Enum.ScaleType.Fit
		inst.Image = ""
		Assets.Apply(inst, icon)
		if opts.ForceTint then
			if typeof(color) == "Color3" then inst.ImageColor3 = color else Theme.Bind(inst, { ImageColor3 = color }) end
		end
	elseif data then
		inst = Instance.new("ImageLabel")
		inst.BackgroundTransparency = 1
		inst.Image = data.Image
		inst.ScaleType = Enum.ScaleType.Fit
		if data.ImageRectSize then inst.ImageRectSize = data.ImageRectSize end
		if data.ImageRectOffset then inst.ImageRectOffset = data.ImageRectOffset end
		local kind = Icons.Parse(icon)
		local isTinted = opts.Tint ~= false and not (kind == "asset" and opts.Tint == nil and not opts.ForceTint)
		if isTinted then
			if typeof(color) == "Color3" then inst.ImageColor3 = color else Theme.Bind(inst, { ImageColor3 = color }) end
		end
	else
		inst = Instance.new("TextLabel")
		inst.BackgroundTransparency = 1
		inst.Text = Icons.Glyph(icon)
		inst.TextScaled = true
		inst.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
		inst.TextXAlignment = Enum.TextXAlignment.Center
		inst.TextYAlignment = Enum.TextYAlignment.Center
		if typeof(color) == "Color3" then inst.TextColor3 = color else Theme.Bind(inst, { TextColor3 = color }) end
	end
	inst.Name = "Icon"
	inst.Size = sizeUDim
	if opts.Position then inst.Position = opts.Position end
	if opts.AnchorPoint then inst.AnchorPoint = opts.AnchorPoint end
	if opts.LayoutOrder then inst.LayoutOrder = opts.LayoutOrder end
	if opts.ZIndex then inst.ZIndex = opts.ZIndex end
	if opts.Parent then inst.Parent = opts.Parent end
	return inst
end

-- Recolor an icon created by Icons.Create (works for both image and glyph variants).
function Icons.SetColor(inst, color)
	if not inst then return end
	local prop = inst:IsA("ImageLabel") and "ImageColor3" or "TextColor3"
	if typeof(color) == "Color3" then
		Theme.Unbind(inst)
		inst[prop] = color
	else
		Theme.Bind(inst, { [prop] = color })
	end
end

-- Preload the remote pack in the background so the first window doesn't wait.
function Icons.Preload()
	task.spawn(tryLoadRemote)
end

return Icons
end

__VMODULES["Core/KeySystem"] = function(require)
-- VeltroxUI key system: a blocking key prompt shown before the window is built.
-- opts:
--   Title, Subtitle, Note, Logo (any asset source), Icon
--   Key        = "KEY" | { "KEY1", "KEY2" }          static keys
--   KeyURL     = "https://.../keys.txt"              remote list (one key per line or comma separated)
--   Validate   = function(key) return ok, message end  custom check (any code you like)
--   Provider   = "workink" | "lootlabs" | "linkvertise" | "api"
--   API        = { URL = "https://my.site/check?key={key}&hwid={hwid}", Method = "GET"|"POST",
--                  Headers = {...}, Body = string|table, Check = function(res, json) return ok, msg end }
--   GetKeyLink = "https://..."                       copied by the "Get Key" button (alias: Link)
--   Discord    = "https://discord.gg/..."            copied by the "Discord" button
--   SaveKey    = true                                remember a valid key (re-checked every run)
--   Folder     = "MyHub"                             where the saved key lives
--   MaxAttempts = number                             close after this many wrong keys

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Assets = require("Core/Assets")

local KeySystem = {}

local function trim(s)
	s = tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")
	return s
end

-- file helpers (executor fs, silently skipped when unavailable)
local function fsCall(name, ...)
	local env = (type(getgenv) == "function" and getgenv()) or {}
	local fn = env[name]
	if type(fn) ~= "function" and type(getfenv) == "function" then fn = getfenv(0)[name] end
	if type(fn) ~= "function" then return nil end
	local ok, res = pcall(fn, ...)
	if ok then return res end
	return nil
end

local function keyPath(opts)
	return tostring(opts.Folder or "VeltroxUI") .. "/key.txt"
end

function KeySystem.LoadSaved(opts)
	local path = keyPath(opts)
	if fsCall("isfile", path) then
		local data = fsCall("readfile", path)
		if data and trim(data) ~= "" then return trim(data) end
	end
	return nil
end

function KeySystem.Save(opts, key)
	local folder = tostring(opts.Folder or "VeltroxUI")
	if not fsCall("isfolder", folder) then fsCall("makefolder", folder) end
	fsCall("writefile", keyPath(opts), key)
end

function KeySystem.ClearSaved(opts)
	local path = keyPath(opts)
	if fsCall("isfile", path) then fsCall("delfile", path) end
end

local remoteCache = {}
local function fetchKeys(url)
	if remoteCache[url] then return remoteCache[url] end
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if not ok or type(body) ~= "string" then return nil end
	local list = {}
	for k in body:gmatch("[^\r\n,]+") do
		k = trim(k)
		if k ~= "" and k:sub(1, 1) ~= "#" then list[k] = true end
	end
	remoteCache[url] = list
	return list
end

local function hwid()
	local fn = rawget(getgenv and getgenv() or {}, "gethwid")
	if type(fn) == "function" then
		local ok, id = pcall(fn)
		if ok and id then return tostring(id) end
	end
	local ok, id = pcall(function() return game:GetService("RbxAnalyticsService"):GetClientId() end)
	return ok and tostring(id) or "unknown"
end
KeySystem.GetHWID = hwid

local function fill(template, key, raw)
	local lp = Players.LocalPlayer
	local enc = function(v)
		if raw then return tostring(v) end
		local ok, r = pcall(HttpService.UrlEncode, HttpService, tostring(v))
		return ok and r or tostring(v)
	end
	return (tostring(template)
		:gsub("{key}", function() return enc(key) end)
		:gsub("{hwid}", function() return enc(hwid()) end)
		:gsub("{userid}", function() return enc(lp and lp.UserId or 0) end)
		:gsub("{username}", function() return enc(lp and lp.Name or "") end)
		:gsub("{placeid}", function() return enc(game.PlaceId) end))
end

local function getRequest()
	local env = (type(getgenv) == "function" and getgenv()) or {}
	return env.request or env.http_request or (env.syn and env.syn.request) or (env.http and env.http.request)
		or (type(request) == "function" and request) or (type(http_request) == "function" and http_request) or nil
end

-- returns statusCode, body
local function httpCall(api, key)
	local url = fill(api.URL or api.Url, key)
	local method = string.upper(api.Method or "GET")
	local req = getRequest()
	if req then
		local headers = {}
		for k, v in pairs(api.Headers or {}) do headers[k] = fill(v, key, true) end
		local body = api.Body
		if type(body) == "table" then
			local filled = {}
			for k, v in pairs(body) do filled[k] = type(v) == "string" and fill(v, key, true) or v end
			body = HttpService:JSONEncode(filled)
			headers["Content-Type"] = headers["Content-Type"] or "application/json"
		elseif type(body) == "string" then
			body = fill(body, key, true)
		end
		local ok, res = pcall(req, { Url = url, Method = method, Headers = headers, Body = method ~= "GET" and body or nil })
		if not ok or type(res) ~= "table" then return nil, tostring(res) end
		return tonumber(res.StatusCode) or 200, tostring(res.Body or "")
	end
	if method ~= "GET" then return nil, "this executor has no request()" end
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if not ok then return nil, tostring(body) end
	return 200, body
end

local function defaultCheck(status, body, json)
	if type(json) == "table" then
		local msg = json.message or json.msg or json.error or json.reason
		for _, f in ipairs({ "valid", "success", "ok", "authorized", "isValid" }) do
			if json[f] ~= nil then return json[f] == true or json[f] == "true" or json[f] == 1, msg end
		end
		if type(json.status) == "string" then
			local st = json.status:lower()
			return st == "valid" or st == "success" or st == "ok" or st == "active", msg
		end
		if type(json.data) == "table" then return defaultCheck(status, body, json.data) end
	end
	local b = trim(body):lower()
	if b == "true" or b == "valid" or b == "ok" or b == "success" or b == "1" then return true end
	return false, (status and status >= 400) and Locale.T("Key server error (%s)", status) or nil
end

KeySystem.Providers = {
	workink = { URL = "https://work.ink/_api/v2/token/isValid/{key}" },
}

local function apiCheck(api, key)
	local status, body = httpCall(api, key)
	if not status then return false, Locale.T("Could not reach the key server") end
	local okJson, json = pcall(HttpService.JSONDecode, HttpService, body)
	if not okJson then json = nil end
	if type(api.Check) == "function" then
		local ok, res, msg = pcall(api.Check, { StatusCode = status, Body = body }, json)
		if not ok then return false, Locale.T("Key check failed: %s", tostring(res)) end
		return res == true, msg
	end
	return defaultCheck(status, body, json)
end
KeySystem.Request = httpCall

-- returns valid:boolean, message:string?
function KeySystem.Check(opts, key)
	key = trim(key)
	if key == "" then return false, Locale.T("Enter a key first") end
	if type(opts.Validate) == "function" then
		local ok, res, msg = pcall(opts.Validate, key)
		if not ok then return false, Locale.T("Key check failed: %s", tostring(res)) end
		if res then return true, msg end
		if opts.Key == nil and opts.KeyURL == nil and opts.API == nil and opts.Provider == nil then return false, msg or Locale.T("Invalid key") end
	end
	local provider = type(opts.Provider) == "string" and opts.Provider:lower():gsub("[%s%.%-_]", "") or nil
	local api = opts.API or (provider and KeySystem.Providers[provider])
	local apiMsg
	if api then
		local ok, msg = apiCheck(api, key)
		if ok then return true, msg end
		apiMsg = msg
	end
	local keys = opts.Key
	if type(keys) == "string" then keys = { keys } end
	if type(keys) == "table" then
		for _, k in ipairs(keys) do
			if trim(k) == key then return true end
		end
	end
	if opts.KeyURL then
		local list = fetchKeys(opts.KeyURL)
		if list and list[key] then return true end
		if not list and not api then return false, Locale.T("Could not reach the key server") end
	end
	return false, apiMsg or Locale.T("Invalid key")
end

local function copy(text)
	local fn = setclipboard or toclipboard or (syn and syn.write_clipboard)
	if type(fn) == "function" then return pcall(fn, text) end
	return false
end

local function button(parent, text, icon, primary, order)
	local btn = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 38),
		ThemeTag = { BackgroundColor3 = primary and "Accent" or "Element" }, Parent = parent,
	})
	Util.Corner(10, btn)
	if not primary then Util.Stroke(btn, "Stroke", 0.9) end
	local inner = Util.New("Frame", {
		BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Parent = btn,
	})
	Util.List(inner, 7, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	if icon then
		Icons.Create(icon, { Size = 16, Color = primary and "AccentText" or "Icon", Parent = inner })
	end
	local label = Util.Label({
		Text = text, TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = primary and "AccentText" or "Text",
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, Parent = inner,
	})
	local base = primary and "Accent" or "Element"
	local hover = primary and function(t) return Util.Darken(t.Accent, -0.08) end or "ElementHover"
	btn.MouseEnter:Connect(function() Theme.Bind(btn, { BackgroundColor3 = hover }) end)
	btn.MouseLeave:Connect(function() Theme.Bind(btn, { BackgroundColor3 = base }) end)
	return btn, label
end

-- Shows the prompt and yields until a valid key (true) or the user closes it (false).
function KeySystem.Prompt(gui, opts)
	opts = opts or {}
	opts.GetKeyLink = opts.GetKeyLink or opts.Link

	if opts.SaveKey then
		local saved = KeySystem.LoadSaved(opts)
		if saved then
			if KeySystem.Check(opts, saved) then return true, saved end
			KeySystem.ClearSaved(opts)
		end
	end

	local done = Instance.new("BindableEvent")
	local result, resultKey = false, nil
	local finished = false

	local overlay = Util.New("Frame", {
		Name = "VeltroxKeySystem", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		ThemeTag = { BackgroundColor3 = "Overlay" }, ZIndex = 300, Parent = gui,
	})
	local card = Util.New("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(400, 0), AutomaticSize = Enum.AutomaticSize.Y,
		GroupTransparency = 1, ThemeTag = { BackgroundColor3 = "Background" }, Parent = overlay,
	})
	Util.Corner(20, card)
	Util.Stroke(card, "Stroke", 0.88)
	Util.NativeShadow(card, { Transparency = 0.45, Blur = 32, Y = 12 })
	local scale = Util.New("UIScale", { Scale = 0.9, Parent = card })
	-- soft accent wash at the top of the card
	local glow = Util.New("Frame", {
		Size = UDim2.new(1, 0, 0, 130), BackgroundTransparency = 0, BorderSizePixel = 0,
		ThemeTag = { BackgroundColor3 = "Accent" }, ZIndex = 0, Parent = card,
	})
	Util.New("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(1, 1) }),
		Parent = glow,
	})

	local body = Util.New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card,
	})
	Util.Padding(body, 22, 22, 22, 22)
	Util.List(body, 14)

	-- header
	local header = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 48), LayoutOrder = 1, Parent = body })
	local logoHolder = Util.New("Frame", {
		Size = UDim2.fromOffset(48, 48), BackgroundTransparency = 0.85, ThemeTag = { BackgroundColor3 = "Accent" }, Parent = header,
	})
	Util.Corner(14, logoHolder)
	if opts.Logo then
		local img = Util.New("ImageLabel", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, Parent = logoHolder,
		})
		Util.Corner(14, img)
		Assets.Apply(img, opts.Logo)
	else
		Icons.Create(opts.Icon or "key", {
			Size = 24, Color = "Accent", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = logoHolder,
		})
	end
	Util.Label({
		Text = opts.Title and tostring(opts.Title) or Locale.T("Key System"), TextSize = 19, Weight = Enum.FontWeight.Bold,
		Position = UDim2.fromOffset(60, 2), Size = UDim2.new(1, -100, 0, 24), Parent = header,
	})
	Util.Label({
		Text = opts.Subtitle and tostring(opts.Subtitle) or Locale.T("Enter your key to continue"), TextSize = 13, Color = "SubText",
		Position = UDim2.fromOffset(60, 26), Size = UDim2.new(1, -100, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = header,
	})
	local closeBtn = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 1, ThemeTag = { BackgroundColor3 = "Element" }, Parent = header,
	})
	Util.Corner(8, closeBtn)
	Icons.Create("x", { Size = 16, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = closeBtn })
	closeBtn.MouseEnter:Connect(function() Util.Tween(closeBtn, 0.15, { BackgroundTransparency = 0 }) end)
	closeBtn.MouseLeave:Connect(function() Util.Tween(closeBtn, 0.15, { BackgroundTransparency = 1 }) end)

	if opts.Note then
		local note = Util.New("Frame", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2,
			BackgroundTransparency = 0.5, ThemeTag = { BackgroundColor3 = "Element" }, Parent = body,
		})
		Util.Corner(10, note)
		Util.Padding(note, 10, 12, 10, 12)
		Util.Label({
			Text = tostring(opts.Note), TextSize = 13, Color = "SubText", TextWrapped = true,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextYAlignment = Enum.TextYAlignment.Top, Parent = note,
		})
	end

	-- input
	local field = Util.New("Frame", {
		Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 3, ThemeTag = { BackgroundColor3 = "Element" }, Parent = body,
	})
	Util.Corner(11, field)
	local fieldStroke = Util.Stroke(field, "Stroke", 0.88, 1.2)
	Icons.Create("key", { Size = 17, Color = "SubText", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Parent = field })
	local box = Util.New("TextBox", {
		Text = "", PlaceholderText = opts.Placeholder and tostring(opts.Placeholder) or Locale.T("Paste your key here..."), ClearTextOnFocus = false,
		BackgroundTransparency = 1, Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -54, 1, 0),
		FontFace = Util.Font(Enum.FontWeight.Medium), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ThemeTag = { TextColor3 = "Text", PlaceholderColor3 = "Placeholder" }, Parent = field,
	})
	local function setStroke(key, transparency)
		Theme.Bind(fieldStroke, { Color = key })
		Util.Tween(fieldStroke, 0.2, { Transparency = transparency })
	end
	box.Focused:Connect(function() setStroke("Accent", 0.2) end)
	box.FocusLost:Connect(function() setStroke("Stroke", 0.88) end)

	local status = Util.Label({
		Text = "", TextSize = 13, Color = "SubText", LayoutOrder = 4, Visible = false,
		Size = UDim2.new(1, 0, 0, 16), Parent = body,
	})
	local function setStatus(text, colorKey)
		status.Visible = text ~= nil and text ~= ""
		status.Text = text or ""
		Theme.Bind(status, { TextColor3 = colorKey or "SubText" })
	end

	-- buttons
	local row = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 5, Parent = body })
	local grid = Util.New("UIGridLayout", {
		CellPadding = UDim2.fromOffset(8, 0), SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = Enum.FillDirection.Horizontal, Parent = row,
	})
	local buttons = {}
	if opts.GetKeyLink then table.insert(buttons, { Locale.T("Get Key"), "link", false, "getkey" }) end
	if opts.Discord then table.insert(buttons, { "Discord", "message-circle", false, "discord" }) end
	table.insert(buttons, { Locale.T("Verify"), "shield-check", true, "verify" })
	local n = #buttons
	grid.CellSize = UDim2.new(1 / n, -math.ceil(8 * (n - 1) / n), 0, 38)
	local made = {}
	for i, b in ipairs(buttons) do
		local btn, label = button(row, b[1], b[2], b[3], i)
		made[b[4]] = { Button = btn, Label = label }
	end

	local function finish(ok, key)
		if finished then return end
		finished = true
		result, resultKey = ok, key
		Util.Tween(card, 0.25, { GroupTransparency = 1 })
		Util.Tween(scale, 0.25, { Scale = ok and 1.06 or 0.92 })
		Util.Tween(overlay, 0.25, { BackgroundTransparency = 1 })
		task.delay(0.27, function()
			overlay:Destroy()
			done:Fire()
		end)
	end

	local function shake()
		local base = card.Position
		task.spawn(function()
			for _, dx in ipairs({ -10, 9, -7, 5, -3, 0 }) do
				Util.Tween(card, 0.045, { Position = base + UDim2.fromOffset(dx, 0) })
				task.wait(0.045)
			end
			card.Position = base
		end)
	end

	local attempts, busy = 0, false
	local function verify()
		if busy or finished then return end
		busy = true
		local key = trim(box.Text)
		setStatus(Locale.T("Checking key..."), "SubText")
		made.verify.Label.Text = Locale.T("Checking...")
		local ok, msg = KeySystem.Check(opts, key)
		made.verify.Label.Text = Locale.T("Verify")
		busy = false
		if finished then return end
		if ok then
			setStatus(msg or Locale.T("Key accepted. Welcome!"), "Success")
			setStroke("Success", 0.1)
			if opts.SaveKey then KeySystem.Save(opts, key) end
			if type(opts.OnSuccess) == "function" then task.spawn(opts.OnSuccess, key) end
			task.delay(0.7, finish, true, key)
		else
			attempts = attempts + 1
			setStroke("Danger", 0.1)
			shake()
			if type(opts.OnFail) == "function" then task.spawn(opts.OnFail, key, msg) end
			local max = tonumber(opts.MaxAttempts)
			if max and attempts >= max then
				setStatus(Locale.T("Too many wrong keys."), "Danger")
				task.delay(1.2, finish, false)
			else
				setStatus(msg or Locale.T("Invalid key"), "Danger")
			end
		end
	end

	made.verify.Button.MouseButton1Click:Connect(verify)
	box.FocusLost:Connect(function(enter) if enter then verify() end end)
	if made.getkey then
		made.getkey.Button.MouseButton1Click:Connect(function()
			if copy(opts.GetKeyLink) then setStatus(Locale.T("Key link copied to clipboard."), "Accent")
			else setStatus(tostring(opts.GetKeyLink), "Accent") end
		end)
	end
	if made.discord then
		made.discord.Button.MouseButton1Click:Connect(function()
			if copy(opts.Discord) then setStatus(Locale.T("Discord invite copied to clipboard."), "Accent")
			else setStatus(tostring(opts.Discord), "Accent") end
		end)
	end
	closeBtn.MouseButton1Click:Connect(function() finish(false) end)
	Util.MakeDraggable(header, card)

	-- holidays: lights and the corner pictures on the card, snow behind it (Decorations = false turns them off)
	local Seasonal = require("Core/Seasonal")
	local festive = Seasonal.Resolve(opts.Decorations)
	if festive then
		Seasonal.Safe(Seasonal.DecorateCard, card, scale, Seasonal.CardStyle(festive), { Corner = 20 })
		if festive.Snow then Seasonal.Safe(Seasonal.Snowfall, overlay, 50, 0, festive.Falling) end
	end

	-- open animation
	Util.Tween(overlay, 0.3, { BackgroundTransparency = 0.45 })
	Util.Tween(card, 0.35, { GroupTransparency = 0 })
	Util.Tween(scale, 0.4, { Scale = Util.IsMobile() and 0.85 or 1 }, Enum.EasingStyle.Back)

	-- expose for scripted use / tests
	KeySystem.Active = { Box = box, Verify = verify, Close = function() finish(false) end }

	done.Event:Wait()
	done:Destroy()
	KeySystem.Active = nil
	return result, resultKey
end

return KeySystem
end

__VMODULES["Core/Locale"] = function(require)
-- Locale: the library's own texts in the player's language.
--
--   Locale.T("Settings")              -> "Ayarlar" for a Turkish player, "Settings" when no translation
--   Locale.T("Open %s", "My Hub")     -> string.format after translating
--   Locale.U(text)                    -> only the hub's own translations (VeltroxUI:AddTranslations)
--
-- Built-in translations come from locales/*.json, packed into Core/LocaleData by build.js.
-- The language is the player's Roblox language unless the script or the player picks one.
-- Everything registered with Track/Bind switches at once when the language changes.

local Data = require("Core/LocaleData")

local Locale = {}

Locale.Names = { en = "English" }
for code, name in pairs(Data.Names) do Locale.Names[code] = name end

local packs = {}      -- code -> { [english] = translated }, built on first use
local user = {}       -- code -> { [text] = translated } from the hub
local hasUser = false
local chosen = nil    -- nil = follow the player's Roblox language
local listeners = {}
local tracked = setmetatable({}, { __mode = "k" }) -- objects with TitleLabel / DescLabel
local bound = setmetatable({}, { __mode = "k" })   -- instance -> { prop -> { key, args } }

local function pack(code)
	local p = packs[code]
	if p then return p end
	local list = Data.Packs[code]
	if not list then return nil end
	p = {}
	for i, key in ipairs(Data.Keys) do
		local v = list[i]
		if v and v ~= "" then p[key] = v end
	end
	packs[code] = p
	return p
end

local function normalize(code)
	if type(code) ~= "string" then return nil end
	code = code:lower():gsub("_", "-")
	if code == "auto" or code == "" then return nil end
	if Locale.Names[code] or user[code] then return code end
	local short = code:sub(1, 2)
	if Locale.Names[short] or user[short] then return short end
	-- a language name ("Türkçe", "turkish") works too
	for c, name in pairs(Locale.Names) do
		if name:lower() == code then return c end
	end
	return nil
end

-- the player's Roblox language, as a code this module knows ("en" when it has none of it)
function Locale.Detect()
	local id
	pcall(function() id = game:GetService("Players").LocalPlayer.LocaleId end)
	if type(id) ~= "string" or id == "" then
		pcall(function() id = game:GetService("LocalizationService").RobloxLocaleId end)
	end
	return normalize(id) or "en"
end

function Locale.Current()
	return chosen or Locale.Detect()
end

function Locale.Chosen() return chosen end

local function format(s, ...)
	if select("#", ...) == 0 then return s end
	local ok, out = pcall(string.format, s, ...)
	return ok and out or s
end

local function lookup(text, builtin)
	local code = Locale.Current()
	if hasUser then
		local u = user[code]
		if u and u[text] then return u[text] end
	end
	if builtin and code ~= "en" then
		local p = pack(code)
		if p and p[text] then return p[text] end
	end
	return nil
end

function Locale.T(text, ...)
	if text == nil then return "" end
	text = tostring(text)
	return format(lookup(text, true) or text, ...)
end

function Locale.U(text, ...)
	if text == nil then return "" end
	text = tostring(text)
	if not hasUser then return format(text, ...) end
	return format(lookup(text, false) or text, ...)
end

-- the translator an object uses: built-in texts for the library's own pieces, else the hub's only
function Locale.For(obj)
	return (type(obj) == "table" and obj._builtin) and Locale.T or Locale.U
end

function Locale.HasUser() return hasUser end

local function applyObject(obj)
	if obj.Destroyed then return false end
	local tr = Locale.For(obj)
	local title = obj.TitleLabel
	if typeof(title) == "Instance" then
		if not title.Parent then return false end
		if obj.Title ~= nil then title.Text = tr(tostring(obj.Title)) end
	end
	local desc = obj.DescLabel
	if typeof(desc) == "Instance" and obj.Desc ~= nil and obj.Desc ~= "" then
		desc.Text = tr(tostring(obj.Desc))
	end
	if type(obj._localize) == "function" then pcall(obj._localize, obj, tr) end
	return true
end

-- keep obj.TitleLabel / obj.DescLabel showing obj.Title / obj.Desc in the current language
function Locale.Track(obj)
	if type(obj) ~= "table" then return obj end
	tracked[obj] = true
	return obj
end

-- mark obj as one of the library's own pieces: it uses the built-in translations from now on
function Locale.Builtin(obj)
	if type(obj) ~= "table" then return obj end
	obj._builtin = true
	tracked[obj] = true
	applyObject(obj)
	return obj
end

function Locale.Apply(obj)
	if type(obj) == "table" then applyObject(obj) end
end

-- set inst[prop] to T(key, ...) now and again whenever the language changes
function Locale.Bind(inst, prop, key, ...)
	if typeof(inst) ~= "Instance" then return end
	local args = table.pack(...)
	inst[prop] = Locale.T(key, table.unpack(args, 1, args.n))
	bound[inst] = bound[inst] or {}
	bound[inst][prop] = { key, args }
end

function Locale.Unbind(inst, prop)
	if bound[inst] then bound[inst][prop] = nil end
end

local function refresh()
	for obj in pairs(tracked) do
		local ok, alive = pcall(applyObject, obj)
		if ok and not alive then tracked[obj] = nil end
	end
	for inst, props in pairs(bound) do
		if inst.Parent then
			for prop, b in pairs(props) do
				pcall(function() inst[prop] = Locale.T(b[1], table.unpack(b[2], 1, b[2].n)) end)
			end
		end
	end
	for _, fn in ipairs(listeners) do task.spawn(pcall, fn, Locale.Current()) end
end

-- code: "tr", "pt-br", "Türkçe" or "Auto"/nil to follow the player's Roblox language
function Locale.Set(code)
	local new = normalize(code)
	if type(code) == "string" and code:lower() ~= "auto" and code ~= "" and not new then
		warn("[VeltroxUI] unknown language: " .. code .. " (have: " .. table.concat(Locale.List(), ", ") .. ")")
		return false
	end
	if new == chosen then return true end
	chosen = new
	refresh()
	return true
end

function Locale.OnChanged(fn)
	table.insert(listeners, fn)
	return {
		Disconnect = function()
			for i, f in ipairs(listeners) do
				if f == fn then table.remove(listeners, i) break end
			end
		end,
	}
end

-- translations from the hub: Locale.Add("tr", { ["Fly"] = "Uçuş" }, "Türkçe")
-- a new code adds a language; built-in texts may be overridden the same way
function Locale.Add(code, map, name)
	if type(code) ~= "string" or type(map) ~= "table" then return end
	code = code:lower():gsub("_", "-")
	user[code] = user[code] or {}
	for k, v in pairs(map) do user[code][tostring(k)] = tostring(v) end
	if name then Locale.Names[code] = tostring(name) end
	if not Locale.Names[code] then Locale.Names[code] = code end
	hasUser = true
	refresh()
end

-- language codes, English first, then by name
function Locale.List()
	local list = {}
	for code in pairs(Locale.Names) do
		if code ~= "en" then table.insert(list, code) end
	end
	table.sort(list, function(a, b) return Locale.Names[a] < Locale.Names[b] end)
	table.insert(list, 1, "en")
	return list
end

function Locale.Reset()
	for k in pairs(tracked) do tracked[k] = nil end
	for k in pairs(bound) do bound[k] = nil end
	table.clear(listeners)
end

return Locale
end

__VMODULES["Core/LocaleData"] = function(require)
-- generated by build.js from locales/*.json: edit those files, not this one
local K = {
	"Settings",
	"Appearance",
	"Theme",
	"Accent color",
	"Builds a 'Custom' theme from the current one",
	"Font",
	"Holiday",
	"Season",
	"Auto picks the holiday from today's date",
	"Auto (by date)",
	"Christmas",
	"New Year",
	"Halloween",
	"Valentine's Day",
	"Easter",
	"Lunar New Year",
	"Eid al-Fitr",
	"Eid al-Adha",
	"Decorations",
	"String lights and the holiday's pictures on the corners",
	"Snowfall",
	"Snow, leaves or hearts: in front of the menu, behind it or over the whole screen",
	"Off",
	"In front",
	"Behind",
	"Whole screen",
	"Light effect",
	"How the bulbs light up",
	"Twinkle",
	"Chase",
	"Fade",
	"Steady",
	"Interface",
	"Language",
	"Auto uses your Roblox language",
	"Auto",
	"UI scale",
	"Make the window smaller or bigger",
	"Window transparency",
	"See the game through the window",
	"Animations",
	"Slow",
	"Normal",
	"Fast",
	"Toggle UI key",
	"Watermark",
	"FPS, ping and time bar (drag it anywhere)",
	"Keybind list",
	"Your keys and which are on, on screen (drag it anywhere)",
	"Sounds",
	"Turn every sound on or off",
	"Volume",
	"Notification sound",
	"Default uses a different sound for each type",
	"Default",
	"None",
	"Click sounds",
	"Buttons, toggles, dropdowns and tabs",
	"Notifications",
	"Position",
	"Bottom Right",
	"Top Right",
	"Bottom Left",
	"Top Left",
	"Info",
	"Success",
	"Warning",
	"Error",
	"This is an info notification.",
	"This is a success notification.",
	"This is a warning notification.",
	"This is an error notification.",
	"Window background",
	"Image or GIF",
	"Asset ID, image / GIF link (Discord too) or workspace file",
	"Image transparency",
	"Apply",
	"Remove",
	"Configs",
	"Saved to disk",
	"Memory only",
	"Configs are stored in %s.",
	"This executor has no file functions; configs last until you leave.",
	"Config name",
	"Saved configs",
	"Save",
	"Load",
	"Delete",
	"Config saved",
	"Save failed",
	"Config loaded",
	"Load failed",
	"%s values applied",
	"Config deleted",
	"Auto load",
	"Load the selected config when the script runs",
	"Reset settings",
	"Back to the defaults of this script",
	"Reset settings?",
	"Theme, font, sounds and the other choices on this page go back to their defaults.",
	"Cancel",
	"Reset",
	"Settings reset",
	"Defaults restored.",
	"Unload script",
	"Close the menu and stop everything the script runs",
	"Unload the script?",
	"The menu closes and its features stop. Run the script again to bring it back.",
	"Unload",
	"Key System",
	"Enter your key to continue",
	"Paste your key here...",
	"Get Key",
	"Verify",
	"Checking key...",
	"Checking...",
	"Key accepted. Welcome!",
	"Too many wrong keys.",
	"Invalid key",
	"Key link copied to clipboard.",
	"Discord invite copied to clipboard.",
	"Enter a key first",
	"Could not reach the key server",
	"Key server error (%s)",
	"Key check failed: %s",
	"Search",
	"Open %s",
	"This tab is locked.",
	"Preparing interface",
	"Loading assets",
	"Applying theme",
	"Almost ready",
	"Are you sure?",
	"OK",
	"Anonymous",
	"Player",
	"Online",
	"%s hidden",
	"Press %s or use the Open button to restore.",
	"Keybinds",
	"ON",
	"OFF",
	"No keys bound yet",
	"Search...",
	"Select...",
	"Type here...",
	"This element is locked",
	"Loading server...",
	"Join",
	"Copied!",
	"Failed",
	"%s online",
	"%s members",
	"Invite copied: %s",
	"Could not copy, invite: %s",
	"NOW PLAYING",
	"No track loaded",
	"Pick a track or paste an audio ID",
	"Audio ID, Discord / web link or file",
	"Invalid audio ID",
	"Loading audio...",
	"Could not load audio",
	"Unknown",
	"Custom",
	"Track",
	"New Year in %s",
	"Happy New Year %d!",
	"No results",
	"Pinned to the screen",
	"Removed from the screen",
	"Nothing to show",
}
local P = {}
P["de"] = {
	"Einstellungen",
	"Aussehen",
	"Design",
	"Akzentfarbe",
	"Erstellt aus dem aktuellen Design ein 'Eigenes'",
	"Schriftart",
	"Feiertage",
	"Anlass",
	"Automatisch wählt den Feiertag nach dem heutigen Datum",
	"Automatisch (nach Datum)",
	"Weihnachten",
	"Neujahr",
	"Halloween",
	"Valentinstag",
	"Ostern",
	"Mondneujahr",
	"Zuckerfest",
	"Opferfest",
	"Dekoration",
	"Lichterkette und Bilder des Feiertags in den Ecken",
	"Schneefall",
	"Schnee, Blätter oder Herzen: vor dem Menü, dahinter oder über den ganzen Bildschirm",
	"Aus",
	"Davor",
	"Dahinter",
	"Ganzer Bildschirm",
	"Lichteffekt",
	"Wie die Lämpchen leuchten",
	"Funkeln",
	"Lauflicht",
	"Überblenden",
	"Dauerlicht",
	"Oberfläche",
	"Sprache",
	"Automatisch nutzt deine Roblox-Sprache",
	"Automatisch",
	"UI-Größe",
	"Fenster kleiner oder größer machen",
	"Fenstertransparenz",
	"Das Spiel durch das Fenster sehen",
	"Animationen",
	"Langsam",
	"Normal",
	"Schnell",
	"Menü-Taste",
	"Wasserzeichen",
	"FPS-, Ping- und Uhrzeitleiste (frei verschiebbar)",
	"Tastenliste",
	"Deine Tasten und was gerade an ist, auf dem Bildschirm (verschiebbar)",
	"Töne",
	"Alle Töne an- oder ausschalten",
	"Lautstärke",
	"Benachrichtigungston",
	"Standard nutzt für jede Art einen eigenen Ton",
	"Standard",
	"Keine",
	"Klicktöne",
	"Schaltflächen, Schalter, Listen und Tabs",
	"Benachrichtigungen",
	"Position",
	"Unten rechts",
	"Oben rechts",
	"Unten links",
	"Oben links",
	"Info",
	"Erfolg",
	"Warnung",
	"Fehler",
	"Das ist eine Info-Benachrichtigung.",
	"Das ist eine Erfolgsmeldung.",
	"Das ist eine Warnung.",
	"Das ist eine Fehlermeldung.",
	"Fensterhintergrund",
	"Bild oder GIF",
	"Asset-ID, Bild-/GIF-Link (auch Discord) oder Datei im Workspace",
	"Bildtransparenz",
	"Anwenden",
	"Entfernen",
	"Konfigurationen",
	"Auf der Festplatte gespeichert",
	"Nur im Speicher",
	"Konfigurationen liegen in %s.",
	"Dieser Executor hat keine Dateifunktionen; Konfigurationen bleiben nur bis zum Verlassen.",
	"Name der Konfiguration",
	"Gespeicherte Konfigurationen",
	"Speichern",
	"Laden",
	"Löschen",
	"Konfiguration gespeichert",
	"Speichern fehlgeschlagen",
	"Konfiguration geladen",
	"Laden fehlgeschlagen",
	"%s Werte übernommen",
	"Konfiguration gelöscht",
	"Automatisch laden",
	"Lädt die gewählte Konfiguration beim Start des Skripts",
	"Einstellungen zurücksetzen",
	"Zurück zu den Standardwerten dieses Skripts",
	"Einstellungen zurücksetzen?",
	"Design, Schrift, Töne und die anderen Einstellungen auf dieser Seite werden zurückgesetzt.",
	"Abbrechen",
	"Zurücksetzen",
	"Einstellungen zurückgesetzt",
	"Standardwerte wiederhergestellt.",
	"Skript beenden",
	"Schließt das Menü und stoppt alles, was das Skript macht",
	"Skript beenden?",
	"Das Menü schließt sich und seine Funktionen stoppen. Starte das Skript neu, um es zurückzuholen.",
	"Beenden",
	"Key-System",
	"Gib deinen Key ein, um fortzufahren",
	"Key hier einfügen...",
	"Key holen",
	"Prüfen",
	"Key wird geprüft...",
	"Prüfe...",
	"Key akzeptiert. Willkommen!",
	"Zu viele falsche Keys.",
	"Ungültiger Key",
	"Key-Link kopiert.",
	"Discord-Einladung kopiert.",
	"Gib zuerst einen Key ein",
	"Key-Server nicht erreichbar",
	"Fehler des Key-Servers (%s)",
	"Key-Prüfung fehlgeschlagen: %s",
	"Suchen",
	"%s öffnen",
	"Dieser Tab ist gesperrt.",
	"Oberfläche wird vorbereitet",
	"Lade Inhalte",
	"Design wird angewendet",
	"Fast fertig",
	"Bist du sicher?",
	"OK",
	"Anonym",
	"Spieler",
	"Online",
	"%s ausgeblendet",
	"Drücke %s oder nutze den Öffnen-Knopf, um es wieder anzuzeigen.",
	"Tasten",
	"AN",
	"AUS",
	"Noch keine Tasten belegt",
	"Suchen...",
	"Auswählen...",
	"Hier eingeben...",
	"Dieses Element ist gesperrt",
	"Server wird geladen...",
	"Beitreten",
	"Kopiert!",
	"Fehler",
	"%s online",
	"%s Mitglieder",
	"Einladung kopiert: %s",
	"Kopieren fehlgeschlagen, Einladung: %s",
	"LÄUFT GERADE",
	"Kein Titel geladen",
	"Wähle einen Titel oder füge eine Audio-ID ein",
	"Audio-ID, Discord-/Web-Link oder Datei",
	"Ungültige Audio-ID",
	"Audio wird geladen...",
	"Audio konnte nicht geladen werden",
	"Unbekannt",
	"Eigenes",
	"Titel",
	"Neujahr in %s",
	"Frohes neues Jahr %d!",
	"Keine Treffer",
	"An den Bildschirm geheftet",
	"Vom Bildschirm entfernt",
	"Nichts anzuzeigen",
}
P["es"] = {
	"Ajustes",
	"Apariencia",
	"Tema",
	"Color de acento",
	"Crea un tema 'Personalizado' a partir del actual",
	"Fuente",
	"Festividades",
	"Celebración",
	"Automático elige la festividad según la fecha de hoy",
	"Automático (por fecha)",
	"Navidad",
	"Año Nuevo",
	"Halloween",
	"San Valentín",
	"Pascua",
	"Año Nuevo Lunar",
	"Eid al-Fitr",
	"Eid al-Adha",
	"Decoraciones",
	"Luces y dibujos de la festividad en las esquinas",
	"Nevada",
	"Nieve, hojas o corazones: delante del menú, detrás o en toda la pantalla",
	"Desactivado",
	"Delante",
	"Detrás",
	"Toda la pantalla",
	"Efecto de luz",
	"Cómo se encienden las luces",
	"Parpadeo",
	"Secuencia",
	"Desvanecer",
	"Fijo",
	"Interfaz",
	"Idioma",
	"Automático usa tu idioma de Roblox",
	"Automático",
	"Escala de la interfaz",
	"Haz la ventana más pequeña o más grande",
	"Transparencia de la ventana",
	"Ve el juego a través de la ventana",
	"Animaciones",
	"Lentas",
	"Normales",
	"Rápidas",
	"Tecla para mostrar el menú",
	"Marca de agua",
	"Barra de FPS, ping y hora (arrástrala a donde quieras)",
	"Lista de teclas",
	"Tus teclas y cuáles están activas, en pantalla (arrástrala)",
	"Sonidos",
	"Activa o desactiva todos los sonidos",
	"Volumen",
	"Sonido de notificación",
	"Predeterminado usa un sonido distinto para cada tipo",
	"Predeterminado",
	"Ninguno",
	"Sonidos al pulsar",
	"Botones, interruptores, listas y pestañas",
	"Notificaciones",
	"Posición",
	"Abajo a la derecha",
	"Arriba a la derecha",
	"Abajo a la izquierda",
	"Arriba a la izquierda",
	"Info",
	"Éxito",
	"Aviso",
	"Error",
	"Esta es una notificación de información.",
	"Esta es una notificación de éxito.",
	"Esta es una notificación de aviso.",
	"Esta es una notificación de error.",
	"Fondo de la ventana",
	"Imagen o GIF",
	"ID de asset, enlace de imagen / GIF (también Discord) o archivo del workspace",
	"Transparencia de la imagen",
	"Aplicar",
	"Quitar",
	"Configuraciones",
	"Se guarda en el disco",
	"Solo en memoria",
	"Las configuraciones se guardan en %s.",
	"Este executor no tiene funciones de archivos; las configuraciones duran hasta que salgas.",
	"Nombre de la configuración",
	"Configuraciones guardadas",
	"Guardar",
	"Cargar",
	"Eliminar",
	"Configuración guardada",
	"No se pudo guardar",
	"Configuración cargada",
	"No se pudo cargar",
	"%s valores aplicados",
	"Configuración eliminada",
	"Carga automática",
	"Carga la configuración elegida al ejecutar el script",
	"Restablecer ajustes",
	"Vuelve a los valores por defecto de este script",
	"¿Restablecer ajustes?",
	"El tema, la fuente, los sonidos y las demás opciones de esta página vuelven a sus valores por defecto.",
	"Cancelar",
	"Restablecer",
	"Ajustes restablecidos",
	"Valores por defecto restaurados.",
	"Cerrar el script",
	"Cierra el menú y detiene todo lo que hace el script",
	"¿Cerrar el script?",
	"El menú se cierra y sus funciones se detienen. Ejecuta el script otra vez para volver a abrirlo.",
	"Cerrar",
	"Sistema de claves",
	"Introduce tu clave para continuar",
	"Pega tu clave aquí...",
	"Obtener clave",
	"Verificar",
	"Comprobando la clave...",
	"Comprobando...",
	"Clave aceptada. ¡Bienvenido!",
	"Demasiadas claves incorrectas.",
	"Clave no válida",
	"Enlace de la clave copiado.",
	"Invitación de Discord copiada.",
	"Primero introduce una clave",
	"No se pudo conectar con el servidor de claves",
	"Error del servidor de claves (%s)",
	"Falló la comprobación de la clave: %s",
	"Buscar",
	"Abrir %s",
	"Esta pestaña está bloqueada.",
	"Preparando la interfaz",
	"Cargando recursos",
	"Aplicando el tema",
	"Casi listo",
	"¿Estás seguro?",
	"Aceptar",
	"Anónimo",
	"Jugador",
	"En línea",
	"%s oculto",
	"Pulsa %s o usa el botón Abrir para volver a mostrarlo.",
	"Teclas",
	"ON",
	"OFF",
	"Aún no hay teclas asignadas",
	"Buscar...",
	"Seleccionar...",
	"Escribe aquí...",
	"Este elemento está bloqueado",
	"Cargando servidor...",
	"Unirse",
	"¡Copiado!",
	"Error",
	"%s en línea",
	"%s miembros",
	"Invitación copiada: %s",
	"No se pudo copiar, invitación: %s",
	"REPRODUCIENDO",
	"Ninguna pista cargada",
	"Elige una pista o pega un ID de audio",
	"ID de audio, enlace de Discord / web o archivo",
	"ID de audio no válido",
	"Cargando audio...",
	"No se pudo cargar el audio",
	"Desconocido",
	"Personalizado",
	"Pista",
	"Año Nuevo en %s",
	"¡Feliz Año Nuevo %d!",
	"Sin resultados",
	"Fijado en la pantalla",
	"Quitado de la pantalla",
	"No hay nada que mostrar",
}
P["fr"] = {
	"Paramètres",
	"Apparence",
	"Thème",
	"Couleur d'accent",
	"Crée un thème 'Personnalisé' à partir de l'actuel",
	"Police",
	"Fêtes",
	"Célébration",
	"Auto choisit la fête selon la date du jour",
	"Auto (selon la date)",
	"Noël",
	"Nouvel An",
	"Halloween",
	"Saint-Valentin",
	"Pâques",
	"Nouvel An lunaire",
	"Aïd el-Fitr",
	"Aïd el-Kébir",
	"Décorations",
	"Guirlande lumineuse et images de la fête dans les coins",
	"Chute de neige",
	"Neige, feuilles ou cœurs : devant le menu, derrière ou sur tout l'écran",
	"Désactivé",
	"Devant",
	"Derrière",
	"Tout l'écran",
	"Effet lumineux",
	"Comment les ampoules s'allument",
	"Scintillement",
	"Chenillard",
	"Fondu",
	"Fixe",
	"Interface",
	"Langue",
	"Auto utilise la langue de ton Roblox",
	"Auto",
	"Taille de l'interface",
	"Rendre la fenêtre plus petite ou plus grande",
	"Transparence de la fenêtre",
	"Voir le jeu à travers la fenêtre",
	"Animations",
	"Lentes",
	"Normales",
	"Rapides",
	"Touche du menu",
	"Filigrane",
	"Barre FPS, ping et heure (déplaçable)",
	"Liste des touches",
	"Tes touches et celles qui sont actives, à l'écran (déplaçable)",
	"Sons",
	"Activer ou couper tous les sons",
	"Volume",
	"Son des notifications",
	"Par défaut utilise un son différent pour chaque type",
	"Par défaut",
	"Aucun",
	"Sons de clic",
	"Boutons, interrupteurs, listes et onglets",
	"Notifications",
	"Position",
	"En bas à droite",
	"En haut à droite",
	"En bas à gauche",
	"En haut à gauche",
	"Info",
	"Succès",
	"Avertissement",
	"Erreur",
	"Ceci est une notification d'information.",
	"Ceci est une notification de succès.",
	"Ceci est un avertissement.",
	"Ceci est une notification d'erreur.",
	"Fond de la fenêtre",
	"Image ou GIF",
	"ID d'asset, lien d'image / GIF (Discord aussi) ou fichier du workspace",
	"Transparence de l'image",
	"Appliquer",
	"Retirer",
	"Configurations",
	"Enregistré sur le disque",
	"Mémoire seulement",
	"Les configurations sont enregistrées dans %s.",
	"Cet exécuteur n'a pas de fonctions de fichiers ; les configurations durent jusqu'à ton départ.",
	"Nom de la configuration",
	"Configurations enregistrées",
	"Enregistrer",
	"Charger",
	"Supprimer",
	"Configuration enregistrée",
	"Échec de l'enregistrement",
	"Configuration chargée",
	"Échec du chargement",
	"%s valeurs appliquées",
	"Configuration supprimée",
	"Chargement auto",
	"Charge la configuration choisie au lancement du script",
	"Réinitialiser les paramètres",
	"Revenir aux réglages par défaut de ce script",
	"Réinitialiser les paramètres ?",
	"Le thème, la police, les sons et les autres choix de cette page reviennent par défaut.",
	"Annuler",
	"Réinitialiser",
	"Paramètres réinitialisés",
	"Réglages par défaut rétablis.",
	"Décharger le script",
	"Ferme le menu et arrête tout ce que lance le script",
	"Décharger le script ?",
	"Le menu se ferme et ses fonctions s'arrêtent. Relance le script pour le retrouver.",
	"Décharger",
	"Système de clé",
	"Entre ta clé pour continuer",
	"Colle ta clé ici...",
	"Obtenir une clé",
	"Vérifier",
	"Vérification de la clé...",
	"Vérification...",
	"Clé acceptée. Bienvenue !",
	"Trop de clés incorrectes.",
	"Clé invalide",
	"Lien de la clé copié.",
	"Invitation Discord copiée.",
	"Entre d'abord une clé",
	"Impossible de joindre le serveur de clés",
	"Erreur du serveur de clés (%s)",
	"Échec de la vérification : %s",
	"Rechercher",
	"Ouvrir %s",
	"Cet onglet est verrouillé.",
	"Préparation de l'interface",
	"Chargement des ressources",
	"Application du thème",
	"Presque prêt",
	"Tu es sûr ?",
	"OK",
	"Anonyme",
	"Joueur",
	"En ligne",
	"%s masqué",
	"Appuie sur %s ou utilise le bouton Ouvrir pour le réafficher.",
	"Touches",
	"ON",
	"OFF",
	"Aucune touche assignée",
	"Rechercher...",
	"Choisir...",
	"Écris ici...",
	"Cet élément est verrouillé",
	"Chargement du serveur...",
	"Rejoindre",
	"Copié !",
	"Échec",
	"%s en ligne",
	"%s membres",
	"Invitation copiée : %s",
	"Copie impossible, invitation : %s",
	"EN COURS DE LECTURE",
	"Aucune piste chargée",
	"Choisis une piste ou colle un ID audio",
	"ID audio, lien Discord / web ou fichier",
	"ID audio invalide",
	"Chargement de l'audio...",
	"Impossible de charger l'audio",
	"Inconnu",
	"Personnalisé",
	"Piste",
	"Nouvel An dans %s",
	"Bonne année %d !",
	"Aucun résultat",
	"Épinglé à l'écran",
	"Retiré de l'écran",
	"Rien à afficher",
}
P["id"] = {
	"Pengaturan",
	"Tampilan",
	"Tema",
	"Warna aksen",
	"Membuat tema 'Kustom' dari tema saat ini",
	"Font",
	"Hari raya",
	"Perayaan",
	"Otomatis memilih hari raya sesuai tanggal hari ini",
	"Otomatis (sesuai tanggal)",
	"Natal",
	"Tahun Baru",
	"Halloween",
	"Hari Valentine",
	"Paskah",
	"Tahun Baru Imlek",
	"Idulfitri",
	"Iduladha",
	"Dekorasi",
	"Lampu hias dan gambar hari raya di sudut",
	"Salju turun",
	"Salju, daun, atau hati: di depan menu, di belakangnya, atau di seluruh layar",
	"Mati",
	"Di depan",
	"Di belakang",
	"Seluruh layar",
	"Efek lampu",
	"Cara lampu menyala",
	"Berkelip",
	"Berkejaran",
	"Memudar",
	"Tetap",
	"Antarmuka",
	"Bahasa",
	"Otomatis memakai bahasa Roblox kamu",
	"Otomatis",
	"Skala antarmuka",
	"Perkecil atau perbesar jendela",
	"Transparansi jendela",
	"Lihat game di balik jendela",
	"Animasi",
	"Lambat",
	"Normal",
	"Cepat",
	"Tombol buka menu",
	"Watermark",
	"Bilah FPS, ping, dan jam (bisa digeser)",
	"Daftar tombol",
	"Tombolmu dan mana yang aktif, di layar (bisa digeser)",
	"Suara",
	"Nyalakan atau matikan semua suara",
	"Volume",
	"Suara notifikasi",
	"Bawaan memakai suara berbeda untuk tiap jenis",
	"Bawaan",
	"Tidak ada",
	"Suara klik",
	"Tombol, sakelar, daftar, dan tab",
	"Notifikasi",
	"Posisi",
	"Kanan bawah",
	"Kanan atas",
	"Kiri bawah",
	"Kiri atas",
	"Info",
	"Berhasil",
	"Peringatan",
	"Kesalahan",
	"Ini notifikasi info.",
	"Ini notifikasi berhasil.",
	"Ini notifikasi peringatan.",
	"Ini notifikasi kesalahan.",
	"Latar jendela",
	"Gambar atau GIF",
	"ID aset, tautan gambar / GIF (Discord juga bisa) atau file workspace",
	"Transparansi gambar",
	"Terapkan",
	"Lepas",
	"Konfigurasi",
	"Disimpan ke disk",
	"Hanya di memori",
	"Konfigurasi disimpan di %s.",
	"Executor ini tidak punya fungsi file; konfigurasi hilang saat kamu keluar.",
	"Nama konfigurasi",
	"Konfigurasi tersimpan",
	"Simpan",
	"Muat",
	"Hapus",
	"Konfigurasi disimpan",
	"Gagal menyimpan",
	"Konfigurasi dimuat",
	"Gagal memuat",
	"%s nilai diterapkan",
	"Konfigurasi dihapus",
	"Muat otomatis",
	"Memuat konfigurasi terpilih saat skrip berjalan",
	"Atur ulang pengaturan",
	"Kembali ke bawaan skrip ini",
	"Atur ulang pengaturan?",
	"Tema, font, suara, dan pilihan lain di halaman ini kembali ke bawaan.",
	"Batal",
	"Atur ulang",
	"Pengaturan diatur ulang",
	"Bawaan dipulihkan.",
	"Matikan skrip",
	"Menutup menu dan menghentikan semua yang dijalankan skrip",
	"Matikan skrip?",
	"Menu tertutup dan fiturnya berhenti. Jalankan skrip lagi untuk membukanya.",
	"Matikan",
	"Sistem Key",
	"Masukkan key untuk lanjut",
	"Tempel key di sini...",
	"Dapatkan Key",
	"Verifikasi",
	"Memeriksa key...",
	"Memeriksa...",
	"Key diterima. Selamat datang!",
	"Terlalu banyak key salah.",
	"Key tidak valid",
	"Tautan key disalin.",
	"Undangan Discord disalin.",
	"Masukkan key dulu",
	"Tidak bisa menghubungi server key",
	"Kesalahan server key (%s)",
	"Pemeriksaan key gagal: %s",
	"Cari",
	"Buka %s",
	"Tab ini terkunci.",
	"Menyiapkan antarmuka",
	"Memuat aset",
	"Menerapkan tema",
	"Hampir siap",
	"Kamu yakin?",
	"OK",
	"Anonim",
	"Pemain",
	"Online",
	"%s disembunyikan",
	"Tekan %s atau pakai tombol Buka untuk menampilkan lagi.",
	"Tombol",
	"ON",
	"OFF",
	"Belum ada tombol diatur",
	"Cari...",
	"Pilih...",
	"Ketik di sini...",
	"Elemen ini terkunci",
	"Memuat server...",
	"Gabung",
	"Disalin!",
	"Gagal",
	"%s online",
	"%s anggota",
	"Undangan disalin: %s",
	"Gagal menyalin, undangan: %s",
	"SEDANG DIPUTAR",
	"Belum ada lagu",
	"Pilih lagu atau tempel ID audio",
	"ID audio, tautan Discord / web, atau file",
	"ID audio tidak valid",
	"Memuat audio...",
	"Gagal memuat audio",
	"Tidak diketahui",
	"Kustom",
	"Lagu",
	"Tahun Baru dalam %s",
	"Selamat Tahun Baru %d!",
	"Tidak ada hasil",
	"Disematkan ke layar",
	"Dihapus dari layar",
	"Tidak ada yang ditampilkan",
}
P["it"] = {
	"Impostazioni",
	"Aspetto",
	"Tema",
	"Colore principale",
	"Crea un tema 'Personalizzato' da quello attuale",
	"Carattere",
	"Festività",
	"Ricorrenza",
	"Automatico sceglie la festività in base alla data di oggi",
	"Automatico (per data)",
	"Natale",
	"Capodanno",
	"Halloween",
	"San Valentino",
	"Pasqua",
	"Capodanno lunare",
	"Eid al-Fitr",
	"Eid al-Adha",
	"Decorazioni",
	"Luci e immagini della festività negli angoli",
	"Nevicata",
	"Neve, foglie o cuori: davanti al menu, dietro o su tutto lo schermo",
	"Disattivato",
	"Davanti",
	"Dietro",
	"Tutto lo schermo",
	"Effetto luci",
	"Come si accendono le lampadine",
	"Scintillio",
	"Rincorsa",
	"Dissolvenza",
	"Fisso",
	"Interfaccia",
	"Lingua",
	"Automatico usa la lingua di Roblox",
	"Automatico",
	"Scala interfaccia",
	"Rendi la finestra più piccola o più grande",
	"Trasparenza finestra",
	"Vedi il gioco attraverso la finestra",
	"Animazioni",
	"Lente",
	"Normali",
	"Veloci",
	"Tasto del menu",
	"Filigrana",
	"Barra FPS, ping e ora (trascinala dove vuoi)",
	"Elenco tasti",
	"I tuoi tasti e quali sono attivi, sullo schermo (trascinabile)",
	"Suoni",
	"Attiva o disattiva tutti i suoni",
	"Volume",
	"Suono notifiche",
	"Predefinito usa un suono diverso per ogni tipo",
	"Predefinito",
	"Nessuno",
	"Suoni dei clic",
	"Pulsanti, interruttori, menu e schede",
	"Notifiche",
	"Posizione",
	"In basso a destra",
	"In alto a destra",
	"In basso a sinistra",
	"In alto a sinistra",
	"Info",
	"Successo",
	"Avviso",
	"Errore",
	"Questa è una notifica informativa.",
	"Questa è una notifica di successo.",
	"Questo è un avviso.",
	"Questa è una notifica di errore.",
	"Sfondo della finestra",
	"Immagine o GIF",
	"ID asset, link immagine / GIF (anche Discord) o file del workspace",
	"Trasparenza immagine",
	"Applica",
	"Rimuovi",
	"Configurazioni",
	"Salvato su disco",
	"Solo in memoria",
	"Le configurazioni sono salvate in %s.",
	"Questo executor non ha funzioni per i file; le configurazioni durano finché non esci.",
	"Nome configurazione",
	"Configurazioni salvate",
	"Salva",
	"Carica",
	"Elimina",
	"Configurazione salvata",
	"Salvataggio non riuscito",
	"Configurazione caricata",
	"Caricamento non riuscito",
	"%s valori applicati",
	"Configurazione eliminata",
	"Caricamento automatico",
	"Carica la configurazione scelta all'avvio dello script",
	"Ripristina impostazioni",
	"Torna alle impostazioni predefinite dello script",
	"Ripristinare le impostazioni?",
	"Tema, carattere, suoni e le altre scelte di questa pagina tornano ai valori predefiniti.",
	"Annulla",
	"Ripristina",
	"Impostazioni ripristinate",
	"Valori predefiniti ripristinati.",
	"Chiudi lo script",
	"Chiude il menu e ferma tutto ciò che lo script esegue",
	"Chiudere lo script?",
	"Il menu si chiude e le funzioni si fermano. Esegui di nuovo lo script per riaverlo.",
	"Chiudi",
	"Sistema di chiavi",
	"Inserisci la tua chiave per continuare",
	"Incolla qui la tua chiave...",
	"Ottieni chiave",
	"Verifica",
	"Controllo della chiave...",
	"Controllo...",
	"Chiave accettata. Benvenuto!",
	"Troppe chiavi sbagliate.",
	"Chiave non valida",
	"Link della chiave copiato.",
	"Invito Discord copiato.",
	"Prima inserisci una chiave",
	"Impossibile raggiungere il server delle chiavi",
	"Errore del server delle chiavi (%s)",
	"Controllo della chiave non riuscito: %s",
	"Cerca",
	"Apri %s",
	"Questa scheda è bloccata.",
	"Preparazione dell'interfaccia",
	"Caricamento risorse",
	"Applicazione del tema",
	"Quasi pronto",
	"Sei sicuro?",
	"OK",
	"Anonimo",
	"Giocatore",
	"Online",
	"%s nascosto",
	"Premi %s o usa il pulsante Apri per riaprirlo.",
	"Tasti",
	"ON",
	"OFF",
	"Nessun tasto assegnato",
	"Cerca...",
	"Seleziona...",
	"Scrivi qui...",
	"Questo elemento è bloccato",
	"Caricamento server...",
	"Entra",
	"Copiato!",
	"Errore",
	"%s online",
	"%s membri",
	"Invito copiato: %s",
	"Impossibile copiare, invito: %s",
	"IN RIPRODUZIONE",
	"Nessuna traccia caricata",
	"Scegli una traccia o incolla un ID audio",
	"ID audio, link Discord / web o file",
	"ID audio non valido",
	"Caricamento audio...",
	"Impossibile caricare l'audio",
	"Sconosciuto",
	"Personalizzato",
	"Traccia",
	"Capodanno tra %s",
	"Buon anno %d!",
	"Nessun risultato",
	"Fissato sullo schermo",
	"Rimosso dallo schermo",
	"Niente da mostrare",
}
P["pl"] = {
	"Ustawienia",
	"Wygląd",
	"Motyw",
	"Kolor akcentu",
	"Tworzy motyw 'Własny' na podstawie obecnego",
	"Czcionka",
	"Święta",
	"Okazja",
	"Automatycznie wybiera święto według dzisiejszej daty",
	"Automatycznie (wg daty)",
	"Boże Narodzenie",
	"Nowy Rok",
	"Halloween",
	"Walentynki",
	"Wielkanoc",
	"Księżycowy Nowy Rok",
	"Id al-Fitr",
	"Id al-Adha",
	"Dekoracje",
	"Lampki i obrazki święta w rogach",
	"Opady śniegu",
	"Śnieg, liście lub serca: przed menu, za nim lub na całym ekranie",
	"Wył.",
	"Z przodu",
	"Z tyłu",
	"Cały ekran",
	"Efekt świateł",
	"Jak świecą żarówki",
	"Migotanie",
	"Biegnące",
	"Przenikanie",
	"Stałe",
	"Interfejs",
	"Język",
	"Automatycznie używa języka Roblox",
	"Automatycznie",
	"Skala interfejsu",
	"Zmniejsz lub powiększ okno",
	"Przezroczystość okna",
	"Widać grę przez okno",
	"Animacje",
	"Wolne",
	"Normalne",
	"Szybkie",
	"Klawisz menu",
	"Znak wodny",
	"Pasek FPS, pingu i godziny (przeciągnij gdzie chcesz)",
	"Lista klawiszy",
	"Twoje klawisze i co jest włączone, na ekranie (przeciągnij)",
	"Dźwięki",
	"Włącz lub wyłącz wszystkie dźwięki",
	"Głośność",
	"Dźwięk powiadomień",
	"Domyślny ma inny dźwięk dla każdego typu",
	"Domyślny",
	"Brak",
	"Dźwięki kliknięć",
	"Przyciski, przełączniki, listy i karty",
	"Powiadomienia",
	"Pozycja",
	"Prawy dolny",
	"Prawy górny",
	"Lewy dolny",
	"Lewy górny",
	"Info",
	"Sukces",
	"Ostrzeżenie",
	"Błąd",
	"To jest powiadomienie informacyjne.",
	"To jest powiadomienie o sukcesie.",
	"To jest ostrzeżenie.",
	"To jest powiadomienie o błędzie.",
	"Tło okna",
	"Obraz lub GIF",
	"ID assetu, link do obrazu / GIF (też Discord) lub plik z workspace",
	"Przezroczystość obrazu",
	"Zastosuj",
	"Usuń",
	"Konfiguracje",
	"Zapisywane na dysku",
	"Tylko w pamięci",
	"Konfiguracje są zapisywane w %s.",
	"Ten executor nie ma funkcji plików; konfiguracje znikną po wyjściu.",
	"Nazwa konfiguracji",
	"Zapisane konfiguracje",
	"Zapisz",
	"Wczytaj",
	"Usuń",
	"Zapisano konfigurację",
	"Nie udało się zapisać",
	"Wczytano konfigurację",
	"Nie udało się wczytać",
	"Zastosowano wartości: %s",
	"Usunięto konfigurację",
	"Wczytuj automatycznie",
	"Wczytuje wybraną konfigurację po uruchomieniu skryptu",
	"Przywróć ustawienia",
	"Powrót do domyślnych ustawień skryptu",
	"Przywrócić ustawienia?",
	"Motyw, czcionka, dźwięki i inne opcje na tej stronie wrócą do domyślnych.",
	"Anuluj",
	"Przywróć",
	"Przywrócono ustawienia",
	"Przywrócono wartości domyślne.",
	"Wyłącz skrypt",
	"Zamyka menu i zatrzymuje wszystko, co robi skrypt",
	"Wyłączyć skrypt?",
	"Menu się zamknie, a funkcje zatrzymają. Uruchom skrypt ponownie, aby je przywrócić.",
	"Wyłącz",
	"System kluczy",
	"Wpisz klucz, aby kontynuować",
	"Wklej tu klucz...",
	"Zdobądź klucz",
	"Sprawdź",
	"Sprawdzanie klucza...",
	"Sprawdzanie...",
	"Klucz przyjęty. Witaj!",
	"Zbyt wiele błędnych kluczy.",
	"Nieprawidłowy klucz",
	"Skopiowano link do klucza.",
	"Skopiowano zaproszenie na Discorda.",
	"Najpierw wpisz klucz",
	"Brak połączenia z serwerem kluczy",
	"Błąd serwera kluczy (%s)",
	"Sprawdzanie klucza nie powiodło się: %s",
	"Szukaj",
	"Otwórz %s",
	"Ta karta jest zablokowana.",
	"Przygotowywanie interfejsu",
	"Wczytywanie zasobów",
	"Nakładanie motywu",
	"Prawie gotowe",
	"Na pewno?",
	"OK",
	"Anonim",
	"Gracz",
	"Online",
	"Ukryto %s",
	"Naciśnij %s lub użyj przycisku Otwórz, aby przywrócić.",
	"Klawisze",
	"WŁ.",
	"WYŁ.",
	"Brak przypisanych klawiszy",
	"Szukaj...",
	"Wybierz...",
	"Wpisz tutaj...",
	"Ten element jest zablokowany",
	"Wczytywanie serwera...",
	"Dołącz",
	"Skopiowano!",
	"Błąd",
	"%s online",
	"Członków: %s",
	"Skopiowano zaproszenie: %s",
	"Nie udało się skopiować, zaproszenie: %s",
	"TERAZ GRA",
	"Brak utworu",
	"Wybierz utwór lub wklej ID audio",
	"ID audio, link Discord / www lub plik",
	"Nieprawidłowe ID audio",
	"Wczytywanie audio...",
	"Nie udało się wczytać audio",
	"Nieznany",
	"Własny",
	"Utwór",
	"Nowy Rok za %s",
	"Szczęśliwego Nowego Roku %d!",
	"Brak wyników",
	"Przypięto do ekranu",
	"Usunięto z ekranu",
	"Nic do pokazania",
}
P["pt"] = {
	"Configurações",
	"Aparência",
	"Tema",
	"Cor de destaque",
	"Cria um tema 'Personalizado' a partir do atual",
	"Fonte",
	"Datas festivas",
	"Celebração",
	"Automático escolhe a data festiva pela data de hoje",
	"Automático (pela data)",
	"Natal",
	"Ano Novo",
	"Halloween",
	"Dia dos Namorados",
	"Páscoa",
	"Ano Novo Lunar",
	"Eid al-Fitr",
	"Eid al-Adha",
	"Decorações",
	"Luzes e desenhos da data nos cantos",
	"Neve caindo",
	"Neve, folhas ou corações: na frente do menu, atrás dele ou na tela inteira",
	"Desligado",
	"Na frente",
	"Atrás",
	"Tela inteira",
	"Efeito de luz",
	"Como as luzes acendem",
	"Piscar",
	"Sequência",
	"Esmaecer",
	"Fixo",
	"Interface",
	"Idioma",
	"Automático usa o idioma do seu Roblox",
	"Automático",
	"Escala da interface",
	"Deixe a janela menor ou maior",
	"Transparência da janela",
	"Veja o jogo através da janela",
	"Animações",
	"Lentas",
	"Normais",
	"Rápidas",
	"Tecla para abrir o menu",
	"Marca d'água",
	"Barra de FPS, ping e hora (arraste para onde quiser)",
	"Lista de teclas",
	"Suas teclas e quais estão ligadas, na tela (arraste)",
	"Sons",
	"Liga ou desliga todos os sons",
	"Volume",
	"Som de notificação",
	"Padrão usa um som diferente para cada tipo",
	"Padrão",
	"Nenhum",
	"Sons de clique",
	"Botões, chaves, listas e abas",
	"Notificações",
	"Posição",
	"Inferior direito",
	"Superior direito",
	"Inferior esquerdo",
	"Superior esquerdo",
	"Info",
	"Sucesso",
	"Aviso",
	"Erro",
	"Esta é uma notificação de informação.",
	"Esta é uma notificação de sucesso.",
	"Esta é uma notificação de aviso.",
	"Esta é uma notificação de erro.",
	"Fundo da janela",
	"Imagem ou GIF",
	"ID de asset, link de imagem / GIF (Discord também) ou arquivo do workspace",
	"Transparência da imagem",
	"Aplicar",
	"Remover",
	"Configs",
	"Salvo no disco",
	"Só na memória",
	"As configs ficam em %s.",
	"Este executor não tem funções de arquivo; as configs duram até você sair.",
	"Nome da config",
	"Configs salvas",
	"Salvar",
	"Carregar",
	"Excluir",
	"Config salva",
	"Falha ao salvar",
	"Config carregada",
	"Falha ao carregar",
	"%s valores aplicados",
	"Config excluída",
	"Carregar automaticamente",
	"Carrega a config escolhida quando o script roda",
	"Redefinir configurações",
	"Volta ao padrão deste script",
	"Redefinir configurações?",
	"Tema, fonte, sons e as outras opções desta página voltam ao padrão.",
	"Cancelar",
	"Redefinir",
	"Configurações redefinidas",
	"Padrões restaurados.",
	"Fechar o script",
	"Fecha o menu e para tudo o que o script roda",
	"Fechar o script?",
	"O menu fecha e as funções param. Rode o script de novo para trazê-lo de volta.",
	"Fechar",
	"Sistema de key",
	"Digite sua key para continuar",
	"Cole sua key aqui...",
	"Pegar key",
	"Verificar",
	"Verificando a key...",
	"Verificando...",
	"Key aceita. Bem-vindo!",
	"Muitas keys erradas.",
	"Key inválida",
	"Link da key copiado.",
	"Convite do Discord copiado.",
	"Digite uma key primeiro",
	"Não foi possível acessar o servidor de keys",
	"Erro no servidor de keys (%s)",
	"Falha ao verificar a key: %s",
	"Pesquisar",
	"Abrir %s",
	"Esta aba está bloqueada.",
	"Preparando a interface",
	"Carregando recursos",
	"Aplicando o tema",
	"Quase pronto",
	"Tem certeza?",
	"OK",
	"Anônimo",
	"Jogador",
	"Online",
	"%s oculto",
	"Aperte %s ou use o botão Abrir para mostrar de novo.",
	"Teclas",
	"ON",
	"OFF",
	"Nenhuma tecla definida ainda",
	"Pesquisar...",
	"Selecionar...",
	"Digite aqui...",
	"Este item está bloqueado",
	"Carregando servidor...",
	"Entrar",
	"Copiado!",
	"Falhou",
	"%s online",
	"%s membros",
	"Convite copiado: %s",
	"Não deu para copiar, convite: %s",
	"TOCANDO AGORA",
	"Nenhuma faixa carregada",
	"Escolha uma faixa ou cole um ID de áudio",
	"ID de áudio, link do Discord / web ou arquivo",
	"ID de áudio inválido",
	"Carregando áudio...",
	"Não foi possível carregar o áudio",
	"Desconhecido",
	"Personalizado",
	"Faixa",
	"Ano Novo em %s",
	"Feliz Ano Novo %d!",
	"Nenhum resultado",
	"Fixado na tela",
	"Removido da tela",
	"Nada para mostrar",
}
P["ru"] = {
	"Настройки",
	"Внешний вид",
	"Тема",
	"Акцентный цвет",
	"Создаёт тему 'Своя' на основе текущей",
	"Шрифт",
	"Праздники",
	"Праздник",
	"Авто выбирает праздник по сегодняшней дате",
	"Авто (по дате)",
	"Рождество",
	"Новый год",
	"Хэллоуин",
	"День святого Валентина",
	"Пасха",
	"Лунный Новый год",
	"Ураза-байрам",
	"Курбан-байрам",
	"Украшения",
	"Гирлянда и праздничные картинки по углам",
	"Снегопад",
	"Снег, листья или сердечки: перед меню, за ним или на весь экран",
	"Выкл.",
	"Спереди",
	"Сзади",
	"Весь экран",
	"Эффект огней",
	"Как горят лампочки",
	"Мерцание",
	"Бегущие огни",
	"Затухание",
	"Ровный",
	"Интерфейс",
	"Язык",
	"Авто использует язык Roblox",
	"Авто",
	"Масштаб интерфейса",
	"Сделать окно меньше или больше",
	"Прозрачность окна",
	"Видеть игру сквозь окно",
	"Анимации",
	"Медленно",
	"Обычно",
	"Быстро",
	"Клавиша меню",
	"Водяной знак",
	"Панель FPS, пинга и времени (можно перетащить)",
	"Список клавиш",
	"Твои клавиши и что включено, на экране (можно перетащить)",
	"Звуки",
	"Включить или выключить все звуки",
	"Громкость",
	"Звук уведомлений",
	"По умолчанию у каждого типа свой звук",
	"По умолчанию",
	"Нет",
	"Звуки нажатий",
	"Кнопки, переключатели, списки и вкладки",
	"Уведомления",
	"Положение",
	"Снизу справа",
	"Сверху справа",
	"Снизу слева",
	"Сверху слева",
	"Инфо",
	"Успех",
	"Предупреждение",
	"Ошибка",
	"Это информационное уведомление.",
	"Это уведомление об успехе.",
	"Это предупреждение.",
	"Это уведомление об ошибке.",
	"Фон окна",
	"Картинка или GIF",
	"ID ассета, ссылка на картинку / GIF (можно Discord) или файл из workspace",
	"Прозрачность картинки",
	"Применить",
	"Убрать",
	"Конфиги",
	"Сохраняется на диск",
	"Только в памяти",
	"Конфиги хранятся в %s.",
	"У этого экзекутора нет функций файлов; конфиги живут до выхода из игры.",
	"Имя конфига",
	"Сохранённые конфиги",
	"Сохранить",
	"Загрузить",
	"Удалить",
	"Конфиг сохранён",
	"Не удалось сохранить",
	"Конфиг загружен",
	"Не удалось загрузить",
	"Применено значений: %s",
	"Конфиг удалён",
	"Автозагрузка",
	"Загружать выбранный конфиг при запуске скрипта",
	"Сбросить настройки",
	"Вернуть стандартные настройки скрипта",
	"Сбросить настройки?",
	"Тема, шрифт, звуки и остальные настройки на этой странице вернутся к стандартным.",
	"Отмена",
	"Сбросить",
	"Настройки сброшены",
	"Стандартные значения восстановлены.",
	"Выгрузить скрипт",
	"Закрыть меню и остановить всё, что делает скрипт",
	"Выгрузить скрипт?",
	"Меню закроется, функции остановятся. Запусти скрипт снова, чтобы вернуть его.",
	"Выгрузить",
	"Система ключей",
	"Введи ключ, чтобы продолжить",
	"Вставь ключ сюда...",
	"Получить ключ",
	"Проверить",
	"Проверка ключа...",
	"Проверка...",
	"Ключ принят. Добро пожаловать!",
	"Слишком много неверных ключей.",
	"Неверный ключ",
	"Ссылка на ключ скопирована.",
	"Приглашение в Discord скопировано.",
	"Сначала введи ключ",
	"Сервер ключей недоступен",
	"Ошибка сервера ключей (%s)",
	"Ошибка проверки ключа: %s",
	"Поиск",
	"Открыть %s",
	"Эта вкладка заблокирована.",
	"Подготовка интерфейса",
	"Загрузка ресурсов",
	"Применение темы",
	"Почти готово",
	"Ты уверен?",
	"ОК",
	"Аноним",
	"Игрок",
	"В сети",
	"%s скрыт",
	"Нажми %s или кнопку «Открыть», чтобы вернуть.",
	"Клавиши",
	"ВКЛ",
	"ВЫКЛ",
	"Клавиши ещё не назначены",
	"Поиск...",
	"Выбрать...",
	"Введи здесь...",
	"Этот элемент заблокирован",
	"Загрузка сервера...",
	"Войти",
	"Скопировано!",
	"Ошибка",
	"%s в сети",
	"Участников: %s",
	"Приглашение скопировано: %s",
	"Не удалось скопировать, приглашение: %s",
	"СЕЙЧАС ИГРАЕТ",
	"Трек не загружен",
	"Выбери трек или вставь ID аудио",
	"ID аудио, ссылка Discord / веб или файл",
	"Неверный ID аудио",
	"Загрузка аудио...",
	"Не удалось загрузить аудио",
	"Неизвестно",
	"Своя",
	"Трек",
	"До Нового года %s",
	"С Новым %d годом!",
	"Ничего не найдено",
	"Закреплено на экране",
	"Убрано с экрана",
	"Пока пусто",
}
P["tr"] = {
	"Ayarlar",
	"Görünüm",
	"Tema",
	"Vurgu rengi",
	"Mevcut temadan 'Özel' bir tema oluşturur",
	"Yazı tipi",
	"Özel günler",
	"Kutlama",
	"Otomatik, bugünün tarihine göre özel günü seçer",
	"Otomatik (tarihe göre)",
	"Noel",
	"Yılbaşı",
	"Cadılar Bayramı",
	"Sevgililer Günü",
	"Paskalya",
	"Ay Yeni Yılı",
	"Ramazan Bayramı",
	"Kurban Bayramı",
	"Süslemeler",
	"Işık zinciri ve köşelerde özel günün resimleri",
	"Kar yağışı",
	"Kar, yaprak ya da kalp: menünün önünde, arkasında ya da tüm ekranda",
	"Kapalı",
	"Önde",
	"Arkada",
	"Tüm ekran",
	"Işık efekti",
	"Ampullerin nasıl yandığı",
	"Pırıltı",
	"Kayan",
	"Solma",
	"Sabit",
	"Arayüz",
	"Dil",
	"Otomatik, Roblox dilini kullanır",
	"Otomatik",
	"Arayüz boyutu",
	"Pencereyi küçült ya da büyüt",
	"Pencere saydamlığı",
	"Oyunu pencerenin arkasından gör",
	"Animasyonlar",
	"Yavaş",
	"Normal",
	"Hızlı",
	"Menü aç/kapat tuşu",
	"Bilgi çubuğu",
	"FPS, ping ve saat çubuğu (istediğin yere sürükle)",
	"Tuş listesi",
	"Tuşların ve hangilerinin açık olduğu, ekranda (istediğin yere sürükle)",
	"Sesler",
	"Tüm sesleri aç ya da kapat",
	"Ses düzeyi",
	"Bildirim sesi",
	"Varsayılan, her tür için farklı bir ses kullanır",
	"Varsayılan",
	"Yok",
	"Tıklama sesleri",
	"Butonlar, anahtarlar, açılır listeler ve sekmeler",
	"Bildirimler",
	"Konum",
	"Sağ alt",
	"Sağ üst",
	"Sol alt",
	"Sol üst",
	"Bilgi",
	"Başarılı",
	"Uyarı",
	"Hata",
	"Bu bir bilgi bildirimi.",
	"Bu bir başarı bildirimi.",
	"Bu bir uyarı bildirimi.",
	"Bu bir hata bildirimi.",
	"Pencere arka planı",
	"Resim ya da GIF",
	"Asset ID, resim / GIF linki (Discord da olur) ya da workspace dosyası",
	"Resim saydamlığı",
	"Uygula",
	"Kaldır",
	"Ayar dosyaları",
	"Diske kaydedilir",
	"Sadece bellekte",
	"Ayar dosyaları %s klasöründe tutulur.",
	"Bu executor'da dosya fonksiyonları yok; ayarlar oyundan çıkana kadar kalır.",
	"Ayar dosyası adı",
	"Kayıtlı ayar dosyaları",
	"Kaydet",
	"Yükle",
	"Sil",
	"Ayar dosyası kaydedildi",
	"Kaydedilemedi",
	"Ayar dosyası yüklendi",
	"Yüklenemedi",
	"%s değer uygulandı",
	"Ayar dosyası silindi",
	"Otomatik yükle",
	"Script çalışınca seçili ayar dosyasını yükle",
	"Ayarları sıfırla",
	"Bu script'in varsayılan ayarlarına dön",
	"Ayarlar sıfırlansın mı?",
	"Tema, yazı tipi, sesler ve bu sayfadaki diğer seçimler varsayılana döner.",
	"İptal",
	"Sıfırla",
	"Ayarlar sıfırlandı",
	"Varsayılanlar geri yüklendi.",
	"Script'i kapat",
	"Menüyü kapat ve script'in çalıştırdığı her şeyi durdur",
	"Script kapatılsın mı?",
	"Menü kapanır ve özellikleri durur. Geri getirmek için script'i tekrar çalıştır.",
	"Kapat",
	"Key Sistemi",
	"Devam etmek için key'ini gir",
	"Key'ini buraya yapıştır...",
	"Key Al",
	"Doğrula",
	"Key kontrol ediliyor...",
	"Kontrol ediliyor...",
	"Key kabul edildi. Hoş geldin!",
	"Çok fazla yanlış key girildi.",
	"Geçersiz key",
	"Key linki panoya kopyalandı.",
	"Discord daveti panoya kopyalandı.",
	"Önce bir key gir",
	"Key sunucusuna ulaşılamadı",
	"Key sunucusu hatası (%s)",
	"Key kontrolü başarısız: %s",
	"Ara",
	"%s menüsünü aç",
	"Bu sekme kilitli.",
	"Arayüz hazırlanıyor",
	"Dosyalar yükleniyor",
	"Tema uygulanıyor",
	"Neredeyse hazır",
	"Emin misin?",
	"Tamam",
	"Anonim",
	"Oyuncu",
	"Çevrimiçi",
	"%s gizlendi",
	"Geri açmak için %s tuşuna bas ya da Aç butonunu kullan.",
	"Tuşlar",
	"AÇIK",
	"KAPALI",
	"Henüz atanmış tuş yok",
	"Ara...",
	"Seç...",
	"Buraya yaz...",
	"Bu öğe kilitli",
	"Sunucu yükleniyor...",
	"Katıl",
	"Kopyalandı!",
	"Başarısız",
	"%s çevrimiçi",
	"%s üye",
	"Davet kopyalandı: %s",
	"Kopyalanamadı, davet: %s",
	"ŞİMDİ ÇALIYOR",
	"Parça yüklenmedi",
	"Bir parça seç ya da ses ID'si yapıştır",
	"Ses ID'si, Discord / web linki ya da dosya",
	"Geçersiz ses ID'si",
	"Ses yükleniyor...",
	"Ses yüklenemedi",
	"Bilinmiyor",
	"Özel",
	"Parça",
	"Yeni yıla %s",
	"Mutlu Yıllar %d!",
	"Sonuç yok",
	"Ekrana sabitlendi",
	"Ekrandan kaldırıldı",
	"Gösterilecek bir şey yok",
}
P["vi"] = {
	"Cài đặt",
	"Diện mạo",
	"Chủ đề",
	"Màu nhấn",
	"Tạo chủ đề 'Tùy chỉnh' từ chủ đề hiện tại",
	"Phông chữ",
	"Ngày lễ",
	"Dịp lễ",
	"Tự động chọn ngày lễ theo ngày hôm nay",
	"Tự động (theo ngày)",
	"Giáng sinh",
	"Năm mới",
	"Halloween",
	"Lễ Tình nhân",
	"Lễ Phục sinh",
	"Tết Nguyên Đán",
	"Lễ Eid al-Fitr",
	"Lễ Eid al-Adha",
	"Trang trí",
	"Dây đèn và hình ngày lễ ở các góc",
	"Tuyết rơi",
	"Tuyết, lá hoặc trái tim: trước menu, sau menu hoặc khắp màn hình",
	"Tắt",
	"Phía trước",
	"Phía sau",
	"Toàn màn hình",
	"Hiệu ứng đèn",
	"Cách bóng đèn sáng",
	"Lấp lánh",
	"Chạy đuổi",
	"Mờ dần",
	"Cố định",
	"Giao diện",
	"Ngôn ngữ",
	"Tự động dùng ngôn ngữ Roblox của bạn",
	"Tự động",
	"Tỷ lệ giao diện",
	"Thu nhỏ hoặc phóng to cửa sổ",
	"Độ trong suốt cửa sổ",
	"Nhìn thấy trò chơi qua cửa sổ",
	"Hiệu ứng chuyển động",
	"Chậm",
	"Bình thường",
	"Nhanh",
	"Phím mở menu",
	"Thanh thông tin",
	"Thanh FPS, ping và giờ (kéo đi đâu cũng được)",
	"Danh sách phím",
	"Các phím của bạn và phím nào đang bật, trên màn hình (kéo được)",
	"Âm thanh",
	"Bật hoặc tắt mọi âm thanh",
	"Âm lượng",
	"Âm báo",
	"Mặc định dùng âm khác nhau cho mỗi loại",
	"Mặc định",
	"Không có",
	"Âm thanh khi bấm",
	"Nút, công tắc, danh sách và thẻ",
	"Thông báo",
	"Vị trí",
	"Dưới bên phải",
	"Trên bên phải",
	"Dưới bên trái",
	"Trên bên trái",
	"Thông tin",
	"Thành công",
	"Cảnh báo",
	"Lỗi",
	"Đây là thông báo thông tin.",
	"Đây là thông báo thành công.",
	"Đây là thông báo cảnh báo.",
	"Đây là thông báo lỗi.",
	"Nền cửa sổ",
	"Ảnh hoặc GIF",
	"ID asset, liên kết ảnh / GIF (cả Discord) hoặc tệp trong workspace",
	"Độ trong suốt ảnh",
	"Áp dụng",
	"Gỡ bỏ",
	"Cấu hình",
	"Lưu vào ổ đĩa",
	"Chỉ trong bộ nhớ",
	"Cấu hình được lưu trong %s.",
	"Executor này không có hàm tệp; cấu hình chỉ còn đến khi bạn thoát.",
	"Tên cấu hình",
	"Cấu hình đã lưu",
	"Lưu",
	"Tải",
	"Xóa",
	"Đã lưu cấu hình",
	"Lưu thất bại",
	"Đã tải cấu hình",
	"Tải thất bại",
	"Đã áp dụng %s giá trị",
	"Đã xóa cấu hình",
	"Tự động tải",
	"Tải cấu hình đã chọn khi chạy script",
	"Đặt lại cài đặt",
	"Quay về mặc định của script này",
	"Đặt lại cài đặt?",
	"Chủ đề, phông chữ, âm thanh và các lựa chọn khác trên trang này sẽ về mặc định.",
	"Hủy",
	"Đặt lại",
	"Đã đặt lại cài đặt",
	"Đã khôi phục mặc định.",
	"Tắt script",
	"Đóng menu và dừng mọi thứ script đang chạy",
	"Tắt script?",
	"Menu sẽ đóng và các tính năng dừng lại. Chạy lại script để mở lại.",
	"Tắt",
	"Hệ thống key",
	"Nhập key để tiếp tục",
	"Dán key vào đây...",
	"Lấy key",
	"Xác minh",
	"Đang kiểm tra key...",
	"Đang kiểm tra...",
	"Key hợp lệ. Chào mừng!",
	"Nhập sai key quá nhiều lần.",
	"Key không hợp lệ",
	"Đã sao chép liên kết key.",
	"Đã sao chép lời mời Discord.",
	"Hãy nhập key trước",
	"Không kết nối được máy chủ key",
	"Lỗi máy chủ key (%s)",
	"Kiểm tra key thất bại: %s",
	"Tìm kiếm",
	"Mở %s",
	"Thẻ này đã bị khóa.",
	"Đang chuẩn bị giao diện",
	"Đang tải tài nguyên",
	"Đang áp dụng chủ đề",
	"Sắp xong",
	"Bạn chắc chứ?",
	"OK",
	"Ẩn danh",
	"Người chơi",
	"Trực tuyến",
	"Đã ẩn %s",
	"Nhấn %s hoặc dùng nút Mở để hiện lại.",
	"Phím tắt",
	"BẬT",
	"TẮT",
	"Chưa gán phím nào",
	"Tìm kiếm...",
	"Chọn...",
	"Nhập tại đây...",
	"Mục này đã bị khóa",
	"Đang tải máy chủ...",
	"Tham gia",
	"Đã chép!",
	"Thất bại",
	"%s trực tuyến",
	"%s thành viên",
	"Đã chép lời mời: %s",
	"Không chép được, lời mời: %s",
	"ĐANG PHÁT",
	"Chưa có bài nào",
	"Chọn bài hoặc dán ID âm thanh",
	"ID âm thanh, liên kết Discord / web hoặc tệp",
	"ID âm thanh không hợp lệ",
	"Đang tải âm thanh...",
	"Không tải được âm thanh",
	"Không rõ",
	"Tùy chỉnh",
	"Bài hát",
	"Năm mới sau %s",
	"Chúc mừng năm mới %d!",
	"Không có kết quả",
	"Đã ghim lên màn hình",
	"Đã gỡ khỏi màn hình",
	"Không có gì để hiển thị",
}
return { Keys = K, Packs = P, Names = { ["de"] = "Deutsch", ["es"] = "Español", ["fr"] = "Français", ["id"] = "Bahasa Indonesia", ["it"] = "Italiano", ["pl"] = "Polski", ["pt"] = "Português", ["ru"] = "Русский", ["tr"] = "Türkçe", ["vi"] = "Tiếng Việt" } }
end

__VMODULES["Core/Notify"] = function(require)
-- VeltroxUI / Core / Notify
-- Stacked toast notifications.
-- opts: Title, Content, Type ("Info" | "Success" | "Warning" | "Error"), Icon, Image (avatar/logo, any asset source),
--       Duration (seconds, 0 = stays until closed), Buttons = { { Title, Icon, Variant = "Primary", Callback } },
--       Callback (click on the card), OnClose, Color (theme key overriding the type color),
--       Sound (preset name, asset id, link or file; false = silent; default comes from Sounds.Notify),
--       SoundVolume (0 - 1, multiplies the notification volume)

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Assets = require("Core/Assets")
local Sounds = require("Core/Sounds")
local Seasonal = require("Core/Seasonal")

local RunService = game:GetService("RunService")

local Notify = {}

Notify.Position = "BottomRight" -- BottomRight | TopRight | BottomLeft | TopLeft
Notify.Max = 5
Notify.Width = 330
Notify.DefaultSound = nil -- legacy: one sound for every type (use Sounds.Notify instead)

local holder
local active = {}
local order = 0

local TypeStyle = {
	Info = { Icon = "info", Color = "Accent" },
	Success = { Icon = "circle-check", Color = "Success" },
	Warning = { Icon = "triangle-alert", Color = "Warning" },
	Error = { Icon = "circle-x", Color = "Danger" },
}

local function placeHolder()
	if not holder then return end
	local right = Notify.Position:find("Right") ~= nil
	local bottom = Notify.Position:find("Bottom") ~= nil
	holder.AnchorPoint = Vector2.new(right and 1 or 0, bottom and 1 or 0)
	holder.Position = UDim2.new(right and 1 or 0, right and -16 or 16, bottom and 1 or 0, bottom and -16 or 16)
	holder.Size = UDim2.new(0, Notify.Width, 1, -32)
	local layout = holder:FindFirstChildOfClass("UIListLayout")
	if layout then
		layout.HorizontalAlignment = right and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left
		layout.VerticalAlignment = bottom and Enum.VerticalAlignment.Bottom or Enum.VerticalAlignment.Top
	end
end

function Notify.Init(screenGui)
	if holder and holder.Parent then return holder end
	holder = Util.New("Frame", {
		Name = "Notifications",
		BackgroundTransparency = 1,
		ZIndex = 100,
		Parent = screenGui,
	})
	Util.List(holder, 10)
	placeHolder()
	return holder
end

function Notify.SetPosition(pos)
	Notify.Position = pos
	placeHolder()
end

function Notify.Send(opts)
	opts = opts or {}
	if not holder or not holder.Parent then return nil end
	local style = TypeStyle[opts.Type or "Info"] or TypeStyle.Info
	local colorKey = opts.Color or style.Color
	local duration = tonumber(opts.Duration) or 5
	local fromRight = Notify.Position:find("Right") ~= nil
	local slide = fromRight and 60 or -60
	order = order + 1

	-- newest closest to the screen edge
	local bottom = Notify.Position:find("Bottom") ~= nil
	local wrap = Util.New("Frame", {
		Name = "Toast",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = bottom and order or -order,
		ZIndex = 100,
		Parent = holder,
	})

	local card = Util.New("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.fromOffset(slide, 0),
		GroupTransparency = 1,
		BackgroundTransparency = 0.04,
		ZIndex = 100,
		ThemeTag = { BackgroundColor3 = "Notification" },
		Parent = wrap,
	})
	Util.Corner(16, card)
	Util.Stroke(card, "Stroke", 0.9)
	Util.NativeShadow(card, { Transparency = 0.6, Blur = 18, Y = 6 })
	-- holidays: a small corner picture and a string of lights on the card
	local festive = Seasonal.NotifyStyle()
	if festive then Seasonal.Safe(Seasonal.DecorateCard, card, nil, festive, { Scale = 0.7, HatOffset = Vector2.new(2, 7), Corner = 16 }) end

	-- soft accent glow on the leading edge
	local glow = Util.New("Frame", {
		BorderSizePixel = 0, Size = UDim2.new(0.55, 0, 1, 0), BackgroundTransparency = 0,
		ThemeTag = { BackgroundColor3 = colorKey }, Parent = card,
	})
	Util.New("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(1, 1) }),
		Parent = glow,
	})
	local bar = Util.New("Frame", {
		BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 14), Size = UDim2.new(0, 3, 1, -28),
		ThemeTag = { BackgroundColor3 = colorKey }, Parent = card,
	})
	Util.Round(bar)

	local inner = Util.New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card,
	})
	Util.Padding(inner, 14, 14, 16, 16)
	Util.List(inner, 10)

	-- header row: icon/image, texts, close
	local row = Util.New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = inner,
	})
	local leadSize = opts.Image and 40 or 34
	local lead = Util.New("Frame", {
		Size = UDim2.fromOffset(leadSize, leadSize), BackgroundTransparency = opts.Image and 1 or 0.82,
		ThemeTag = { BackgroundColor3 = colorKey }, Parent = row,
	})
	if opts.Image then
		Util.Round(lead)
		local img = Util.New("ImageLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, Parent = lead,
		})
		Util.Round(img)
		Util.Stroke(img, colorKey, 0.3, 1.5)
		Assets.Apply(img, opts.Image)
	else
		Util.Corner(11, lead)
		Icons.Create(opts.Icon or style.Icon, {
			Size = 18, Color = colorKey, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = lead,
		})
	end

	local texts = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(leadSize + 12, 0), Size = UDim2.new(1, -(leadSize + 40), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = row,
	})
	Util.List(texts, 3)
	Util.New("UISizeConstraint", { MinSize = Vector2.new(0, leadSize), Parent = texts })
	local titleLabel = Util.Label({
		Text = tostring(opts.Title or "Notification"), TextSize = 15, Weight = Enum.FontWeight.Bold,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Parent = texts,
	})
	local contentLabel = Util.Label({
		Text = tostring(opts.Content or ""), TextSize = 13, Color = "SubText", Weight = Enum.FontWeight.Regular,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 2,
		Visible = opts.Content ~= nil and opts.Content ~= "", Parent = texts,
	})

	local closeBtn = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 4, 0, -2), Size = UDim2.fromOffset(24, 24), ZIndex = 3, Parent = row,
	})
	Util.Round(closeBtn)
	Theme.Bind(closeBtn, { BackgroundColor3 = "ElementHover" })
	Icons.Create("x", { Size = 14, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = closeBtn })
	closeBtn.MouseEnter:Connect(function() Util.Tween(closeBtn, 0.15, { BackgroundTransparency = 0 }) end)
	closeBtn.MouseLeave:Connect(function() Util.Tween(closeBtn, 0.15, { BackgroundTransparency = 1 }) end)

	local toast = { Closed = false }

	-- action buttons
	if type(opts.Buttons) == "table" and #opts.Buttons > 0 then
		local btnRow = Util.New("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), LayoutOrder = 2, Parent = inner,
		})
		local n = math.min(#opts.Buttons, 3)
		Util.List(btnRow, 8, Enum.FillDirection.Horizontal)
		for i = 1, n do
			local b = opts.Buttons[i]
			local primary = b.Variant == "Primary" or (b.Variant == nil and i == 1 and n > 1)
			local bg = primary and colorKey or "Element"
			local fg = primary and (colorKey == "Accent" and "AccentText" or "Background") or "Text"
			local btn = Util.New("TextButton", {
				Text = "", AutoButtonColor = false, Size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0), LayoutOrder = i,
				ThemeTag = { BackgroundColor3 = bg }, Parent = btnRow,
			})
			Util.Corner(10, btn)
			local c = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = btn })
			Util.List(c, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
			if b.Icon then Icons.Create(b.Icon, { Size = 14, Color = fg, Parent = c }) end
			Util.Label({
				Text = tostring(b.Title or "OK"), TextSize = 13, Weight = Enum.FontWeight.SemiBold, Color = fg,
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = c,
			})
			btn.MouseButton1Click:Connect(function()
				Util.SafeCall(b.Callback)
				if b.KeepOpen ~= true then task.spawn(toast.Close, toast) end
			end)
		end
	end

	-- progress
	local track = Util.New("Frame", {
		BackgroundTransparency = 0.9, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 3), LayoutOrder = 3,
		Visible = duration > 0, ThemeTag = { BackgroundColor3 = "Stroke" }, Parent = inner,
	})
	Util.Round(track)
	local fill = Util.New("Frame", {
		BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ThemeTag = { BackgroundColor3 = colorKey }, Parent = track,
	})
	Util.Round(fill)

	-- click on the card body
	local hover = false
	local hit = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = card,
	})
	hit.MouseEnter:Connect(function() hover = true end)
	hit.MouseLeave:Connect(function() hover = false end)
	if opts.Callback then
		hit.MouseButton1Click:Connect(function()
			Util.SafeCall(opts.Callback)
			task.spawn(toast.Close, toast)
		end)
	end
	-- keep foreground controls above the hit area
	for _, d in ipairs({ row, closeBtn }) do d.ZIndex = 2 end
	inner.ZIndex = 2

	function toast:Close()
		if self.Closed then return end
		self.Closed = true
		for i, t in ipairs(active) do if t == self then table.remove(active, i) break end end
		Util.Tween(card, 0.25, { GroupTransparency = 1, Position = UDim2.fromOffset(slide, 0) })
		task.wait(0.18)
		Util.Tween(wrap, 0.25, { Size = UDim2.new(1, 0, 0, 0) })
		task.wait(0.27)
		wrap:Destroy()
		if opts.OnClose then Util.SafeCall(opts.OnClose) end
	end
	function toast:SetTitle(t) titleLabel.Text = tostring(t) end
	function toast:SetContent(t)
		contentLabel.Text = tostring(t or "")
		contentLabel.Visible = t ~= nil and t ~= ""
	end

	closeBtn.MouseButton1Click:Connect(function() task.spawn(toast.Close, toast) end)

	table.insert(active, toast)
	while #active > Notify.Max do
		local oldest = table.remove(active, 1)
		task.spawn(oldest.Close, oldest)
	end

	local sound = opts.Sound
	if sound == nil then sound = Notify.DefaultSound end
	Sounds.PlayNotify(TypeStyle[opts.Type or "Info"] and (opts.Type or "Info") or "Info", sound, opts.SoundVolume)

	task.defer(function()
		local h = card.AbsoluteSize.Y
		if h <= 1 then task.wait() h = card.AbsoluteSize.Y end
		Util.Tween(wrap, 0.3, { Size = UDim2.new(1, 0, 0, h) })
		Util.Tween(card, 0.45, { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
		card:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if not toast.Closed then wrap.Size = UDim2.new(1, 0, 0, card.AbsoluteSize.Y) end
		end)
		if duration <= 0 then return end
		local remaining = duration
		while remaining > 0 and not toast.Closed do
			local dt = RunService.Heartbeat:Wait()
			if not hover then
				remaining = remaining - dt
				fill.Size = UDim2.fromScale(math.max(remaining / duration, 0), 1)
			end
		end
		toast:Close()
	end)

	return toast
end

return Notify
end

__VMODULES["Core/Seasonal"] = function(require)
-- VeltroxUI / Core / Seasonal
-- Holiday decorations: a string of glass bulbs that glow and light up the window, a picture on
-- each top corner, sparkles and falling snow (or leaves, or hearts). They show on the window, the
-- key screen, the loading screen, notifications and the open button.
--
-- The date picks the style (Seasonal.Default = "Auto"), so scripts written before this version
-- keep working unchanged and simply get the decorations in season:
--   Christmas   1 December - 6 January    lights, Santa hat, holly, snow and a snow cap
--   NewYear     31 December - 1 January   Christmas plus fireworks and a countdown to midnight
--   Halloween   24 October - 1 November   orange and purple lights, a pumpkin, a web, leaves, bats
--   Valentine   10 - 15 February          red and pink lights, hearts
--   Easter        Thursday before Easter - Easter Monday (worked out each year)   eggs, a bunny, petals
--   LunarNewYear  the day before - 6 days after (dates to 2035)   a red lantern, plum blossom, fireworks
--   EidFitr       Ramazan Bayramı: the day before and its 3 days (dates to 2035)   a crescent, a lantern, stars
--   EidAdha       Kurban Bayramı: the day before and its 4 days (dates to 2035)    the same
--
--   CreateWindow({ Decorations = "Auto" })       -- the default: the style of the season, nothing otherwise
--   CreateWindow({ Decorations = "Halloween" })  -- always this style
--   CreateWindow({ Decorations = false })        -- never
--   Window:SetDecorations({
--       Style = "Christmas",       -- the base the other options change
--       Lights = true,
--       Hat = true, Holly = true,  -- the left and right corner pictures (a hat and holly at Christmas)
--       Snow = "Front",            -- falling snow/leaves/hearts: "Front" | "Back" | "Screen" | false
--       SnowAmount = 26,
--       Mode = "Twinkle",          -- "Twinkle" | "Chase" | "Fade" | "Steady"
--       Glow = true,               -- coloured light from the bulbs falls on the window
--       Sparkles = true,           -- tiny glints around the bulbs
--       SnowCap = true,            -- snow piled up along the top edge
--       Garland = "grass",         -- without snow, the band the lights hang on: "grass" | "silk" |
--                                  -- "gold" | "ribbon" | "night" | false
--       Swing = true,              -- bulbs and hat swing when the window moves or the mouse brushes them
--       Bats = true,               -- (Halloween) bats fly past now and then
--       Fireworks = true,          -- (NewYear) fireworks behind the window
--       Countdown = true,          -- (NewYear) time left to midnight in the title bar
--       Colors = { Color3, ... },  -- your own bulb colours
--   })
--   VeltroxUI.Seasonal.Default = false   -- before CreateWindow: no decorations unless asked for
--   VeltroxUI.Seasonal.Lite = true       -- fewer snowflakes, fewer light updates (on by default on phones and tablets)
--   VeltroxUI.Seasonal.Calendar          -- the dates above; remove an entry to skip that season
--   VeltroxUI.Seasonal.TimeOffset = 3600 -- seconds added to the clock (try a season or the countdown)
--
-- All the pictures are in one small file (assets/seasonal/atlas-5.png), downloaded once while the
-- library loads and then read from disk. It needs getcustomasset; without it the bulbs are drawn
-- with frames and the snowflakes are round. A decoration that fails never stops the hub.

local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Assets = require("Core/Assets")

local Seasonal = {}

Seasonal.BaseURL = "https://raw.githubusercontent.com/haktocan/VeltroxUI/main/assets/seasonal/"
Seasonal.Default = "Auto"
-- Left/Right: the corner pictures, Bulbs: which bulbs of the atlas (see BulbColors), Falling:
-- what falls ("snow", "leaves", "hearts"), Theme: used when the script picks no theme
local christmas = {
	Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 26,
	Mode = "Twinkle", Glow = true, Sparkles = true, SnowCap = true,
	Left = "santa-hat", Right = "holly", Bulbs = { 1, 2, 3, 4, 5 }, Falling = "snow", Theme = "Christmas",
}
local newYear = table.clone(christmas)
newYear.Fireworks, newYear.Countdown = true, true
Seasonal.Presets = {
	Christmas = christmas,
	NewYear = newYear,
	Halloween = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 18,
		Mode = "Twinkle", Glow = true, Sparkles = false, SnowCap = false, Garland = "night", Bats = true,
		Left = "pumpkin", Right = "web", Bulbs = { 5, 6, 3 }, Falling = "leaves", Theme = "Halloween",
		WireColor = Color3.fromRGB(28, 20, 30),
	},
	Valentine = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 20,
		Mode = "Fade", Glow = true, Sparkles = true, SnowCap = false,
		Left = "heart-bow", Right = "hearts", Bulbs = { 2, 7, 8, 7 }, Falling = "hearts", Theme = "Valentine", Garland = "ribbon",
		WireColor = Color3.fromRGB(58, 24, 36),
	},
	Easter = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 18,
		Mode = "Fade", Glow = true, Sparkles = true, SnowCap = false,
		Left = "egg", Right = "bunny", Bulbs = { 1, 7, 3, 4, 6 }, Falling = "petals", Theme = "Spring", Garland = "grass",
		WireColor = Color3.fromRGB(46, 70, 44),
	},
	LunarNewYear = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 16,
		Mode = "Chase", Glow = true, Sparkles = true, SnowCap = false, Fireworks = true,
		Left = "lantern", Right = "blossom", Bulbs = { 2, 1, 2, 5 }, Falling = "blossoms", Theme = "Lunar", Garland = "silk",
		WireColor = Color3.fromRGB(70, 22, 16),
	},
	EidFitr = {
		Lights = true, Hat = true, Holly = true, Snow = "Front", SnowAmount = 16,
		Mode = "Twinkle", Glow = true, Sparkles = true, SnowCap = false,
		Left = "crescent", Right = "fanoos", Bulbs = { 1, 3, 8, 1 }, Falling = "stars", Theme = "Eid", Garland = "gold",
		WireColor = Color3.fromRGB(70, 56, 24),
	},
}
Seasonal.Presets.EidAdha = table.clone(Seasonal.Presets.EidFitr)
-- the day of Easter Sunday in `year` (Western churches), as month, day
function Seasonal.Easter(year)
	local fl = math.floor
	local a, b, c = year % 19, fl(year / 100), year % 100
	local d, e = fl(b / 4), b % 4
	local f = fl((b + 8) / 25)
	local g = fl((b - f + 1) / 3)
	local h = (19 * a + b - d - g + 15) % 30
	local i, k = fl(c / 4), c % 4
	local l = (32 + 2 * e + 2 * i - h - k) % 7
	local m = fl((a + 11 * h + 22 * l) / 451)
	local n = h + l - 7 * m + 114
	return fl(n / 31), n % 31 + 1
end

-- holidays that move each year: the first day, by year (a day may be off by one in some countries,
-- so the decorations start a day early)
Seasonal.Dates = {
	LunarNewYear = {
		[2026] = { 2, 17 }, [2027] = { 2, 6 }, [2028] = { 1, 26 }, [2029] = { 2, 13 }, [2030] = { 2, 3 },
		[2031] = { 1, 23 }, [2032] = { 2, 11 }, [2033] = { 1, 31 }, [2034] = { 2, 19 }, [2035] = { 2, 8 },
	},
	EidFitr = {
		[2026] = { 3, 20 }, [2027] = { 3, 9 }, [2028] = { 2, 26 }, [2029] = { 2, 14 }, [2030] = { 2, 4 },
		[2031] = { 1, 24 }, [2032] = { 1, 14 }, [2033] = { { 1, 2 }, { 12, 23 } }, [2034] = { 12, 12 }, [2035] = { 12, 1 },
	},
	EidAdha = {
		[2026] = { 5, 27 }, [2027] = { 5, 16 }, [2028] = { 5, 5 }, [2029] = { 4, 24 }, [2030] = { 4, 13 },
		[2031] = { 4, 2 }, [2032] = { 3, 22 }, [2033] = { 3, 11 }, [2034] = { 3, 1 }, [2035] = { 2, 18 },
	},
}

-- first match wins, so short holidays come before long ones (the New Year and the Eids before the
-- weeks of Christmas); From/To are { month, day }. An entry with Date = function(year) -> month, day
-- (or a Seasonal.Dates table) runs Before days early and lasts Days days.
Seasonal.Calendar = {
	{ Style = "Halloween", From = { 10, 24 }, To = { 11, 1 } },
	{ Style = "NewYear", From = { 12, 31 }, To = { 1, 1 } },
	{ Style = "EidFitr", Date = Seasonal.Dates.EidFitr, Before = 1, Days = 3 },
	{ Style = "EidAdha", Date = Seasonal.Dates.EidAdha, Before = 1, Days = 4 },
	{ Style = "LunarNewYear", Date = Seasonal.Dates.LunarNewYear, Before = 1, Days = 7 },
	{ Style = "Easter", Date = Seasonal.Easter, Before = 3, Days = 2 },
	{ Style = "Christmas", From = { 12, 1 }, To = { 1, 6 } },
	{ Style = "Valentine", From = { 2, 10 }, To = { 2, 15 } },
}
Seasonal.Modes = { "Twinkle", "Chase", "Fade", "Steady" }
-- phones and tablets: fewer snowflakes and 20 light updates a second instead of 30
Seasonal.Lite = UIS.TouchEnabled and not UIS.KeyboardEnabled
Seasonal.SnowLayers = { "Front", "Back", "Screen" }
-- same order as the bulbs in the atlas
Seasonal.BulbColors = {
	Color3.fromRGB(255, 196, 64),  -- warm yellow
	Color3.fromRGB(242, 66, 76),   -- red
	Color3.fromRGB(70, 206, 112),  -- green
	Color3.fromRGB(72, 152, 255),  -- blue
	Color3.fromRGB(255, 142, 52),  -- orange
	Color3.fromRGB(170, 96, 255),  -- purple
	Color3.fromRGB(255, 96, 180),  -- pink
	Color3.fromRGB(255, 244, 222), -- warm white
}
-- settings of the decorations on screen: windows set it, notifications follow it
-- (nil = no window yet, so Default decides; false = switched off)
Seasonal.Current = nil
-- seconds added to the clock, to try a season or the New Year countdown on any day
Seasonal.TimeOffset = 0
-- how fast the decorations move: 0.5 = slow motion (handy for recording a demo)
Seasonal.Speed = 1

function Seasonal.Now()
	return os.time() + (tonumber(Seasonal.TimeOffset) or 0)
end

function Seasonal.Today()
	return os.date("*t", Seasonal.Now())
end

-- the style of the season on `date` (default: today), or nil
-- a day count for comparing dates (both read the same way, so the time zone doesn't matter)
local function dayNumber(year, month, day)
	return math.floor(os.time({ year = year, month = month, day = day, hour = 12 }) / 86400)
end

local function onMovingDay(e, date)
	local today = dayNumber(date.year, date.month, date.day)
	for year = date.year, date.year + 1 do -- a holiday early in January starts in December
		local starts = {}
		if type(e.Date) == "function" then
			local ok, m, d = pcall(e.Date, year)
			if ok and m then starts = { { m, d } } end
		elseif type(e.Date) == "table" then
			local v = e.Date[year]
			if type(v) == "table" then starts = type(v[1]) == "table" and v or { v } end
		end
		for _, md in ipairs(starts) do
			local first = dayNumber(year, md[1], md[2])
			if today >= first - (e.Before or 0) and today < first + (e.Days or 1) then return true end
		end
	end
	return false
end

function Seasonal.Season(date)
	date = date or Seasonal.Today()
	local md = date.month * 100 + date.day
	for _, e in ipairs(Seasonal.Calendar) do
		local inside = false
		if e.Date then
			inside = onMovingDay(e, date)
		elseif e.From and e.To then
			local from, to = e.From[1] * 100 + e.From[2], e.To[1] * 100 + e.To[2]
			if from <= to then inside = md >= from and md <= to else inside = md >= from or md <= to end
		end
		if inside and Seasonal.Presets[e.Style] then return e.Style end
	end
	return nil
end

-- 1 December - 6 January
function Seasonal.IsChristmas(date)
	date = date or Seasonal.Today()
	return date.month == 12 or (date.month == 1 and date.day <= 6)
end

-- spec -> full settings table, or nil when nothing should show
function Seasonal.Normalize(spec)
	if spec == "Auto" or spec == "auto" then
		spec = Seasonal.Season()
		if not spec then return nil end
	end
	if spec == true or type(spec) == "string" then spec = { Style = spec == true and "Christmas" or spec } end
	if type(spec) ~= "table" then return nil end
	local style = spec.Style
	if spec.Auto then
		style = Seasonal.Season()
		if not style then return nil end
	end
	if not Seasonal.Presets[style or ""] then style = "Christmas" end
	local out = {}
	for k, v in pairs(Seasonal.Presets[style]) do out[k] = v end
	for k, v in pairs(spec) do out[k] = v end
	out.Style, out.Auto = style, nil
	-- the snow cap comes with the lights and corner pictures unless asked for (1.5.0 tables stay as they were)
	if spec.SnowCap == nil and out.SnowCap then out.SnowCap = (out.Lights or out.Hat or out.Holly) and true or false end
	if out.Snow == true then out.Snow = "Front" end
	if out.Snow ~= false and not table.find(Seasonal.SnowLayers, out.Snow) then out.Snow = false end
	if out.Twinkle == false then out.Mode = "Steady" end -- 1.5 beta option
	if not table.find(Seasonal.Modes, out.Mode) then out.Mode = "Twinkle" end
	if out.Garland ~= nil and not Seasonal.Garlands[out.Garland] then out.Garland = false end
	if not (out.Lights or out.Hat or out.Holly or out.Snow or out.SnowCap or out.Fireworks or out.Countdown) then return nil end
	return out
end

-- what a window with this Decorations option (nil = the default) shows
function Seasonal.Resolve(spec)
	if spec == nil then spec = Seasonal.Default end
	return Seasonal.Normalize(spec)
end

-- runs fn(...) and returns its result; an error only prints a warning, so a decoration that
-- fails never stops a window, key screen or notification from opening
function Seasonal.Safe(fn, ...)
	local ok, res = pcall(fn, ...)
	if ok then return res end
	warn("[VeltroxUI] decorations: " .. tostring(res))
	return nil
end

-- One Heartbeat drives every decoration ------------------------------------------------------
local tickers = {}
local tickConn
local clock = 0

local renderers = {}
local renderConn

-- runs right before each frame is drawn: layers that follow a card stay exactly on it while it moves
local function trackRender(fn)
	renderers[fn] = true
	if not renderConn then
		renderConn = RunService.RenderStepped:Connect(function()
			for f in pairs(renderers) do
				local ok, err = pcall(f)
				if not ok then
					renderers[f] = nil
					warn("[VeltroxUI] decorations: " .. tostring(err))
				end
			end
			if next(renderers) == nil and renderConn then
				renderConn:Disconnect()
				renderConn = nil
			end
		end)
	end
	return { Disconnect = function() renderers[fn] = nil end }
end

local function track(fn)
	tickers[fn] = true
	if not tickConn then
		tickConn = RunService.Heartbeat:Connect(function(dt)
			dt = dt * (tonumber(Seasonal.Speed) or 1)
			clock = clock + dt
			local still = (Util.AnimationSpeed or 1) <= 0
			for f in pairs(tickers) do
				local ok, err = pcall(f, dt, clock, still)
				if not ok then
					tickers[f] = nil
					warn("[VeltroxUI] decorations: " .. tostring(err))
				end
			end
			if next(tickers) == nil and tickConn then
				tickConn:Disconnect()
				tickConn = nil
			end
		end)
	end
	return { Disconnect = function() tickers[fn] = nil end }
end

-- Pictures -------------------------------------------------------------------------------------
-- where each picture sits in the atlas: x, y, width, height (keep in step with tools/make_seasonal.py)
local ATLAS = {
	["santa-hat"] = { 4, 4, 128, 128 },
	holly = { 140, 4, 128, 128 },
	pumpkin = { 276, 4, 128, 128 },
	glow = { 412, 4, 64, 64 },
	sparkle = { 412, 72, 32, 32 },
	snowflake = { 448, 72, 32, 32 },
	leaf = { 412, 108, 32, 32 },
	heart = { 448, 108, 32, 32 },
	web = { 4, 140, 128, 128 },
	["heart-bow"] = { 140, 140, 128, 128 },
	hearts = { 276, 140, 128, 128 },
	bat = { 412, 144, 64, 40 },
	egg = { 4, 404, 128, 128 },
	bunny = { 140, 404, 128, 128 },
	lantern = { 276, 404, 128, 128 },
	petal = { 412, 404, 32, 32 },
	star = { 448, 404, 32, 32 },
	blossom = { 4, 540, 128, 128 },
	crescent = { 140, 540, 128, 128 },
	fanoos = { 276, 540, 128, 128 },
	bulbs = { 4, 276, 320, 64 },        -- eight bulbs, 40 x 64 each, in the order of BulbColors
	["cap-left"] = { 4, 348, 52, 48 },
	["cap-middle"] = { 72, 348, 360, 48 },
	["cap-right"] = { 444, 348, 52, 48 },
}
-- garlands, laid out like the snow cap, one row each (the band the lights hang on when there is
-- no snow): Easter grass, Lunar New Year silk, the Eids' green and gold, a Valentine ribbon, Halloween
Seasonal.Garlands = {}
for i, name in ipairs({ "grass", "silk", "gold", "ribbon", "night" }) do
	local y = 676 + (i - 1) * 52
	ATLAS[name .. "-left"] = { 4, y, 52, 48 }
	ATLAS[name .. "-middle"] = { 72, y, 360, 48 }
	ATLAS[name .. "-right"] = { 444, y, 52, 48 }
	Seasonal.Garlands[name] = true
end
Seasonal.Atlas = ATLAS

-- players keep a downloaded copy: give the file a new name when the art changes
Seasonal.AtlasFile = "atlas-5.png"

local atlasId, atlasFor          -- content id of the atlas, and the URL it came from
local waiting, loading, failedAt = {}, false, nil

-- fn(id) once the atlas is available: right away when it already is, so nothing flickers
local onAtlas
function onAtlas(fn)
	local url = Seasonal.BaseURL .. Seasonal.AtlasFile
	if atlasId and atlasFor == url then fn(atlasId) return end
	table.insert(waiting, fn)
	if loading then return end
	if failedAt and os.clock() - failedAt < 30 then return end -- don't hammer a link that just failed
	loading = true
	task.spawn(function()
		local ok, id = pcall(Assets.Resolve, url, "image")
		loading = false
		if ok and type(id) == "string" and id ~= "" and url == Seasonal.BaseURL .. Seasonal.AtlasFile then
			atlasId, atlasFor, failedAt = id, url, nil
		else
			failedAt = os.clock()
		end
		local list = waiting
		waiting = {}
		if atlasId then
			for _, f in ipairs(list) do task.spawn(f, atlasId) end
		elseif not failedAt and #list > 0 then
			-- BaseURL changed while the old link was loading: load the new one
			for _, f in ipairs(list) do onAtlas(f) end
		end
	end)
end

-- start the download early (the library does this while it loads, in season)
function Seasonal.Preload()
	onAtlas(function() end)
end

-- point an ImageLabel at one picture of the atlas (column picks a bulb)
local function usePicture(img, id, name, column)
	local r = ATLAS[name]
	if not r then return end
	img.Image = id
	if name == "bulbs" then
		img.ImageRectOffset = Vector2.new(r[1] + ((column or 1) - 1) * 40, r[2])
		img.ImageRectSize = Vector2.new(40, 64)
	else
		img.ImageRectOffset = Vector2.new(r[1], r[2])
		img.ImageRectSize = Vector2.new(r[3], r[4])
	end
end

local function frame(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 0
	props.BorderSizePixel = 0
	props.Active = false
	return Util.New("Frame", props)
end

-- an ImageLabel showing one picture of the atlas ("santa-hat", "holly", ...); it fades in if
-- the atlas is still downloading
function Seasonal.Picture(name, props)
	name = tostring(name):gsub("%.png$", "")
	local target = props.ImageTransparency or 0
	props.BackgroundTransparency = 1
	props.Active = false
	props.ImageTransparency = 1
	local img = Util.New("ImageLabel", props)
	local now = true
	onAtlas(function(id)
		if not now and not img.Parent then return end
		usePicture(img, id, name)
		img:SetAttribute("Loaded", true)
		if now then img.ImageTransparency = target else Util.Tween(img, 0.4, { ImageTransparency = target }) end
	end)
	now = false
	return img
end

-- Swing --------------------------------------------------------------------------------------
-- What hangs from the window swings like a pendulum: when the window (or card) starts moving,
-- speeds up or stops, the bulbs lag behind, swing back and settle. Angles are in degrees.
local function newSwing(stiff, damp, gain, limit)
	return { A = 0, V = 0, Stiff = stiff, Damp = damp, Gain = gain, Limit = limit }
end

-- one step; ax = horizontal acceleration of the holder on screen (pixels/s²)
local function stepSwing(w, ax, dt)
	dt = math.min(dt, 1 / 20)
	w.V = w.V + (w.Gain * ax - w.Stiff * w.A - w.Damp * w.V) * dt
	w.A = w.A + w.V * dt
	if w.A > w.Limit then
		w.A, w.V = w.Limit, math.min(w.V, 0)
	elseif w.A < -w.Limit then
		w.A, w.V = -w.Limit, math.max(w.V, 0)
	end
	return w.A
end

-- horizontal acceleration of a GuiObject on screen, smoothed: drags move in uneven steps
local function newMotion(inst)
	return { Inst = inst, X = nil, V = 0, At = 0 }
end

local function stepMotion(m, dt)
	local x = m.Inst.AbsolutePosition.X
	local now = os.clock()
	local gap = now - m.At
	m.At = now
	-- first look, or not looked at for a while (hidden, minimized): start again from here
	if not m.X or dt <= 0 or gap > 0.25 then
		m.X, m.V = x, 0
		return 0
	end
	local v = (x - m.X) / dt
	m.X = x
	if math.abs(v) > 8000 then
		-- a jump, not a drag (shown again somewhere else, screen resized): no swing
		m.V = 0
		return 0
	end
	local nv = m.V + (v - m.V) * math.min(1, dt * 14)
	local a = (nv - m.V) / dt
	m.V = nv
	return a
end

-- Lights ---------------------------------------------------------------------------------------
local BULB = Vector2.new(11, 18)   -- shown size of a bulb

-- A string of lights along the top edge of `holder` (a frame that does not clip).
-- o.Left / o.Right: free space at the corners, o.Scale: size, o.Spill: a frame that clips,
-- where the light of each bulb falls (the window or the card under the lights).
local function newLights(holder, cfg, o)
	local L = { Bulbs = {}, Sparkles = {}, Width = nil }
	local s = o.Scale or 1
	local rng = Random.new()
	-- the style's bulbs from the atlas (cfg.Bulbs = their numbers), or drawn bulbs in cfg.Colors
	local columns = cfg.Colors == nil and (cfg.Bulbs or { 1, 2, 3, 4, 5 }) or nil
	local colors = cfg.Colors
	if not colors then
		colors = {}
		for _, n in ipairs(columns) do table.insert(colors, Seasonal.BulbColors[n] or Seasonal.BulbColors[1]) end
	end
	local useSprite = columns ~= nil
	local wireColor = cfg.WireColor or Color3.fromRGB(22, 42, 30)
	local layer = frame({ Name = "Lights", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), ZIndex = 2, Parent = holder })
	-- zero-height layers: only the pictures themselves sit over the window, never a full-size frame
	local spill = o.Spill and frame({
		Name = "VeltroxBulbLight", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), ZIndex = o.SpillZ or 58, Parent = o.Spill,
	})
	L.Layer, L.SpillLayer = layer, spill

	function L.Build(width)
		L.Width = width
		layer:ClearAllChildren()
		if spill then spill:ClearAllChildren() end
		table.clear(L.Bulbs)
		table.clear(L.Sparkles)
		local left, right = o.Left or 20 * s, width - (o.Right or 20 * s)
		if right - left < 50 * s then return end
		local count = math.max(2, math.floor((right - left) / (44 * s) + 0.5))
		local span = (right - left) / count
		local wireY, sag = -6 * s, 6 * s
		local function point(x0, t) return x0 + span * t, wireY + sag * 4 * t * (1 - t) end
		local function pin(x)
			local p = frame({
				Name = "Clip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, wireY),
				Size = UDim2.fromOffset(4 * s + 1, 4 * s + 1), BackgroundColor3 = wireColor, ZIndex = 2, Parent = layer,
			})
			Util.Round(p)
		end

		for i = 0, count - 1 do
			local x0 = left + span * i
			-- the wire sags between two clips; a few straight pieces follow the curve
			for st = 0, 7 do
				local ax, ay = point(x0, st / 8)
				local bx, by = point(x0, (st + 1) / 8)
				local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
				frame({
					Name = "Wire", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((ax + bx) / 2, (ay + by) / 2),
					Size = UDim2.fromOffset(len + 1, math.max(2, 2 * s)), Rotation = math.deg(math.atan2(by - ay, bx - ax)),
					BackgroundColor3 = wireColor, ZIndex = 1, Parent = layer,
				})
			end
			pin(x0)

			-- the bulb hangs from the lowest point; its frame is twice its height so that
			-- rotating it swings the bulb around the point where it hangs
			local hx, hy = point(x0, 0.5)
			local ci = i % #colors + 1
			local color = colors[ci]
			local bw, bh = BULB.X * s, BULB.Y * s
			local pivot = frame({
				Name = "Bulb", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(hx, hy),
				Size = UDim2.fromOffset(bw, bh * 2), ZIndex = 3, Parent = layer,
			})
			local b = {
				Pivot = pivot, Color = color, Dim = color:Lerp(Color3.new(0, 0, 0), 0.5),
				X = hx, Y = hy + bh * 0.62, Base = (i % 2 == 0 and 1 or -1) * (2 + (i * 7) % 5),
				Phase = (i * 2.399) % (math.pi * 2), Speed = 1.3 + (i * 0.37) % 1.2,
				Next = rng:NextNumber(0.5, 6), BlinkAt = -10,
				-- slightly different lengths: the bulbs don't swing in step
				Swing = newSwing(38 + (i * 13) % 14, 3.4, 0.11, 30), PushAt = -10,
			}
			pivot.Rotation = b.Base
			if L.AtlasId then
				b.Glow = Util.New("ImageLabel", {
					Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, bh * 0.62),
					Size = UDim2.fromOffset(44 * s, 44 * s), BackgroundTransparency = 1, ImageColor3 = color,
					ImageTransparency = 0.5, Active = false, ZIndex = 1, Parent = pivot,
				})
				usePicture(b.Glow, L.AtlasId, "glow")
				if spill then
					b.Spill = Util.New("ImageLabel", {
						Name = "Light", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(hx, 0),
						Size = UDim2.fromOffset(130 * s, 86 * s), BackgroundTransparency = 1, ImageColor3 = color,
						ImageTransparency = 0.85, Active = false, Parent = spill,
					})
					usePicture(b.Spill, L.AtlasId, "glow")
				end
			end
			if useSprite and L.AtlasId then
				b.Sprite = Util.New("ImageLabel", {
					Name = "Glass", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(bw, bh),
					BackgroundTransparency = 1, Active = false, ZIndex = 2, Parent = pivot,
				})
				usePicture(b.Sprite, L.AtlasId, "bulbs", columns[ci])
			else
				-- drawn bulb: socket, glass and a shine
				local socket = frame({
					Name = "Socket", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(math.max(5, 6 * s), math.max(4, 5 * s)), BackgroundColor3 = Color3.fromRGB(30, 66, 42),
					ZIndex = 3, Parent = pivot,
				})
				Util.Corner(1, socket)
				local glass = frame({
					Name = "Glass", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, math.max(3, 4 * s)),
					Size = UDim2.fromOffset(math.max(6, 8 * s), math.max(9, 12 * s)), BackgroundColor3 = color, ZIndex = 2, Parent = pivot,
				})
				Util.Round(glass)
				Util.New("UIGradient", {
					Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)), Parent = glass,
				})
				local shine = frame({
					Name = "Shine", Position = UDim2.fromOffset(2, 3), Size = UDim2.fromOffset(2, 4),
					BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.35, ZIndex = 3, Parent = glass,
				})
				Util.Round(shine)
				b.Glass = glass
			end
			table.insert(L.Bulbs, b)
		end
		pin(right)
	end

	-- brightness in 1/40 steps: properties are only written when the step changes
	local function light(b, k)
		local q = math.floor(k * 40 + 0.5)
		if q == b.Q then return end
		b.Q = q
		k = q / 40
		if b.Sprite then
			local d = 0.38 + 0.62 * k
			b.Sprite.ImageColor3 = Color3.new(d, d, d)
		elseif b.Glass then
			b.Glass.BackgroundColor3 = b.Dim:Lerp(b.Color, 0.3 + 0.7 * k)
		end
		if b.Glow then b.Glow.ImageTransparency = 1 - 0.75 * k end
		if b.Spill then b.Spill.ImageTransparency = 1 - (cfg.GlowStrength or 0.3) * k end
	end

	local swings = cfg.Swing ~= false
	local motion = newMotion(layer)
	local mouseX

	-- the mouse (or a finger) brushing past the bulbs pushes them
	local function brush(dt, t)
		local m = UIS:GetMouseLocation()
		local mvx = mouseX and (m.X - mouseX) / dt or 0
		mouseX = m.X
		if math.abs(mvx) < 40 or #L.Bulbs == 0 then return end
		-- GetMouseLocation counts from the screen corner, AbsolutePosition from below Roblox's top bar
		-- (for every ScreenGui, IgnoreGuiInset or not)
		m = m - GuiService:GetGuiInset()
		local first = L.Bulbs[1].Pivot
		local scale = first.AbsoluteSize.Y / math.max(1, BULB.Y * s * 2) -- screen pixels per bulb pixel
		local top = layer.AbsolutePosition.Y
		if m.Y < top - 8 * scale or m.Y > top + 30 * s * scale then return end
		local reach = BULB.Y * s * scale * 0.85
		for _, b in ipairs(L.Bulbs) do
			local p = b.Pivot
			local c = p.AbsolutePosition + Vector2.new(p.AbsoluteSize.X * 0.5, p.AbsoluteSize.Y * 0.75)
			if (m - c).Magnitude < reach and t - b.PushAt > 0.2 then
				b.PushAt = t
				-- moving right pushes the bottom of the bulb right: anticlockwise
				b.Swing.V = math.clamp(b.Swing.V - mvx * 0.12, -170, 170)
			end
		end
	end

	local acc = 0
	function L.Update(dt, t, still)
		-- 30 updates a second are plenty for lights (20 in Lite)
		acc = acc + dt
		if acc < (Seasonal.Lite and 1 / 20 or 1 / 30) then return end
		dt, acc = acc, 0
		local mode = cfg.Mode
		local ax = 0
		if swings and not still then
			ax = stepMotion(motion, dt)
			brush(dt, t)
		end
		for i, b in ipairs(L.Bulbs) do
			local k
			if still then
				k = 1
			elseif mode == "Chase" then
				-- every third bulb lit, the light runs along the string
				local c = math.cos((t * 1.5 - (i - 1) / 3) * math.pi * 2)
				k = 0.2 + 0.8 * math.max(c, 0) ^ 2
			elseif mode == "Fade" then
				k = 0.5 + 0.5 * math.sin(t * 1.4 + i * 0.8)
			elseif mode == "Steady" then
				k = 0.96 + 0.04 * math.sin(t * 9 + b.Phase)
			else
				-- Twinkle: a warm glow that breathes a little, and every bulb blinks now and then
				k = 0.88 + 0.12 * math.sin(t * b.Speed + b.Phase)
				if t >= b.Next then
					b.BlinkAt = t
					b.Next = t + rng:NextNumber(2.5, 8)
				end
				local since = t - b.BlinkAt
				if since < 0.7 then k = k * (1 - 0.8 * math.sin(math.pi * since / 0.7)) end
			end
			b.K = k
			light(b, k)
			if not still then
				local swing = swings and stepSwing(b.Swing, ax, dt) or 0
				local r = math.floor((b.Base + math.sin(t * 0.9 + b.Phase) * 2.5 + swing) * 4 + 0.5) / 4
				if r ~= b.R then
					b.R = r
					b.Pivot.Rotation = r
				end
			end
		end

		-- sparkles: tiny four-point glints next to lit bulbs
		if L.AtlasId and cfg.Sparkles ~= false and not still and #L.Bulbs > 0 then
			L.NextSparkle = (L.NextSparkle or 0) - dt
			if L.NextSparkle <= 0 and #L.Sparkles < 4 then
				L.NextSparkle = rng:NextNumber(0.25, 0.75)
				local b = L.Bulbs[rng:NextInteger(1, #L.Bulbs)]
				if (b.K or 1) > 0.6 then
					local img = Util.New("ImageLabel", {
						Name = "Sparkle", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1,
						ImageColor3 = b.Color:Lerp(Color3.new(1, 1, 1), 0.65), Active = false, ZIndex = 5,
						Position = UDim2.fromOffset(b.X + rng:NextNumber(-8, 8) * s, b.Y + rng:NextNumber(-4, 8) * s),
						Size = UDim2.fromOffset(0, 0), Parent = layer,
					})
					usePicture(img, L.AtlasId, "sparkle")
					table.insert(L.Sparkles, { Inst = img, T = 0, Life = rng:NextNumber(0.6, 0.95), Max = rng:NextNumber(8, 13) * s, Spin = rng:NextNumber(-90, 90) })
				end
			end
		end
		for i = #L.Sparkles, 1, -1 do
			local sp = L.Sparkles[i]
			sp.T = sp.T + dt
			local p = sp.T / sp.Life
			if p >= 1 or still then
				sp.Inst:Destroy()
				table.remove(L.Sparkles, i)
			else
				local z = math.sin(math.pi * p) * sp.Max
				sp.Inst.Size = UDim2.fromOffset(z, z)
				sp.Inst.Rotation = sp.Spin * p
				sp.Inst.ImageTransparency = 0.1 + 0.5 * (1 - math.sin(math.pi * p))
			end
		end
	end

	function L.Destroy()
		pcall(function() layer:Destroy() end)
		if spill then pcall(function() spill:Destroy() end) end
	end

	-- with the atlas already loaded the first build uses it; otherwise rebuild once it arrives
	onAtlas(function(id)
		L.AtlasId = id
		if L.Width and layer.Parent then L.Build(L.Width) end
	end)
	return L
end

-- Snow cap ------------------------------------------------------------------------------------
-- Snow piled up along the top edge of `holder`: a left end that follows the rounded corner, a
-- middle piece repeated along the edge and a right end. `corner` is the corner radius.
local CAP_RADIUS = 51 -- corner radius drawn in the end pieces, in atlas pixels

-- kind: "snow" (the snow cap) or the name of a garland; both use the same three pieces
local function newCap(holder, corner, kind)
	local C = {}
	local prefix = (kind == nil or kind == "snow") and "cap" or kind
	local k = corner / CAP_RADIUS          -- shown pixels per atlas pixel
	local h, top, endW = 48 * k, -34 * k, 52 * k
	local layer = frame({
		Name = prefix == "cap" and "SnowCap" or "Garland", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0),
		ZIndex = 1, Parent = holder,
	})
	local pieces = 0
	local id

	local function piece(name, pos, size)
		local img = Util.New("ImageLabel", {
			Name = name, BackgroundTransparency = 1, Active = false, Position = pos, Size = size, Parent = layer,
		})
		usePicture(img, id, name)
		return img
	end

	-- the middle pieces stretch with the width (scale sizes), so only a new count rebuilds them
	function C.Build(width)
		if not id then return end
		local n = math.max(1, math.floor((width - 2 * endW) / (360 * k) + 0.5))
		if n == pieces then return end
		pieces = n
		layer:ClearAllChildren()
		piece(prefix .. "-left", UDim2.fromOffset(0, top), UDim2.fromOffset(endW, h))
		piece(prefix .. "-right", UDim2.new(1, -endW, 0, top), UDim2.fromOffset(endW, h))
		for i = 0, n - 1 do
			piece(prefix .. "-middle", UDim2.new(i / n, endW - 2 * endW * i / n, 0, top), UDim2.new(1 / n, -2 * endW / n + 1, 0, h))
		end
	end
	function C.Destroy()
		pcall(function() layer:Destroy() end)
	end
	onAtlas(function(atlas)
		if not layer.Parent then return end
		id = atlas
		if C.Width then C.Build(C.Width) end
	end)
	return C
end

-- Lights on the top edge, a hat on the top-left corner and holly on the top-right corner of
-- `holder`. getWidth() gives the logical width; the lights are rebuilt when it changes.
-- o.Corner: corner radius of the box, for the snow cap.
-- where each corner picture sits: shown size, centre offset from its corner, tilt, and the room it
-- takes from the lights; Inside = it hangs over the corner, so cards (whose close button is there)
-- leave it out
local CORNERS = {
	["santa-hat"] = { Size = 62, X = 18, Y = -9, Tilt = -24, Room = 54 },
	pumpkin = { Size = 54, X = 20, Y = -10, Tilt = -8, Room = 52 },
	["heart-bow"] = { Size = 56, X = 18, Y = -8, Tilt = -12, Room = 52 },
	holly = { Size = 52, X = -14, Y = -2, Tilt = 14, Room = 50 },
	web = { Size = 70, X = -33, Y = 33, Tilt = 0, Room = 60, Inside = true },
	hearts = { Size = 50, X = -14, Y = -4, Tilt = 10, Room = 48 },
	egg = { Size = 56, X = 18, Y = -8, Tilt = -10, Room = 52 },
	lantern = { Size = 56, X = 16, Y = -10, Tilt = -6, Room = 50 },
	crescent = { Size = 54, X = 16, Y = -8, Tilt = -8, Room = 50 },
	bunny = { Size = 54, X = -16, Y = -8, Tilt = 10, Room = 50 },
	blossom = { Size = 66, X = -26, Y = 14, Tilt = 0, Room = 58 },
	fanoos = { Size = 56, X = -16, Y = -4, Tilt = 4, Room = 50 },
}
Seasonal.Corners = CORNERS

local function decorateBox(holder, cfg, getWidth, o)
	o = o or {}
	local s = o.Scale or 1
	local box = {}
	local cap
	-- snow along the top, or else (with the lights) the style's garland for the wire to lie on
	local capKind = cfg.SnowCap and "snow" or (cfg.Lights and cfg.Garland and Seasonal.Garlands[cfg.Garland] and cfg.Garland) or nil
	if capKind then
		cap = newCap(holder, o.Corner or 18 * s, capKind)
		cap.Width = getWidth()
		cap.Build(cap.Width)
	end
	local left = CORNERS[cfg.Left or "santa-hat"] or CORNERS["santa-hat"]
	local right = CORNERS[cfg.Right or "holly"] or CORNERS.holly
	if cfg.Hat then
		local off = o.HatOffset or Vector2.zero
		box.Hat = Seasonal.Picture(cfg.Left or "santa-hat", {
			Name = "CornerLeft", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(left.X * s + off.X, left.Y * s + off.Y),
			Size = UDim2.fromOffset(left.Size * s, left.Size * s), Rotation = left.Tilt, ZIndex = 6, Parent = holder,
		})
	end
	-- the left picture sits on the corner: when the box speeds up its top tips back, then settles
	local hatSwing, hatMotion, hatR
	if box.Hat and cfg.Swing ~= false then
		hatSwing, hatMotion = newSwing(80, 5, -0.1, 12), newMotion(holder)
	end
	if cfg.Holly and not (right.Inside and o.Card) then
		box.Holly = Seasonal.Picture(cfg.Right or "holly", {
			Name = "CornerRight", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, right.X * s, 0, right.Y * s),
			Size = UDim2.fromOffset(right.Size * s, right.Size * s), Rotation = right.Tilt, ZIndex = 6, Parent = holder,
		})
	end
	local lights, wantW, wantAt
	if cfg.Lights then
		lights = newLights(holder, cfg, {
			Left = cfg.Hat and left.Room * s or 20 * s, Right = box.Holly and right.Room * s or 20 * s,
			Scale = s, Spill = o.Spill, SpillZ = o.SpillZ,
		})
		lights.Build(getWidth())
		box.Lights = lights
	end
	function box.Update(dt, t, still)
		if hatSwing and not still then
			local a = stepSwing(hatSwing, stepMotion(hatMotion, dt), dt)
			local r = math.floor((left.Tilt + a) * 4 + 0.5) / 4
			if r ~= hatR then
				hatR = r
				box.Hat.Rotation = r
			end
		end
		if not (lights or cap) then return end
		local w = getWidth()
		if cap and w ~= cap.Width then
			cap.Width = w
			cap.Build(w)
		end
		if not lights then return end
		if math.abs(w - (lights.Width or 0)) >= 2 then
			-- wait until the size settles (resize drag, maximize tween)
			if wantW ~= w then wantW, wantAt = w, t end
			if t - wantAt > 0.08 then lights.Build(w) end
		end
		lights.Update(dt, t, still)
	end
	function box.Destroy()
		if lights then lights.Destroy() end
		if cap then cap.Destroy() end
	end
	return box
end

-- Snow -----------------------------------------------------------------------------------------
local function snowColor()
	local bg = Theme.Get("Background")
	local light = (bg.R * 0.299 + bg.G * 0.587 + bg.B * 0.114) > 0.6
	return light and Color3.fromRGB(150, 176, 214) or Color3.new(1, 1, 1)
end

-- Falling snow inside a new frame that fills `parent` (and clips). The flakes sit on three
-- sheets (far, middle, near) that are twice as tall as the box and hold every flake twice, one
-- box height apart: moving a sheet down by a box height and back looks seamless, so a frame
-- of snow costs three position updates instead of one per flake.
local SHEETS = {
	{ Share = 0.42, Size = { 2, 3 }, Alpha = { 0.45, 0.7 }, Speed = 0.05, Sway = 4, Freq = 0.45 },
	{ Share = 0.34, Size = { 3, 4 }, Alpha = { 0.25, 0.5 }, Speed = 0.075, Sway = 7, Freq = 0.6, Pictures = 0.35 },
	{ Share = 0.24, Size = { 4, 5 }, Alpha = { 0.1, 0.35 }, Speed = 0.105, Sway = 10, Freq = 0.8, Pictures = 0.6 },
}

-- what can fall: picture = the atlas picture, Share = how many of the bigger flakes are pictures,
-- Colors = fixed tints (nil = snow colour, which follows the theme), Rise = floats up
local FALLING = {
	snow = { Picture = "snowflake" },
	leaves = {
		Picture = "leaf", All = true, Size = { 11, 16 }, Speed = 0.8, Spin = 40,
		Colors = { Color3.fromRGB(236, 120, 36), Color3.fromRGB(200, 64, 30), Color3.fromRGB(240, 172, 52), Color3.fromRGB(150, 84, 40) },
	},
	hearts = {
		Picture = "heart", All = true, Size = { 9, 14 }, Speed = 0.7, Spin = 14, Rise = true,
		Colors = { Color3.fromRGB(255, 92, 140), Color3.fromRGB(240, 48, 84), Color3.fromRGB(255, 170, 200) },
	},
	petals = {
		Picture = "petal", All = true, Size = { 9, 13 }, Speed = 0.6, Spin = 60,
		Colors = { Color3.fromRGB(255, 190, 220), Color3.fromRGB(190, 230, 160), Color3.fromRGB(255, 236, 150), Color3.fromRGB(180, 210, 255) },
	},
	blossoms = {
		Picture = "petal", All = true, Size = { 9, 13 }, Speed = 0.6, Spin = 60,
		Colors = { Color3.fromRGB(255, 160, 190), Color3.fromRGB(255, 110, 140), Color3.fromRGB(255, 210, 222) },
	},
	stars = {
		Picture = "star", All = true, Size = { 7, 12 }, Speed = 0.5, Spin = 30,
		Colors = { Color3.fromRGB(255, 214, 100), Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 190, 70) },
	},
}
Seasonal.Falling = FALLING

local function newSnow(parent, amount, z, kind)
	if Seasonal.Lite then amount = math.ceil(amount * 0.6) end
	local look = FALLING[kind or "snow"] or FALLING.snow
	local S = { Sheets = {} }
	local rng = Random.new()
	local container = frame({
		Name = "VeltroxSnow", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z or 1,
		ClipsDescendants = true, Parent = parent,
	})
	S.Box = container
	local flakes = {}

	local function fill(flakeImage)
		for _, sh in ipairs(S.Sheets) do sh.Frame:Destroy() end
		table.clear(S.Sheets)
		table.clear(flakes)
		local color = snowColor()
		local direction = look.Rise and -1 or 1
		S.Direction = direction
		for li, def in ipairs(SHEETS) do
			local sheet = frame({
				Name = "Sheet", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 2), Position = UDim2.fromScale(0, -1),
				ZIndex = li, Parent = container,
			})
			for _ = 1, math.max(1, math.floor(amount * def.Share + 0.5)) do
				local picture = flakeImage and (look.All or (def.Pictures and rng:NextNumber() < def.Pictures))
				local size
				if picture then
					local range = look.Size or { 9, 14 }
					size = rng:NextInteger(range[1], range[2])
					if look.All then size = math.max(5, math.floor(size * (0.6 + 0.2 * li))) end -- far sheets: smaller
				else
					size = rng:NextInteger(def.Size[1], def.Size[2])
				end
				local alpha = rng:NextNumber(def.Alpha[1], def.Alpha[2])
				local x, y = rng:NextNumber(), rng:NextNumber(0, 0.5)
				local rot = look.Spin and rng:NextNumber(0, 360) or rng:NextNumber(0, 60)
				local tint = look.Colors and look.Colors[rng:NextInteger(1, #look.Colors)] or color
				local spin = look.Spin and { Base = rot, Amp = rng:NextNumber(0.5, 1) * look.Spin, Freq = rng:NextNumber(0.6, 1.4), Phase = rng:NextNumber(0, 6.28) }
				for copy = 0, 1 do
					local inst
					if picture then
						inst = Util.New("ImageLabel", {
							BackgroundTransparency = 1, ImageColor3 = tint, ImageTransparency = alpha,
							Rotation = rot, Active = false, Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(x, y + copy * 0.5), Parent = sheet,
						})
						usePicture(inst, flakeImage, look.Picture)
					else
						inst = frame({
							BackgroundColor3 = tint, BackgroundTransparency = alpha, Size = UDim2.fromOffset(size, size),
							AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y + copy * 0.5), Parent = sheet,
						})
						Util.Round(inst)
					end
					table.insert(flakes, { Inst = inst, Image = picture, Fixed = look.Colors ~= nil, Spin = picture and spin or nil })
				end
			end
			table.insert(S.Sheets, { Frame = sheet, Def = def, Offset = rng:NextNumber(), Phase = rng:NextNumber(0, math.pi * 2) })
		end
	end
	-- pictures of snowflakes when the atlas is there (now or once it arrives), round flakes until then
	local filled = false
	onAtlas(function(id)
		if not container.Parent then return end
		filled = true
		fill(id)
	end)
	if not filled then fill(nil) end
	local themeConn = Theme.OnChanged(function()
		local c = snowColor()
		for _, f in ipairs(flakes) do
			if not f.Fixed then
				if f.Image then f.Inst.ImageColor3 = c else f.Inst.BackgroundColor3 = c end
			end
		end
	end)

	local spinAt = 0
	function S.Update(dt, t)
		-- the same speed in pixels whatever the height of the box
		local h = math.max(container.AbsoluteSize.Y, 1)
		local speed = math.clamp(420 / h, 0.35, 1.6) * (look.Speed or 1) * (S.Direction or 1)
		local sway = look.Spin and 1.8 or 1
		for _, sh in ipairs(S.Sheets) do
			sh.Offset = (sh.Offset + sh.Def.Speed * speed * dt) % 1
			sh.Frame.Position = UDim2.new(0, math.sin(t * sh.Def.Freq + sh.Phase) * sh.Def.Sway * sway, sh.Offset - 1, 0)
		end
		-- leaves and hearts rock as they fall (20 times a second is plenty)
		if look.Spin and t - spinAt >= 0.05 then
			spinAt = t
			for _, f in ipairs(flakes) do
				local sp = f.Spin
				if sp then f.Inst.Rotation = math.floor((sp.Base + math.sin(t * sp.Freq + sp.Phase) * sp.Amp) * 2 + 0.5) / 2 end
			end
		end
	end
	function S.Destroy()
		pcall(function() themeConn:Disconnect() end)
		pcall(function() container:Destroy() end)
	end
	return S
end

-- Snowfall on its own (key screen, loading screen). Stops when `parent` goes away.
function Seasonal.Snowfall(parent, amount, z, kind)
	local snow = newSnow(parent, amount or 40, z, kind)
	local ctl = {}
	local ticker
	function ctl:Destroy()
		if ticker then ticker.Disconnect() end
		snow.Destroy()
	end
	ticker = track(function(dt, t, still)
		if not snow.Box.Parent then ctl:Destroy() return end
		snow.Box.Visible = not still
		if not still then snow.Update(dt, t) end
	end)
	ctl.Box = snow.Box
	return ctl
end

-- Fireworks (New Year) -------------------------------------------------------------------------
local FIREWORK_COLORS = {
	Color3.fromRGB(255, 214, 92), Color3.fromRGB(255, 86, 96), Color3.fromRGB(96, 226, 140),
	Color3.fromRGB(110, 176, 255), Color3.fromRGB(255, 120, 210), Color3.fromRGB(196, 140, 255),
	Color3.fromRGB(255, 255, 255),
}

local function lerp(a, b, k) return a + (b - a) * k end

-- Small fireworks on the screen around the window (behind it, so they never cover the menu).
-- A rocket climbs, then bursts into streaks of light that slow down, sag and fade.
local STREAK_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.45), NumberSequenceKeypoint.new(1, 0),
})

local function newFireworks(gui, main)
	local F = {}
	local rng = Random.new()
	local layer = frame({
		Name = "VeltroxFireworks", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = gui,
	})
	F.Layer = layer
	local atlasReady
	onAtlas(function(id) atlasReady = id end)

	-- spare streaks and blooms are hidden and reused, so a burst creates nothing new after the first few
	local spare, spareBlooms = {}, {}
	local function streak()
		local p = table.remove(spare)
		if not p then
			p = frame({ AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = layer })
			Util.Round(p)
			-- the head (right end, the way it flies) is bright, the tail fades out
			Util.New("UIGradient", { Transparency = STREAK_FADE, Parent = p })
		end
		p.Visible = true
		return p
	end
	local function bloom()
		if not atlasReady then return nil end
		local p = table.remove(spareBlooms)
		if not p then
			p = Util.New("ImageLabel", {
				BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Active = false, ZIndex = 1, Parent = layer,
			})
			usePicture(p, atlasReady, "glow")
		end
		p.Visible = true
		return p
	end
	local function free(p, list)
		p.Visible = false
		if #list < 160 then table.insert(list, p) else p:Destroy() end
	end
	-- place a streak whose bright end is at `head`, pointing along `vel`
	local function draw(p, head, vel, thick, alpha)
		local speed = vel.Magnitude
		local u = speed > 0.01 and vel / speed or Vector2.new(0, -1)
		local len = math.clamp(speed * 0.065, thick + 1, 22)
		local c = head - u * (len * 0.5)
		p.Position = UDim2.fromOffset(c.X, c.Y)
		p.Size = UDim2.fromOffset(len, thick)
		p.Rotation = math.deg(math.atan2(u.Y, u.X))
		p.BackgroundTransparency = alpha
	end

	local shows = {}
	local nextAt, finaleUntil = clock + 0.8, 0

	-- a free spot on the screen, away from the window (nil when the window fills the screen)
	local function spot()
		local W, H = layer.AbsoluteSize.X, layer.AbsoluteSize.Y
		if W < 100 or H < 100 then return nil end
		-- in the layer's own coordinates (AbsolutePosition starts below Roblox's top bar, the layer at the very top)
		local p, s = main.AbsolutePosition - layer.AbsolutePosition, main.AbsoluteSize
		-- below Roblox's own top bar (its buttons sit there)
		local top = 60
		pcall(function() top = GuiService:GetGuiInset().Y + 70 end)
		if H * 0.8 - top < 60 then return nil end
		for _ = 1, 12 do
			local x = rng:NextNumber(60, W - 60)
			local y = top + (H * 0.8 - top) * rng:NextNumber() ^ 1.4 -- mostly in the upper part
			local inside = x > p.X - 30 and x < p.X + s.X + 30 and y > p.Y - 40 and y < p.Y + s.Y + 30
			if not inside then return Vector2.new(x, y) end
		end
		return nil
	end

	local function launch(big)
		local at = spot()
		if not at then return false end
		local color = FIREWORK_COLORS[rng:NextInteger(1, #FIREWORK_COLORS)]
		local second = rng:NextNumber() < 0.35 and FIREWORK_COLORS[rng:NextInteger(1, #FIREWORK_COLORS)] or color
		local n = Seasonal.Lite and 14 or (big and 34 or 26)
		local show = {
			At = at, From = at + Vector2.new(rng:NextNumber(-30, 30), rng:NextNumber(110, 170)),
			Age = 0, Rise = rng:NextNumber(0.5, 0.7), Life = rng:NextNumber(1.3, 1.7),
			Radius = big and rng:NextNumber(95, 135) or rng:NextNumber(70, 105), Color = color,
			Thick = big and 3.5 or 3, Rocket = streak(), Sparks = {},
		}
		show.Rocket.BackgroundColor3 = Color3.fromRGB(255, 236, 200)
		local turn = rng:NextNumber(0, math.pi * 2)
		for i = 1, n do
			local a = turn + i / n * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
			table.insert(show.Sparks, {
				Dir = Vector2.new(math.cos(a), math.sin(a)) * rng:NextNumber(0.8, 1.08),
				Color = i % 2 == 0 and second or color, Flicker = rng:NextNumber(0, 6.28),
			})
		end
		table.insert(shows, show)
		return true
	end

	local function finish(show)
		if show.Rocket then free(show.Rocket, spare) show.Rocket = nil end
		if show.Bloom then free(show.Bloom, spareBlooms) show.Bloom = nil end
		for _, sp in ipairs(show.Sparks) do if sp.Inst then free(sp.Inst, spare) sp.Inst = nil end end
	end

	-- midnight: a few seconds of many bigger fireworks
	function F.Celebrate(seconds)
		finaleUntil = math.max(finaleUntil, clock + (seconds or 12))
		nextAt = clock
	end

	function F.Update(dt, t, shown)
		layer.Visible = shown
		if not shown then return end
		local finale = t < finaleUntil
		if t >= nextAt and #shows < (finale and 9 or 4) then
			local ok = launch(finale)
			if finale then
				nextAt = t + rng:NextNumber(0.15, 0.4)
			elseif Seasonal.Lite then
				nextAt = t + (ok and rng:NextNumber(1.4, 2.8) or 1.5)
			else
				nextAt = t + (ok and rng:NextNumber(0.7, 1.9) or 1)
			end
		end
		for i = #shows, 1, -1 do
			local show = shows[i]
			show.Age = show.Age + dt
			if show.Age < show.Rise then
				-- the rocket climbs and slows down
				local k = show.Age / show.Rise
				local pos = show.From:Lerp(show.At, 1 - (1 - k) * (1 - k))
				local vel = (show.At - show.From) * (2 * (1 - k) / show.Rise)
				draw(show.Rocket, pos, vel, 2.5, 0.05 + 0.4 * k)
			else
				if show.Rocket then
					free(show.Rocket, spare)
					show.Rocket = nil
					show.Bloom = bloom()
					for _, sp in ipairs(show.Sparks) do
						sp.Inst = streak()
						sp.Inst.BackgroundColor3 = sp.Color
					end
				end
				local age = show.Age - show.Rise
				local k = age / show.Life
				if k >= 1 then
					finish(show)
					table.remove(shows, i)
				else
					-- a soft coloured light where it bursts
					if show.Bloom then
						local bk = math.min(age / 0.5, 1)
						local size = show.Radius * lerp(1.2, 2.6, bk)
						show.Bloom.ImageColor3 = show.Color
						show.Bloom.ImageTransparency = lerp(0.35, 1, bk)
						show.Bloom.Size = UDim2.fromOffset(size, size)
						show.Bloom.Position = UDim2.fromOffset(show.At.X, show.At.Y)
						if bk >= 1 then free(show.Bloom, spareBlooms) show.Bloom = nil end
					end
					local decay = math.exp(-3.4 * age)
					local drop = Vector2.new(0, 28 * age * age)
					local fall = Vector2.new(0, 56 * age)
					local fade = k < 0.5 and 0 or (k - 0.5) / 0.5
					local thick = show.Thick * (1 - 0.35 * k)
					for _, sp in ipairs(show.Sparks) do
						local head = show.At + sp.Dir * (show.Radius * (1 - decay)) + drop
						local vel = sp.Dir * (show.Radius * 3.4 * decay) + fall
						local twinkle = k > 0.6 and (math.sin(t * 30 + sp.Flicker) > 0.4 and 0.4 or 0) or 0
						draw(sp.Inst, head, vel, thick, math.min(1, fade + twinkle))
					end
				end
			end
		end
	end

	function F.Destroy()
		for _, show in ipairs(shows) do finish(show) end
		table.clear(shows)
		pcall(function() layer:Destroy() end)
	end
	return F
end

-- Bats (Halloween) -------------------------------------------------------------------------------
-- Now and then one to three bats flap past across the top of the window.
local function newBats(gui, main)
	local B = {}
	local rng = Random.new()
	local layer = frame({
		Name = "VeltroxBats", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = gui,
	})
	local batId
	onAtlas(function(id) batId = id end)
	local flock = {}
	local nextAt = clock + rng:NextNumber(2.5, 5)

	local function spawn()
		local W = layer.AbsoluteSize.X
		local p, s = main.AbsolutePosition - layer.AbsolutePosition, main.AbsoluteSize
		local dir = rng:NextNumber() < 0.5 and 1 or -1
		-- across the top of the window, where they show against the title bar
		local baseY = math.max(24, p.Y + rng:NextNumber(-50, math.min(36, s.Y * 0.15)))
		for i = 1, rng:NextInteger(1, 3) do
			local size = rng:NextNumber(34, 48)
			local img = Util.New("ImageLabel", {
				BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Active = false,
				Size = UDim2.fromOffset(size, size * 0.625), Parent = layer,
			})
			usePicture(img, batId, "bat")
			table.insert(flock, {
				Inst = img, Size = size, Dir = dir, X = dir > 0 and -40 - i * rng:NextNumber(30, 60) or W + 40 + i * rng:NextNumber(30, 60),
				Y = baseY + rng:NextNumber(-22, 22), Speed = rng:NextNumber(230, 330), Wave = rng:NextNumber(10, 22),
				Freq = rng:NextNumber(2, 3.4), Phase = rng:NextNumber(0, 6.28), Flap = rng:NextNumber(11, 15),
			})
		end
	end

	function B.Update(dt, t, shown)
		layer.Visible = shown
		if not shown then return end
		if #flock == 0 and t >= nextAt then
			if batId then spawn() end
			nextAt = t + rng:NextNumber(9, 18)
		end
		local W = layer.AbsoluteSize.X
		for i = #flock, 1, -1 do
			local b = flock[i]
			b.X = b.X + b.Dir * b.Speed * dt
			local y = b.Y + math.sin(t * b.Freq + b.Phase) * b.Wave
			-- flapping: the wings fold and open (the picture is squashed)
			local open = 0.45 + 0.55 * math.abs(math.sin(t * b.Flap + b.Phase))
			b.Inst.Position = UDim2.fromOffset(b.X, y)
			b.Inst.Size = UDim2.fromOffset(b.Size, b.Size * 0.625 * open)
			b.Inst.Rotation = math.sin(t * b.Freq + b.Phase + 1.2) * 10
			if (b.Dir > 0 and b.X > W + 80) or (b.Dir < 0 and b.X < -80) then
				b.Inst:Destroy()
				table.remove(flock, i)
			end
		end
	end

	function B.Destroy()
		for _, b in ipairs(flock) do pcall(function() b.Inst:Destroy() end) end
		table.clear(flock)
		pcall(function() layer:Destroy() end)
	end
	return B
end

-- New Year countdown --------------------------------------------------------------------------
-- In the player's language (Core/Locale); Seasonal.Text overrides it (see the header).
Seasonal.Text = nil -- { Countdown = "...%s...", Greeting = "...%d..." }

local function texts()
	local custom = type(Seasonal.Text) == "table" and Seasonal.Text or {}
	return custom.Countdown or Locale.T("New Year in %s"), custom.Greeting or Locale.T("Happy New Year %d!")
end

-- seconds to the next midnight of 1 January, the year that starts then, and whether it is
-- New Year's Day now
-- (worked out from the local date: Roblox reads os.time({...}) as UTC, which would put midnight
-- hours off for most players)
function Seasonal.NewYearClock(now)
	now = now or Seasonal.Now()
	local d = os.date("*t", now)
	if d.month == 1 and d.day == 1 then return 0, d.year, true end
	local y = d.year
	local leap = (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0
	local daysAfterToday = (leap and 366 or 365) - d.yday
	local left = daysAfterToday * 86400 + (86400 - (d.hour * 3600 + d.min * 60 + d.sec))
	return math.max(0, left), y + 1, false
end

local function clockText(left)
	local days = math.floor(left / 86400)
	local h, m, s = math.floor(left % 86400 / 3600), math.floor(left % 3600 / 60), math.floor(left % 60)
	if days > 0 then return string.format("%dd %02d:%02d:%02d", days, h, m, s) end
	return string.format("%02d:%02d:%02d", h, m, s)
end

-- a badge in the title bar: time left to midnight, then a greeting
local function newCountdown(window, onMidnight)
	local row = window.TitleRow
	if not row then return nil end
	local C = {}
	local badge = Util.New("Frame", {
		Name = "NewYearCountdown", Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 60,
		ThemeTag = { BackgroundColor3 = "Element" }, Parent = row,
	})
	Util.Round(badge)
	local stroke = Util.Stroke(badge, "Accent", 0.55)
	Util.Padding(badge, 0, 11, 0, 9)
	Util.List(badge, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local star = Seasonal.Picture("sparkle", {
		Size = UDim2.fromOffset(16, 16), ImageColor3 = Color3.fromRGB(255, 214, 92), LayoutOrder = 1, Parent = badge,
	})
	local label = Util.Label({
		Text = "", TextSize = 13, Weight = Enum.FontWeight.Bold, Color = "Text",
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = badge,
	})
	local layout = row:FindFirstChildOfClass("UIListLayout")
	C.Badge, C.Label = badge, label
	local lastLeft, lastText, compact = nil, nil, false
	local shownAt = -1

	function C.Update(t)
		if t - shownAt < 0.25 then
			star.Rotation = (star.Rotation + 1.5) % 360
			return
		end
		shownAt = t
		local left, year, newYearDay = Seasonal.NewYearClock()
		local countdown, greeting = texts()
		local text
		if newYearDay then
			text = compact and tostring(year) .. "!" or string.format(greeting, year)
		else
			text = compact and clockText(left) or string.format(countdown, clockText(left))
		end
		if text ~= lastText then
			lastText = text
			label.Text = text
		end
		-- midnight: celebrate once, when the clock actually passes it while the window is open
		if newYearDay and lastLeft and lastLeft > 0 then
			Util.Tween(stroke, 0.4, { Transparency = 0 })
			label.TextColor3 = Color3.fromRGB(255, 214, 92)
			if onMidnight then task.spawn(onMidnight) end
		end
		lastLeft = newYearDay and 0 or left
		-- short form when the title row runs out of room
		if layout and row.AbsoluteSize.X > 0 then
			local over = layout.AbsoluteContentSize.X > row.AbsoluteSize.X
			if over ~= compact and (over or layout.AbsoluteContentSize.X + 90 < row.AbsoluteSize.X) then
				compact = over
				lastText = nil
			end
		end
	end

	function C.Destroy()
		pcall(function() badge:Destroy() end)
	end
	C.Update(0)
	return C
end

-- Window ---------------------------------------------------------------------------------------
function Seasonal.Apply(window, spec)
	local cfg = Seasonal.Normalize(spec)
	if not cfg then return nil end

	local ctl = { Config = cfg, Destroyed = false }
	local main = window.Main
	local root = frame({
		Name = "VeltroxDecorations", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), ZIndex = 10, Parent = main,
	})
	ctl.Root = root
	local box = decorateBox(root, cfg, function() return main.Size.X.Offset end, {
		Spill = cfg.Glow ~= false and window.Clip or nil, Corner = 18,
	})
	ctl.Hat, ctl.Holly = box.Hat, box.Holly

	local snow
	if cfg.Snow then
		local parent, z, amount = window.Clip, 60, cfg.SnowAmount or 26
		if cfg.Snow == "Back" then
			parent, z = window.BackgroundFrame, 2
		elseif cfg.Snow == "Screen" then
			parent, z, amount = window.Library.ScreenGui, 0, math.floor(amount * 2.2)
		end
		snow = newSnow(parent, amount, z, cfg.Falling)
		ctl.Snow = snow.Box
	end

	local gui = window.Library and window.Library.ScreenGui
	local fireworks, bats, countdown
	if cfg.Fireworks and gui then
		fireworks = newFireworks(gui, main)
		ctl.Fireworks = fireworks.Layer
	end
	if cfg.Bats and gui then bats = newBats(gui, main) end
	if cfg.Countdown then
		countdown = newCountdown(window, function()
			if fireworks then fireworks.Celebrate(15) end
		end)
		ctl.Countdown = countdown and countdown.Badge
	end
	-- try the midnight show any time: window:GetDecorations() ... ctl:Celebrate()
	function ctl:Celebrate(seconds)
		if fireworks then fireworks.Celebrate(seconds) end
	end

	local ticker
	function ctl:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		if ticker then ticker.Disconnect() end
		box.Destroy()
		if snow then snow.Destroy() end
		if fireworks then fireworks.Destroy() end
		if bats then bats.Destroy() end
		if countdown then countdown.Destroy() end
		pcall(function() root:Destroy() end)
	end
	ticker = track(function(dt, t, still)
		if ctl.Destroyed then return end
		if not root.Parent then ctl:Destroy() return end
		local shown = window.Visible and main.Visible
		if snow then snow.Box.Visible = shown and not still and not window.Minimized end
		if fireworks then fireworks.Update(dt, t, shown and not still) end
		if bats then bats.Update(dt, t, shown and not still) end
		if countdown then countdown.Update(t) end
		if not shown then return end
		box.Update(dt, t, still)
		if snow and snow.Box.Visible then snow.Update(dt, t) end
	end)
	return ctl
end

-- Cards ----------------------------------------------------------------------------------------
-- Decorations for something whose children are clipped or laid out (the key screen card,
-- notifications, the open button): they sit on a layer next to it that follows its position,
-- size, scale and fade. `scaleObj` is the UIScale on the target, if any.
function Seasonal.DecorateCard(target, scaleObj, spec, o)
	local cfg = Seasonal.Normalize(spec)
	if not cfg then return nil end
	o = o or {}
	local M = 70 -- room around the card for the hat and the bulbs
	local isGroup = target:IsA("CanvasGroup")
	local follow = Util.New(isGroup and "CanvasGroup" or "Frame", {
		Name = "VeltroxDecorations", BackgroundTransparency = 1, AnchorPoint = target.AnchorPoint,
		ZIndex = target.ZIndex + (o.ZOffset or 1), Active = false, Parent = target.Parent,
	})
	local fscale = Util.New("UIScale", { Parent = follow })
	local holder = frame({
		BackgroundTransparency = 1, Position = UDim2.fromOffset(M, M), Size = UDim2.new(1, -2 * M, 1, -2 * M), Parent = follow,
	})
	local function scaleOf()
		local sc = scaleObj and scaleObj.Scale or 1
		return sc > 0 and sc or 1
	end
	local function logical() return target.AbsoluteSize / scaleOf() end
	local box = decorateBox(holder, cfg, function() return logical().X end, {
		Scale = o.Scale, HatOffset = o.HatOffset, Spill = cfg.Glow ~= false and isGroup and o.Spill ~= false and target or nil, SpillZ = 50,
		Corner = o.Corner, Card = true,
	})
	local ctl = { Config = cfg, Layer = follow, Hat = box.Hat, Holly = box.Holly }
	local ticker, follower
	function ctl:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		if ticker then ticker.Disconnect() end
		if follower then follower.Disconnect() end
		box.Destroy()
		pcall(function() follow:Destroy() end)
	end
	-- copy the card's place, size, scale and fade; a property is only written when it changed
	local last = {}
	local function put(key, value)
		if last[key] ~= value then
			last[key] = value
			follow[key] = value
		end
	end
	local function sync()
		local size = logical()
		local a = target.AnchorPoint
		local p = target.Position
		local sc = scaleOf()
		local m = M * sc -- the margin as it shows on screen
		put("AnchorPoint", a)
		put("Size", UDim2.fromOffset(size.X + 2 * M, size.Y + 2 * M))
		put("Position", UDim2.new(p.X.Scale, p.X.Offset + m * (2 * a.X - 1), p.Y.Scale, p.Y.Offset + m * (2 * a.Y - 1)))
		if fscale.Scale ~= sc then fscale.Scale = sc end
		put("Visible", target.Visible)
		if isGroup then put("GroupTransparency", target.GroupTransparency) end
	end
	sync()
	-- right before each frame is drawn, so the decorations stay on the card while it is
	-- dragged or slides in, without trailing a frame behind
	follower = trackRender(function()
		if ctl.Destroyed then return end
		if not target.Parent or not follow.Parent then ctl:Destroy() return end
		sync()
	end)
	ticker = track(function(dt, t, still)
		if ctl.Destroyed then return end
		if follow.Visible then box.Update(dt, t, still) end
	end)
	return ctl
end

-- the same style for something smaller (the extras that only a window shows are left out)
function Seasonal.CardStyle(cfg, changes)
	local out = {}
	for k, v in pairs(cfg) do out[k] = v end
	out.Snow, out.Fireworks, out.Bats, out.Countdown = false, false, false, false
	for k, v in pairs(changes or {}) do out[k] = v end
	return out
end

-- the decorations notifications use (smaller, no right picture: the close button sits there)
function Seasonal.NotifyStyle()
	local cfg = Seasonal.Current
	if cfg == nil then cfg = Seasonal.Resolve(nil) end
	if not cfg or not (cfg.Lights or cfg.Hat) then return nil end
	return Seasonal.CardStyle(cfg, { Holly = false, Sparkles = false, GlowStrength = 0.22 })
end

return Seasonal
end

__VMODULES["Core/Sounds"] = function(require)
-- VeltroxUI / Core / Sounds
-- Notification and UI sounds. A sound can be a preset name ("Chime"), a Roblox asset ID,
-- a web / Discord link or a workspace file. false or "None" means silent.
--
-- The presets are original sounds made with tools/make_sounds.py and hosted in the repo.
-- They need writefile + getcustomasset; without those they fall back to "Tick", which ships
-- with the Roblox client and works everywhere.

local Assets = require("Core/Assets")

local Sounds = {}

Sounds.BaseURL = "https://raw.githubusercontent.com/haktocan/VeltroxUI/main/assets/sounds/"
Sounds.Presets = { "Pop", "Chime", "Ding", "Bubble", "Soft", "Success", "Warning", "Error", "Click", "Toggle", "Tick", "None" }

Sounds.Enabled = true -- master switch
Sounds.Volume = 0.5   -- master volume, 0 - 1

-- per notification type; Default is used for types that are not listed
Sounds.Notify = {
	Enabled = true,
	Volume = 1,
	Default = "Pop",
	Info = "Pop",
	Success = "Success",
	Warning = "Warning",
	Error = "Error",
}

-- button / toggle / tab sounds (off by default)
Sounds.UI = {
	Enabled = false,
	Volume = 0.6,
	Click = "Click",
	Toggle = "Toggle",
	Tab = "Click",
}

local BUILTIN = { tick = "rbxasset://sounds/volume_slider.ogg" }
local presetLookup = {}
for _, name in ipairs(Sounds.Presets) do presetLookup[name:lower()] = name end

local resolved = {}   -- source -> content id, or os.clock() of the last failure
local lastPlayed = {} -- content id -> os.clock()

function Sounds.IsPreset(src)
	return type(src) == "string" and presetLookup[src:lower()] ~= nil
end

local function isSilent(src)
	return src == nil or src == false or src == "" or (type(src) == "string" and src:lower() == "none")
end

-- Resolve(src) -> content id | nil (may yield while a link downloads)
function Sounds.Resolve(src)
	if isSilent(src) then return nil end
	local key = tostring(src)
	local hit = resolved[key]
	if type(hit) == "string" then return hit end
	if type(hit) == "number" and os.clock() - hit < 30 then return nil end -- failed recently
	local id
	if Sounds.IsPreset(src) then
		local lower = src:lower()
		id = BUILTIN[lower]
		if not id then
			id = Assets.Resolve(Sounds.BaseURL .. lower .. ".ogg", "audio")
			if not id then id = BUILTIN.tick end -- no file functions: use the client's own sound
		end
	else
		id = Assets.Resolve(src, "audio")
	end
	resolved[key] = id or os.clock()
	return id
end

local function parent()
	local ok, ss = pcall(function() return game:GetService("SoundService") end)
	return ok and ss or workspace
end

-- Play(src, volume?) plays once; volume is multiplied by the master volume
function Sounds.Play(src, volume)
	if not Sounds.Enabled or isSilent(src) then return end
	task.spawn(function()
		local id = Sounds.Resolve(src)
		if not id then return end
		-- the same sound fired many times in one moment plays once
		local now = os.clock()
		if lastPlayed[id] and now - lastPlayed[id] < 0.06 then return end
		lastPlayed[id] = now
		local s = Instance.new("Sound")
		s.Name = "VeltroxSound"
		s.SoundId = id
		s.Volume = math.clamp((tonumber(volume) or 1) * Sounds.Volume, 0, 10)
		local ok = pcall(function() s.Parent = parent() end)
		if not ok then s:Destroy() return end
		s.Ended:Connect(function() s:Destroy() end)
		s:Play()
		task.delay(6, function() if s.Parent then s:Destroy() end end)
	end)
end

-- sound for a notification of this type ("Info" | "Success" | "Warning" | "Error");
-- override: the notification's own Sound option (false = silent)
function Sounds.PlayNotify(kind, override, volume)
	local cfg = Sounds.Notify
	if override == false then return end
	if override == nil and not cfg.Enabled then return end
	local src = override
	if src == nil then
		src = cfg[kind or "Info"]
		if src == nil then src = cfg.Default end
	end
	Sounds.Play(src, (tonumber(volume) or 1) * (tonumber(cfg.Volume) or 1))
end

-- kind: "Click" | "Toggle" | "Tab"
function Sounds.PlayUI(kind)
	local cfg = Sounds.UI
	if not cfg.Enabled then return end
	Sounds.Play(cfg[kind] or cfg.Click, tonumber(cfg.Volume) or 1)
end

-- downloads the sounds that are switched on, so the first one plays without a delay
function Sounds.Preload()
	if not Sounds.Enabled then return end
	local list = {}
	if Sounds.Notify.Enabled then
		for _, k in ipairs({ "Default", "Info", "Success", "Warning", "Error" }) do table.insert(list, Sounds.Notify[k]) end
	end
	if Sounds.UI.Enabled then
		for _, k in ipairs({ "Click", "Toggle", "Tab" }) do table.insert(list, Sounds.UI[k]) end
	end
	task.spawn(function()
		for _, src in ipairs(list) do
			if not isSilent(src) then pcall(Sounds.Resolve, src) end
		end
	end)
end

-- Configure({ Enabled, Volume, Notify = {...} | false, UI = {...} | true | false })
function Sounds.Configure(opts)
	if type(opts) ~= "table" then return end
	if opts.Enabled ~= nil then Sounds.Enabled = opts.Enabled and true or false end
	if opts.Volume ~= nil then Sounds.SetVolume(opts.Volume) end
	for _, section in ipairs({ "Notify", "UI" }) do
		local v = opts[section]
		if type(v) == "boolean" then
			Sounds[section].Enabled = v
		elseif type(v) == "table" then
			for k, val in pairs(v) do Sounds[section][k] = val end
			if v.Enabled == nil and section == "UI" then Sounds.UI.Enabled = true end
		end
	end
	Sounds.Preload()
end

-- accepts 0-1 or 0-100
function Sounds.SetVolume(v)
	v = tonumber(v) or Sounds.Volume
	if v > 1 then v = v / 100 end
	Sounds.Volume = math.clamp(v, 0, 1)
end

return Sounds
end

__VMODULES["Core/Theme"] = function(require)
-- VeltroxUI / Core / Theme
-- Theme registry, live binding of instance properties and runtime switching.

local TweenService = game:GetService("TweenService")

local Theme = {}

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- Every theme key used by the library. Custom themes inherit missing keys from "Dark".
Theme.Keys = {
	"Accent", "AccentText", "Background", "Topbar", "Sidebar", "Content", "Element", "ElementHover",
	"Section", "Stroke", "Text", "SubText", "Placeholder", "Toggle", "Knob", "Icon",
	"Success", "Warning", "Danger", "Highlight", "Overlay", "Shadow", "Notification",
}

Theme.Themes = {
	Dark = {
		Accent = rgb(62, 214, 232), AccentText = rgb(10, 18, 22),
		Background = rgb(17, 17, 19), Topbar = rgb(17, 17, 19), Sidebar = rgb(17, 17, 19),
		Content = rgb(26, 26, 29), Element = rgb(38, 38, 42), ElementHover = rgb(46, 46, 51),
		Section = rgb(31, 31, 35), Stroke = rgb(255, 255, 255), Text = rgb(240, 240, 245),
		SubText = rgb(150, 150, 160), Placeholder = rgb(110, 110, 120), Toggle = rgb(62, 62, 68),
		Knob = rgb(255, 255, 255), Icon = rgb(220, 220, 228),
		Success = rgb(52, 211, 120), Warning = rgb(250, 190, 60), Danger = rgb(244, 72, 60),
		Highlight = rgb(160, 240, 40), Overlay = rgb(10, 10, 12), Shadow = rgb(0, 0, 0),
		Notification = rgb(24, 24, 27),
	},
	Midnight = {
		Accent = rgb(59, 99, 255), AccentText = rgb(255, 255, 255),
		Background = rgb(10, 13, 26), Topbar = rgb(10, 13, 26), Sidebar = rgb(10, 13, 26),
		Content = rgb(16, 21, 40), Element = rgb(25, 31, 56), ElementHover = rgb(32, 40, 70),
		Section = rgb(20, 26, 48), Text = rgb(232, 236, 255), SubText = rgb(138, 148, 190),
		Placeholder = rgb(98, 108, 150), Toggle = rgb(44, 52, 86), Icon = rgb(200, 210, 255),
		Overlay = rgb(6, 8, 18), Notification = rgb(15, 19, 36),
	},
	["Vanta Red"] = {
		Accent = rgb(232, 36, 56), AccentText = rgb(255, 255, 255),
		Background = rgb(9, 8, 9), Topbar = rgb(9, 8, 9), Sidebar = rgb(9, 8, 9),
		Content = rgb(18, 15, 16), Element = rgb(29, 23, 25), ElementHover = rgb(38, 29, 31),
		Section = rgb(23, 19, 20), Text = rgb(245, 235, 236), SubText = rgb(160, 136, 140),
		Placeholder = rgb(120, 98, 102), Toggle = rgb(52, 40, 43), Icon = rgb(240, 210, 214),
		Overlay = rgb(6, 4, 5), Notification = rgb(17, 13, 14),
	},
	Emerald = {
		Accent = rgb(16, 200, 130), AccentText = rgb(4, 24, 16),
		Background = rgb(9, 20, 16), Topbar = rgb(9, 20, 16), Sidebar = rgb(9, 20, 16),
		Content = rgb(14, 30, 24), Element = rgb(21, 42, 34), ElementHover = rgb(27, 52, 42),
		Section = rgb(17, 36, 29), Text = rgb(226, 250, 240), SubText = rgb(128, 176, 156),
		Placeholder = rgb(92, 136, 118), Toggle = rgb(36, 64, 54), Icon = rgb(190, 240, 220),
		Overlay = rgb(5, 12, 9), Notification = rgb(13, 27, 22),
	},
	Violet = {
		Accent = rgb(140, 92, 255), AccentText = rgb(255, 255, 255),
		Background = rgb(16, 12, 26), Topbar = rgb(16, 12, 26), Sidebar = rgb(16, 12, 26),
		Content = rgb(24, 18, 40), Element = rgb(35, 27, 58), ElementHover = rgb(44, 34, 72),
		Section = rgb(29, 22, 48), Text = rgb(240, 234, 255), SubText = rgb(160, 146, 200),
		Placeholder = rgb(116, 104, 156), Toggle = rgb(56, 44, 88), Icon = rgb(220, 206, 255),
		Overlay = rgb(9, 7, 16), Notification = rgb(22, 17, 36),
	},
	-- winter themes
	Christmas = {
		Accent = rgb(230, 57, 70), AccentText = rgb(255, 255, 255),
		Background = rgb(11, 20, 15), Topbar = rgb(11, 20, 15), Sidebar = rgb(11, 20, 15),
		Content = rgb(16, 29, 22), Element = rgb(24, 41, 32), ElementHover = rgb(31, 52, 41),
		Section = rgb(19, 34, 26), Text = rgb(244, 248, 245), SubText = rgb(152, 180, 164),
		Placeholder = rgb(110, 138, 122), Toggle = rgb(40, 62, 50), Icon = rgb(216, 238, 224),
		Highlight = rgb(255, 204, 92), Overlay = rgb(6, 12, 9), Notification = rgb(15, 27, 21),
	},
	Frost = {
		Accent = rgb(120, 196, 255), AccentText = rgb(8, 20, 34),
		Background = rgb(12, 17, 27), Topbar = rgb(12, 17, 27), Sidebar = rgb(12, 17, 27),
		Content = rgb(18, 25, 39), Element = rgb(27, 37, 56), ElementHover = rgb(35, 47, 70),
		Section = rgb(22, 30, 46), Text = rgb(236, 244, 255), SubText = rgb(146, 166, 196),
		Placeholder = rgb(104, 122, 152), Toggle = rgb(44, 58, 84), Icon = rgb(206, 226, 255),
		Overlay = rgb(7, 10, 17), Notification = rgb(16, 22, 35),
	},
	Halloween = {
		Accent = rgb(255, 128, 32), AccentText = rgb(22, 12, 4),
		Background = rgb(16, 11, 20), Topbar = rgb(16, 11, 20), Sidebar = rgb(16, 11, 20),
		Content = rgb(23, 16, 29), Element = rgb(34, 24, 42), ElementHover = rgb(44, 31, 54),
		Section = rgb(28, 20, 35), Text = rgb(248, 240, 232), SubText = rgb(178, 158, 176),
		Placeholder = rgb(128, 110, 128), Toggle = rgb(52, 38, 62), Icon = rgb(255, 196, 140),
		Highlight = rgb(176, 112, 255), Overlay = rgb(8, 5, 10), Notification = rgb(21, 15, 27),
	},
	Valentine = {
		Accent = rgb(255, 84, 140), AccentText = rgb(255, 255, 255),
		Background = rgb(22, 11, 17), Topbar = rgb(22, 11, 17), Sidebar = rgb(22, 11, 17),
		Content = rgb(31, 16, 24), Element = rgb(44, 23, 34), ElementHover = rgb(56, 30, 44),
		Section = rgb(37, 19, 29), Text = rgb(255, 242, 246), SubText = rgb(206, 160, 178),
		Placeholder = rgb(150, 112, 128), Toggle = rgb(66, 36, 51), Icon = rgb(255, 196, 214),
		Highlight = rgb(255, 196, 92), Overlay = rgb(10, 5, 8), Notification = rgb(28, 14, 22),
	},
	Spring = {
		Accent = rgb(126, 214, 140), AccentText = rgb(16, 26, 18),
		Background = rgb(18, 16, 26), Topbar = rgb(18, 16, 26), Sidebar = rgb(18, 16, 26),
		Content = rgb(26, 23, 37), Element = rgb(37, 33, 52), ElementHover = rgb(48, 43, 66),
		Section = rgb(31, 28, 44), Text = rgb(246, 244, 255), SubText = rgb(184, 176, 214),
		Placeholder = rgb(130, 124, 160), Toggle = rgb(56, 50, 76), Icon = rgb(255, 200, 226),
		Highlight = rgb(255, 214, 110), Overlay = rgb(8, 7, 12), Notification = rgb(22, 20, 32),
	},
	Lunar = {
		Accent = rgb(240, 62, 56), AccentText = rgb(255, 255, 255),
		Background = rgb(22, 10, 10), Topbar = rgb(22, 10, 10), Sidebar = rgb(22, 10, 10),
		Content = rgb(32, 14, 14), Element = rgb(46, 20, 20), ElementHover = rgb(60, 26, 26),
		Section = rgb(38, 16, 16), Text = rgb(255, 244, 232), SubText = rgb(214, 170, 150),
		Placeholder = rgb(150, 112, 100), Toggle = rgb(70, 32, 30), Icon = rgb(255, 206, 120),
		Highlight = rgb(255, 196, 64), Overlay = rgb(10, 4, 4), Notification = rgb(28, 12, 12),
	},
	Eid = {
		Accent = rgb(232, 186, 80), AccentText = rgb(22, 20, 12),
		Background = rgb(10, 20, 18), Topbar = rgb(10, 20, 18), Sidebar = rgb(10, 20, 18),
		Content = rgb(14, 28, 25), Element = rgb(20, 40, 36), ElementHover = rgb(28, 52, 47),
		Section = rgb(17, 34, 30), Text = rgb(240, 248, 240), SubText = rgb(160, 196, 184),
		Placeholder = rgb(110, 140, 130), Toggle = rgb(32, 58, 52), Icon = rgb(240, 206, 130),
		Highlight = rgb(64, 200, 170), Overlay = rgb(4, 10, 9), Notification = rgb(12, 24, 22),
	},
	Light = {
		Accent = rgb(37, 99, 235), AccentText = rgb(255, 255, 255),
		Background = rgb(236, 237, 241), Topbar = rgb(236, 237, 241), Sidebar = rgb(236, 237, 241),
		Content = rgb(248, 248, 250), Element = rgb(255, 255, 255), ElementHover = rgb(242, 243, 247),
		Section = rgb(241, 242, 246), Stroke = rgb(0, 0, 0), Text = rgb(24, 24, 30),
		SubText = rgb(100, 100, 115), Placeholder = rgb(150, 150, 160), Toggle = rgb(208, 210, 218),
		Icon = rgb(50, 50, 60), Overlay = rgb(230, 231, 236), Notification = rgb(255, 255, 255),
	},
}

Theme.Order = { "Dark", "Midnight", "Vanta Red", "Emerald", "Violet", "Christmas", "Frost", "Halloween", "Valentine", "Spring", "Lunar", "Eid", "Light" }
Theme.CurrentName = "Dark"
Theme.Current = Theme.Themes.Dark
Theme.StrokeTransparency = { Dark = 0.93, Light = 0.9 }

-- Strong keys on purpose: Roblox may collect an Instance's Lua wrapper while the Instance is
-- still on screen, and a weak-keyed table would then silently drop the binding (that element
-- would stop following theme changes). Entries are removed when the Instance is destroyed.
local bindings = {}
local destroyConns = {}
local listeners = {}

local function resolve(name)
	local base = Theme.Themes.Dark
	local t = Theme.Themes[name]
	if not t then return nil end
	if t == base then return t end
	return setmetatable({}, {
		__index = function(_, k)
			local v = rawget(t, k)
			if v == nil then v = base[k] end
			return v
		end,
	})
end

function Theme.Get(key)
	local v = Theme.Current[key]
	if v == nil then v = Theme.Themes.Dark[key] end
	return v or Color3.new(1, 0, 1)
end

local function valueOf(key, theme)
	if type(key) == "function" then return key(theme) end
	if typeof(key) == "Color3" then return key end
	return Theme.Get(key)
end

-- Bind: map of Property -> ThemeKey (or Color3, or function(theme) -> value)
function Theme.Bind(inst, map)
	local existing = bindings[inst]
	if existing then
		for k, v in pairs(map) do existing[k] = v end
	else
		bindings[inst] = map
		existing = map
		if typeof(inst) == "Instance" then
			local ok, conn = pcall(function()
				return inst.Destroying:Connect(function()
					bindings[inst] = nil
					destroyConns[inst] = nil
				end)
			end)
			if ok then destroyConns[inst] = conn end
		end
	end
	for prop, key in pairs(map) do
		local value = valueOf(key, Theme.Current)
		pcall(function() inst[prop] = value end)
	end
	return inst
end

function Theme.Unbind(inst)
	bindings[inst] = nil
	local conn = destroyConns[inst]
	destroyConns[inst] = nil
	if conn then conn:Disconnect() end
end

function Theme.OnChanged(fn)
	table.insert(listeners, fn)
	return {
		Disconnect = function()
			for i, f in ipairs(listeners) do
				if f == fn then table.remove(listeners, i) break end
			end
		end,
	}
end

function Theme.Add(name, palette)
	assert(type(name) == "string", "Theme name must be a string")
	local t = {}
	for k, v in pairs(palette or {}) do
		if typeof(v) == "Color3" then
			t[k] = v
		elseif k == "BackgroundImage" or k == "BackgroundImageTransparency" then
			t[k] = v
		elseif type(v) == "string" and v:sub(1, 1) == "#" then
			local hex = v:sub(2)
			if #hex == 6 then
				t[k] = Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
			end
		end
	end
	local isNew = Theme.Themes[name] == nil
	Theme.Themes[name] = t
	if isNew then table.insert(Theme.Order, name) end
	if Theme.CurrentName == name then Theme.Set(name, true) end
	return t
end

function Theme.Set(name, instant)
	local resolved = resolve(name)
	if not resolved then
		warn("[VeltroxUI] Unknown theme: " .. tostring(name))
		return false
	end
	Theme.CurrentName = name
	Theme.Current = resolved
	local info = TweenInfo.new(instant and 0 or 0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	for inst, map in pairs(bindings) do
		if typeof(inst) == "Instance" then
			local goal = {}
			for prop, key in pairs(map) do
				goal[prop] = valueOf(key, resolved)
			end
			-- tween what is on screen; set the rest directly so it is right when shown again
			local ok = inst.Parent ~= nil and pcall(function() TweenService:Create(inst, info, goal):Play() end)
			if not ok then
				for prop, value in pairs(goal) do pcall(function() inst[prop] = value end) end
			end
		end
	end
	for _, fn in ipairs(listeners) do
		task.spawn(pcall, fn, resolved, name)
	end
	return true
end

function Theme.GetStrokeTransparency()
	return Theme.CurrentName == "Light" and 0.9 or 0.93
end

return Theme
end

__VMODULES["Core/Util"] = function(require)
-- VeltroxUI / Core / Util
-- Instance factory, tweens, drag/resize helpers and safe service access.

local Theme = require("Core/Theme")

local Util = {}

local cloneref = (type(cloneref) == "function" and cloneref) or function(x) return x end

local function Service(name)
	local ok, svc = pcall(function() return game:GetService(name) end)
	if ok and svc then return cloneref(svc) end
	return nil
end

Util.Services = {
	Players = Service("Players"),
	TweenService = Service("TweenService"),
	UserInputService = Service("UserInputService"),
	RunService = Service("RunService"),
	HttpService = Service("HttpService"),
	SoundService = Service("SoundService"),
	CoreGui = Service("CoreGui"),
	TextService = Service("TextService"),
	GuiService = Service("GuiService"),
}

local TweenService = Util.Services.TweenService
local UIS = Util.Services.UserInputService

Util.FontFamily = "rbxasset://fonts/families/BuilderSans.json"

function Util.Font(weight)
	return Font.new(Util.FontFamily, weight or Enum.FontWeight.Medium, Enum.FontStyle.Normal)
end

-- Fonts that ship with every Roblox client
Util.FontPresets = {
	"Builder Sans", "Montserrat", "Nunito", "Roboto", "Ubuntu", "Source Sans Pro", "Titillium Web",
	"Josefin Sans", "Oswald", "Fredoka One", "Michroma", "Jura", "Press Start 2P",
}
local fontFiles = {}
for _, name in ipairs(Util.FontPresets) do
	local file = name:gsub("%s", "")
	fontFiles[file:lower()] = file
end

-- ResolveFont("Montserrat" | "rbxasset://fonts/families/X.json" | Font | Enum.Font) -> family path | nil
function Util.ResolveFont(font)
	if typeof(font) == "Font" then return font.Family end
	if typeof(font) == "EnumItem" then
		local ok, f = pcall(Font.fromEnum, font)
		return ok and f.Family or nil
	end
	if type(font) ~= "string" or font == "" then return nil end
	if font:find("^rbxasset") then return font end
	local compact = font:gsub("[%s%-_]", "")
	return "rbxasset://fonts/families/" .. (fontFiles[compact:lower()] or compact) .. ".json"
end

-- SetFont(font, roots): switch the UI font; text already on screen under roots changes too
-- (text in other fonts, like code blocks, keeps its own font)
function Util.SetFont(font, roots)
	local family = Util.ResolveFont(font)
	if not family then return false end
	local old = Util.FontFamily
	Util.FontFamily = family
	if family == old then return true end
	for _, root in ipairs(roots or {}) do
		if typeof(root) == "Instance" then
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
					local f = d.FontFace
					if f.Family == old then d.FontFace = Font.new(family, f.Weight, f.Style) end
				end
			end
		end
	end
	return true
end

-- Instance builder ---------------------------------------------------------
-- Special keys:
--   ThemeTag = { Property = "ThemeKey" }  -> bound to the active theme
--   Children = { ... }                    -> parented after creation
--   [event name] = function               -> connected when value is a function and key is an RBXScriptSignal
function Util.New(className, props, children)
	local inst = Instance.new(className)
	local themeTag, parent
	if props then
		for k, v in pairs(props) do
			if k == "ThemeTag" then
				themeTag = v
			elseif k == "Parent" then
				parent = v
			elseif k ~= "Children" then
				if type(v) == "function" then
					local ok, sig = pcall(function() return inst[k] end)
					if ok and typeof(sig) == "RBXScriptSignal" then
						sig:Connect(v)
					else
						inst[k] = v
					end
				else
					inst[k] = v
				end
			end
		end
		if props.Children then
			for _, c in ipairs(props.Children) do c.Parent = inst end
		end
	end
	if children then
		for _, c in ipairs(children) do c.Parent = inst end
	end
	if themeTag then Theme.Bind(inst, themeTag) end
	if parent then inst.Parent = parent end
	return inst
end

function Util.Corner(radius, parent)
	return Util.New("UICorner", { CornerRadius = UDim.new(0, radius or 10), Parent = parent })
end

function Util.Round(parent)
	return Util.New("UICorner", { CornerRadius = UDim.new(1, 0), Parent = parent })
end

-- Roblox's own soft shadow (UIShadow) under `frame`, where the client has it; nil otherwise (then
-- the caller keeps its picture shadow, or none). On a CanvasGroup it fades with the group.
-- Util.NativeEffects = false turns it off.
Util.NativeEffects = true
local nativeShadow = nil -- nil = not tried yet
function Util.NativeShadow(frame, o)
	if Util.NativeEffects == false or nativeShadow == false then return nil end
	local ok, s = pcall(Instance.new, "UIShadow")
	if not ok or not s then nativeShadow = false return nil end
	nativeShadow = true
	o = o or {}
	local base = o.Transparency or 0.55
	local set = pcall(function()
		s.Color = o.Color or Color3.new(0, 0, 0)
		s.BlurRadius = UDim.new(0, o.Blur or 24)
		s.Offset = UDim2.fromOffset(0, o.Y or 8)
		s.Transparency = base
	end)
	if not set then s:Destroy() nativeShadow = false return nil end
	if frame:IsA("CanvasGroup") then
		local function follow() s.Transparency = base + (1 - base) * frame.GroupTransparency end
		follow()
		frame:GetPropertyChangedSignal("GroupTransparency"):Connect(follow)
	end
	s.Parent = frame
	return s
end

function Util.Stroke(parent, themeKey, transparency, thickness)
	return Util.New("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ThemeTag = { Color = themeKey or "Stroke" },
		Parent = parent,
	})
end

function Util.Padding(parent, t, r, b, l)
	t = t or 0
	return Util.New("UIPadding", {
		PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r or t),
		PaddingBottom = UDim.new(0, b or t),
		PaddingLeft = UDim.new(0, l or r or t),
		Parent = parent,
	})
end

function Util.List(parent, padding, direction, hAlign, vAlign)
	return Util.New("UIListLayout", {
		Padding = UDim.new(0, padding or 0),
		FillDirection = direction or Enum.FillDirection.Vertical,
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

function Util.Label(props)
	local base = {
		BackgroundTransparency = 1,
		FontFace = Util.Font(props.Weight or Enum.FontWeight.Medium),
		TextSize = props.TextSize or 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		RichText = true,
		ThemeTag = { TextColor3 = props.Color or "Text" },
	}
	for k, v in pairs(props) do
		if k ~= "Weight" and k ~= "Color" then base[k] = v end
	end
	return Util.New("TextLabel", base)
end

-- Tweens -------------------------------------------------------------------
-- AnimationSpeed: 1 = normal, 2 = twice as fast, 0.5 = slower, 0 = no animations
Util.AnimationSpeed = 1

function Util.Tween(inst, time, props, style, direction)
	if not inst then return nil end
	local speed = tonumber(Util.AnimationSpeed) or 1
	time = speed <= 0 and 0 or (time or 0.2) / speed
	local ok, tw = pcall(function()
		return TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), props)
	end)
	if ok and tw then
		tw:Play()
		return tw
	end
	for k, v in pairs(props) do pcall(function() inst[k] = v end) end
	return nil
end

-- Callbacks ----------------------------------------------------------------
local unpack = table.unpack or unpack

function Util.SafeCall(fn, ...)
	if type(fn) ~= "function" then return end
	local args = { ... }
	local n = select("#", ...)
	task.spawn(function()
		local ok, err = pcall(fn, unpack(args, 1, n))
		if not ok then warn("[VeltroxUI] callback error: " .. tostring(err)) end
	end)
end

-- Colors -------------------------------------------------------------------
function Util.ToHex(c)
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

function Util.FromHex(hex)
	if typeof(hex) == "Color3" then return hex end
	if type(hex) ~= "string" then return nil end
	hex = hex:gsub("#", "")
	if #hex == 3 then hex = hex:sub(1, 1):rep(2) .. hex:sub(2, 2):rep(2) .. hex:sub(3, 3):rep(2) end
	if #hex ~= 6 or hex:find("[^%x]") then return nil end
	return Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
end

function Util.Darken(c, amount)
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, s, math.clamp(v - (amount or 0.1), 0, 1))
end

function Util.FormatTime(sec)
	sec = math.max(0, math.floor(tonumber(sec) or 0))
	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

-- Input --------------------------------------------------------------------
function Util.IsClick(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

function Util.IsMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

-- Keys -----------------------------------------------------------------------
-- the key an input stands for: a KeyCode name ("F", "LeftShift") or "MB1" / "MB2" / "MB3"
local MOUSE_KEYS = {
	[Enum.UserInputType.MouseButton1] = "MB1",
	[Enum.UserInputType.MouseButton2] = "MB2",
	[Enum.UserInputType.MouseButton3] = "MB3",
}
function Util.InputKey(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then return input.KeyCode.Name end
	return MOUSE_KEYS[input.UserInputType]
end

-- a short label for a key name, for small key chips ("LeftShift" -> "LShift", "One" -> "1")
local SHORT_KEYS = {
	LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
	LeftAlt = "LAlt", RightAlt = "RAlt", LeftSuper = "LWin", RightSuper = "RWin", Backquote = "`",
	CapsLock = "Caps", Return = "Enter", Backspace = "Back", Insert = "Ins", Delete = "Del",
	PageUp = "PgUp", PageDown = "PgDn", Escape = "Esc", Space = "Space", Minus = "-", Equals = "=",
	LeftBracket = "[", RightBracket = "]", BackSlash = "\\", Semicolon = ";", Quote = "'", Comma = ",",
	Period = ".", Slash = "/", Up = "↑", Down = "↓", Left = "←", Right = "→",
	Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
}
function Util.ShortKey(name)
	if typeof(name) == "EnumItem" then name = name.Name end
	if type(name) ~= "string" or name == "" then return "None" end
	if SHORT_KEYS[name] then return SHORT_KEYS[name] end
	local pad = name:match("^Keypad(.+)$")
	if pad then return "Num" .. (SHORT_KEYS[pad] or pad) end
	return name
end

function Util.IsMobile()
	return UIS and UIS.TouchEnabled and not UIS.KeyboardEnabled
end

-- Drag a target by a handle with light smoothing. Returns a connection bag.
-- onDrag(position) runs while it moves, onEnd(position) once when it is let go after moving.
function Util.MakeDraggable(handle, target, onDrag, onEnd)
	local dragging, dragStart, startPos, dragInput = false, nil, nil, nil
	local lastPos = nil
	local conns = {}
	table.insert(conns, handle.InputBegan:Connect(function(input)
		if Util.IsClick(input) then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
			lastPos = nil
			local c
			c = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if c then c:Disconnect() end
					if onEnd and lastPos then onEnd(lastPos) end
				end
			end)
		end
	end))
	table.insert(conns, handle.InputChanged:Connect(function(input)
		if Util.IsMove(input) then dragInput = input end
	end))
	table.insert(conns, UIS.InputChanged:Connect(function(input)
		if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local delta = input.Position - dragStart
			local pos = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			Util.Tween(target, 0.08, { Position = pos }, Enum.EasingStyle.Quad)
			lastPos = pos
			if onDrag then onDrag(pos) end
		end
	end))
	return conns
end

function Util.MakeResizable(handle, target, minSize, maxSize)
	local resizing, startInput, startSize = false, nil, nil
	local conns = {}
	table.insert(conns, handle.InputBegan:Connect(function(input)
		if Util.IsClick(input) then
			resizing = true
			startInput = input.Position
			startSize = target.AbsoluteSize
			local c
			c = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					resizing = false
					if c then c:Disconnect() end
				end
			end)
		end
	end))
	table.insert(conns, UIS.InputChanged:Connect(function(input)
		if resizing and Util.IsMove(input) then
			local d = input.Position - startInput
			local w = math.clamp(startSize.X + d.X, minSize.X, maxSize and maxSize.X or 4000)
			local h = math.clamp(startSize.Y + d.Y, minSize.Y, maxSize and maxSize.Y or 4000)
			target.Size = UDim2.fromOffset(w, h)
		end
	end))
	return conns
end

-- Drag along an axis inside a frame; callback receives alpha 0..1 (x, y).
function Util.MakeSlider(hitbox, callback, onEnd)
	local active = false
	local conns = {}
	local function update(input)
		local abs, size = hitbox.AbsolutePosition, hitbox.AbsoluteSize
		local ax = math.clamp((input.Position.X - abs.X) / math.max(size.X, 1), 0, 1)
		local ay = math.clamp((input.Position.Y - abs.Y) / math.max(size.Y, 1), 0, 1)
		callback(ax, ay)
	end
	-- while dragging on touch screens, stop the page from scrolling with the finger
	local thaw = nil
	local function freezeScroll(on)
		if thaw then thaw() thaw = nil end
		if on then thaw = Util.FreezeScroll(hitbox) end
	end
	table.insert(conns, hitbox.InputBegan:Connect(function(input)
		if Util.IsClick(input) then
			active = true
			if input.UserInputType == Enum.UserInputType.Touch then freezeScroll(true) end
			update(input)
			local c
			c = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					active = false
					freezeScroll(false)
					if c then c:Disconnect() end
					if onEnd then onEnd() end
				end
			end)
		end
	end))
	table.insert(conns, UIS.InputChanged:Connect(function(input)
		if active and Util.IsMove(input) then update(input) end
	end))
	table.insert(conns, { Disconnect = function() freezeScroll(false) end })
	return conns
end

-- stops every scrolling frame around gui from scrolling (a finger dragging a slider or turning a
-- 3D view would scroll the page too); returns the function that lets them scroll again
function Util.FreezeScroll(gui)
	local frozen = {}
	local p = gui.Parent
	while p do
		if p:IsA("ScrollingFrame") and p.ScrollingEnabled then
			p.ScrollingEnabled = false
			table.insert(frozen, p)
		end
		p = p.Parent
	end
	return function()
		for _, f in ipairs(frozen) do f.ScrollingEnabled = true end
		table.clear(frozen)
	end
end

-- a light and dark checkerboard (behind see-through colours): rows of hard-edged stripes,
-- every other row shifted by one square
function Util.Checker(parent, cols, rows, zindex)
	cols, rows = math.clamp(cols or 6, 1, 9), rows or 2
	local light, dark = Color3.fromRGB(236, 236, 236), Color3.fromRGB(186, 186, 186)
	local holder = Util.New("Frame", {
		Name = "Checker", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = zindex or 1,
		ClipsDescendants = true, Parent = parent,
	})
	for r = 0, rows - 1 do
		local row = Util.New("Frame", {
			BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromScale(0, r / rows),
			Size = UDim2.fromScale(1, 1 / rows), ZIndex = zindex or 1, Parent = holder,
		})
		local keys = {}
		for c = 0, cols - 1 do
			local col = ((c + r) % 2 == 0) and light or dark
			local a, b = c / cols, (c + 1) / cols
			table.insert(keys, ColorSequenceKeypoint.new(c == 0 and 0 or a + 0.0005, col))
			table.insert(keys, ColorSequenceKeypoint.new(c == cols - 1 and 1 or b, col))
		end
		Util.New("UIGradient", { Color = ColorSequence.new(keys), Parent = row })
	end
	return holder
end

function Util.Disconnect(list)
	if not list then return end
	for _, c in ipairs(list) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(list)
end

-- GUI parent: gethui > protected CoreGui > PlayerGui
function Util.GetGuiParent()
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then return hui end
	end
	local core = Util.Services.CoreGui
	if core then
		local ok = pcall(function()
			local probe = Instance.new("Folder")
			probe.Parent = core
			probe:Destroy()
		end)
		if ok then return core end
	end
	local lp = Util.Services.Players and Util.Services.Players.LocalPlayer
	if lp then return lp:WaitForChild("PlayerGui") end
	return nil
end

function Util.Protect(gui)
	pcall(function()
		if syn and syn.protect_gui then syn.protect_gui(gui) end
	end)
end

function Util.RandomName()
	local s = {}
	for i = 1, 12 do s[i] = string.char(math.random(97, 122)) end
	return table.concat(s)
end

return Util
end

__VMODULES["Core/Watch"] = function(require)
-- VeltroxUI / Core / Watch
-- Reacting to element changes. Every element calls Watch.Changed(library) when its value changes;
-- once per frame at most, the library then
--   * shows or hides elements that have a ShowWhen condition
--   * runs its listeners (the keybind list)
--
-- ShowWhen conditions:
--   toggle                       shown while the toggle is on (any element: while it has a value)
--   "Flag"                       the same, for the element with that Flag (it may be made later)
--   { dropdown, "Teleport" }     shown while the value is "Teleport" (a multi dropdown: contains it)
--   { dropdown, { "A", "B" } }   shown while the value is any of these
--   { toggle, false }            shown while the toggle is off
--   { slider, function(v) return v > 50 end }
--   function() return ... end    any test of your own (checked again when an element changes)

local Watch = {}

local function valueOf(ref, lib)
	if type(ref) == "string" then ref = lib and lib.Flags[ref] end
	if type(ref) ~= "table" then return nil end
	return ref.Value
end

local function truthy(v)
	if type(v) == "table" then return next(v) ~= nil end
	return v ~= nil and v ~= false and v ~= "" and v ~= 0
end

local function equals(v, expected)
	if type(expected) == "function" then
		local ok, r = pcall(expected, v)
		return ok and r and true or false
	end
	if type(v) == "table" then
		for _, x in ipairs(v) do if x == expected then return true end end
		return false
	end
	return v == expected
end

function Watch.Met(cond, lib)
	local t = type(cond)
	if t == "function" then
		local ok, r = pcall(cond)
		return ok and r and true or false
	elseif t == "boolean" then
		return cond
	elseif t == "string" then
		return truthy(valueOf(cond, lib))
	elseif t == "table" then
		if cond[1] == nil then return truthy(cond.Value) end -- an element
		local v = valueOf(cond[1], lib)
		if #cond == 1 then return truthy(v) end
		local expected = cond[2]
		if type(expected) == "table" then
			for _, e in ipairs(expected) do if equals(v, e) then return true end end
			return false
		end
		return equals(v, expected)
	end
	return true
end

local function setShown(el, shown)
	if el.SetVisible then
		pcall(el.SetVisible, el, shown)
	elseif el.Frame then
		el.Frame.Visible = shown
	end
end

local function apply(item, lib)
	local shown = Watch.Met(item.Condition, lib)
	if item.Shown == shown then return end
	item.Shown = shown
	setShown(item.Element, shown)
end

-- show el only while cond is met (cond nil: always shown again)
function Watch.ShowWhen(lib, el, cond)
	if not lib or type(el) ~= "table" then return el end
	lib._watchItems = lib._watchItems or {}
	for i, item in ipairs(lib._watchItems) do
		if item.Element == el then table.remove(lib._watchItems, i) break end
	end
	if cond == nil then
		setShown(el, true)
		return el
	end
	local item = { Element = el, Condition = cond }
	table.insert(lib._watchItems, item)
	apply(item, lib)
	return el
end

function Watch.Refresh(lib)
	local items = lib._watchItems
	if items then
		for i = #items, 1, -1 do
			local item = items[i]
			local frame = item.Element.Frame
			if typeof(frame) == "Instance" and not frame.Parent then
				table.remove(items, i) -- destroyed
			else
				apply(item, lib)
			end
		end
	end
	if lib._watchListeners then
		for _, fn in ipairs(table.clone(lib._watchListeners)) do
			local ok, err = pcall(fn)
			if not ok then warn("[VeltroxUI] " .. tostring(err)) end
		end
	end
end

function Watch.Changed(lib)
	if type(lib) ~= "table" or lib.Destroyed or lib._watchQueued then return end
	lib._watchQueued = true
	task.defer(function()
		lib._watchQueued = false
		if not lib.Destroyed then Watch.Refresh(lib) end
	end)
end

-- fn() runs after elements change; returns a handle with :Disconnect()
function Watch.Listen(lib, fn)
	lib._watchListeners = lib._watchListeners or {}
	table.insert(lib._watchListeners, fn)
	return {
		Disconnect = function()
			local list = lib._watchListeners
			if not list then return end
			for i, f in ipairs(list) do
				if f == fn then table.remove(list, i) break end
			end
		end,
	}
end

-- elements with a key (toggles with a Keybind, keybinds), for the keybind list
function Watch.AddKeyed(lib, el)
	if not lib then return end
	lib._keyed = lib._keyed or {}
	table.insert(lib._keyed, el)
	Watch.Changed(lib)
end

function Watch.RemoveKeyed(lib, el)
	if not lib or not lib._keyed then return end
	for i, e in ipairs(lib._keyed) do
		if e == el then table.remove(lib._keyed, i) break end
	end
	Watch.Changed(lib)
end

return Watch
end

__VMODULES["Elements/Banner"] = function(require)
-- VeltroxUI / Elements / Banner & StatGrid

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Assets = require("Core/Assets")

local M = {}

local WHITE = Color3.new(1, 1, 1)

-- opts:
--   Title, Desc, Icon, Tag, Height
--   Image                -- round avatar/logo on the right (any asset source)
--   Background           -- full-size background image (asset id, URL, Discord link, workspace file)
--   Animation            -- animated background: { Frames = {...}, FPS } or { Sheet, Columns, Rows, Count, FPS }
--   BackgroundTransparency, Overlay (0..1 darkness behind the text, default 0.35 with a background)
--   Buttons = { { Title, Icon, Variant = "Primary", Callback } }
function M.Banner(container, opts)
	opts = opts or {}
	local height = opts.Height or 132
	local hasMedia = opts.Background ~= nil or opts.Animation ~= nil
	local textColor = hasMedia and WHITE or "AccentText"
	local banner = { Type = "Banner", Title = opts.Title }

	local frame = Util.New("Frame", {
		Name = "Banner", Size = UDim2.new(1, 0, 0, height), ClipsDescendants = true,
		ThemeTag = { BackgroundColor3 = hasMedia and "Element" or "Accent" }, Parent = container.Holder,
	})
	Util.Corner(18, frame)
	banner.Frame = frame

	if not hasMedia then
		Util.New("UIGradient", {
			Rotation = 20,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, WHITE),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 70, 80)),
			}),
			Parent = frame,
		})
		for _, d in ipairs({ { 1.02, -0.35, 200, 0.82 }, { 0.82, 0.55, 140, 0.88 }, { 0.62, -0.6, 110, 0.9 } }) do
			local orb = Util.New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(d[1], d[2]),
				Size = UDim2.fromOffset(d[3], d[3]), BackgroundColor3 = WHITE,
				BackgroundTransparency = d[4], Parent = frame,
			})
			Util.Round(orb)
		end
	else
		local media = Util.New("Frame", {
			Name = "Media", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = frame,
		})
		Util.Corner(18, media)
		if opts.Background then
			local bg = Util.New("ImageLabel", {
				Name = "Background", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
				ScaleType = Enum.ScaleType.Crop, ImageTransparency = opts.BackgroundTransparency or 0, Parent = media,
			})
			Util.Corner(18, bg)
			Assets.Apply(bg, opts.Background)
			banner.BackgroundLabel = bg
		end
		if opts.Animation then
			banner.Animation = Assets.Animate(media, opts.Animation, { ImageTransparency = opts.BackgroundTransparency })
		end
		-- readability scrim: dark on the text side, fading out
		local scrim = Util.New("Frame", {
			Name = "Scrim", BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = frame,
		})
		Util.Corner(18, scrim)
		local dark = 1 - (opts.Overlay or 0.55)
		Util.New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, dark), NumberSequenceKeypoint.new(0.6, math.min(dark + 0.35, 1)), NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = scrim,
		})
	end

	local rightW = 0
	if opts.Image then
		local size = height - 36
		local imgHolder = Util.New("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.5, 0), Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = WHITE, BackgroundTransparency = 0.8, ZIndex = 2, Parent = frame,
		})
		Util.Round(imgHolder)
		Util.New("UIStroke", { Color = WHITE, Transparency = 0.5, Thickness = 2, Parent = imgHolder })
		local img = Util.New("ImageLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, ZIndex = 3, Parent = imgHolder,
		})
		Util.Round(img)
		Assets.Apply(img, opts.Image)
		banner.ImageLabel = img
		rightW = size + 30
	end

	local content = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -(44 + rightW), 1, 0),
		ZIndex = 2, Parent = frame,
	})
	Util.List(content, 4, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	if opts.Icon or opts.Tag then
		local chip = Util.New("Frame", {
			BackgroundColor3 = WHITE, BackgroundTransparency = hasMedia and 0.85 or 0.8, Size = UDim2.fromOffset(0, 24),
			AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = content,
		})
		Util.Round(chip)
		Util.Padding(chip, 0, 10, 0, 8)
		Util.List(chip, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		if opts.Icon then Icons.Create(opts.Icon, { Size = 14, Color = textColor, ZIndex = 3, Parent = chip }) end
		Util.Label({
			Text = tostring(opts.Tag or "VeltroxUI"), TextSize = 12, Weight = Enum.FontWeight.Bold, Color = textColor,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 3, Parent = chip,
		})
	end
	banner.TitleLabel = Util.Label({
		Text = tostring(opts.Title or "Welcome"), TextSize = opts.TitleSize or 24, Weight = Enum.FontWeight.Bold,
		Color = textColor, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
		LayoutOrder = 2, ZIndex = 2, Parent = content,
	})
	banner.DescLabel = Util.Label({
		Text = tostring(opts.Desc or ""), TextSize = 14, Weight = Enum.FontWeight.Medium, Color = textColor,
		TextTransparency = 0.2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
		LayoutOrder = 3, ZIndex = 2, Visible = opts.Desc ~= nil, Parent = content,
	})

	if type(opts.Buttons) == "table" and #opts.Buttons > 0 then
		local row = Util.New("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 4, ZIndex = 2, Parent = content,
		})
		Util.List(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom)
		for i, b in ipairs(opts.Buttons) do
			local primary = b.Variant == "Primary"
			local btn = Util.New("TextButton", {
				Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = WHITE, BackgroundTransparency = primary and 0 or 0.82, LayoutOrder = i, ZIndex = 3, Parent = row,
			})
			Util.Round(btn)
			Util.Padding(btn, 0, 12, 0, 10)
			Util.List(btn, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
			local fg = primary and Color3.fromRGB(15, 15, 18) or WHITE
			if b.Icon then Icons.Create(b.Icon, { Size = 13, Color = fg, ZIndex = 4, Parent = btn }) end
			local l = Util.Label({
				Text = tostring(b.Title or "Button"), TextSize = 13, Weight = Enum.FontWeight.SemiBold, Color = fg,
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 4, Parent = btn,
			})
			btn.MouseButton1Click:Connect(function() Util.SafeCall(b.Callback) end)
		end
		content.Size = UDim2.new(1, -(44 + rightW), 1, -10)
	end

	function banner:SetTitle(t) self.TitleLabel.Text = tostring(t) end
	function banner:SetDesc(t) self.DescLabel.Text = tostring(t) self.DescLabel.Visible = t ~= nil end
	function banner:SetImage(img)
		if self.ImageLabel then Assets.Apply(self.ImageLabel, img) end
	end
	function banner:SetBackground(src)
		if self.BackgroundLabel then Assets.Apply(self.BackgroundLabel, src) end
	end
	function banner:SetVisible(v) frame.Visible = v and true or false end
	function banner:Destroy()
		if self.Animation then self.Animation:Stop() end
		frame:Destroy()
	end
	return banner
end

-- opts: Columns (default 3), Stats = { { Title, Value, Icon, Color = themeKey } }
function M.StatGrid(container, opts)
	opts = opts or {}
	local cols = opts.Columns or 3
	local gap = 8
	local grid = { Type = "StatGrid", Cards = {} }

	local frame = Util.New("Frame", {
		Name = "StatGrid", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = container.Holder,
	})
	-- ceil() leaves a pixel of slack so rounding never pushes the last card onto a new row
	Util.New("UIGridLayout", {
		CellPadding = UDim2.fromOffset(gap, gap),
		CellSize = UDim2.new(1 / cols, -math.ceil(gap * (cols - 1) / cols), 0, opts.CardHeight or 74),
		FillDirectionMaxCells = cols,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = frame,
	})
	grid.Frame = frame

	for i, st in ipairs(opts.Stats or {}) do
		local colorKey = st.Color or "Accent"
		local card = Util.New("Frame", { LayoutOrder = i, ThemeTag = { BackgroundColor3 = "Element" }, Parent = frame })
		Util.Corner(14, card)
		Util.Padding(card, 12, 12, 12, 14)
		local badge = Util.New("Frame", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(30, 30),
			BackgroundTransparency = 0.82, ThemeTag = { BackgroundColor3 = colorKey }, Parent = card,
		})
		Util.Corner(9, badge)
		Icons.Create(st.Icon or "activity", {
			Size = 16, Color = colorKey, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = badge,
		})
		local value = Util.Label({
			Text = tostring(st.Value or "-"), TextSize = 22, Weight = Enum.FontWeight.Bold,
			Size = UDim2.new(1, -36, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
		})
		local title = Util.Label({
			Text = tostring(st.Title or ""), TextSize = 13, Color = "SubText", Weight = Enum.FontWeight.Medium,
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 16),
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
		})
		grid.Cards[i] = { Frame = card, Value = value, Title = title, Key = st.Title }
	end

	-- Set(indexOrTitle, value)
	function grid:Set(key, value)
		for i, c in ipairs(self.Cards) do
			if i == key or c.Key == key then
				c.Value.Text = tostring(value)
				return true
			end
		end
		return false
	end
	function grid:SetVisible(v) frame.Visible = v and true or false end
	function grid:Destroy() frame:Destroy() end
	return grid
end

return M
end

__VMODULES["Elements/Base"] = function(require)
-- VeltroxUI / Elements / Base
-- Shared element card: title/description/icon, right-side slot, optional body,
-- hover feedback and the Lock/Unlock overlay.

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Watch = require("Core/Watch")

local Base = {}
Base.__index = Base

-- opts: Title, Desc, Icon, RightWidth, RightHeight, Clickable, NoCard, BackgroundKey
function Base.new(container, opts, kind)
	local self = setmetatable({}, Base)
	self.Type = kind or "Element"
	self.Container = container
	self.Window = container.Window
	self.Library = container.Library
	self.Title = opts.Title or kind or "Element"
	self.Desc = opts.Desc
	self.Locked = false
	self.Connections = {}
	self.ThemeConns = {}
	self.BackgroundKey = opts.BackgroundKey or "Element"

	local outer = Util.New("Frame", {
		Name = kind or "Element",
		BackgroundTransparency = opts.Transparent and 1 or 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ThemeTag = { BackgroundColor3 = self.BackgroundKey },
		Parent = container.Holder,
	})
	Util.Corner(opts.Radius or 14, outer)
	self.Frame = outer

	local inner = Util.New("Frame", {
		Name = "Inner",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = outer,
	})
	Util.Padding(inner, opts.PaddingY or 13, 14, opts.PaddingY or 13, 16)
	Util.List(inner, 10)
	self.Inner = inner

	local header = Util.New("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = inner,
	})
	Util.New("UISizeConstraint", { MinSize = Vector2.new(0, opts.MinHeight or 22), Parent = header })
	Util.List(header, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	self.Header = header

	local rightW = opts.RightWidth or 0
	local iconW = 0
	if opts.Icon then
		local iconSize = opts.IconSize or 18
		iconW = iconSize + 10
		self.IconInstance = Icons.Create(opts.Icon, { Size = iconSize, Color = opts.IconColorKey or "Icon", LayoutOrder = 0, Parent = header })
	end

	local texts = Util.New("Frame", {
		Name = "Texts",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -(rightW + iconW + (rightW > 0 and 10 or 0)), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = header,
	})
	Util.List(texts, 3)
	self.Texts = texts

	self.TitleLabel = Util.Label({
		Name = "Title",
		Text = Locale.U(self.Title),
		TextSize = 15,
		Weight = Enum.FontWeight.SemiBold,
		Color = opts.TitleColor or "Text",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextXAlignment = opts.CenterTitle and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
		Parent = texts,
	})
	self.DescLabel = Util.Label({
		Name = "Desc",
		Text = self.Desc ~= nil and Locale.U(self.Desc) or "",
		TextSize = 13,
		Weight = Enum.FontWeight.Regular,
		Color = opts.DescColor or "SubText",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		Visible = self.Desc ~= nil and self.Desc ~= "",
		LayoutOrder = 2,
		TextXAlignment = opts.CenterTitle and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
		Parent = texts,
	})

	if rightW > 0 then
		self.Right = Util.New("Frame", {
			Name = "Right",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(rightW, opts.RightHeight or 26),
			LayoutOrder = 2,
			Parent = header,
		})
	end

	if opts.Clickable then
		local hit = Util.New("TextButton", {
			Name = "Hit",
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
			Parent = outer,
		})
		self.Hit = hit
		self:_hover(hit)
	end

	-- Search registry
	if container.RegisterElement then container:RegisterElement(self) end
	Locale.Track(self)
	return self
end

function Base:_hover(btn)
	table.insert(self.Connections, btn.MouseEnter:Connect(function()
		if self.Locked or self.NoHover then return end
		Util.Tween(self.Frame, 0.15, { BackgroundColor3 = Theme.Get("ElementHover") })
	end))
	table.insert(self.Connections, btn.MouseLeave:Connect(function()
		Util.Tween(self.Frame, 0.2, { BackgroundColor3 = Theme.Get(self.BackgroundKey) })
	end))
end

function Base:AddBody(height)
	local body = Util.New("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height or 0),
		AutomaticSize = height and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
		LayoutOrder = 5,
		Parent = self.Inner,
	})
	self.Body = body
	return body
end

function Base:OnTheme(fn)
	local c = Theme.OnChanged(fn)
	table.insert(self.ThemeConns, c)
	return c
end

function Base:SetTitle(text)
	self.Title = text
	self.TitleLabel.Text = Locale.For(self)(text)
end

function Base:SetDesc(text)
	self.Desc = text
	self.DescLabel.Text = text ~= nil and Locale.For(self)(text) or ""
	self.DescLabel.Visible = text ~= nil and text ~= ""
end

function Base:SetVisible(v)
	self.Frame.Visible = v and true or false
end

-- show this element only while cond is met (see Core/Watch): a toggle, a flag name,
-- { element, value }, or a function; nil shows it again
function Base:ShowWhen(cond)
	return Watch.ShowWhen(self.Library, self, cond)
end

-- elements call this when their value changes (ShowWhen conditions, the keybind list)
function Base:_changed()
	Watch.Changed(self.Library)
end

function Base:Lock(message)
	if self.Locked then
		if self.LockLabel then self.LockLabel.Text = message and tostring(message) or Locale.T("This element is locked") end
		return
	end
	self.Locked = true
	local overlay = Util.New("TextButton", {
		Name = "LockOverlay",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 20,
		ThemeTag = { BackgroundColor3 = "Overlay" },
		Parent = self.Frame,
	})
	Util.Corner(14, overlay)
	local row = Util.New("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -24, 0, 22),
		ZIndex = 21,
		Parent = overlay,
	})
	Util.List(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local icon = Icons.Create("lock", { Size = 17, Color = "Text", ZIndex = 22, Parent = row })
	local label = Util.Label({
		Text = message and tostring(message) or Locale.T("This element is locked"),
		TextSize = 15,
		Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		TextTransparency = 1,
		ZIndex = 22,
		LayoutOrder = 2,
		Parent = row,
	})
	if icon:IsA("ImageLabel") then icon.ImageTransparency = 1 else icon.TextTransparency = 1 end
	self.LockOverlay = overlay
	self.LockLabel = label
	Util.Tween(overlay, 0.25, { BackgroundTransparency = 0.25 })
	Util.Tween(label, 0.25, { TextTransparency = 0 })
	Util.Tween(icon, 0.25, icon:IsA("ImageLabel") and { ImageTransparency = 0 } or { TextTransparency = 0 })
	Util.Tween(self.Frame, 0.2, { BackgroundColor3 = Theme.Get(self.BackgroundKey) })
	if self.OnLockChanged then self:OnLockChanged(true) end
end

function Base:Unlock()
	if not self.Locked then return end
	self.Locked = false
	local overlay = self.LockOverlay
	self.LockOverlay, self.LockLabel = nil, nil
	if overlay then
		Util.Tween(overlay, 0.2, { BackgroundTransparency = 1 })
		for _, d in ipairs(overlay:GetDescendants()) do
			if d:IsA("TextLabel") then Util.Tween(d, 0.2, { TextTransparency = 1 }) end
			if d:IsA("ImageLabel") then Util.Tween(d, 0.2, { ImageTransparency = 1 }) end
		end
		task.delay(0.22, function() overlay:Destroy() end)
	end
	if self.OnLockChanged then self:OnLockChanged(false) end
end

function Base:Destroy()
	self.Destroyed = true
	Util.Disconnect(self.Connections)
	for _, c in ipairs(self.ThemeConns) do c.Disconnect() end
	if self.Flag and self.Library and self.Library.Flags[self.Flag] == self then
		self.Library.Flags[self.Flag] = nil
	end
	if self.Container and self.Container.UnregisterElement then self.Container:UnregisterElement(self) end
	if self.OnDestroy then pcall(self.OnDestroy, self) end
	self.Frame:Destroy()
end

-- Tooltip: shown after hovering for a moment (mouse) or on a long press (touch).
local UIS = Util.Services.UserInputService
local shared = nil
local function tooltipFor(gui)
	if shared and shared.Frame.Parent == gui then return shared end
	local frame = Util.New("Frame", {
		Name = "VeltroxTooltip", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(),
		BackgroundTransparency = 0.04, Visible = false, ZIndex = 500,
		ThemeTag = { BackgroundColor3 = "Notification" }, Parent = gui,
	})
	Util.Corner(8, frame)
	Util.Stroke(frame, "Stroke", 0.88)
	Util.Padding(frame, 6, 10, 6, 10)
	local label = Util.Label({
		Text = "", TextSize = 13, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(),
		TextWrapped = true, ZIndex = 501, Parent = frame,
	})
	Util.New("UISizeConstraint", { MaxSize = Vector2.new(260, math.huge), Parent = label })
	shared = { Frame = frame, Label = label, Owner = nil }
	return shared
end

local function placeTooltip(tip, pos)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local size = tip.Frame.AbsoluteSize
	local x = math.clamp(pos.X + 14, 4, math.max(4, vp.X - size.X - 4))
	local y = pos.Y + 18
	if y + size.Y > vp.Y - 4 then y = pos.Y - size.Y - 10 end
	tip.Frame.Position = UDim2.fromOffset(x, y)
end

-- a tooltip on any frame: getText() is asked each time it shows (nil or "" shows nothing);
-- the connections go into conns
function Base.AttachTooltip(gui, frame, getText, conns)
	local hovering, token = false, 0
	local function text()
		local ok, t = pcall(getText)
		return ok and t ~= nil and tostring(t) or ""
	end
	local function show(pos)
		local t = text()
		if t == "" or not frame.Parent then return end
		local tip = tooltipFor(gui)
		tip.Owner = frame
		tip.Label.Text = t
		tip.Frame.Visible = true
		placeTooltip(tip, pos or UIS:GetMouseLocation())
	end
	local function hide()
		if shared and shared.Owner == frame then
			shared.Frame.Visible = false
			shared.Owner = nil
		end
	end
	table.insert(conns, frame.MouseEnter:Connect(function()
		hovering = true
		token = token + 1
		local my = token
		task.delay(0.45, function()
			if hovering and token == my then show() end
		end)
	end))
	table.insert(conns, frame.MouseLeave:Connect(function()
		hovering = false
		token = token + 1
		hide()
	end))
	table.insert(conns, frame.MouseMoved:Connect(function()
		if shared and shared.Owner == frame and shared.Frame.Visible then placeTooltip(shared, UIS:GetMouseLocation()) end
	end))
	table.insert(conns, frame.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then return end
		token = token + 1
		local my = token
		local start = input.Position
		task.delay(0.5, function()
			if token == my and input.UserInputState ~= Enum.UserInputState.End
				and (input.Position - start).Magnitude < 12 then
				show(Vector2.new(input.Position.X, input.Position.Y))
				task.delay(2.5, function() if token == my then hide() end end)
			end
		end)
	end))
	table.insert(conns, { Disconnect = hide })
end

function Base:SetTooltip(text)
	self.Tooltip = text
	if self._tooltipHooked or not text then return end
	local gui = self.Library and self.Library.ScreenGui
	if not gui then return end
	self._tooltipHooked = true
	Base.AttachTooltip(gui, self.Frame, function() return self.Tooltip end, self.Connections)
end

-- Register a flag for the config system.
function Base:_flag(opts)
	if opts.Flag and self.Library then
		self.Flag = opts.Flag
		self.Save = opts.Save
		self.Library.Flags[opts.Flag] = self
	end
end

-- Element-style builder helpers
function Base.Pill(parent, props)
	local p = Util.New("Frame", {
		BackgroundTransparency = 0,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		ThemeTag = { BackgroundColor3 = props.Color or "Content" },
		Parent = parent,
	})
	Util.Corner(props.Radius or 9, p)
	if props.Stroke ~= false then Util.Stroke(p, "Stroke", 0.92) end
	return p
end

return Base
end

__VMODULES["Elements/Button"] = function(require)
-- VeltroxUI / Elements / Button
-- Variants: "Default", "Highlight" (accent outline), "Primary", "Success", "Danger", "Warning", "Lime",
--           "Ghost" (no background, accent text), "Outline" (no background, a thin outline)
-- Confirm = true | { Title, Content, Wait, ConfirmText }: asks "Are you sure?" first; Wait = seconds
--           before the confirm button can be pressed
-- Hold = seconds: press and hold it that long to run it (a bar fills while held)
-- ScreenButton = true (phones and tablets) | "Always": a button for it on the screen as well

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Sounds = require("Core/Sounds")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")

local Variants = {
	Default = { Bg = "Element", Text = "Text", Sub = "SubText", Icon = "Icon" },
	Highlight = { Bg = "Element", Text = "Text", Sub = "SubText", Icon = "Accent", Stroke = "Accent" },
	Primary = { Bg = "Accent", Text = "AccentText", Sub = "AccentText", Icon = "AccentText", Hover = 0.08 },
	Success = { Bg = "Success", Text = "Background", Sub = "Background", Icon = "Background", Hover = 0.08 },
	Danger = { Bg = "Danger", Text = "Knob", Sub = "Knob", Icon = "Knob", Hover = 0.08 },
	Warning = { Bg = "Warning", Text = "Background", Sub = "Background", Icon = "Background", Hover = 0.08 },
	Lime = { Bg = "Highlight", Text = "Background", Sub = "Background", Icon = "Background", Hover = 0.08 },
	Ghost = { Bg = "Element", Text = "Accent", Sub = "SubText", Icon = "Accent", Clear = true },
	Outline = { Bg = "Element", Text = "Text", Sub = "SubText", Icon = "Text", Stroke = "Stroke", StrokeAlpha = 0.75, Clear = true },
}

return function(container, opts)
	opts = opts or {}
	local variant = Variants[opts.Variant or "Default"] or Variants.Default
	local centered = opts.Center or (opts.Variant ~= nil and opts.Variant ~= "Default" and opts.Variant ~= "Highlight" and not opts.Desc)
	local hasRightIcon = not centered and opts.RightIcon ~= false

	local self = Base.new(container, {
		Title = opts.Title or "Button",
		Desc = opts.Desc,
		Icon = (not centered) and opts.Icon or nil,
		IconColorKey = variant.Icon,
		RightWidth = hasRightIcon and 22 or 0,
		RightHeight = 22,
		Clickable = true,
		BackgroundKey = variant.Bg,
		TitleColor = variant.Text,
		DescColor = variant.Sub,
		Transparent = variant.Clear,
	}, "Button")
	self.Callback = opts.Callback

	if variant.Hover then self.NoHover = true end
	if variant.Stroke then Util.Stroke(self.Frame, variant.Stroke, variant.StrokeAlpha or 0.55, 1) end
	if variant.Clear then
		-- see-through until hovered
		table.insert(self.Connections, self.Hit.MouseEnter:Connect(function()
			if not self.Locked then Util.Tween(self.Frame, 0.15, { BackgroundTransparency = 0.4 }) end
		end))
		table.insert(self.Connections, self.Hit.MouseLeave:Connect(function()
			Util.Tween(self.Frame, 0.2, { BackgroundTransparency = 1 })
		end))
	end

	if centered then
		self.Texts.Size = UDim2.new(1, 0, 0, 0)
		self.TitleLabel.TextXAlignment = Enum.TextXAlignment.Center
		self.DescLabel.TextXAlignment = Enum.TextXAlignment.Center
		if opts.Icon then
			-- icon + text centered as a row
			self.TitleLabel.AutomaticSize = Enum.AutomaticSize.XY
			self.TitleLabel.Size = UDim2.new(0, 0, 0, 0)
			local row = Util.New("Frame", {
				BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), Parent = self.Texts,
			})
			Util.List(row, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
			Icons.Create(opts.Icon, { Size = 18, Color = variant.Icon, Parent = row })
			self.TitleLabel.Parent = row
			self.TitleLabel.LayoutOrder = 2
		end
	elseif hasRightIcon then
		self.RightIcon = Icons.Create(opts.RightIcon or "mouse-pointer-click", {
			Size = 18, Color = variant.Sub, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Parent = self.Right,
		})
	end

	if variant.Hover then
		table.insert(self.Connections, self.Hit.MouseEnter:Connect(function()
			if self.Locked then return end
			Util.Tween(self.Frame, 0.15, { BackgroundColor3 = Util.Darken(Theme.Get(variant.Bg), variant.Hover) })
		end))
		table.insert(self.Connections, self.Hit.MouseLeave:Connect(function()
			Util.Tween(self.Frame, 0.2, { BackgroundColor3 = Theme.Get(variant.Bg) })
		end))
	end

	local scale = Util.New("UIScale", { Parent = self.Frame })
	table.insert(self.Connections, self.Hit.MouseButton1Down:Connect(function()
		if self.Locked then return end
		Util.Tween(scale, 0.1, { Scale = 0.98 })
	end))
	table.insert(self.Connections, self.Hit.MouseButton1Up:Connect(function()
		Util.Tween(scale, 0.15, { Scale = 1 })
	end))
	table.insert(self.Connections, self.Hit.MouseLeave:Connect(function()
		Util.Tween(scale, 0.15, { Scale = 1 })
	end))
	local function sound()
		-- Sound = "Chime" / asset id / link plays on click; otherwise the UI click sound (if switched on)
		if opts.Sound ~= nil then Sounds.Play(opts.Sound, opts.SoundVolume) else Sounds.PlayUI("Click") end
	end

	-- Confirm: a dialog asks first (in the window; without one it just runs)
	local function press()
		if self.Locked then return end
		local c = opts.Confirm
		if c and self.Window and self.Window.Dialog then
			c = type(c) == "table" and c or {}
			self.Window:Dialog({
				Title = c.Title, Icon = c.Icon or "triangle-alert", Color = c.Color or "Warning",
				Content = c.Content or (opts.Desc and Locale.U(opts.Desc)) or nil,
				OutsideClick = true,
				Buttons = {
					{ Title = c.CancelText or Locale.T("Cancel") },
					{
						Title = c.ConfirmText or self.TitleLabel.Text, Wait = c.Wait,
						Variant = c.Variant or (opts.Variant == "Danger" and "Danger" or "Primary"),
						Callback = function() Util.SafeCall(self.Callback) end,
					},
				},
			})
		else
			Util.SafeCall(self.Callback)
		end
	end

	local hold = tonumber(opts.Hold)
	if hold and hold > 0 then
		-- Hold: a bar fills while it is held; let go early and nothing happens
		local fill = Util.New("Frame", {
			Name = "HoldFill", Size = UDim2.fromScale(0, 1), BorderSizePixel = 0, ZIndex = 1,
			BackgroundTransparency = variant.Hover and 0.75 or 0.8,
			BackgroundColor3 = variant.Hover and Color3.new(1, 1, 1) or Theme.Get("Accent"), Parent = self.Frame,
		})
		Util.Corner(14, fill)
		local token = 0
		local function cancel()
			token = token + 1
			Util.Tween(fill, 0.2, { Size = UDim2.fromScale(0, 1) })
		end
		table.insert(self.Connections, self.Hit.MouseButton1Down:Connect(function()
			if self.Locked then return end
			token = token + 1
			local my = token
			fill.Size = UDim2.fromScale(0, 1)
			Util.Tween(fill, hold, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Linear)
			task.delay(hold, function()
				if token ~= my or self.Locked then return end
				token = token + 1
				sound()
				press()
				Util.Tween(fill, 0.25, { Size = UDim2.fromScale(0, 1) })
			end)
		end))
		table.insert(self.Connections, self.Hit.MouseButton1Up:Connect(cancel))
		table.insert(self.Connections, self.Hit.MouseLeave:Connect(cancel))
		table.insert(self.Connections, self.Hit.InputEnded:Connect(function(input)
			if Util.IsClick(input) then cancel() end
		end))
	else
		table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
			if self.Locked then return end
			sound()
			press()
		end))
	end

	-- a button for it on the screen too
	local sb = opts.ScreenButton
	if sb and (sb == "Always" or Util.IsMobile()) and self.Window and self.Window.ScreenButton then
		self._screenButton = self.Window:ScreenButton({
			Title = opts.Title or "Button", Icon = opts.Icon, Id = opts.Flag or opts.Title, Callback = press,
		})
		self.OnDestroy = function(s)
			if s._screenButton then s._screenButton:Destroy() s._screenButton = nil end
		end
	end

	function self:Fire()
		if not self.Locked then Util.SafeCall(self.Callback) end
	end
	function self:SetCallback(fn) self.Callback = fn end

	return self
end
end

__VMODULES["Elements/ColorPicker"] = function(require)
-- VeltroxUI / Elements / ColorPicker
-- opts: Title, Desc, Icon, Default (Color3 or "#hex"), Flag, Callback(Color3, transparency)
--       Transparency = 0 - 1: adds a see-through slider (0 = solid); the callback gets it second

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Base = require("Elements/Base")

return function(container, opts)
	opts = opts or {}
	local self = Base.new(container, {
		Title = opts.Title or "Color",
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = 40,
		RightHeight = 26,
		Clickable = true,
	}, "Colorpicker")
	self.Callback = opts.Callback
	self.Opened = false

	local start = Util.FromHex(opts.Default) or Color3.fromRGB(62, 214, 232)
	local h, s, v = start:ToHSV()
	self.Value = start
	local alpha = tonumber(opts.Transparency)
	local hasAlpha = alpha ~= nil
	if hasAlpha then alpha = math.clamp(alpha, 0, 1) end
	self.Transparency = alpha

	-- the swatch sits on a checkerboard, so a see-through colour looks see-through
	-- (a CanvasGroup clips the checkerboard to the rounded corners)
	local swatchBox = Util.New(hasAlpha and "CanvasGroup" or "Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(40, 26),
		BackgroundTransparency = 1, Parent = self.Right,
	})
	Util.Corner(8, swatchBox)
	if hasAlpha then Util.Checker(swatchBox, 6, 4) end
	local swatch = Util.New("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = start, ZIndex = 2, Parent = swatchBox,
	})
	Util.Corner(8, swatch)
	Util.Stroke(swatch, "Stroke", 0.85)

	local body = self:AddBody(0)
	body.ClipsDescendants = true
	body.Visible = false
	local panelH = hasAlpha and 208 or 186
	local bottomY = hasAlpha and 184 or 162

	local sv = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 130),
		BackgroundColor3 = Color3.fromHSV(h, 1, 1), Parent = body,
	})
	Util.Corner(10, sv)
	local white = Util.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = sv })
	Util.Corner(10, white)
	Util.New("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		Parent = white,
	})
	local black = Util.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 2, Parent = sv })
	Util.Corner(10, black)
	Util.New("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }),
		Parent = black,
	})
	local svKnob = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, ZIndex = 3, Parent = sv,
	})
	Util.Round(svKnob)
	Util.New("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, Parent = svKnob })

	local hue = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(0, 140), Size = UDim2.new(1, 0, 0, 12),
		BackgroundColor3 = Color3.new(1, 1, 1), Parent = body,
	})
	Util.Round(hue)
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 6) % 1, 1, 1)))
	end
	keys[#keys] = ColorSequenceKeypoint.new(1, Color3.fromHSV(0, 1, 1))
	Util.New("UIGradient", { Color = ColorSequence.new(keys), Parent = hue })
	local hueKnob = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(h, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Color3.new(1, 1, 1), Parent = hue,
	})
	Util.Round(hueKnob)

	-- see-through slider: the colour fades out over a checkerboard
	local alphaBar, alphaFill, alphaKnob
	if hasAlpha then
		alphaBar = Util.New("TextButton", {
			Name = "Transparency", Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(0, 162),
			Size = UDim2.new(1, 0, 0, 12), BackgroundTransparency = 1, Parent = body,
		})
		local track = Util.New("CanvasGroup", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = alphaBar })
		Util.Round(track)
		Util.Checker(track, 9, 2)
		alphaFill = Util.New("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = track })
		Util.Round(alphaFill)
		Util.New("UIGradient", {
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
			Parent = alphaFill,
		})
		alphaKnob = Util.New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(alpha, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16),
			BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = alphaBar,
		})
		Util.Round(alphaKnob)
		Util.New("UIStroke", { Color = Color3.fromRGB(40, 40, 40), Transparency = 0.6, Parent = alphaKnob })
	end

	local bottom = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, bottomY), Size = UDim2.new(1, 0, 0, 24), Parent = body,
	})
	local hexPill = Base.Pill(bottom, { Color = "Content", Size = UDim2.new(0, 110, 1, 0) })
	local hexBox = Util.New("TextBox", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "", ClearTextOnFocus = false,
		FontFace = Util.Font(Enum.FontWeight.SemiBold), TextSize = 13, ThemeTag = { TextColor3 = "Text" }, Parent = hexPill,
	})
	local rgbLabel = Util.Label({
		Text = "", TextSize = 13, Color = "SubText", Position = UDim2.fromOffset(122, 0), Size = UDim2.new(1, -122, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = bottom,
	})

	local function render(fire)
		local c = Color3.fromHSV(h, s, v)
		self.Value = c
		swatch.BackgroundColor3 = c
		sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svKnob.Position = UDim2.new(s, 0, 1 - v, 0)
		hueKnob.Position = UDim2.new(h, 0, 0.5, 0)
		hexBox.Text = Util.ToHex(c)
		rgbLabel.Text = string.format("RGB %d, %d, %d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
		if hasAlpha then
			self.Transparency = alpha
			swatch.BackgroundTransparency = alpha
			alphaFill.BackgroundColor3 = c
			alphaKnob.Position = UDim2.new(alpha, 0, 0.5, 0)
			-- how solid it is first: in a narrow column the end of the line is cut off
			rgbLabel.Text = string.format("%d%%  ·  %s", math.floor((1 - alpha) * 100 + 0.5), rgbLabel.Text)
		end
		self:_changed()
		if fire then Util.SafeCall(self.Callback, c, alpha) end
	end
	render(false)

	for _, c in ipairs(Util.MakeSlider(sv, function(ax, ay)
		if self.Locked then return end
		s, v = ax, 1 - ay
		render(true)
	end)) do table.insert(self.Connections, c) end
	for _, c in ipairs(Util.MakeSlider(hue, function(ax)
		if self.Locked then return end
		h = math.clamp(ax, 0, 0.999)
		render(true)
	end)) do table.insert(self.Connections, c) end

	if hasAlpha then
		for _, c in ipairs(Util.MakeSlider(alphaBar, function(ax)
			if self.Locked then return end
			alpha = math.floor(ax * 100 + 0.5) / 100
			render(true)
		end)) do table.insert(self.Connections, c) end
	end

	table.insert(self.Connections, hexBox.FocusLost:Connect(function()
		local c = Util.FromHex(hexBox.Text)
		if c and not self.Locked then
			h, s, v = c:ToHSV()
			render(true)
		else
			render(false)
		end
	end))

	function self:Open()
		if self.Locked or self.Opened then return end
		self.Opened = true
		body.Visible = true
		Util.Tween(body, 0.25, { Size = UDim2.new(1, 0, 0, panelH) })
	end
	function self:Close()
		if not self.Opened then return end
		self.Opened = false
		Util.Tween(body, 0.2, { Size = UDim2.new(1, 0, 0, 0) })
		task.delay(0.21, function() if not self.Opened then body.Visible = false end end)
	end
	-- Set(Color3 | "#hex" | { Color = ..., Transparency = ... }, silent); "#RRGGBBTT" carries the transparency too
	function self:Set(color, silent)
		local t
		if type(color) == "table" then
			color, t = color.Color, color.Transparency
		elseif type(color) == "string" then
			local hex = color:gsub("#", "")
			if #hex == 8 then
				t = (tonumber(hex:sub(7, 8), 16) or 0) / 255
				color = "#" .. hex:sub(1, 6)
			end
		end
		local c = Util.FromHex(color)
		if not c then return end
		h, s, v = c:ToHSV()
		if hasAlpha and tonumber(t) then alpha = math.clamp(tonumber(t), 0, 1) end
		render(not silent)
	end
	function self:SetTransparency(t, silent)
		if not hasAlpha then return end
		alpha = math.clamp(tonumber(t) or 0, 0, 1)
		render(not silent)
	end
	function self:GetTransparency() return self.Transparency end
	function self:Get() return self.Value end
	-- what configs keep: the colour, and how see-through it is when it has the slider
	function self:SaveValue()
		if hasAlpha then return { Color = self.Value, Transparency = self.Transparency } end
		return self.Value
	end
	function self:SetCallback(fn) self.Callback = fn end
	function self:OnLockChanged(locked) if locked then self:Close() end end

	self.Hit.Size = UDim2.new(1, 0, 0, 0)
	local function syncHit() self.Hit.Size = UDim2.new(1, 0, 0, self.Header.AbsoluteSize.Y + 26) end
	syncHit()
	table.insert(self.Connections, self.Header:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncHit))
	table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
		if self.Opened then self:Close() else self:Open() end
	end))

	self:_flag(opts)
	return self
end
end

__VMODULES["Elements/Container"] = function(require)
-- VeltroxUI / Elements / Container
-- Mixin that gives tabs, sections and groups every element constructor.
-- A container must provide: Holder (Frame), Window, Library.

local Locale = require("Core/Locale")
local Container = {}

local Button = require("Elements/Button")
local Toggle = require("Elements/Toggle")
local Slider = require("Elements/Slider")
local Dropdown = require("Elements/Dropdown")
local Input = require("Elements/Input")
local Keybind = require("Elements/Keybind")
local ColorPicker = require("Elements/ColorPicker")
local Paragraph = require("Elements/Paragraph")
local Layout = require("Elements/Section")
local Banner = require("Elements/Banner")
local MusicPlayer = require("Elements/MusicPlayer")
local Extra = require("Elements/Extra")
local Table = require("Elements/Table")
local Watch = require("Core/Watch")

local Methods = {}

local order = 0
local function track(container, el, opts)
	container.Children = container.Children or {}
	table.insert(container.Children, el)
	order = order + 1
	if el and el.Frame then el.Frame.LayoutOrder = order end
	if el and type(opts) == "table" and opts.Tooltip and el.SetTooltip then el:SetTooltip(opts.Tooltip) end
	if type(el) == "table" and container._builtin then Locale.Builtin(el) end
	if type(el) == "table" then
		-- sections, groups and the other layout pieces get ShowWhen too
		if el.ShowWhen == nil then
			el.ShowWhen = function(s, cond) return Watch.ShowWhen(container.Library, s, cond) end
		end
		if type(opts) == "table" and opts.ShowWhen ~= nil then Watch.ShowWhen(container.Library, el, opts.ShowWhen) end
	end
	return el
end

function Methods:Button(opts) return track(self, Button(self, opts), opts) end
function Methods:Toggle(opts) return track(self, Toggle(self, opts), opts) end
function Methods:Checkbox(opts)
	opts = opts or {}
	opts.Type = "Checkbox"
	return track(self, Toggle(self, opts), opts)
end
function Methods:Slider(opts) return track(self, Slider(self, opts), opts) end
function Methods:Dropdown(opts) return track(self, Dropdown(self, opts), opts) end
function Methods:Input(opts) return track(self, Input(self, opts), opts) end
function Methods:Keybind(opts) return track(self, Keybind(self, opts), opts) end
function Methods:Colorpicker(opts) return track(self, ColorPicker(self, opts), opts) end
Methods.ColorPicker = Methods.Colorpicker
function Methods:Paragraph(opts) return track(self, Paragraph(self, opts), opts) end
function Methods:Section(opts) return track(self, Layout.Section(self, opts), opts) end
function Methods:Group(opts) return track(self, Layout.Group(self, opts), opts) end
function Methods:Divider(opts) return track(self, Layout.Divider(self, opts), opts) end
function Methods:Space(opts) return track(self, Layout.Space(self, opts), opts) end
function Methods:Label(opts) return track(self, Layout.Label(self, opts), opts) end
function Methods:Banner(opts) return track(self, Banner.Banner(self, opts), opts) end
function Methods:StatGrid(opts) return track(self, Banner.StatGrid(self, opts), opts) end
function Methods:MusicPlayer(opts) return track(self, MusicPlayer(self, opts), opts) end
function Methods:Code(opts) return track(self, Extra.Code(self, opts), opts) end
function Methods:Image(opts) return track(self, Extra.Image(self, opts), opts) end
function Methods:Progress(opts) return track(self, Extra.Progress(self, opts), opts) end
function Methods:Discord(opts) return track(self, Extra.Discord(self, opts), opts) end
function Methods:Viewport(opts) return track(self, Extra.Viewport(self, opts), opts) end
function Methods:Video(opts) return track(self, Extra.Video(self, opts), opts) end
function Methods:Table(opts) return track(self, Table(self, opts), opts) end
function Methods:Tabbox(opts) return track(self, Layout.Tabbox(self, opts), opts) end
-- local left, right = Tab:Columns() / Tab:Columns(3) / Tab:Columns({ Count = 2, MinWidth = 260 })
function Methods:Columns(opts)
	local row = track(self, Layout.Columns(self, opts), type(opts) == "table" and opts or nil)
	return table.unpack(row.Columns)
end

Container.Methods = Methods

function Container.Extend(obj)
	for name, fn in pairs(Methods) do
		if obj[name] == nil then obj[name] = fn end
	end
	return obj
end

return Container
end

__VMODULES["Elements/Dropdown"] = function(require)
-- VeltroxUI / Elements / Dropdown
-- opts: Title, Desc, Icon, Values, Default (value or table), Multi, AllowNone, Search, Flag, Callback
-- Values may be strings or { Title = "...", Icon = "...", Image = "rbxthumb://...", Color = Color3 } tables
-- (Title is the value; Label, when given, is the text shown instead).
-- Values = "Players": the players in the server, kept up to date as they join and leave (you are left
-- out unless IncludeSelf = true). The value is the player's user name; :GetPlayer() gives the Player.
-- Values = "Teams": the teams, kept up to date; :GetTeam() gives the Team.
-- Someone who leaves (or a team removed) drops out of the selection and the Callback runs.

local Util = require("Core/Util")
local Sounds = require("Core/Sounds")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")
local Locale = require("Core/Locale")

local Players = game:GetService("Players")

local function titleOf(v)
	if type(v) == "table" then return tostring(v.Title or v.Name or v[1]) end
	return tostring(v)
end

return function(container, opts)
	opts = opts or {}
	local multi = opts.Multi == true
	local self = Base.new(container, {
		Title = opts.Title or "Dropdown",
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = opts.Width or 170,
		RightHeight = 30,
		Clickable = true,
	}, "Dropdown")
	self.Multi = multi
	local special = (opts.Values == "Players" or opts.Values == "Teams") and opts.Values or nil
	self.Special = special
	self.Values = type(opts.Values) == "table" and opts.Values or {}
	self.Callback = opts.Callback
	self.Opened = false

	if multi then
		self.Value = {}
		if type(opts.Default) == "table" then
			for _, v in ipairs(opts.Default) do table.insert(self.Value, titleOf(v)) end
		elseif opts.Default ~= nil then
			table.insert(self.Value, titleOf(opts.Default))
		end
	else
		if type(opts.Default) == "number" and self.Values[opts.Default] then
			self.Value = titleOf(self.Values[opts.Default])
		elseif opts.Default ~= nil then
			self.Value = titleOf(opts.Default)
		end
	end

	-- right pill
	local pill = Base.Pill(self.Right, { Color = "Content" })
	local selLabel = Util.Label({
		Text = "", TextSize = 13, Color = "Text",
		Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -34, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = pill,
	})
	local chevron = Icons.Create("chevron-down", {
		Size = 14, Color = "SubText", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Parent = pill,
	})

	-- options panel (inline expansion)
	local body = self:AddBody(0)
	body.ClipsDescendants = true
	body.Visible = false

	local panel = Util.New("Frame", {
		BackgroundTransparency = 0, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = body,
	})
	Util.Corner(10, panel)
	Util.Stroke(panel, "Stroke", 0.93)
	Util.Padding(panel, 6)
	Util.List(panel, 6)

	local searchBox
	local showSearch = opts.Search == true or (opts.Search ~= false and (#self.Values > 7
		or (special == "Players" and Players.MaxPlayers > 7)))
	if showSearch then
		local sb = Base.Pill(panel, { Color = "Element", Size = UDim2.new(1, 0, 0, 30), Stroke = false })
		Icons.Create("search", { Size = 14, Color = "Placeholder", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = sb })
		searchBox = Util.New("TextBox", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -40, 1, 0),
			Text = "", ClearTextOnFocus = false, FontFace = Util.Font(),
			TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
			ThemeTag = { TextColor3 = "Text", PlaceholderColor3 = "Placeholder" }, Parent = sb,
		})
		Locale.Bind(searchBox, "PlaceholderText", "Search...")
	end

	local list = Util.New("ScrollingFrame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y, LayoutOrder = 2,
		ThemeTag = { ScrollBarImageColor3 = "SubText" }, Parent = panel,
	})
	local listLayout = Util.List(list, 3)

	local optionRows = {}

	local function isSelected(name)
		if multi then
			for _, v in ipairs(self.Value) do if v == name then return true end end
			return false
		end
		return self.Value == name
	end

	-- the text a value shows: its Label (else the value) in the player's language; player and team
	-- lists show the plain name
	local function shownOf(name)
		if special then return name end
		local tr = Locale.For(self)
		for _, v in ipairs(self.Values) do
			if titleOf(v) == name then
				return tr(type(v) == "table" and v.Label and tostring(v.Label) or name)
			end
		end
		return tr(name)
	end

	local function displayText()
		if multi then
			if #self.Value == 0 then return Locale.T("None") end
			local shown = {}
			for i, v in ipairs(self.Value) do shown[i] = shownOf(v) end
			return table.concat(shown, ", ")
		end
		return self.Value ~= nil and shownOf(tostring(self.Value)) or Locale.T("Select...")
	end

	local function renderRows()
		for name, row in pairs(optionRows) do
			local on = isSelected(name)
			Util.Tween(row.Frame, 0.15, { BackgroundTransparency = on and 0 or 1 })
			row.Label.TextColor3 = on and Theme.Get("Text") or Theme.Get("SubText")
			row.Check.Visible = on
		end
		selLabel.Text = displayText()
		selLabel.TextColor3 = (multi and #self.Value == 0 or (not multi and self.Value == nil)) and Theme.Get("Placeholder") or Theme.Get("Text")
	end

	local function panelHeight()
		local rows = 0
		for _, row in pairs(optionRows) do if row.Frame.Visible then rows = rows + 1 end end
		local listH = math.min(rows, 6) * 33
		list.Size = UDim2.new(1, 0, 0, listH)
		return listH + 12 + (showSearch and 36 or 0)
	end

	local function fire()
		self:_changed()
		if multi then
			local copy = {}
			for i, v in ipairs(self.Value) do copy[i] = v end
			Util.SafeCall(self.Callback, copy)
		else
			Util.SafeCall(self.Callback, self.Value)
		end
	end

	local function choose(name)
		if self.Locked then return end
		if multi then
			local idx
			for i, v in ipairs(self.Value) do if v == name then idx = i end end
			if idx then table.remove(self.Value, idx) else table.insert(self.Value, name) end
		else
			if self.Value == name and opts.AllowNone then
				self.Value = nil
			else
				self.Value = name
			end
		end
		renderRows()
		fire()
		if not multi then self:Close() end
	end

	local function build()
		for _, row in pairs(optionRows) do row.Frame:Destroy() end
		optionRows = {}
		for i, v in ipairs(self.Values) do
			local name = titleOf(v)
			local frame = Util.New("TextButton", {
				Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, -4, 0, 30),
				LayoutOrder = i, ThemeTag = { BackgroundColor3 = "Element" }, Parent = list,
			})
			Util.Corner(8, frame)
			local x = 10
			local shown = type(v) == "table" and v.Label and tostring(v.Label) or name
			if not special then shown = Locale.For(self)(shown) end
			if type(v) == "table" and v.Image then
				local pic = Util.New("ImageLabel", {
					Image = tostring(v.Image), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0),
					Size = UDim2.fromOffset(22, 22), ThemeTag = { BackgroundColor3 = "Element" }, Parent = frame,
				})
				Util.Round(pic)
				x = 36
			elseif type(v) == "table" and typeof(v.Color) == "Color3" then
				local dot = Util.New("Frame", {
					BackgroundColor3 = v.Color, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0),
					Size = UDim2.fromOffset(10, 10), Parent = frame,
				})
				Util.Round(dot)
				x = 30
			elseif type(v) == "table" and v.Icon then
				Icons.Create(v.Icon, { Size = 15, Color = "Icon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = frame })
				x = 32
			end
			local label = Util.Label({
				Text = shown, TextSize = 14, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -(x + 30), 1, 0),
				TextTruncate = Enum.TextTruncate.AtEnd, Parent = frame,
			})
			local check = Icons.Create("check", { Size = 14, Color = "Accent", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Parent = frame })
			frame.MouseButton1Click:Connect(function()
				Sounds.PlayUI("Click")
				choose(name)
			end)
			frame.MouseEnter:Connect(function()
				if not isSelected(name) then Util.Tween(frame, 0.12, { BackgroundTransparency = 0.5 }) end
			end)
			frame.MouseLeave:Connect(function()
				Util.Tween(frame, 0.15, { BackgroundTransparency = isSelected(name) and 0 or 1 })
			end)
			optionRows[name] = { Frame = frame, Label = label, Check = check, Search = (shown .. " " .. name):lower() }
		end
		renderRows()
	end

	local function applySearch()
		local q = searchBox and searchBox.Text:lower() or ""
		for _, row in pairs(optionRows) do
			row.Frame.Visible = q == "" or row.Search:find(q, 1, true) ~= nil
		end
	end

	-- Players / Teams lists ------------------------------------------------------
	local function playerValues(leaving)
		local list = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= leaving and (opts.IncludeSelf or p ~= Players.LocalPlayer) then
				table.insert(list, {
					Title = p.Name,
					Label = p.DisplayName ~= p.Name and (p.DisplayName .. " (@" .. p.Name .. ")") or p.Name,
					Image = "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=48&h=48",
				})
			end
		end
		table.sort(list, function(a, b) return a.Label:lower() < b.Label:lower() end)
		return list
	end
	local function teamValues(leaving)
		local list = {}
		for _, t in ipairs(game:GetService("Teams"):GetTeams()) do
			if t ~= leaving then table.insert(list, { Title = t.Name, Color = t.TeamColor.Color }) end
		end
		table.sort(list, function(a, b) return a.Title:lower() < b.Title:lower() end)
		return list
	end
	local function syncSpecial(leaving)
		if self.Destroyed then return end
		local values = special == "Players" and playerValues(leaving) or teamValues(leaving)
		local present = {}
		for _, v in ipairs(values) do present[v.Title] = true end
		local dropped = false
		if multi then
			for i = #self.Value, 1, -1 do
				if not present[self.Value[i]] then table.remove(self.Value, i) dropped = true end
			end
		elseif self.Value ~= nil and not present[self.Value] then
			self.Value = nil
			dropped = true
		end
		self.Values = values
		build()
		applySearch()
		if self.Opened then body.Size = UDim2.new(1, 0, 0, panelHeight()) end
		if dropped then fire() end
	end
	if special == "Players" then
		self.Values = playerValues()
		table.insert(self.Connections, Players.PlayerAdded:Connect(function() syncSpecial() end))
		table.insert(self.Connections, Players.PlayerRemoving:Connect(function(p) syncSpecial(p) end))
	elseif special == "Teams" then
		local Teams = game:GetService("Teams")
		self.Values = teamValues()
		table.insert(self.Connections, Teams.ChildAdded:Connect(function(c) if c:IsA("Team") then syncSpecial() end end))
		table.insert(self.Connections, Teams.ChildRemoved:Connect(function(c) if c:IsA("Team") then syncSpecial(c) end end))
	end

	build()

	-- a new language: the rows and the pill show the new words
	function self:_localize()
		build()
		applySearch()
	end

	if searchBox then
		table.insert(self.Connections, searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			applySearch()
			if self.Opened then body.Size = UDim2.new(1, 0, 0, panelHeight()) end
		end))
	end

	function self:Open()
		if self.Locked or self.Opened then return end
		self.Opened = true
		body.Visible = true
		Util.Tween(body, 0.25, { Size = UDim2.new(1, 0, 0, panelHeight()) })
		Util.Tween(chevron, 0.25, { Rotation = 180 })
	end
	function self:Close()
		if not self.Opened then return end
		self.Opened = false
		Util.Tween(chevron, 0.25, { Rotation = 0 })
		local tw = Util.Tween(body, 0.2, { Size = UDim2.new(1, 0, 0, 0) })
		task.delay(0.21, function() if not self.Opened then body.Visible = false end end)
	end
	function self:Set(value, silent)
		if multi then
			self.Value = {}
			if type(value) == "table" then
				for _, v in ipairs(value) do table.insert(self.Value, titleOf(v)) end
			elseif value ~= nil then
				table.insert(self.Value, titleOf(value))
			end
		else
			self.Value = value ~= nil and titleOf(value) or nil
		end
		renderRows()
		if silent then self:_changed() else fire() end
	end
	self.Select = self.Set
	function self:Get()
		if multi then
			local copy = {}
			for i, v in ipairs(self.Value) do copy[i] = v end
			return copy
		end
		return self.Value
	end
	function self:Refresh(values, keepSelection)
		if special then syncSpecial() return end -- player and team lists refresh themselves
		self.Values = values or {}
		if not keepSelection then
			if multi then self.Value = {} else self.Value = nil end
		end
		build()
		applySearch()
		if self.Opened then body.Size = UDim2.new(1, 0, 0, panelHeight()) end
		self:_changed()
	end
	-- Values = "Players": the selected Player (a list of them for Multi), nil when gone
	function self:GetPlayer()
		if multi then
			local out = {}
			for _, name in ipairs(self.Value) do
				local p = Players:FindFirstChild(name)
				if p and p:IsA("Player") then table.insert(out, p) end
			end
			return out
		end
		local p = self.Value and Players:FindFirstChild(self.Value)
		return (p and p:IsA("Player")) and p or nil
	end
	-- Values = "Teams": the selected Team (a list of them for Multi)
	function self:GetTeam()
		local Teams = game:GetService("Teams")
		if multi then
			local out = {}
			for _, name in ipairs(self.Value) do
				local t = Teams:FindFirstChild(name)
				if t and t:IsA("Team") then table.insert(out, t) end
			end
			return out
		end
		local t = self.Value and Teams:FindFirstChild(self.Value)
		return (t and t:IsA("Team")) and t or nil
	end
	function self:SetCallback(fn) self.Callback = fn end
	function self:OnLockChanged(locked) if locked then self:Close() end end

	table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
		if self.Opened then self:Close() else self:Open() end
	end))
	self:OnTheme(function() renderRows() end)

	-- keep the hit area to the header so clicks on options aren't captured
	self.Hit.Size = UDim2.new(1, 0, 0, 0)
	local function syncHit()
		self.Hit.Size = UDim2.new(1, 0, 0, self.Header.AbsoluteSize.Y + 26)
	end
	syncHit()
	table.insert(self.Connections, self.Header:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncHit))

	self:_flag(opts)
	return self
end
end

__VMODULES["Elements/Extra"] = function(require)
-- VeltroxUI / Elements / Extra
-- Code block, Image, Progress bar, Discord invite card, 3D preview (Viewport) and Video.

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Assets = require("Core/Assets")
local Base = require("Elements/Base")

local HttpService = Util.Services.HttpService

local Extra = {}

local function copy(text)
	local fn = setclipboard or toclipboard or (syn and syn.write_clipboard)
	if type(fn) ~= "function" then return false end
	return pcall(fn, tostring(text))
end

local function escape(s)
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- Code ------------------------------------------------------------------------
local KEYWORDS = {}
for _, k in ipairs({ "and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in",
	"local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while", "continue", "export", "type" }) do
	KEYWORDS[k] = true
end
local BUILTINS = {}
for _, k in ipairs({ "game", "workspace", "script", "print", "warn", "error", "task", "math", "string", "table",
	"pairs", "ipairs", "require", "loadstring", "tostring", "tonumber", "typeof", "type", "Instance", "Vector3",
	"Vector2", "CFrame", "Color3", "UDim2", "Enum", "pcall", "select", "setmetatable", "getgenv", "self" }) do
	BUILTINS[k] = true
end

local function hex(c) return "#" .. c:ToHex() end

-- simple Luau highlighter -> RichText
local function highlight(code)
	local t = Theme.Current
	local cKeyword = hex(t.Accent)
	local cString, cNumber, cBuiltin = "#A6E3A1", "#FAB387", "#89B4FA"
	local cComment = hex(t.SubText)
	local out = {}
	local i, n = 1, #code
	local function push(text, color)
		text = escape(text)
		if color then
			table.insert(out, '<font color="' .. color .. '">' .. text .. "</font>")
		else
			table.insert(out, text)
		end
	end
	while i <= n do
		local c = code:sub(i, i)
		local two = code:sub(i, i + 1)
		if two == "--" then
			local long = code:match("^%-%-%[(=*)%[", i)
			local j
			if long then
				local _, e = code:find("]" .. long .. "]", i, true)
				j = e or n
			else
				j = (code:find("\n", i, true) or n + 1) - 1
			end
			push(code:sub(i, j), cComment)
			i = j + 1
		elseif c == '"' or c == "'" or c == "`" then
			local j = i + 1
			while j <= n do
				local d = code:sub(j, j)
				if d == "\\" then j = j + 2
				elseif d == c or d == "\n" then break
				else j = j + 1 end
			end
			push(code:sub(i, math.min(j, n)), cString)
			i = j + 1
		elseif code:match("^%[=*%[", i) then
			local eq = code:match("^%[(=*)%[", i)
			local _, e = code:find("]" .. eq .. "]", i, true)
			e = e or n
			push(code:sub(i, e), cString)
			i = e + 1
		elseif c:match("%d") then
			local num = code:match("^0[xX]%x+", i) or code:match("^%d[%d_]*%.?[%d_]*[eE]?[%+%-]?%d*", i)
			push(num, cNumber)
			i = i + #num
		elseif c:match("[%a_]") then
			local word = code:match("^[%w_]+", i)
			if KEYWORDS[word] then push(word, cKeyword)
			elseif BUILTINS[word] then push(word, cBuiltin)
			else push(word) end
			i = i + #word
		else
			local run = code:match("^[^%w_\"'`%-%[%d]+", i) or c
			push(run)
			i = i + #run
		end
	end
	return table.concat(out)
end

function Extra.Code(container, opts)
	opts = opts or {}
	local self = Base.new(container, {
		Title = opts.Title or "Code", Icon = opts.Icon or "code", RightWidth = 30, RightHeight = 30,
	}, "Code")
	self.Code = tostring(opts.Code or "")

	local copyBtn = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(30, 30),
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = self.Right,
	})
	Util.Corner(8, copyBtn)
	local copyIcon = Icons.Create("copy", { Size = 15, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = copyBtn })

	local body = self:AddBody()
	local box = Util.New("Frame", {
		Size = UDim2.new(1, 0, 0, 0), ThemeTag = { BackgroundColor3 = "Content" }, Parent = body,
	})
	Util.Corner(10, box)
	Util.Stroke(box, "Stroke", 0.93)
	local scroll = Util.New("ScrollingFrame", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.XY, ScrollBarThickness = 3, BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.XY, ThemeTag = { ScrollBarImageColor3 = "SubText" }, Parent = box,
	})
	Util.Padding(scroll, 10, 12, 10, 12)
	local label = Util.New("TextLabel", {
		BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(),
		FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json"), TextSize = 13, RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		ThemeTag = { TextColor3 = "Text" }, Parent = scroll,
	})
	local maxHeight = tonumber(opts.MaxHeight) or 260

	local function render()
		local ok, rich = pcall(highlight, self.Code)
		label.Text = ok and rich or escape(self.Code)
		local lines = select(2, self.Code:gsub("\n", "")) + 1
		box.Size = UDim2.new(1, 0, 0, math.min(lines * 16 + 22, maxHeight))
	end
	render()
	self:OnTheme(render)

	table.insert(self.Connections, copyBtn.MouseButton1Click:Connect(function()
		if self.Locked then return end
		local ok = copy(self.Code)
		Icons.SetColor(copyIcon, ok and "Success" or "Danger")
		if opts.Callback then Util.SafeCall(opts.Callback, self.Code) end
		task.delay(1.2, function() if copyIcon.Parent then Icons.SetColor(copyIcon, "SubText") end end)
	end))

	function self:SetCode(code)
		self.Code = tostring(code or "")
		render()
	end
	function self:Get() return self.Code end
	function self:Set(code) self:SetCode(code) end
	return self
end

-- Image -----------------------------------------------------------------------
-- opts: Image (any source, GIF included), Title, Desc, Height (default 180), ScaleType = "Crop"|"Fit"|"Stretch",
-- Radius, Callback (makes it clickable)
function Extra.Image(container, opts)
	opts = opts or {}
	local hasHeader = opts.Title ~= nil or opts.Desc ~= nil
	local self = Base.new(container, { Title = opts.Title or "", Desc = opts.Desc, Icon = opts.Icon }, "Image")
	if not hasHeader then self.Header.Visible = false end
	local body = self:AddBody(tonumber(opts.Height) or 180)
	local img = Util.New("ImageButton", {
		AutoButtonColor = false, BackgroundTransparency = 0, Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType[opts.ScaleType or "Crop"] or Enum.ScaleType.Crop,
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = body,
	})
	Util.Corner(tonumber(opts.Radius) or 10, img)
	self.ImageLabel = img
	if opts.Image then Assets.Apply(img, opts.Image) end
	if opts.Callback then
		table.insert(self.Connections, img.MouseButton1Click:Connect(function()
			if not self.Locked then Util.SafeCall(opts.Callback) end
		end))
	end
	function self:SetImage(src) Assets.Apply(img, src) end
	function self:SetHeight(h) body.Size = UDim2.new(1, 0, 0, tonumber(h) or 180) end
	function self.OnDestroy() Assets.Stop(img) end
	return self
end

-- Progress --------------------------------------------------------------------
-- opts: Title, Desc, Icon, Value, Min = 0, Max = 100, Suffix = "%", Color = "Accent", Decimals = 0
function Extra.Progress(container, opts)
	opts = opts or {}
	local self = Base.new(container, { Title = opts.Title or "Progress", Desc = opts.Desc, Icon = opts.Icon, RightWidth = 70 }, "Progress")
	self.Min = tonumber(opts.Min) or 0
	self.Max = tonumber(opts.Max) or 100
	self.Suffix = opts.Suffix == nil and "%" or tostring(opts.Suffix)
	self.Decimals = tonumber(opts.Decimals) or 0
	self.Color = opts.Color or "Accent"

	local valueLabel = Util.Label({
		Text = "", TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = "SubText",
		Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Right, Parent = self.Right,
	})
	local body = self:AddBody(8)
	local track = Util.New("Frame", { Size = UDim2.fromScale(1, 1), ThemeTag = { BackgroundColor3 = "Toggle" }, Parent = body })
	Util.Round(track)
	local fill = Util.New("Frame", { Size = UDim2.fromScale(0, 1), ThemeTag = { BackgroundColor3 = self.Color }, Parent = track })
	Util.Round(fill)
	Util.New("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }),
		Parent = fill,
	})

	function self:Set(v)
		v = math.clamp(tonumber(v) or self.Min, self.Min, self.Max)
		self.Value = v
		local range = self.Max - self.Min
		local pct = range > 0 and (v - self.Min) / range or 0
		Util.Tween(fill, 0.35, { Size = UDim2.fromScale(pct, 1) })
		local shown = self.Suffix == "%" and pct * 100 or v
		local mult = 10 ^ self.Decimals
		valueLabel.Text = tostring(math.floor(shown * mult + 0.5) / mult):gsub("%.0$", "") .. self.Suffix
	end
	function self:Get() return self.Value end
	function self:SetColor(key)
		self.Color = key
		Theme.Bind(fill, { BackgroundColor3 = key })
	end
	self:Set(opts.Value or opts.Default or self.Min)
	return self
end

-- Discord invite card -----------------------------------------------------------
-- opts: Invite = "code" | "https://discord.gg/code", Title (fallback name), Desc
local function inviteCode(s)
	s = tostring(s or "")
	return s:match("discord%.gg/([%w%-_]+)") or s:match("discord%.com/invite/([%w%-_]+)") or s:match("^([%w%-_]+)$")
end

local function fetchInvite(code)
	local req = (type(request) == "function" and request) or (type(http_request) == "function" and http_request)
		or (syn and syn.request) or (http and http.request)
	local url = "https://discord.com/api/v10/invites/" .. code .. "?with_counts=true"
	local body
	for attempt = 1, 3 do
		if req then
			local ok, res = pcall(req, { Url = url, Method = "GET" })
			if ok and type(res) == "table" then
				local status = tonumber(res.StatusCode) or 0
				if status == 404 then return nil end -- unknown or expired invite
				if status >= 200 and status < 300 then body = res.Body end
			end
		end
		if not body then
			local ok, b = pcall(function() return game:HttpGet(url) end)
			if ok and type(b) == "string" and b ~= "" then body = b end
		end
		if body then break end
		if attempt < 3 then task.wait(attempt * 0.6) end
	end
	if type(body) ~= "string" then return nil end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, body)
	if not ok or type(data) ~= "table" or type(data.guild) ~= "table" then return nil end
	return data
end

local function formatCount(n)
	n = tonumber(n) or 0
	if n >= 1e6 then return string.format("%.1fM", n / 1e6):gsub("%.0M", "M") end
	if n >= 1e4 then return string.format("%.1fK", n / 1e3):gsub("%.0K", "K") end
	return tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

function Extra.Discord(container, opts)
	opts = opts or {}
	local code = inviteCode(opts.Invite)
	local self = Base.new(container, { Title = opts.Title or "Discord", Desc = opts.Desc or Locale.T("Loading server..."), RightWidth = 84, RightHeight = 32, MinHeight = 48 }, "Discord")
	self.Invite = code

	-- server icon in front of the texts
	local iconHolder = Util.New("Frame", {
		Size = UDim2.fromOffset(48, 48), LayoutOrder = 0, BackgroundColor3 = Color3.fromRGB(88, 101, 242), Parent = self.Header,
	})
	Util.Corner(14, iconHolder)
	local fallback = Icons.Create("message-circle", { Size = 24, Color = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = iconHolder })
	local iconImg = Util.New("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, Parent = iconHolder })
	Util.Corner(14, iconImg)
	self.Texts.Size = UDim2.new(1, -(84 + 48 + 20), 0, 0)

	local join = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(88, 101, 242), Parent = self.Right,
	})
	Util.Corner(9, join)
	local joinLabel = Util.Label({
		Text = Locale.T("Join"), TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = Color3.new(1, 1, 1),
		Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = join,
	})
	table.insert(self.Connections, join.MouseEnter:Connect(function() Util.Tween(join, 0.15, { BackgroundColor3 = Color3.fromRGB(71, 82, 196) }) end))
	table.insert(self.Connections, join.MouseLeave:Connect(function() Util.Tween(join, 0.15, { BackgroundColor3 = Color3.fromRGB(88, 101, 242) }) end))
	table.insert(self.Connections, join.MouseButton1Click:Connect(function()
		if self.Locked or not code then return end
		local link = "https://discord.gg/" .. code
		local ok = copy(link)
		joinLabel.Text = Locale.T(ok and "Copied!" or "Failed")
		if self.Library then
			self.Library:Notify({
				Title = "Discord", Icon = "message-circle", Type = ok and "Success" or "Error",
				Content = ok and Locale.T("Invite copied: %s", link) or Locale.T("Could not copy, invite: %s", link),
			})
		end
		if opts.Callback then Util.SafeCall(opts.Callback, link) end
		task.delay(1.5, function() if joinLabel.Parent then joinLabel.Text = Locale.T("Join") end end)
	end))

	function self:Refresh()
		if not code then
			self:SetDesc("Invalid invite")
			return
		end
		task.spawn(function()
			local data = fetchInvite(code)
			if not self.Frame.Parent then return end
			if not data then
				self:SetDesc("discord.gg/" .. code)
				return
			end
			local g = data.guild
			self:SetTitle(opts.Title or g.name or "Discord")
			local online, total = data.approximate_presence_count, data.approximate_member_count
			if online and total then
				self:SetDesc('<font color="#43B581">●</font> ' .. Locale.T("%s online", formatCount(online)) .. '   <font color="#99AAB5">●</font> ' .. Locale.T("%s members", formatCount(total)))
			else
				self:SetDesc("discord.gg/" .. code)
			end
			if g.icon and g.id then
				local animated = tostring(g.icon):sub(1, 2) == "a_"
				local url = "https://cdn.discordapp.com/icons/" .. g.id .. "/" .. g.icon .. (animated and ".gif" or ".png") .. "?size=128"
				Assets.Apply(iconImg, url, "Image", function(ok)
					if ok and fallback.Parent then fallback.Visible = false end
				end)
			end
		end)
	end
	function self.OnDestroy() Assets.Stop(iconImg) end
	self:Refresh()
	return self
end

-- Viewport: a 3D preview ---------------------------------------------------------
-- opts: Title, Desc, Icon, Object (a Model, a part, or "Character" for the player's own avatar),
--       Height = 220, Interactive = true (drag to turn, wheel to zoom), AutoRotate = false | speed,
--       FieldOfView = 40, Distance, Clone = true (false shows the object itself, moving it)
local UIS = Util.Services.UserInputService
local RunService = Util.Services.RunService
local Players = Util.Services.Players

local function copyOf(obj)
	if obj == "Character" then
		local lp = Players.LocalPlayer
		obj = lp and lp.Character
	end
	if typeof(obj) ~= "Instance" then return nil end
	local was = obj.Archivable
	pcall(function() obj.Archivable = true end)
	local ok, copy = pcall(function() return obj:Clone() end)
	pcall(function() obj.Archivable = was end)
	if not ok or not copy then return nil end
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("ForceField") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	if copy:IsA("BasePart") then copy.Anchored = true end
	return copy
end

function Extra.Viewport(container, opts)
	opts = opts or {}
	local hasHeader = opts.Title ~= nil or opts.Desc ~= nil
	local self = Base.new(container, { Title = opts.Title or "", Desc = opts.Desc, Icon = opts.Icon }, "Viewport")
	if not hasHeader then self.Header.Visible = false end
	local body = self:AddBody(tonumber(opts.Height) or 220)
	local view = Util.New("ViewportFrame", {
		Name = "View", Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(195, 195, 205),
		LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.6, -1, -0.5),
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = body,
	})
	Util.Corner(10, view)
	local world = Instance.new("WorldModel")
	world.Parent = view
	local cam = Instance.new("Camera")
	cam.FieldOfView = math.clamp(tonumber(opts.FieldOfView) or 40, 1, 120)
	cam.Parent = view
	view.CurrentCamera = cam
	self.ViewportFrame, self.Camera = view, cam

	local yaw, pitch = math.rad(tonumber(opts.Yaw) or 25), math.rad(tonumber(opts.Pitch) or -12)
	local center, radius, dist = Vector3.zero, 4, tonumber(opts.Distance)
	local spin = opts.AutoRotate == true and 20 or tonumber(opts.AutoRotate) or 0
	local interactive = opts.Interactive ~= false
	local holder = nil

	local function place()
		cam.CFrame = CFrame.new(center) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, 0, dist or radius * 3)
	end

	-- fit the whole object in view
	function self:Focus()
		if holder then
			local ok, cf, size = pcall(holder.GetBoundingBox, holder)
			if ok then
				center = cf.Position
				radius = math.max(size.Magnitude / 2, 0.5)
			end
		end
		dist = radius / math.tan(math.rad(cam.FieldOfView / 2)) * 1.1
		place()
	end

	function self:SetObject(obj)
		if holder then holder:Destroy() holder = nil end
		self.Object = nil
		local shown = obj
		if opts.Clone ~= false or obj == "Character" then shown = copyOf(obj) end
		if typeof(shown) ~= "Instance" then return nil end
		holder = Instance.new("Model")
		holder.Name = "Preview"
		shown.Parent = holder
		holder.Parent = world
		self.Object = shown
		self:Focus()
		if tonumber(opts.Distance) then dist = tonumber(opts.Distance) place() end
		return shown
	end

	function self:Rotate(dyaw, dpitch)
		yaw = yaw + math.rad(tonumber(dyaw) or 0)
		pitch = math.clamp(pitch + math.rad(tonumber(dpitch) or 0), -1.4, 1.4)
		place()
	end
	function self:SetDistance(d) dist = math.max(tonumber(d) or dist, 0.1) place() end
	function self:GetDistance() return dist end
	function self:Zoom(factor) dist = math.clamp(dist * (tonumber(factor) or 1), radius * 0.4, radius * 12) place() end
	function self:SetFieldOfView(f) cam.FieldOfView = math.clamp(tonumber(f) or 40, 1, 120) place() end
	function self:SetAutoRotate(speed) spin = speed == true and 20 or tonumber(speed) or 0 end
	function self:SetInteractive(on) interactive = on and true or false end
	function self:SetHeight(h) body.Size = UDim2.new(1, 0, 0, tonumber(h) or 220) end
	function self:LookAt(pos) if typeof(pos) == "Vector3" then center = pos place() end end

	-- drag to turn it, mouse wheel to zoom
	local dragging, lastPos, thaw = false, nil, nil
	table.insert(self.Connections, view.InputBegan:Connect(function(input)
		if not interactive or self.Locked or not Util.IsClick(input) then return end
		dragging, lastPos = true, input.Position
		if input.UserInputType == Enum.UserInputType.Touch then thaw = Util.FreezeScroll(view) end
		local c
		c = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
				if thaw then thaw() thaw = nil end
				c:Disconnect()
			end
		end)
	end))
	table.insert(self.Connections, UIS.InputChanged:Connect(function(input)
		if not dragging or not Util.IsMove(input) then return end
		local d = input.Position - lastPos
		lastPos = input.Position
		yaw = yaw - d.X * 0.012
		pitch = math.clamp(pitch - d.Y * 0.01, -1.4, 1.4)
		place()
	end))
	table.insert(self.Connections, view.InputChanged:Connect(function(input)
		if interactive and not self.Locked and input.UserInputType == Enum.UserInputType.MouseWheel then
			self:Zoom(input.Position.Z > 0 and 0.88 or 1.14)
		end
	end))
	table.insert(self.Connections, RunService.Heartbeat:Connect(function(dt)
		if spin ~= 0 and not dragging and holder then
			yaw = yaw + math.rad(spin) * dt
			place()
		end
	end))
	table.insert(self.Connections, { Disconnect = function() if thaw then thaw() thaw = nil end end })

	if opts.Object then self:SetObject(opts.Object) else place() end
	return self
end

-- Video ---------------------------------------------------------------------------
-- opts: Title, Desc, Icon, Video ("rbxassetid://..." or an id), Height = 200, Looped = true,
--       Playing = true, Volume = 0.5, Controls = true (play / pause and sound buttons on it)
function Extra.Video(container, opts)
	opts = opts or {}
	local hasHeader = opts.Title ~= nil or opts.Desc ~= nil
	local self = Base.new(container, { Title = opts.Title or "", Desc = opts.Desc, Icon = opts.Icon }, "Video")
	if not hasHeader then self.Header.Visible = false end
	local body = self:AddBody(tonumber(opts.Height) or 200)
	local video = Util.New("VideoFrame", {
		Name = "Video", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
		Looped = opts.Looped ~= false, Volume = tonumber(opts.Volume) or 0.5, Parent = body,
	})
	Util.Corner(10, video)
	self.VideoFrame = video
	local volume = video.Volume

	local function source(src)
		if tonumber(src) then return "rbxassetid://" .. tostring(src) end
		return tostring(src or "")
	end

	local playIcon, soundIcon
	local render = function() end -- redraws the play and sound buttons (when there are any)
	if opts.Controls ~= false then
		local function control(icon, x)
			local b = Util.New("TextButton", {
				Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, x, 1, -10),
				Size = UDim2.fromOffset(32, 32), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45,
				ZIndex = 3, Parent = body,
			})
			Util.Round(b)
			local i = Icons.Create(icon, {
				Size = 15, Color = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 4, Parent = b,
			})
			return b, i
		end
		local playBtn, soundBtn
		playBtn, playIcon = control("pause", 10)
		soundBtn, soundIcon = control("volume-2", 48)
		local function swap(btn, old, name)
			local new = Icons.Create(name, {
				Size = 15, Color = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 4, Parent = btn,
			})
			old:Destroy()
			return new
		end
		render = function()
			playIcon = swap(playBtn, playIcon, video.Playing and "pause" or "play")
			soundIcon = swap(soundBtn, soundIcon, video.Volume > 0 and "volume-2" or "volume-x")
		end
		table.insert(self.Connections, playBtn.MouseButton1Click:Connect(function()
			if self.Locked then return end
			if video.Playing then self:Pause() else self:Play() end
		end))
		table.insert(self.Connections, soundBtn.MouseButton1Click:Connect(function()
			if self.Locked then return end
			if video.Volume > 0 then video.Volume = 0 else video.Volume = volume > 0 and volume or 0.5 end
			render()
		end))
		table.insert(self.Connections, video:GetPropertyChangedSignal("Playing"):Connect(function() render() end))
	end

	function self:Play() video:Play() render() end
	function self:Pause() video:Pause() render() end
	function self:IsPlaying() return video.Playing end
	function self:SetVideo(src)
		video.Video = source(src)
		if opts.Playing ~= false then video:Play() end
		render()
	end
	function self:SetLooped(v) video.Looped = v and true or false end
	function self:SetVolume(v)
		volume = math.clamp(tonumber(v) or 0.5, 0, 10)
		video.Volume = volume
		render()
	end
	function self:SetHeight(h) body.Size = UDim2.new(1, 0, 0, tonumber(h) or 200) end
	function self.OnDestroy() pcall(function() video:Pause() end) end

	if opts.Video then self:SetVideo(opts.Video) else render() end
	return self
end

return Extra
end

__VMODULES["Elements/Input"] = function(require)
-- VeltroxUI / Elements / Input
-- opts: Title, Desc, Icon, Placeholder, Default, Numeric, MultiLine, Live, ClearOnFocus, MaxLength, Flag, Callback

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")

return function(container, opts)
	opts = opts or {}
	local multiLine = opts.MultiLine == true or opts.Type == "Textarea"
	local self = Base.new(container, {
		Title = opts.Title or "Input",
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = multiLine and 0 or (opts.Width or 170),
		RightHeight = 30,
	}, "Input")
	self.Value = tostring(opts.Default or opts.Value or "")
	self.Callback = opts.Callback

	local holder
	if multiLine then
		holder = Base.Pill(self:AddBody(), { Color = "Content", Size = UDim2.new(1, 0, 0, 0) })
		holder.AutomaticSize = Enum.AutomaticSize.Y
		Util.New("UISizeConstraint", { MinSize = Vector2.new(0, 70), Parent = holder })
	else
		holder = Base.Pill(self.Right, { Color = "Content" })
	end
	local stroke = holder:FindFirstChildOfClass("UIStroke")

	local leftPad = 10
	if opts.InputIcon then
		Icons.Create(opts.InputIcon, { Size = 14, Color = "Placeholder", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = holder })
		leftPad = 30
	end

	local box = Util.New("TextBox", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(leftPad, multiLine and 8 or 0),
		Size = multiLine and UDim2.new(1, -leftPad - 10, 0, 0) or UDim2.new(1, -leftPad - 10, 1, 0),
		AutomaticSize = multiLine and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
		Text = self.Value,
		PlaceholderText = opts.Placeholder or Locale.T("Type here..."),
		ClearTextOnFocus = opts.ClearOnFocus == true,
		MultiLine = multiLine,
		TextWrapped = multiLine,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = multiLine and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
		ClipsDescendants = true,
		FontFace = Util.Font(),
		TextSize = 13,
		ThemeTag = { TextColor3 = "Text", PlaceholderColor3 = "Placeholder" },
		Parent = holder,
	})
	if multiLine then Util.Padding(holder, 0, 0, 8, 0) end
	self.TextBox = box

	local function sanitize(text)
		if opts.Numeric then text = text:gsub("[^%d%.%-]", "") end
		if opts.MaxLength and #text > opts.MaxLength then text = text:sub(1, opts.MaxLength) end
		return text
	end

	table.insert(self.Connections, box:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = sanitize(box.Text)
		if clean ~= box.Text then box.Text = clean return end
		if opts.Live and not self.Locked then
			self.Value = clean
			self:_changed()
			Util.SafeCall(self.Callback, clean)
		end
	end))
	table.insert(self.Connections, box.Focused:Connect(function()
		if stroke then
			Util.Tween(stroke, 0.15, { Transparency = 0.4 })
			stroke.Color = require("Core/Theme").Get("Accent")
		end
	end))
	table.insert(self.Connections, box.FocusLost:Connect(function(enter)
		if stroke then
			Util.Tween(stroke, 0.2, { Transparency = 0.92 })
			stroke.Color = require("Core/Theme").Get("Stroke")
		end
		if self.Locked then box.Text = self.Value return end
		if not opts.Live then
			self.Value = box.Text
			self:_changed()
			Util.SafeCall(self.Callback, self.Value, enter)
		end
	end))

	function self:Set(value, silent)
		self.Value = sanitize(tostring(value or ""))
		box.Text = self.Value
		self:_changed()
		if not silent and not opts.Live then Util.SafeCall(self.Callback, self.Value) end
	end
	function self:Get() return self.Value end
	function self:SetPlaceholder(t) box.PlaceholderText = tostring(t) end
	function self:SetCallback(fn) self.Callback = fn end
	function self:OnLockChanged(locked)
		box.TextEditable = not locked
		if locked then box:ReleaseFocus() end
	end

	self:_flag(opts)
	return self
end
end

__VMODULES["Elements/Keybind"] = function(require)
-- VeltroxUI / Elements / Keybind
-- opts: Title, Desc, Icon, Default ("Q" | Enum.KeyCode.Q), Flag, Callback(keyName) on press,
--       ChangedCallback(keyName) on rebind, Mode ("Press" | "Toggle" | "Hold"),
--       KeyList (false: leave it out of the keybind list)

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Base = require("Elements/Base")
local Watch = require("Core/Watch")

local UIS = game:GetService("UserInputService")

local MouseNames = {
	[Enum.UserInputType.MouseButton1] = "MB1",
	[Enum.UserInputType.MouseButton2] = "MB2",
	[Enum.UserInputType.MouseButton3] = "MB3",
}

local function keyName(k)
	if typeof(k) == "EnumItem" then return k.Name end
	if type(k) == "string" and k ~= "" then return k end
	return nil
end

return function(container, opts)
	opts = opts or {}
	local self = Base.new(container, {
		Title = opts.Title or "Keybind",
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = 90,
		RightHeight = 28,
		Clickable = true,
	}, "Keybind")
	self.Value = keyName(opts.Default or opts.Value)
	self.Callback = opts.Callback
	self.ChangedCallback = opts.ChangedCallback
	self.Mode = opts.Mode or "Press"
	self.Listening = false
	self.Active = false

	local pill = Base.Pill(self.Right, {
		Color = "Content", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(0, 0, 1, 0),
	})
	pill.AutomaticSize = Enum.AutomaticSize.X
	local label = Util.Label({
		Text = "", TextSize = 13, Weight = Enum.FontWeight.SemiBold, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 20, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, Parent = pill,
	})
	Util.Padding(pill, 0, 12, 0, 12)

	local function render()
		if self.Listening then
			label.Text = "..."
			label.TextColor3 = Theme.Get("Accent")
		else
			label.Text = self.Value and Util.ShortKey(self.Value) or Locale.T("None")
			label.TextColor3 = self.Value and Theme.Get("Text") or Theme.Get("Placeholder")
		end
	end
	render()
	self:OnTheme(render)

	function self:Set(value, silent)
		self.Value = keyName(value)
		render()
		self:_changed()
		if not silent then Util.SafeCall(self.ChangedCallback, self.Value) end
	end
	function self:Get() return self.Value end
	function self:SetCallback(fn) self.Callback = fn end

	table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
		if self.Locked or self.Listening then return end
		self.Listening = true
		render()
	end))

	local function matches(input)
		if not self.Value then return false end
		if input.UserInputType == Enum.UserInputType.Keyboard then return input.KeyCode.Name == self.Value end
		return MouseNames[input.UserInputType] == self.Value
	end

	table.insert(self.Connections, UIS.InputBegan:Connect(function(input, processed)
		if self.Listening then
			local name
			if input.UserInputType == Enum.UserInputType.Keyboard then
				if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace then
					name = nil
				else
					name = input.KeyCode.Name
				end
			elseif MouseNames[input.UserInputType] and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				name = MouseNames[input.UserInputType]
			else
				return
			end
			self.Listening = false
			self:Set(name)
			return
		end
		if self.Locked or UIS:GetFocusedTextBox() then return end
		if matches(input) then
			if self.Mode == "Toggle" then
				self.Active = not self.Active
				self:_changed()
				Util.SafeCall(self.Callback, self.Active)
			elseif self.Mode == "Hold" then
				self.Active = true
				self:_changed()
				Util.SafeCall(self.Callback, true)
			else
				Util.SafeCall(self.Callback, self.Value)
			end
		end
	end))
	table.insert(self.Connections, UIS.InputEnded:Connect(function(input)
		if self.Mode == "Hold" and self.Active and matches(input) then
			self.Active = false
			self:_changed()
			Util.SafeCall(self.Callback, false)
		end
	end))

	-- the keybind list
	function self:_keyInfo()
		if not self.Value then return nil end
		local on = nil
		if self.Mode == "Toggle" or self.Mode == "Hold" then on = self.Active end
		return { Key = self.Value, Title = self.Title, On = on, Mode = self.Mode }
	end
	if opts.KeyList ~= false then
		Watch.AddKeyed(self.Library, self)
		self.OnDestroy = function() Watch.RemoveKeyed(self.Library, self) end
	end

	self:_flag(opts)
	return self
end
end

__VMODULES["Elements/MusicPlayer"] = function(require)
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
end

__VMODULES["Elements/Paragraph"] = function(require)
-- VeltroxUI / Elements / Paragraph
-- opts: Title, Desc, Icon, Image, ImageSize, Color ("Accent" | "Success" | "Danger" | ... theme key), Buttons = { {Title, Icon, Callback} }

local Util = require("Core/Util")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")

return function(container, opts)
	opts = opts or {}
	local tinted = opts.Color ~= nil
	local self = Base.new(container, {
		Title = opts.Title or "Paragraph",
		Desc = opts.Desc or opts.Content,
		Icon = opts.Icon,
		IconSize = 20,
		IconColorKey = tinted and opts.Color or "Icon",
	}, "Paragraph")

	if tinted then
		self.Frame.BackgroundTransparency = 0.85
		require("Core/Theme").Bind(self.Frame, { BackgroundColor3 = opts.Color })
		self.BackgroundKey = opts.Color
		Util.Stroke(self.Frame, opts.Color, 0.6)
	end

	if opts.Image then
		local size = opts.ImageSize or 44
		local img = Util.New("ImageLabel", {
			BackgroundTransparency = 1, Image = (Icons.Get(opts.Image) or {}).Image or "",
			Size = UDim2.fromOffset(size, size), LayoutOrder = -1, ScaleType = Enum.ScaleType.Crop, Parent = self.Header,
		})
		Util.Corner(10, img)
		self.Texts.Size = UDim2.new(1, -(size + 10 + (opts.Icon and 28 or 0)), 0, 0)
	end

	if type(opts.Buttons) == "table" and #opts.Buttons > 0 then
		local row = self:AddBody()
		Util.List(row, 8, Enum.FillDirection.Horizontal)
		local n = #opts.Buttons
		for i, b in ipairs(opts.Buttons) do
			local btn = Util.New("TextButton", {
				Text = "", AutoButtonColor = false, Size = UDim2.new(1 / n, -(8 * (n - 1)) / n, 0, 34),
				LayoutOrder = i, ThemeTag = { BackgroundColor3 = b.Variant == "Primary" and "Accent" or "Content" }, Parent = row,
			})
			Util.Corner(10, btn)
			local inner = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = btn })
			Util.List(inner, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
			local textKey = b.Variant == "Primary" and "AccentText" or "Text"
			if b.Icon then Icons.Create(b.Icon, { Size = 15, Color = textKey, Parent = inner }) end
			Util.Label({
				Text = tostring(b.Title or "Button"), TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = textKey,
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = inner,
			})
			btn.MouseButton1Click:Connect(function()
				if not self.Locked then Util.SafeCall(b.Callback) end
			end)
		end
	end

	function self:SetContent(text) self:SetDesc(text) end
	return self
end
end

__VMODULES["Elements/Section"] = function(require)
-- VeltroxUI / Elements / Section, Group, Divider, Space, Tabbox, Columns
-- A Section is a collapsible container that accepts every element method.

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Icons = require("Core/Icons")
local Theme = require("Core/Theme")
local Sounds = require("Core/Sounds")

local Layout = {}

function Layout.Section(container, opts)
	opts = opts or {}
	local Container = require("Elements/Container")
	local boxed = opts.Box ~= false
	local section = {
		Type = "Section",
		Title = opts.Title or "Section",
		Window = container.Window,
		Library = container.Library,
		Parent = container,
		Opened = opts.Opened ~= false,
		Elements = {},
	}

	local frame = Util.New("Frame", {
		Name = "Section",
		BackgroundTransparency = boxed and 0 or 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ThemeTag = { BackgroundColor3 = "Section" },
		Parent = container.Holder,
	})
	Util.Corner(16, frame)
	if boxed then
		Util.Stroke(frame, "Stroke", 0.95)
		Util.Padding(frame, 12, 10, 10, 10)
	end
	Util.List(frame, 10)
	section.Frame = frame

	local header = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = frame,
	})
	Util.Padding(header, 0, 6, 0, 6)
	local x = 0
	if opts.Icon then
		Icons.Create(opts.Icon, { Size = 18, Color = "Accent", AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(0, 1), Parent = header })
		x = 26
	end
	local texts = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -(x + 26), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = header,
	})
	Util.List(texts, 2)
	section.TitleLabel = Util.Label({
		Text = Locale.U(section.Title), TextSize = opts.TextSize or 17, Weight = Enum.FontWeight.SemiBold,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Parent = texts,
	})
	if opts.Desc then
		Util.Label({
			Text = tostring(opts.Desc), TextSize = 13, Color = "SubText", Weight = Enum.FontWeight.Regular,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 2, Parent = texts,
		})
	end
	local chevron
	if opts.Collapsible ~= false then
		chevron = Icons.Create("chevron-down", {
			Size = 16, Color = "SubText", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2),
			Parent = header,
		})
		chevron.Rotation = section.Opened and 180 or 0
	end

	local holder = Util.New("Frame", {
		Name = "Holder", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Visible = section.Opened, Parent = frame,
	})
	Util.List(holder, 8)
	section.Holder = holder

	Container.Extend(section)

	function section:Open()
		self.Opened = true
		holder.Visible = true
		if chevron then Util.Tween(chevron, 0.25, { Rotation = 180 }) end
	end
	function section:Close()
		self.Opened = false
		holder.Visible = false
		if chevron then Util.Tween(chevron, 0.25, { Rotation = 0 }) end
	end
	section.Reveal = section.Open -- search opens it to show what it found
	function section:SetTitle(t)
		self.Title = t
		self.TitleLabel.Text = Locale.For(self)(t)
	end
	Locale.Track(section)
	function section:SetVisible(v) frame.Visible = v and true or false end
	function section:Destroy() frame:Destroy() end
	-- search: forward registrations to the owning tab
	function section:RegisterElement(el)
		table.insert(self.Elements, el)
		if container.RegisterElement then container:RegisterElement(el) end
	end
	function section:UnregisterElement(el)
		if container.UnregisterElement then container:UnregisterElement(el) end
	end

	if chevron then
		header.MouseButton1Click:Connect(function()
			if section.Opened then section:Close() else section:Open() end
		end)
	end
	return section
end

-- Horizontal row; elements inside share the width equally.
function Layout.Group(container, opts)
	opts = opts or {}
	local Container = require("Elements/Container")
	local gap = opts.Gap or 8
	local group = {
		Type = "Group", Window = container.Window, Library = container.Library, Parent = container,
	}
	local frame = Util.New("Frame", {
		Name = "Group", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = container.Holder,
	})
	Util.List(frame, gap, Enum.FillDirection.Horizontal)
	group.Frame = frame
	group.Holder = frame

	-- the visible children share the row (a hidden one, e.g. by ShowWhen, leaves no gap)
	local function relayout()
		local items = {}
		for _, c in ipairs(frame:GetChildren()) do
			if c:IsA("GuiObject") and c.Visible then table.insert(items, c) end
		end
		local n = #items
		for _, c in ipairs(items) do
			c.Size = UDim2.new(1 / n, -gap * (n - 1) / n, c.Size.Y.Scale, c.Size.Y.Offset)
		end
	end
	frame.ChildAdded:Connect(function(c)
		if c:IsA("GuiObject") then c:GetPropertyChangedSignal("Visible"):Connect(relayout) end
		task.defer(relayout)
	end)
	frame.ChildRemoved:Connect(function() task.defer(relayout) end)

	Container.Extend(group)
	function group:RegisterElement(el) if container.RegisterElement then container:RegisterElement(el) end end
	function group:UnregisterElement(el) if container.UnregisterElement then container:UnregisterElement(el) end end
	function group:Destroy() frame:Destroy() end
	return group
end

function Layout.Divider(container)
	local d = Util.New("Frame", {
		Name = "Divider", BorderSizePixel = 0, BackgroundTransparency = 0.92, Size = UDim2.new(1, 0, 0, 1),
		ThemeTag = { BackgroundColor3 = "Stroke" }, Parent = container.Holder,
	})
	return { Frame = d, Destroy = function() d:Destroy() end }
end

function Layout.Space(container, opts)
	local size = type(opts) == "table" and (opts.Size or 8) or tonumber(opts) or 8
	local s = Util.New("Frame", {
		Name = "Space", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, size), Parent = container.Holder,
	})
	return { Frame = s, Destroy = function() s:Destroy() end }
end

-- Plain heading label (non-collapsible title text between elements)
function Layout.Label(container, opts)
	opts = type(opts) == "table" and opts or { Title = tostring(opts) }
	local l = Util.Label({
		Text = tostring(opts.Title or ""), TextSize = opts.TextSize or 16, Weight = Enum.FontWeight.SemiBold,
		Color = opts.Color or "Text", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true, Parent = container.Holder,
	})
	Util.Padding(l, 6, 4, 2, 4)
	return {
		Frame = l,
		Set = function(_, t) l.Text = tostring(t) end,
		Destroy = function() l:Destroy() end,
	}
end

-- Tabbox: a card with its own small tabs. box:Tab({ Title, Icon }) gives a container for elements.
-- opts: Title (above the tabs, optional), Box = true
function Layout.Tabbox(container, opts)
	opts = opts or {}
	local Container = require("Elements/Container")
	local box = {
		Type = "Tabbox", Window = container.Window, Library = container.Library, Parent = container, Tabs = {},
	}
	local boxed = opts.Box ~= false
	local frame = Util.New("Frame", {
		Name = "Tabbox", BackgroundTransparency = boxed and 0 or 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, ThemeTag = { BackgroundColor3 = "Section" }, Parent = container.Holder,
	})
	Util.Corner(16, frame)
	if boxed then
		Util.Stroke(frame, "Stroke", 0.95)
		Util.Padding(frame, 10, 10, 10, 10)
	end
	Util.List(frame, 10)
	box.Frame = frame
	if opts.Title then
		box.TitleLabel = Util.Label({
			Text = Locale.U(tostring(opts.Title)), TextSize = 16, Weight = Enum.FontWeight.SemiBold,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Parent = frame,
		})
		Util.Padding(box.TitleLabel, 2, 6, 0, 6)
		box.Title = opts.Title
	end

	-- the tab row: a segmented bar, every tab the same width
	local bar = Util.New("Frame", {
		Name = "Bar", Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 1, ThemeTag = { BackgroundColor3 = "Content" }, Parent = frame,
	})
	Util.Corner(11, bar)
	Util.Padding(bar, 3, 3, 3, 3)
	Util.List(bar, 3, Enum.FillDirection.Horizontal)
	local pages = Util.New("Frame", {
		Name = "Pages", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2, Parent = frame,
	})

	local function relayout()
		local n = #box.Tabs
		for _, t in ipairs(box.Tabs) do t.TabButton.Size = UDim2.new(1 / n, -3 * (n - 1) / n, 1, 0) end
	end

	function box:Select(sub)
		if type(sub) == "number" then sub = self.Tabs[sub] end
		if not sub then return end
		self.Current = sub
		for _, t in ipairs(self.Tabs) do
			local on = t == sub
			t.Holder.Visible = on
			Util.Tween(t.TabButton, 0.18, { BackgroundTransparency = on and 0 or 1 })
			t.TitleLabel.TextColor3 = Theme.Get(on and "Text" or "SubText")
			if t.IconInstance then Icons.SetColor(t.IconInstance, on and "Accent" or "SubText") end
		end
	end

	function box:Tab(o)
		o = type(o) == "table" and o or { Title = tostring(o) }
		local sub = {
			Type = "SubTab", Title = tostring(o.Title or "Tab"), Window = self.Window, Library = self.Library,
			Parent = self, OwnerFrame = frame,
		}
		local btn = Util.New("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundTransparency = 1, LayoutOrder = #self.Tabs + 1,
			ThemeTag = { BackgroundColor3 = "Element" }, Parent = bar,
		})
		Util.Corner(9, btn)
		local row = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = btn })
		Util.List(row, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		if o.Icon then sub.IconInstance = Icons.Create(o.Icon, { Size = 15, Color = "SubText", Parent = row }) end
		sub.TitleLabel = Util.Label({
			Text = Locale.U(sub.Title), TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = "SubText",
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2,
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
		})
		sub.TabButton = btn -- (not .Button: that is the element method)
		local page = Util.New("Frame", {
			Name = sub.Title, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Visible = false, Parent = pages,
		})
		Util.List(page, 8)
		sub.Holder = page
		Container.Extend(sub)
		Locale.Track(sub)
		function sub:Select() box:Select(self) end
		sub.Reveal = sub.Select
		function sub:SetTitle(t)
			self.Title = t
			self.TitleLabel.Text = Locale.For(self)(t)
		end
		function sub:RegisterElement(el) if container.RegisterElement then container:RegisterElement(el) end end
		function sub:UnregisterElement(el) if container.UnregisterElement then container:UnregisterElement(el) end end
		btn.MouseEnter:Connect(function() if box.Current ~= sub then Util.Tween(btn, 0.12, { BackgroundTransparency = 0.6 }) end end)
		btn.MouseLeave:Connect(function() if box.Current ~= sub then Util.Tween(btn, 0.15, { BackgroundTransparency = 1 }) end end)
		btn.MouseButton1Click:Connect(function()
			if box.Current ~= sub then Sounds.PlayUI("Tab") end
			box:Select(sub)
		end)
		table.insert(self.Tabs, sub)
		relayout()
		if not self.Current then self:Select(sub) else self:Select(self.Current) end
		return sub
	end

	local themeConn = Theme.OnChanged(function() if box.Current then box:Select(box.Current) end end)
	function box:SetVisible(v) frame.Visible = v and true or false end
	function box:Destroy()
		themeConn.Disconnect()
		frame:Destroy()
	end
	for _, t in ipairs(opts.Tabs or {}) do box:Tab(t) end
	return box
end

-- Columns: elements side by side. local left, right = Tab:Columns() (or Columns(3)).
-- When the page is too narrow for them (a phone), they stack.
-- opts: Count = 2, Gap = 8, MinWidth = 200 (narrower columns stack)
function Layout.Columns(container, opts)
	if type(opts) ~= "table" then opts = { Count = opts } end
	local Container = require("Elements/Container")
	local n = math.clamp(math.floor(tonumber(opts.Count) or 2), 2, 4)
	local gap = tonumber(opts.Gap) or 8
	local minW = tonumber(opts.MinWidth) or 200
	local row = {
		Type = "Columns", Window = container.Window, Library = container.Library, Parent = container, Columns = {},
	}
	local frame = Util.New("Frame", {
		Name = "Columns", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Parent = container.Holder,
	})
	local layout = Util.List(frame, gap, Enum.FillDirection.Horizontal)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	row.Frame = frame
	for i = 1, n do
		local holder = Util.New("Frame", {
			Name = "Column" .. i, BackgroundTransparency = 1, Size = UDim2.new(1 / n, -gap * (n - 1) / n, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = i, Parent = frame,
		})
		Util.List(holder, 8)
		local col = { Type = "Column", Window = row.Window, Library = row.Library, Parent = row, Holder = holder, Index = i }
		Container.Extend(col)
		function col:RegisterElement(el) if container.RegisterElement then container:RegisterElement(el) end end
		function col:UnregisterElement(el) if container.UnregisterElement then container:UnregisterElement(el) end end
		row.Columns[i] = col
	end
	local stacked = nil
	local function relayout()
		local w = frame.AbsoluteSize.X
		if w <= 0 then return end
		local scale = 1
		local s = frame:FindFirstAncestorWhichIsA("GuiObject")
		while s do
			local ui = s:FindFirstChildOfClass("UIScale")
			if ui then scale = scale * ui.Scale end
			s = s.Parent and s.Parent:IsA("GuiObject") and s.Parent or nil
		end
		local narrow = (w / scale) < n * minW + gap * (n - 1)
		if narrow == stacked then return end
		stacked = narrow
		layout.FillDirection = narrow and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
		for _, col in ipairs(row.Columns) do
			col.Holder.Size = narrow and UDim2.new(1, 0, 0, 0) or UDim2.new(1 / n, -gap * (n - 1) / n, 0, 0)
		end
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	task.defer(relayout)
	function row:SetVisible(v) frame.Visible = v and true or false end
	function row:Destroy() frame:Destroy() end
	return row
end

return Layout
end

__VMODULES["Elements/Slider"] = function(require)
-- VeltroxUI / Elements / Slider
-- opts: Title, Desc, Icon, Min, Max, Default, Step, Suffix, Flag, Callback
--       (WindUI-style opts.Value = { Min, Max, Default } also accepted)

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Base = require("Elements/Base")

return function(container, opts)
	opts = opts or {}
	local v = type(opts.Value) == "table" and opts.Value or {}
	local min = tonumber(opts.Min or v.Min) or 0
	local max = tonumber(opts.Max or v.Max) or 100
	local step = tonumber(opts.Step) or 1
	local suffix = opts.Suffix or ""

	local self = Base.new(container, {
		Title = opts.Title or "Slider",
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = 64,
		RightHeight = 26,
	}, "Slider")
	self.Min, self.Max, self.Step = min, max, step
	self.Callback = opts.Callback

	local function round(x)
		local r = math.floor((x - min) / step + 0.5) * step + min
		r = math.clamp(r, min, max)
		local decimals = tostring(step):match("%.(%d+)")
		if decimals then
			local m = 10 ^ #decimals
			r = math.floor(r * m + 0.5) / m
		end
		return r
	end
	self.Value = round(tonumber(opts.Default or v.Default) or min)

	local box = Base.Pill(self.Right, { Color = "Content" })
	local valueBox = Util.New("TextBox", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ClearTextOnFocus = false,
		FontFace = Util.Font(Enum.FontWeight.SemiBold),
		TextSize = 13,
		ThemeTag = { TextColor3 = "Text" },
		Parent = box,
	})

	local body = self:AddBody(18)
	local hit = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1), Parent = body,
	})
	local track = Util.New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 6), ThemeTag = { BackgroundColor3 = "Toggle" }, Parent = hit,
	})
	Util.Round(track)
	local fill = Util.New("Frame", {
		Size = UDim2.fromScale(0, 1), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = track,
	})
	Util.Round(fill)
	local knob = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(16, 16), ThemeTag = { BackgroundColor3 = "Knob" }, ZIndex = 2, Parent = track,
	})
	Util.Round(knob)
	local knobScale = Util.New("UIScale", { Parent = knob })

	local function fmt(x)
		return tostring(x) .. suffix
	end

	local function render(instant)
		local alpha = (max == min) and 0 or (self.Value - min) / (max - min)
		local t = instant and 0 or 0.12
		Util.Tween(fill, t, { Size = UDim2.fromScale(alpha, 1) }, Enum.EasingStyle.Quad)
		Util.Tween(knob, t, { Position = UDim2.new(alpha, 0, 0.5, 0) }, Enum.EasingStyle.Quad)
		valueBox.Text = fmt(self.Value)
	end
	render(true)

	function self:Set(value, silent)
		value = round(tonumber(value) or self.Value)
		local changed = value ~= self.Value
		self.Value = value
		render(false)
		if changed then self:_changed() end
		if changed and not silent then Util.SafeCall(self.Callback, value) end
	end
	function self:Get() return self.Value end
	function self:SetMin(x) min = x self.Min = x self:Set(self.Value, true) end
	function self:SetMax(x) max = x self.Max = x self:Set(self.Value, true) end
	function self:SetCallback(fn) self.Callback = fn end

	local dragConns = Util.MakeSlider(hit, function(alpha)
		if self.Locked then return end
		Util.Tween(knobScale, 0.12, { Scale = 1.2 })
		self:Set(min + (max - min) * alpha)
	end, function()
		Util.Tween(knobScale, 0.15, { Scale = 1 })
	end)
	for _, c in ipairs(dragConns) do table.insert(self.Connections, c) end

	table.insert(self.Connections, valueBox.FocusLost:Connect(function()
		if self.Locked then valueBox.Text = fmt(self.Value) return end
		local n = tonumber((valueBox.Text:gsub("[^%d%.%-]", "")))
		if n then self:Set(n) end
		valueBox.Text = fmt(self.Value)
	end))

	self:_flag(opts)
	return self
end
end

__VMODULES["Elements/Table"] = function(require)
-- VeltroxUI / Elements / Table
-- Rows and columns, e.g. a player list, stats or a shop.
-- opts: Title, Desc, Icon,
--       Columns = { "Name", "Level" } or { { Title = "Name", Width = 0.5 }, ... } (Width: share of the row),
--       Rows = { { "Alex", 12 }, ... } or { { Name = "Alex", Level = 12 }, ... } (keys = column titles),
--       MaxRows = 8 (more scroll), Sortable = true (click a column title), Callback(row, index) on a row click
-- Methods: SetRows(rows), AddRow(row), RemoveRow(index), UpdateRow(index, row), Clear(), GetRows(), Sort(column, descending)

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")

local ROW_H = 32

return function(container, opts)
	opts = opts or {}
	local hasHeader = opts.Title ~= nil or opts.Desc ~= nil
	local self = Base.new(container, { Title = opts.Title or "", Desc = opts.Desc, Icon = opts.Icon }, "Table")
	if not hasHeader then self.Header.Visible = false end
	self.Callback = opts.Callback

	-- columns and their widths (the ones without a Width share what is left)
	local columns = {}
	local taken, free = 0, 0
	for _, c in ipairs(opts.Columns or { "" }) do
		local col = type(c) == "table" and { Title = tostring(c.Title or ""), Width = tonumber(c.Width) } or { Title = tostring(c) }
		if col.Width then taken = taken + col.Width else free = free + 1 end
		table.insert(columns, col)
	end
	for _, col in ipairs(columns) do
		if not col.Width then col.Width = free > 0 and math.max(1 - taken, 0) / free or 0 end
	end
	self.Columns = columns

	local rows = {}
	local sortCol, sortDesc = nil, false
	local maxRows = math.max(tonumber(opts.MaxRows) or 8, 1)

	local body = self:AddBody()
	Util.List(body, 4)

	-- column titles
	local head = Util.New("Frame", { Name = "Columns", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), Parent = body })
	local arrows = {}
	local x = 0
	for i, col in ipairs(columns) do
		local cell = Util.New("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.new(x, 0, 0, 0),
			Size = UDim2.new(col.Width, 0, 1, 0), Parent = head,
		})
		Util.Padding(cell, 0, 8, 0, 10)
		local row = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = cell })
		Util.List(row, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		local label = Util.Label({
			Text = Locale.U(col.Title), TextSize = 12, Weight = Enum.FontWeight.Bold, Color = "SubText",
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
		})
		Util.New("UISizeConstraint", { MaxSize = Vector2.new(400, 26), Parent = label })
		arrows[i] = Icons.Create("chevron-down", { Size = 12, Color = "Accent", LayoutOrder = 2, Parent = row })
		arrows[i].Visible = false
		if opts.Sortable ~= false then
			table.insert(self.Connections, cell.MouseButton1Click:Connect(function()
				if self.Locked then return end
				if sortCol == i then sortDesc = not sortDesc else sortCol, sortDesc = i, false end
				self:_render()
			end))
		end
		x = x + col.Width
	end

	local list = Util.New("ScrollingFrame", {
		Name = "Rows", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, ROW_H), LayoutOrder = 2,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
		ScrollingDirection = Enum.ScrollingDirection.Y, ThemeTag = { ScrollBarImageColor3 = "SubText" }, Parent = body,
	})
	Util.List(list, 2)
	local empty = Util.Label({
		Text = Locale.T("Nothing to show"), TextSize = 13, Color = "SubText", Size = UDim2.new(1, 0, 0, ROW_H),
		TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 3, Visible = false, Parent = body,
	})

	-- a row's value in column i: by position, or by the column's title
	local function cellOf(row, i)
		if type(row) ~= "table" then return i == 1 and row or nil end
		local v = row[i]
		if v == nil then v = row[columns[i].Title] end
		return v
	end

	local function less(a, b)
		local na, nb = tonumber(a), tonumber(b)
		if na and nb then return na < nb end
		return tostring(a or ""):lower() < tostring(b or ""):lower()
	end

	function self:_render()
		for _, c in ipairs(list:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		local order = {}
		for i in ipairs(rows) do order[i] = i end
		if sortCol then
			table.sort(order, function(a, b)
				local va, vb = cellOf(rows[a], sortCol), cellOf(rows[b], sortCol)
				if sortDesc then return less(vb, va) end
				return less(va, vb)
			end)
		end
		for i, arrow in ipairs(arrows) do
			arrow.Visible = sortCol == i
			arrow.Rotation = sortDesc and 0 or 180
		end
		for n, index in ipairs(order) do
			local data = rows[index]
			local row = Util.New("TextButton", {
				Name = "Row", Text = "", AutoButtonColor = false, Size = UDim2.new(1, -4, 0, ROW_H), LayoutOrder = n,
				BackgroundTransparency = n % 2 == 1 and 0 or 1, ThemeTag = { BackgroundColor3 = "Content" }, Parent = list,
			})
			Util.Corner(8, row)
			local cx = 0
			for i, col in ipairs(columns) do
				local v = cellOf(data, i)
				local cell = Util.Label({
					Text = v ~= nil and tostring(v) or "", TextSize = 13, Weight = i == 1 and Enum.FontWeight.Medium or Enum.FontWeight.Regular,
					Position = UDim2.new(cx, 10, 0, 0), Size = UDim2.new(col.Width, -18, 1, 0),
					TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
				})
				cell.Name = "Cell" .. i
				cx = cx + col.Width
			end
			if self.Callback then
				local base = n % 2 == 1 and 0 or 1
				row.MouseEnter:Connect(function()
					row.BackgroundColor3 = Theme.Get("ElementHover")
					Util.Tween(row, 0.12, { BackgroundTransparency = 0 })
				end)
				row.MouseLeave:Connect(function()
					row.BackgroundColor3 = Theme.Get("Content")
					Util.Tween(row, 0.15, { BackgroundTransparency = base })
				end)
				row.MouseButton1Click:Connect(function()
					if not self.Locked then Util.SafeCall(self.Callback, data, index) end
				end)
			end
		end
		local count = #rows
		list.Size = UDim2.new(1, 0, 0, math.min(math.max(count, 0), maxRows) * (ROW_H + 2))
		list.Visible = count > 0
		empty.Visible = count == 0
	end

	function self:SetRows(t)
		rows = {}
		for i, r in ipairs(type(t) == "table" and t or {}) do rows[i] = r end
		self:_render()
	end
	function self:AddRow(r)
		table.insert(rows, r)
		self:_render()
		return #rows
	end
	function self:RemoveRow(i)
		i = tonumber(i)
		if i and rows[i] ~= nil then table.remove(rows, i) self:_render() end
	end
	function self:UpdateRow(i, r)
		i = tonumber(i)
		if i and rows[i] ~= nil then rows[i] = r self:_render() end
	end
	function self:Clear() self:SetRows({}) end
	function self:GetRows() return rows end
	function self:Sort(col, descending)
		if type(col) == "string" then
			for i, c in ipairs(columns) do if c.Title == col then col = i break end end
		end
		sortCol, sortDesc = tonumber(col), descending and true or false
		self:_render()
	end
	function self:SetCallback(fn) self.Callback = fn self:_render() end

	self:SetRows(opts.Rows)
	return self
end
end

__VMODULES["Elements/Toggle"] = function(require)
-- VeltroxUI / Elements / Toggle (also Checkbox via opts.Type = "Checkbox")
-- opts: Title, Desc, Icon, Default, Flag, Callback(value), FireOnStart, Sound, SoundVolume,
--       Keybind ("F" | Enum.KeyCode.F | true: no key yet, the player picks one) switches it from the
--       keyboard; KeybindMode ("Toggle" | "Hold": on only while the key is held); KeybindChanged(key).
-- The key shows in a small pill left of the switch (click it to change the key, Esc/Backspace
-- clears it); with a Flag, configs save the key as "<Flag>/Key".
-- ScreenButton (true: on phones and tablets | "Always": everywhere) puts a button for it on the screen
-- that works while the window is closed. Phones have no keys: there a toggle with a Keybind or a
-- ScreenButton gets a pin instead of the key pill, which adds or removes that button (remembered).

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Icons = require("Core/Icons")
local Sounds = require("Core/Sounds")
local Theme = require("Core/Theme")
local Base = require("Elements/Base")
local Watch = require("Core/Watch")

local UIS = game:GetService("UserInputService")
local KEY_ROOM = 64 -- width kept free for the key pill

local function keyOf(k)
	if typeof(k) == "EnumItem" then return k.Name end
	if type(k) == "string" and k ~= "" then return k end
	return nil
end

return function(container, opts)
	opts = opts or {}
	local isCheckbox = opts.Type == "Checkbox"
	local trackW = isCheckbox and 26 or 46
	local keyed = opts.Keybind ~= nil and opts.Keybind ~= false
	-- touch screens have no keys: no pill (a keyboard plugged in later still works with the key)
	local showKey = keyed and UIS.KeyboardEnabled
	-- ...but a pin that puts a button for it on the screen
	local touchOnly = UIS.TouchEnabled and not UIS.KeyboardEnabled
	local showPin = touchOnly and opts.ScreenButton ~= false and (keyed or opts.ScreenButton ~= nil)
	local self = Base.new(container, {
		Title = opts.Title or (isCheckbox and "Checkbox" or "Toggle"),
		Desc = opts.Desc,
		Icon = opts.Icon,
		RightWidth = trackW + ((showKey or showPin) and KEY_ROOM or 0),
		RightHeight = 26,
		Clickable = true,
	}, isCheckbox and "Checkbox" or "Toggle")
	self.Type = "Toggle"
	self.Value = opts.Default == true or opts.Value == true
	self.Callback = opts.Callback
	self.Keybind = keyed and keyOf(opts.Keybind) or nil
	self.KeybindMode = opts.KeybindMode == "Hold" and "Hold" or "Toggle"

	local track, knob, check
	if isCheckbox then
		track = Util.New("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(26, 26), Parent = self.Right,
		})
		Util.Corner(8, track)
		Util.Stroke(track, "Stroke", 0.9)
		check = Util.New("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "✓",
			FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold),
			TextSize = 16, Parent = track,
		})
		local s = Util.New("UIScale", { Parent = check })
		check:SetAttribute("_scale", true)
		self._checkScale = s
	else
		track = Util.New("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(46, 26), Parent = self.Right,
		})
		Util.Round(track)
		knob = Util.New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0),
			Size = UDim2.fromOffset(18, 18), Parent = track,
		})
		Util.Round(knob)
		Theme.Bind(knob, { BackgroundColor3 = "Knob" })
	end
	self.Track = track

	local function render(instant)
		local t = instant and 0 or 0.22
		local on = self.Value
		if isCheckbox then
			Util.Tween(track, t, { BackgroundColor3 = on and Theme.Get("Accent") or Theme.Get("Toggle") })
			check.TextColor3 = Theme.Get("AccentText")
			Util.Tween(check, t, { TextTransparency = on and 0 or 1 })
			Util.Tween(self._checkScale, t, { Scale = on and 1 or 0.4 }, Enum.EasingStyle.Back)
		else
			Util.Tween(track, t, { BackgroundColor3 = on and Theme.Get("Accent") or Theme.Get("Toggle") })
			Util.Tween(knob, t, { Position = on and UDim2.new(1, -22, 0.5, 0) or UDim2.new(0, 4, 0.5, 0) }, Enum.EasingStyle.Back)
		end
	end
	render(true)

	-- key pill: a child of the card above its click area, so clicking it doesn't flip the switch
	local keyPill, keyLabel
	local listening = false
	local function renderKey()
		if not keyLabel then return end
		if listening then
			keyLabel.Text = "..."
			keyLabel.TextColor3 = Theme.Get("Accent")
		else
			keyLabel.Text = self.Keybind and Util.ShortKey(self.Keybind) or Locale.T("None")
			keyLabel.TextColor3 = self.Keybind and Theme.Get("Text") or Theme.Get("Placeholder")
		end
	end
	if showKey then
		keyPill = Util.New("TextButton", {
			Name = "Key", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(14 + trackW + 8), 0.5, 0), Size = UDim2.fromOffset(0, 24),
			AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3,
			ThemeTag = { BackgroundColor3 = "Content" }, Parent = self.Frame,
		})
		Util.Corner(7, keyPill)
		Util.Stroke(keyPill, "Stroke", 0.9)
		Util.Padding(keyPill, 0, 8, 0, 8)
		Util.New("UISizeConstraint", { MinSize = Vector2.new(30, 24), Parent = keyPill })
		Util.List(keyPill, 0, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		keyLabel = Util.Label({
			Text = "", TextSize = 12, Weight = Enum.FontWeight.SemiBold, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = keyPill,
		})
		renderKey()
		table.insert(self.Connections, keyPill.MouseButton1Click:Connect(function()
			if self.Locked then return end
			Sounds.PlayUI("Click")
			listening = true
			renderKey()
		end))
		table.insert(self.Connections, keyPill.MouseEnter:Connect(function()
			Util.Tween(keyPill, 0.12, { BackgroundColor3 = Theme.Get("ElementHover") })
		end))
		table.insert(self.Connections, keyPill.MouseLeave:Connect(function()
			Util.Tween(keyPill, 0.15, { BackgroundColor3 = Theme.Get("Content") })
		end))
	end
	self:OnTheme(function() render(false) renderKey() end)

	-- the pin (phones): adds or removes this toggle's button on the screen
	local pinId = tostring(opts.Flag or self.Title)
	local pinIcon
	local function renderPin()
		if pinIcon then Icons.SetColor(pinIcon, self._screenButton and "Accent" or "SubText") end
	end
	if showPin then
		local pin = Util.New("TextButton", {
			Name = "Pin", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(14 + trackW + 8), 0.5, 0), Size = UDim2.fromOffset(34, 26), ZIndex = 3,
			ThemeTag = { BackgroundColor3 = "Content" }, Parent = self.Frame,
		})
		Util.Corner(7, pin)
		Util.Stroke(pin, "Stroke", 0.9)
		pinIcon = Icons.Create("pin", {
			Size = 15, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 4, Parent = pin,
		})
		table.insert(self.Connections, pin.MouseButton1Click:Connect(function()
			if self.Locked then return end
			Sounds.PlayUI("Click")
			local on = self:SetScreenButton(not self._screenButton) ~= nil
			if self.Library then
				self.Library:Notify({
					Title = self.TitleLabel.Text, Icon = on and "pin" or "pin-off", Duration = 2.5,
					Content = on and Locale.T("Pinned to the screen") or Locale.T("Removed from the screen"),
				})
			end
		end))
		self.PinButton = pin
	end

	-- SetScreenButton(true | false): this toggle's button on the screen; returns it (or nil)
	function self:SetScreenButton(on, nosave)
		local win = self.Window
		if not win or not win.ScreenButton then return nil end
		if on and not self._screenButton then
			self._screenButton = win:ScreenButton({ Title = self.Title, Icon = opts.Icon, Toggle = self, Id = pinId })
		elseif not on and self._screenButton then
			self._screenButton:Destroy()
			self._screenButton = nil
		end
		renderPin()
		if not nosave and win._saveSpot then win:_saveSpot("Pin:" .. pinId, self._screenButton ~= nil) end
		return self._screenButton
	end

	function self:Set(value, silent)
		value = value and true or false
		local changed = value ~= self.Value
		self.Value = value
		render(false)
		if self._screenButton then self._screenButton:SetOn(value) end
		if changed then self:_changed() end
		if not silent then Util.SafeCall(self.Callback, value) end
	end
	function self:Get() return self.Value end
	function self:Toggle() self:Set(not self.Value) end
	function self:SetCallback(fn) self.Callback = fn end
	function self:SetKeybind(key, silent)
		self.Keybind = keyOf(key)
		renderKey()
		self:_changed()
		if not silent then Util.SafeCall(opts.KeybindChanged, self.Keybind) end
	end
	function self:GetKeybind() return self.Keybind end

	table.insert(self.Connections, self.Hit.MouseButton1Click:Connect(function()
		if self.Locked then return end
		if opts.Sound ~= nil then Sounds.Play(opts.Sound, opts.SoundVolume) else Sounds.PlayUI("Toggle") end
		self:Set(not self.Value)
	end))

	if keyed then
		local holding = false
		table.insert(self.Connections, UIS.InputBegan:Connect(function(input)
			if listening then
				local name
				if input.UserInputType == Enum.UserInputType.Keyboard then
					if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= Enum.KeyCode.Backspace then
						name = input.KeyCode.Name
					end
				elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
					name = Util.InputKey(input)
				elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					listening = false -- clicked somewhere else: keep the key
					renderKey()
					return
				else
					return
				end
				listening = false
				self:SetKeybind(name)
				return
			end
			if not self.Keybind or self.Locked or UIS:GetFocusedTextBox() or not self.Frame.Parent then return end
			if Util.InputKey(input) ~= self.Keybind then return end
			if self.KeybindMode == "Hold" then
				holding = true
				self:Set(true)
			else
				self:Set(not self.Value)
			end
		end))
		table.insert(self.Connections, UIS.InputEnded:Connect(function(input)
			if holding and Util.InputKey(input) == self.Keybind then
				holding = false
				self:Set(false)
			end
		end))

		-- the keybind list
		function self:_keyInfo()
			if not self.Keybind then return nil end
			return { Key = self.Keybind, Title = self.Title, On = self.Value, Mode = self.KeybindMode }
		end
		Watch.AddKeyed(self.Library, self)

		-- configs keep the key next to the value
		local keyFlag
		if opts.Flag and self.Library then
			keyFlag = { Type = "Keybind", Save = opts.Save }
			local toggle = self
			function keyFlag:Get() return toggle.Keybind end
			function keyFlag:Set(v) toggle:SetKeybind(v, true) end
			self.Library.Flags[opts.Flag .. "/Key"] = keyFlag
		end
		self.OnDestroy = function()
			Watch.RemoveKeyed(self.Library, self)
			if keyFlag and self.Library.Flags[opts.Flag .. "/Key"] == keyFlag then
				self.Library.Flags[opts.Flag .. "/Key"] = nil
			end
		end
	end

	-- the screen button: as the player left it, else as the script asks
	if opts.ScreenButton ~= nil and opts.ScreenButton ~= false or showPin then
		local saved = self.Window and self.Window._loadSpot and self.Window:_loadSpot("Pin:" .. pinId)
		local want
		if type(saved) == "boolean" then
			want = saved
		else
			want = opts.ScreenButton == "Always" or (opts.ScreenButton == true and touchOnly)
		end
		if want then self:SetScreenButton(true, true) end
	end
	local keyedDestroy = self.OnDestroy
	self.OnDestroy = function(s)
		if keyedDestroy then keyedDestroy(s) end
		if s._screenButton then s._screenButton:Destroy() s._screenButton = nil end
	end

	self:_flag(opts)
	if self.Value and opts.FireOnStart ~= false then Util.SafeCall(self.Callback, true) end
	return self
end
end

__VMODULES["init"] = function(require)
-- VeltroxUI — modern Roblox UI library
-- Entry module: exposes CreateWindow, Notify, theming, icons and config.

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Config = require("Core/Config")
local Notify = require("Core/Notify")
local Window = require("Window/Window")
local KeySystem = require("Core/KeySystem")
local Sounds = require("Core/Sounds")
local Seasonal = require("Core/Seasonal")
local Locale = require("Core/Locale")

local VeltroxUI = {
	Version = "1.8.0",
	Flags = {},
	Windows = {},
	Theme = Theme,
	Themes = Theme.Themes,
	Icons = Icons,
	Config = Config,
	Util = Util,
	Assets = require("Core/Assets"),
	Gif = require("Core/Gif"), -- .Decode(data, opts, onFrame), .EncodePNG(...)
	NotifyConfig = Notify, -- .Max, .Width, .Position
	Sounds = Sounds, -- .Volume, .Notify, .UI, .Presets, .Play(src)
	Seasonal = Seasonal, -- .Season(), .Calendar, .Presets, .BulbColors, .TimeOffset
	Keys = KeySystem, -- .Check, .GetHWID, .Providers, .ClearSaved
}

-- Re-execution: shut the previous copy down completely (its key listeners included),
-- otherwise the old copy keeps reacting to input and can tear down the new GUI.
-- "__VertoxUI_Instance" is the key used before the rename; checking it shuts old copies down too.
local genv = (type(getgenv) == "function" and getgenv()) or _G
for _, key in ipairs({ "__VeltroxUI_Instance", "__VertoxUI_Instance" }) do
	local previous = rawget(genv, key)
	if type(previous) == "table" and type(previous.Destroy) == "function" and not previous.Destroyed then
		pcall(previous.Destroy, previous)
	end
	rawset(genv, key, VeltroxUI)
end

-- In season, start downloading the decorations' pictures while the script builds its window
-- (deferred, so a script that changes Seasonal.Default or Seasonal.BaseURL first is respected)
task.defer(function()
	if not VeltroxUI.Destroyed and Seasonal.Safe(Seasonal.Resolve, nil) then Seasonal.Safe(Seasonal.Preload) end
end)

local function ensureGui(self)
	if self.Destroyed then return nil end
	if self.ScreenGui and self.ScreenGui.Parent then return self.ScreenGui end
	local parent = Util.GetGuiParent()
	-- leftover GUI from an older build that had no shutdown hook
	if not self.ScreenGui then
		pcall(function()
			for _, name in ipairs({ "VeltroxUI", "VertoxUI" }) do
				local old = parent:FindFirstChild(name)
				if old and old:IsA("ScreenGui") then old:Destroy() end
			end
		end)
	end
	local gui = Util.New("ScreenGui", {
		Name = "VeltroxUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 999,
	})
	Util.Protect(gui)
	gui.Parent = parent
	self.ScreenGui = gui
	Notify.Init(gui)
	Sounds.Preload()
	return gui
end

function VeltroxUI:CreateWindow(opts)
	opts = opts or {}
	if self.Destroyed then error("[VeltroxUI] this instance was destroyed; load the library again", 2) end
	ensureGui(self)
	if opts.Language ~= nil then Locale.Set(opts.Language) end
	-- holidays: decorations everywhere in season, and the season's theme when the script picked none
	local festive = Seasonal.Safe(Seasonal.Resolve, opts.Decorations)
	if opts.Theme then
		Theme.Set(opts.Theme, true)
	elseif festive and not self._themeChosen and Theme.Themes[festive.Theme or "Christmas"] then
		Theme.Set(festive.Theme or "Christmas", true)
	end
	if opts.IconType then Icons.SetType(opts.IconType) end
	if opts.Font then Util.FontFamily = Util.ResolveFont(opts.Font) or Util.FontFamily end
	if opts.AnimationSpeed ~= nil then self:SetAnimationSpeed(opts.AnimationSpeed) end
	if opts.Sounds ~= nil then
		if type(opts.Sounds) == "table" then Sounds.Configure(opts.Sounds) else Sounds.Enabled = opts.Sounds and true or false end
	end
	if opts.KeySystem then
		local ks = type(opts.KeySystem) == "table" and opts.KeySystem or {}
		ks.Title = ks.Title or opts.Title
		ks.Logo = ks.Logo or opts.Logo
		ks.Icon = ks.Icon or (not opts.Logo and opts.Icon) or nil
		ks.Folder = ks.Folder or (type(opts.Config) == "table" and opts.Config.Folder) or "VeltroxUI"
		if ks.Decorations == nil then ks.Decorations = opts.Decorations end
		if not self:KeySystem(ks) then
			-- closed without a valid key: shut down and stop the calling script here
			self:Destroy()
			coroutine.yield()
			return nil
		end
	end
	local win = Window.new(self, opts)
	table.insert(self.Windows, win)
	return win
end

-- Blocking key prompt; returns valid:boolean, key:string?
-- (CreateWindow runs this for you when opts.KeySystem is set)
function VeltroxUI:KeySystem(opts)
	local gui = ensureGui(self)
	if not gui then return false end
	return KeySystem.Prompt(gui, opts or {})
end

function VeltroxUI:ClearSavedKey(folder)
	KeySystem.ClearSaved({ Folder = folder })
end

function VeltroxUI:Notify(opts)
	if not ensureGui(self) then return nil end
	for _, w in ipairs(self.Windows) do
		if w._introRunning then
			-- keep the loading screen clean: show it once the window is open
			local real = nil
			local proxy = setmetatable({}, {
				__index = function(_, k)
					return function(_, ...)
						if real and type(real[k]) == "function" then return real[k](real, ...) end
					end
				end,
			})
			task.spawn(function()
				while w._introRunning and not self.Destroyed do task.wait(0.05) end
				if self.Destroyed then return end
				task.wait(0.3)
				real = Notify.Send(opts)
			end)
			return proxy
		end
	end
	return Notify.Send(opts)
end

-- "BottomRight" | "TopRight" | "BottomLeft" | "TopLeft"
function VeltroxUI:SetNotifyPosition(position)
	Notify.SetPosition(position)
end

function VeltroxUI:SetTheme(name)
	self._themeChosen = true
	return Theme.Set(name)
end

-- fn(name, palette) runs after every theme change; returns a connection with :Disconnect()
function VeltroxUI:OnThemeChanged(fn)
	assert(type(fn) == "function", "OnThemeChanged expects a function")
	return Theme.OnChanged(function(palette, name) fn(name, palette) end)
end

-- palette: { Accent = Color3 | "#hex", Background = ..., ... } — missing keys inherit from Dark
function VeltroxUI:AddTheme(name, palette)
	return Theme.Add(name, palette)
end

function VeltroxUI:GetThemes()
	local list = {}
	for _, n in ipairs(Theme.Order) do table.insert(list, n) end
	return list
end

function VeltroxUI:GetCurrentTheme()
	return Theme.CurrentName
end

-- SetFont("Montserrat" | "rbxasset://fonts/families/X.json" | Enum.Font): text on screen changes too
function VeltroxUI:SetFont(font)
	return Util.SetFont(font, { self.ScreenGui })
end

function VeltroxUI:GetFonts()
	return table.clone(Util.FontPresets)
end

-- 1 = normal, 2 = faster, 0.5 = slower, 0 = no animations
function VeltroxUI:SetAnimationSpeed(speed)
	Util.AnimationSpeed = math.clamp(tonumber(speed) or 1, 0, 4)
end

-- Sounds ---------------------------------------------------------------------
-- SetNotifySound(false | true)             -> notification sounds off / on
-- SetNotifySound("Chime")                  -> one sound for every type
-- SetNotifySound("Error", "Ding")          -> sound for one type ("Info" | "Success" | "Warning" | "Error")
-- A sound is a preset name (VeltroxUI.Sounds.Presets), an asset id, a link or a workspace file.
function VeltroxUI:SetNotifySound(a, b)
	local cfg = Sounds.Notify
	if type(a) == "boolean" and b == nil then
		cfg.Enabled = a
	elseif b ~= nil then
		cfg[tostring(a)] = b
		cfg.Enabled = true
	else
		for _, k in ipairs({ "Default", "Info", "Success", "Warning", "Error" }) do cfg[k] = a end
		cfg.Enabled = a ~= nil and a ~= false
	end
	Sounds.Preload()
end

-- true from 1 December to 6 January (handy for seasonal content of your own)
function VeltroxUI:IsChristmas()
	return Seasonal.IsChristmas()
end

-- the holiday today: "Christmas", "NewYear", "Halloween", "Valentine", "Easter", "LunarNewYear",
-- "EidFitr", "EidAdha" or nil (see Seasonal.Calendar)
function VeltroxUI:Season()
	return Seasonal.Season()
end

-- Languages ------------------------------------------------------------------------
-- The library's own words (settings page, key screen, dialogs, lists) follow the player's Roblox
-- language: English, Türkçe, Español, Português, Français, Deutsch, Русский, Italiano, Polski,
-- Bahasa Indonesia, Tiếng Việt. Players can switch on the settings page.

-- "tr", "pt-br", "Türkçe" ... or "Auto" (the player's Roblox language); changes everything at once
function VeltroxUI:SetLanguage(code)
	return Locale.Set(code)
end

-- the language in use, as a code ("en", "tr", ...)
function VeltroxUI:GetLanguage()
	return Locale.Current()
end

-- { { Code = "en", Name = "English" }, { Code = "tr", Name = "Türkçe" }, ... }
function VeltroxUI:GetLanguages()
	local out = {}
	for _, code in ipairs(Locale.List()) do table.insert(out, { Code = code, Name = Locale.Names[code] }) end
	return out
end

-- translate your own hub: element, section and tab titles (and dropdown options) that match a key
-- show the translation for players of that language, and switch with the language
--   VeltroxUI:AddTranslations("tr", { ["Auto Farm"] = "Otomatik Farm", ["Fly"] = "Uçuş" })
-- a new code adds a whole language (give its name as the third argument)
function VeltroxUI:AddTranslations(code, map, name)
	Locale.Add(code, map, name)
end

-- text in the current language (your translations first, then the built-in ones);
-- extra arguments fill %s / %d like string.format
function VeltroxUI:Translate(text, ...)
	return Locale.T(text, ...)
end
VeltroxUI.T = VeltroxUI.Translate

-- fn(code) runs whenever the language changes; returns { Disconnect }
function VeltroxUI:OnLanguageChanged(fn)
	return Locale.OnChanged(fn)
end

-- master volume: 0 - 1 (or 0 - 100)
function VeltroxUI:SetSoundVolume(v)
	Sounds.SetVolume(v)
end

-- SetUISounds(true | false) or SetUISounds({ Click = "Pop", Toggle = "Bubble", Tab = "Click", Volume = 0.6 })
function VeltroxUI:SetUISounds(v)
	if type(v) == "table" then
		Sounds.Configure({ UI = v })
	else
		Sounds.UI.Enabled = v and true or false
		Sounds.Preload()
	end
end

function VeltroxUI:PlaySound(src, volume)
	Sounds.Play(src, volume)
end

-- Cleanup --------------------------------------------------------------------
-- The library unloads when the script runs again, when the player presses "Unload" on the settings
-- page, or on VeltroxUI:Unload(). These stop what your script started with it:
--   VeltroxUI:OnUnload(fn)            fn() runs on unload (put walk speed back, remove your ESP, ...)
--   VeltroxUI:Connect(signal, fn)     a connection that is disconnected on unload
--   VeltroxUI:Spawn(fn, ...)          a thread that is stopped on unload
--   VeltroxUI:Loop(seconds, fn)       fn() every `seconds` until unload (an error doesn't stop it)
--   VeltroxUI.Unloaded                true once unloaded (for loops of your own)
local function cleanupList(self, key)
	local list = rawget(self, key)
	if not list then
		list = {}
		rawset(self, key, list)
	end
	return list
end

function VeltroxUI:OnUnload(fn)
	assert(type(fn) == "function", "OnUnload expects a function")
	local list = cleanupList(self, "_unloadFns")
	table.insert(list, fn)
	return {
		Disconnect = function()
			for i, f in ipairs(list) do if f == fn then table.remove(list, i) break end end
		end,
	}
end

function VeltroxUI:Connect(signal, fn)
	local conn = signal:Connect(fn)
	table.insert(cleanupList(self, "_unloadConns"), conn)
	if self.Destroyed then conn:Disconnect() end
	return conn
end

function VeltroxUI:Spawn(fn, ...)
	local thread = task.spawn(fn, ...)
	table.insert(cleanupList(self, "_unloadThreads"), thread)
	return thread
end

function VeltroxUI:Loop(seconds, fn)
	assert(type(fn) == "function", "Loop expects (seconds, function)")
	return self:Spawn(function()
		while not self.Destroyed do
			local ok, err = pcall(fn)
			if not ok then warn("[VeltroxUI] loop error: " .. tostring(err)) end
			task.wait(tonumber(seconds) or 0)
		end
	end)
end

function VeltroxUI:Destroy()
	if self.Destroyed then return end
	self.Destroyed = true
	self.Unloaded = true
	-- the script's own cleanup first, while its window still exists; each in its own thread,
	-- so one that errors or waits doesn't hold up the others
	for _, fn in ipairs(rawget(self, "_unloadFns") or {}) do
		task.spawn(function()
			local ok, err = pcall(fn)
			if not ok then warn("[VeltroxUI] OnUnload error: " .. tostring(err)) end
		end)
	end
	Util.Disconnect(rawget(self, "_unloadConns"))
	local current = coroutine.running()
	for _, thread in ipairs(rawget(self, "_unloadThreads") or {}) do
		if thread ~= current then pcall(task.cancel, thread) end
	end
	for i = #self.Windows, 1, -1 do
		pcall(function() self.Windows[i]:Destroy() end)
	end
	table.clear(self.Flags)
	self._watchItems, self._watchListeners, self._keyed = nil, nil, nil
	pcall(Locale.Reset)
	pcall(self.Assets.Shutdown)
	if self.ScreenGui then self.ScreenGui:Destroy() end
	self.ScreenGui = nil
end
VeltroxUI.Unload = VeltroxUI.Destroy

-- start fetching the remote icon pack early (non-blocking)
Icons.Preload()

return VeltroxUI
end

__VMODULES["Window/KeyList"] = function(require)
-- VeltroxUI / Window / KeyList
-- A small panel on screen with the keys that are bound: toggles with a Keybind and keybinds, with
-- whether each is on. Made by Window:KeybindList(opts); drag it anywhere.
-- opts: Title ("Keybinds"), Position (UDim2), Width (200)

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Watch = require("Core/Watch")

return function(window, opts)
	opts = opts or {}
	local lib = window.Library
	local gui = lib.ScreenGui
	local frame = Util.New("Frame", {
		Name = "VeltroxKeybinds", Size = UDim2.fromOffset(opts.Width or 200, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Position = opts.Position or UDim2.new(0, 12, 0.36, 0),
		BackgroundTransparency = 0.06, ThemeTag = { BackgroundColor3 = "Background" }, ZIndex = 150, Parent = gui,
	})
	Util.Corner(10, frame)
	Util.Stroke(frame, "Stroke", 0.88)
	Util.Padding(frame, 8, 10, 9, 10)
	Util.List(frame, 6)

	local header = Util.New("Frame", {
		Name = "Header", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), ZIndex = 151, Parent = frame,
	})
	Util.List(header, 7, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local accent = Util.New("Frame", { Size = UDim2.fromOffset(3, 14), ThemeTag = { BackgroundColor3 = "Accent" }, ZIndex = 151, Parent = header })
	Util.Round(accent)
	Icons.Create("keyboard", { Size = 15, Color = "Accent", LayoutOrder = 1, ZIndex = 151, Parent = header })
	local titleLabel = Util.Label({
		TextSize = 13, Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 151, Parent = header,
	})
	if opts.Title then titleLabel.Text = Locale.U(opts.Title) else Locale.Bind(titleLabel, "Text", "Keybinds") end

	local rows = Util.New("Frame", {
		Name = "Rows", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2, ZIndex = 151, Parent = frame,
	})
	Util.List(rows, 4)
	local made = {}

	local function collect()
		local list = {}
		for _, el in ipairs(lib._keyed or {}) do
			if el._keyInfo and not el.Destroyed and el.Frame and el.Frame.Parent then
				local ok, info = pcall(el._keyInfo, el)
				if ok and type(info) == "table" and info.Key then table.insert(list, info) end
			end
		end
		return list
	end

	local function row(info, order)
		local r = Util.New("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = order, ZIndex = 151, Parent = rows,
		})
		local chip = Util.New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(46, 18),
			ThemeTag = { BackgroundColor3 = "Content" }, ZIndex = 151, Parent = r,
		})
		Util.Corner(5, chip)
		Util.Label({
			Text = Util.ShortKey(info.Key), TextSize = 11, Weight = Enum.FontWeight.Bold, Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 152, Parent = chip,
		})
		local hasState = info.On ~= nil
		Util.Label({
			Text = Locale.U(info.Title or ""), TextSize = 13, Color = (info.On == false) and "SubText" or "Text",
			Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, hasState and -102 or -54, 1, 0),
			TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 151, Parent = r,
		})
		if hasState then
			Util.Label({
				Text = Locale.T(info.On and "ON" or "OFF"), TextSize = 11, Weight = Enum.FontWeight.Bold,
				Color = info.On and "Accent" or "Placeholder", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0, 44, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 151, Parent = r,
			})
		end
		return r
	end

	local signature
	local function render(force)
		if not frame.Parent then return end
		local list = collect()
		local parts = {}
		for _, info in ipairs(list) do
			table.insert(parts, table.concat({ info.Key, tostring(info.Title), tostring(info.On) }, "\0"))
		end
		local sig = table.concat(parts, "\1")
		if sig == signature and not force then return end
		signature = sig
		for _, r in ipairs(made) do r:Destroy() end
		table.clear(made)
		if #list == 0 then
			table.insert(made, Util.Label({
				Text = Locale.T("No keys bound yet"), TextSize = 12, Color = "Placeholder", Size = UDim2.new(1, 0, 0, 18),
				ZIndex = 151, Parent = rows,
			}))
		else
			for i, info in ipairs(list) do table.insert(made, row(info, i)) end
		end
	end
	render(true)

	local kl = { Frame = frame }
	function kl.Decorate()
		if kl.Decorations then kl.Decorations:Destroy() kl.Decorations = nil end
		local cfg = window:GetDecorations()
		if cfg and cfg.Hat and frame.Parent then
			local Seasonal = require("Core/Seasonal")
			kl.Decorations = Seasonal.DecorateCard(frame, nil,
				Seasonal.CardStyle(cfg, { Hat = true, Lights = false, Holly = false, SnowCap = false }), { Scale = 0.42 })
		end
	end
	pcall(kl.Decorate) -- a decoration that fails never stops the list

	local listen = Watch.Listen(lib, function() render(false) end)
	local themeConn = Theme.OnChanged(function() render(true) end) -- the rows' colours
	local langConn = Locale.OnChanged(function() render(true) end) -- ON / OFF and the titles
	local drags = Util.MakeDraggable(frame, frame, function(pos) window:_savePosition("Keybinds", pos) end)
	window:_restorePosition("Keybinds", frame)

	function kl:Refresh() render(true) end
	function kl:SetVisible(v) frame.Visible = v and true or false end
	function kl:Destroy()
		listen.Disconnect()
		themeConn.Disconnect()
		langConn.Disconnect()
		Util.Disconnect(drags)
		if kl.Decorations then pcall(kl.Decorations.Destroy, kl.Decorations) kl.Decorations = nil end
		frame:Destroy()
		if window._keyList == kl then window._keyList = nil end
	end
	window._keyList = kl
	table.insert(window.Connections, { Disconnect = function() if frame.Parent then kl:Destroy() end end })
	return kl
end
end

__VMODULES["Window/Screen"] = function(require)
-- VeltroxUI / Window / Screen
-- Small things that stay on the screen while the window is closed, and that players drag anywhere
-- (the spot is saved like the open button's):
--   Window:ScreenButton({ Title, Icon, Callback, Toggle, Id })  a button to tap; with Toggle it flips
--       that toggle and lights up while it is on (phones have no keys for toggle keys)
--   Window:ScreenLabel({ Text, Icon, Interval, Id })  a small label; Text may be a function, or hold
--       {fps} {ping} {time} {players} which fill in live

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Locale = require("Core/Locale")
local Sounds = require("Core/Sounds")

local RunService = Util.Services.RunService
local Players = Util.Services.Players

local Screen = {}

local GAP = 50 -- room for each new item in the default column at the right edge

-- where the next new item goes when it has no saved spot
local function nextSpot(window)
	window._screenCount = (window._screenCount or 0) + 1
	local i = window._screenCount - 1
	return UDim2.new(1, -16, 0.5, -60 + (i % 8) * GAP)
end

local function card(window, name, id, height)
	local gui = window.Library.ScreenGui
	local frame = Util.New("TextButton", {
		Name = name, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0),
		Position = nextSpot(window), Size = UDim2.fromOffset(0, height), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0.06, ZIndex = 140, ThemeTag = { BackgroundColor3 = "Background" }, Parent = gui,
	})
	Util.Corner(12, frame)
	local stroke = Util.Stroke(frame, "Stroke", 0.85, 1.2)
	Util.Padding(frame, 0, 14, 0, 12)
	Util.List(frame, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	return frame, stroke
end

-- dragging moves it (and saves the spot); a tap without moving calls onTap
local function draggable(window, frame, key, onTap)
	local moved, downAt = false, nil
	local conns = Util.MakeDraggable(frame, frame, function(pos)
		moved = true
		window:_savePosition(key, pos)
	end)
	table.insert(conns, frame.InputBegan:Connect(function(input)
		if Util.IsClick(input) then moved, downAt = false, input.Position end
	end))
	table.insert(conns, frame.InputChanged:Connect(function(input)
		if downAt and Util.IsMove(input) and (input.Position - downAt).Magnitude > 6 then moved = true end
	end))
	if onTap then
		table.insert(conns, frame.MouseButton1Click:Connect(function()
			if not moved then onTap() end
		end))
	end
	window:_restorePosition(key, frame)
	return conns
end

function Screen.Button(window, opts)
	opts = opts or {}
	local id = tostring(opts.Id or opts.Flag or opts.Title or "Button")
	local key = "Screen:" .. id
	local frame, stroke = card(window, "VeltroxScreenButton", id, 40)
	local toggle = opts.Toggle
	local scale = Util.New("UIScale", { Parent = frame })

	local dot
	if toggle then
		dot = Util.New("Frame", { Size = UDim2.fromOffset(8, 8), LayoutOrder = 0, ZIndex = 141, ThemeTag = { BackgroundColor3 = "SubText" }, Parent = frame })
		Util.Round(dot)
	end
	if opts.Icon then
		Icons.Create(opts.Icon, { Size = 17, Color = "Accent", LayoutOrder = 1, ZIndex = 141, Parent = frame })
	end
	local label = Util.Label({
		Text = Locale.U(tostring(opts.Title or "Button")), TextSize = 14, Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 141, Parent = frame,
	})

	local btn = { Frame = frame, Id = id, On = false }
	local function render()
		local on = btn.On
		if dot then Util.Tween(dot, 0.2, { BackgroundColor3 = Theme.Get(on and "Accent" or "SubText") }) end
		Util.Tween(stroke, 0.2, { Color = Theme.Get(on and "Accent" or "Stroke"), Transparency = on and 0.25 or 0.85 })
	end
	local themeConn = Theme.OnChanged(render)

	local conns = draggable(window, frame, key, function()
		Util.Tween(scale, 0.08, { Scale = 0.94 })
		task.delay(0.09, function() Util.Tween(scale, 0.15, { Scale = 1 }, Enum.EasingStyle.Back) end)
		if toggle then
			if not toggle.Locked then
				Sounds.PlayUI("Toggle")
				toggle:Set(not toggle.Value)
			end
		else
			Sounds.PlayUI("Click")
			Util.SafeCall(opts.Callback)
		end
	end)

	function btn:SetOn(v)
		self.On = v and true or false
		render()
	end
	function btn:SetText(t) label.Text = tostring(t) end
	function btn:SetVisible(v) frame.Visible = v and true or false end
	function btn:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		Util.Disconnect(conns)
		themeConn.Disconnect()
		frame:Destroy()
		window._screenItems[self] = nil
	end
	if toggle then btn.On = toggle.Value and true or false end
	render()
	window._screenItems = window._screenItems or {}
	window._screenItems[btn] = true
	return btn
end

-- shared frame counter for {fps}
local fps, frames, last, fpsConn, fpsUsers = 0, 0, os.clock(), nil, 0
local function useFps(on)
	fpsUsers = fpsUsers + (on and 1 or -1)
	if fpsUsers > 0 and not fpsConn then
		frames, last = 0, os.clock()
		fpsConn = RunService.Heartbeat:Connect(function()
			frames = frames + 1
			local now = os.clock()
			if now - last >= 0.5 then
				fps = math.floor(frames / (now - last) + 0.5)
				frames, last = 0, now
			end
		end)
	elseif fpsUsers <= 0 and fpsConn then
		fpsConn:Disconnect()
		fpsConn, fpsUsers = nil, 0
	end
end

local TOKENS = {
	fps = function() return tostring(fps) end,
	ping = function()
		local ok, p = pcall(function() return Players.LocalPlayer:GetNetworkPing() end)
		return tostring(ok and math.floor(p * 1000 + 0.5) or 0)
	end,
	time = function() return os.date("%H:%M") end,
	players = function() return tostring(#Players:GetPlayers()) end,
}
Screen.Tokens = TOKENS

local function fill(text)
	return (tostring(text):gsub("{(%w+)}", function(k)
		local fn = TOKENS[k:lower()]
		return fn and fn() or nil
	end))
end

function Screen.Label(window, opts)
	if type(opts) == "string" then opts = { Text = opts } end
	opts = opts or {}
	local source = opts.Text or ""
	local id = tostring(opts.Id or (type(source) == "string" and source) or "Label")
	local frame = card(window, "VeltroxScreenLabel", id, 32)
	frame.AutoButtonColor = false
	local accent = Util.New("Frame", { Size = UDim2.fromOffset(3, 14), LayoutOrder = 0, ZIndex = 141, ThemeTag = { BackgroundColor3 = "Accent" }, Parent = frame })
	Util.Round(accent)
	if opts.Icon then Icons.Create(opts.Icon, { Size = 15, Color = "Accent", LayoutOrder = 1, ZIndex = 141, Parent = frame }) end
	local label = Util.Label({
		Text = "", TextSize = 13, Weight = Enum.FontWeight.Medium, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 141, Parent = frame,
	})

	local lbl = { Frame = frame, Id = id }
	local live = type(source) == "function" or (type(source) == "string" and source:find("{%w+}") ~= nil)
	local usesFps = type(source) == "function" or (type(source) == "string" and source:lower():find("{fps}", 1, true) ~= nil)
	local function render()
		if type(source) == "function" then
			local ok, t = pcall(source)
			label.Text = ok and tostring(t) or ""
		else
			label.Text = fill(Locale.U(source))
		end
	end
	render()
	local conns = draggable(window, frame, "Label:" .. id)
	local loop = nil
	local function startLoop()
		if loop or not live then return end
		if usesFps then useFps(true) end
		local interval = math.max(tonumber(opts.Interval) or 0.5, 0.1)
		local alive = true
		task.spawn(function()
			while alive and frame.Parent do
				render()
				task.wait(interval)
			end
		end)
		loop = function()
			alive = false
			if usesFps then useFps(false) end
		end
	end
	startLoop()

	function lbl:SetText(t)
		source = t
		if loop then loop() loop = nil end
		live = type(t) == "function" or (type(t) == "string" and t:find("{%w+}") ~= nil)
		usesFps = type(t) == "function" or (type(t) == "string" and t:lower():find("{fps}", 1, true) ~= nil)
		render()
		startLoop()
	end
	function lbl:SetVisible(v) frame.Visible = v and true or false end
	function lbl:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		if loop then loop() loop = nil end
		Util.Disconnect(conns)
		frame:Destroy()
		window._screenItems[self] = nil
	end
	window._screenItems = window._screenItems or {}
	window._screenItems[lbl] = true
	return lbl
end

return Screen
end

__VMODULES["Window/Settings"] = function(require)
-- VeltroxUI / Window / Settings
-- Window:SettingsTab(opts) builds a complete settings page for the people using your hub.
-- Their choices are saved to <Config.Folder>/interface.json and restored on the next run.
--
-- opts: Title ("Settings"), Icon ("settings"), IconColor, Category (put the tab in a category),
--       Save (true), Watermark (options for Window:Watermark),
--       and section switches (all true by default):
--       Appearance, Holiday, Interface, Sounds, Notifications, Background, Configs

local HttpService = game:GetService("HttpService")

local Util = require("Core/Util")
local Theme = require("Core/Theme")
local Sounds = require("Core/Sounds")
local Notify = require("Core/Notify")
local Config = require("Core/Config")
local Seasonal = require("Core/Seasonal")
local Locale = require("Core/Locale")
local T = Locale.T

local ANIMATIONS = { "Off", "Slow", "Normal", "Fast" }
local ANIMATION_SPEED = { Off = 0, Slow = 0.6, Normal = 1, Fast = 1.6 }
local POSITIONS = { "Bottom Right", "Top Right", "Bottom Left", "Top Left" }
local NOTIFY_KEYS = { "Default", "Info", "Success", "Warning", "Error" }
local SAMPLE_NOTIFY = {
	Info = "This is an info notification.", Success = "This is a success notification.",
	Warning = "This is a warning notification.", Error = "This is an error notification.",
}
local SNOW_LABELS = { "Off", "In front", "Behind", "Whole screen" }
local SNOW_LAYER = { ["In front"] = "Front", Behind = "Back", ["Whole screen"] = "Screen" }

local function snowLabel(layer)
	for label, l in pairs(SNOW_LAYER) do
		if l == layer then return label end
	end
	return "Off"
end

local STYLE_LABELS = {
	"Auto (by date)", "Christmas", "New Year", "Halloween", "Valentine's Day", "Easter", "Lunar New Year",
	"Eid al-Fitr", "Eid al-Adha",
}
local STYLE_VALUE = {
	["Auto (by date)"] = "Auto", Christmas = "Christmas", ["New Year"] = "NewYear",
	Halloween = "Halloween", ["Valentine's Day"] = "Valentine", Easter = "Easter",
	["Lunar New Year"] = "LunarNewYear", ["Eid al-Fitr"] = "EidFitr", ["Eid al-Adha"] = "EidAdha",
}

local function decorated(cfg)
	return cfg ~= nil and (cfg.Lights or cfg.Hat or cfg.Holly) and true or false
end

local function styleLabel(style)
	for label, v in pairs(STYLE_VALUE) do
		if v == style then return label end
	end
	return STYLE_LABELS[1]
end

-- the holiday style the window follows: "Auto" (the date decides) or a style name
local function styleOf(window)
	if window._holidayStyle then return window._holidayStyle end
	local spec = window._decorationSpec
	if spec == nil or spec == "Auto" or spec == "auto" or (type(spec) == "table" and spec.Auto) then return "Auto" end
	local base = window._decorationBase
	return base and base.Style or "Auto"
end

local function animationName(speed)
	local best, diff = "Normal", math.huge
	for _, name in ipairs(ANIMATIONS) do
		local d = math.abs(ANIMATION_SPEED[name] - (tonumber(speed) or 1))
		if d < diff then best, diff = name, d end
	end
	return best
end

local function spaced(position)
	return (tostring(position):gsub("(%l)(%u)", "%1 %2"))
end

local function fontName(family)
	for _, name in ipairs(Util.FontPresets) do
		if Util.ResolveFont(name) == family then return name end
	end
	return nil
end

return function(window, opts)
	opts = opts or {}
	local lib = window.Library
	local FS = Config.FS
	local path = window.ConfigManager.Folder .. "/interface.json"
	local saveEnabled = opts.Save ~= false

	-- the developer's setup, used by "Reset"
	local defaults = {
		theme = Theme.CurrentName,
		font = Util.FontFamily,
		scale = window.ScaleMultiplier or 1,
		transparency = window.Transparency or 0,
		animation = animationName(Util.AnimationSpeed),
		toggleKey = window.ToggleKey and window.ToggleKey.Name or "RightShift",
		watermark = window._watermark ~= nil,
		keyList = window._keyList ~= nil,
		sounds = Sounds.Enabled,
		volume = math.floor(Sounds.Volume * 100 + 0.5),
		notifySound = "Default",
		uiSounds = Sounds.UI.Enabled,
		notifyPosition = Notify.Position,
		background = type(window._userBackground) == "string" and window._userBackground or "",
		backgroundTransparency = window._backgroundTransparency or 0.35,
		decorations = decorated(window:GetDecorations()),
		holidayStyle = styleLabel(styleOf(window)),
		snow = snowLabel(window:GetDecorations() and window:GetDecorations().Snow),
		lightMode = window:GetDecorations() and window:GetDecorations().Mode or "Twinkle",
		language = Locale.Chosen() or "Auto",
	}
	local notifyDefaults = {}
	for _, k in ipairs(NOTIFY_KEYS) do notifyDefaults[k] = Sounds.Notify[k] end
	notifyDefaults.Enabled = Sounds.Notify.Enabled

	-- saved choices ------------------------------------------------------------
	local prefs = {}
	if saveEnabled then
		local raw = FS.Read(path)
		if type(raw) == "string" and raw ~= "" then
			local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
			if ok and type(data) == "table" then prefs = data end
		end
	end

	local applying = false
	local saveQueued = false
	local function save()
		if not saveEnabled or applying or saveQueued then return end
		saveQueued = true
		task.delay(0.5, function()
			saveQueued = false
			if next(prefs) == nil then FS.Delete(path) return end -- nothing chosen (e.g. right after Reset)
			local ok, json = pcall(HttpService.JSONEncode, HttpService, prefs)
			if ok then FS.Write(path, json) end
		end)
	end
	local function set(key, value)
		if applying then return end
		prefs[key] = value
		save()
	end

	-- appliers -----------------------------------------------------------------
	local function applyAccent(hex, base)
		local color = Util.FromHex(hex)
		if not color then return end
		if base and base ~= "Custom" and Theme.Themes[base] then Theme.Set(base, true) end
		local palette = {}
		for k, v in pairs(Theme.Current) do palette[k] = v end
		palette.Accent = color
		lib:AddTheme("Custom", palette)
		lib:SetTheme("Custom")
	end

	local function applyNotifySound(name)
		if name == nil or name == "Default" then
			for k, v in pairs(notifyDefaults) do Sounds.Notify[k] = v end
		else
			for _, k in ipairs(NOTIFY_KEYS) do Sounds.Notify[k] = name end
			Sounds.Notify.Enabled = name ~= "None"
		end
	end

	-- decorations: true/false, snow: a SNOW_LABELS entry, mode: a light effect, styleName: a
	-- STYLE_LABELS entry (nil keeps each)
	local function applyHoliday(decorations, snow, mode, styleName)
		local current = window:GetDecorations()
		if decorations == nil then decorations = decorated(current) end
		if snow == nil then snow = snowLabel(current and current.Snow) end
		local base = window._decorationBase or {}
		local style = styleName and STYLE_VALUE[styleName]
		if style then
			local oldTheme = Seasonal.Presets[base.Style or "Christmas"] and Seasonal.Presets[base.Style or "Christmas"].Theme
			window._holidayStyle = style
			local resolved = style == "Auto" and Seasonal.Season() or style
			if not resolved then
				window:SetDecorations(false) -- "Auto" on a day without a holiday
				window._holidayStyle = style
				return
			end
			base = Seasonal.Normalize({ Style = resolved }) or base
			-- the theme came with the old holiday: switch it to the new one's
			if oldTheme and Theme.CurrentName == oldTheme and base.Theme and Theme.Themes[base.Theme] and base.Theme ~= oldTheme then
				lib:SetTheme(base.Theme)
			end
		end
		local preset = Seasonal.Presets[base.Style or "Christmas"] or {}
		local spec = {}
		for k, v in pairs(base) do spec[k] = v end
		spec.Lights, spec.Hat, spec.Holly = decorations, decorations, decorations
		-- the extras of the style come and go with the decorations
		spec.SnowCap = decorations and preset.SnowCap or false
		spec.Fireworks = decorations and preset.Fireworks or false
		spec.Countdown = decorations and preset.Countdown or false
		spec.Bats = decorations and preset.Bats or false
		spec.Snow = SNOW_LAYER[snow] or false
		if mode then spec.Mode = mode end
		spec.Auto = nil
		window:SetDecorations(spec)
		if window._holidayStyle == nil then window._holidayStyle = styleOf(window) end
	end

	local function setKeyList(on)
		if on and not window._keyList then
			window:KeybindList(opts.KeybindList)
		elseif not on and window._keyList then
			window:KeybindList(false)
		end
	end

	local function setWatermark(on)
		if on and not window._watermark then
			window:Watermark(opts.Watermark or {})
		elseif not on and window._watermark then
			window._watermark:Destroy()
		end
	end

	-- p holds only the values to apply
	local function applyValues(p)
		if p.language ~= nil then Locale.Set(p.language) end
		if p.theme ~= nil then
			if p.theme == "Custom" and p.accent then
				applyAccent(p.accent, p.baseTheme)
			elseif Theme.Themes[p.theme] then
				lib:SetTheme(p.theme)
			end
		end
		if p.font ~= nil then lib:SetFont(p.font) end
		if p.scale ~= nil then window:SetScale(p.scale) end
		if p.transparency ~= nil then window:SetTransparency(p.transparency) end
		if p.animation ~= nil then lib:SetAnimationSpeed(ANIMATION_SPEED[p.animation] or 1) end
		if p.toggleKey ~= nil then window:SetToggleKey(p.toggleKey) end
		if p.watermark ~= nil then setWatermark(p.watermark) end
		if p.keyList ~= nil then setKeyList(p.keyList) end
		if p.sounds ~= nil then Sounds.Enabled = p.sounds and true or false end
		if p.volume ~= nil then Sounds.SetVolume((tonumber(p.volume) or 50) / 100) end
		if p.notifySound ~= nil then applyNotifySound(p.notifySound) end
		if p.uiSounds ~= nil then Sounds.UI.Enabled = p.uiSounds and true or false end
		if p.notifyPosition ~= nil then lib:SetNotifyPosition(p.notifyPosition) end
		if p.background ~= nil then
			if p.background == "" then
				if window._userBackground then window:SetBackground(nil) end
			elseif p.background ~= window._backgroundSource then
				window:SetBackground(p.background, p.backgroundTransparency or window._backgroundTransparency)
			end
		end
		if p.backgroundTransparency ~= nil then window:SetBackgroundTransparency(p.backgroundTransparency) end
		if p.decorations ~= nil or p.snow ~= nil or p.lightMode ~= nil or p.holidayStyle ~= nil then
			applyHoliday(p.decorations, p.snow, p.lightMode, p.holidayStyle)
		end
		Sounds.Preload()
	end
	local function apply(p)
		applying = true
		local ok, err = pcall(applyValues, p)
		applying = false
		if not ok then warn("[VeltroxUI] settings: " .. tostring(err)) end
	end

	apply(prefs)

	-- page ---------------------------------------------------------------------
	local tabOpts = { Title = opts.Title or "Settings", Icon = opts.Icon or "settings", IconColor = opts.IconColor }
	local tab = opts.Category and opts.Category:Tab(tabOpts) or window:Tab(tabOpts)
	-- this page is the library's own: its words come in the player's language
	Locale.Builtin(tab)
	local function on(key) return opts[key] ~= false end
	local ui = {}

	if on("Appearance") then
		local sec = tab:Section({ Title = "Appearance", Icon = "palette" })
		ui.theme = sec:Dropdown({
			Title = "Theme", Values = lib:GetThemes(), Default = Theme.CurrentName,
			Callback = function(name)
				if not name then return end
				lib:SetTheme(name)
				if name ~= "Custom" then set("baseTheme", name) end
				set("theme", name)
			end,
		})
		-- keep the controls in step when the script changes the theme, and remember that choice
		local themeConn = lib:OnThemeChanged(function(name)
			if not ui.theme then return end
			ui.theme:Refresh(lib:GetThemes(), true)
			ui.theme:Set(name, true)
			if name ~= "Custom" then
				-- not while dragging the picker: that path always lands on "Custom"
				if ui.accent then ui.accent:Set(Theme.Get("Accent"), true) end
				if Theme.Themes[name] then set("baseTheme", name) end
				set("theme", name)
			end
		end)
		table.insert(window.Connections, themeConn)

		-- the picker fires while dragging; rebuild the theme at most every 0.12 s
		local latest, scheduled = nil, false
		ui.accent = sec:Colorpicker({
			Title = "Accent color", Desc = "Builds a 'Custom' theme from the current one",
			Default = Util.ToHex(Theme.Get("Accent")),
			Callback = function(color)
				latest = Util.ToHex(color)
				if scheduled then return end
				scheduled = true
				task.delay(0.12, function()
					scheduled = false
					if Theme.CurrentName ~= "Custom" then prefs.baseTheme = Theme.CurrentName end
					applyAccent(latest, prefs.baseTheme)
					set("accent", latest)
					set("theme", "Custom")
				end)
			end,
		})
		ui.font = sec:Dropdown({
			Title = "Font", Values = lib:GetFonts(), Default = fontName(Util.FontFamily) or "Builder Sans",
			Callback = function(name)
				if not name then return end
				lib:SetFont(name)
				set("font", name)
			end,
		})
	end

	if on("Holiday") then
		local sec = tab:Section({ Title = "Holiday", Icon = "snowflake" })
		local cfg = window:GetDecorations()
		ui.holidayStyle = sec:Dropdown({
			Title = "Season", Desc = "Auto picks the holiday from today's date",
			Values = STYLE_LABELS, Default = styleLabel(styleOf(window)),
			Callback = function(label)
				if not label then return end
				applyHoliday(nil, nil, nil, label)
				set("holidayStyle", label)
			end,
		})
		ui.decorations = sec:Toggle({
			Title = "Decorations", Desc = "String lights and the holiday's pictures on the corners",
			Default = decorated(cfg), FireOnStart = false,
			Callback = function(v)
				applyHoliday(v, nil)
				set("decorations", v)
			end,
		})
		ui.snow = sec:Dropdown({
			Title = "Snowfall", Desc = "Snow, leaves or hearts: in front of the menu, behind it or over the whole screen",
			Values = SNOW_LABELS, Default = snowLabel(cfg and cfg.Snow),
			Callback = function(label)
				if not label then return end
				applyHoliday(nil, label)
				set("snow", label)
			end,
		})
		ui.lightMode = sec:Dropdown({
			Title = "Light effect", Desc = "How the bulbs light up",
			Values = Seasonal.Modes, Default = cfg and cfg.Mode or "Twinkle",
			Callback = function(mode)
				if not mode then return end
				applyHoliday(nil, nil, mode)
				set("lightMode", mode)
			end,
		})
	end

	if on("Interface") then
		local sec = tab:Section({ Title = "Interface", Icon = "monitor" })
		local languages = { { Title = "Auto", Label = "Auto" } }
		for _, code in ipairs(Locale.List()) do table.insert(languages, { Title = code, Label = Locale.Names[code] }) end
		ui.language = sec:Dropdown({
			Title = "Language", Desc = "Auto uses your Roblox language",
			Values = languages, Default = Locale.Chosen() or "Auto", Search = false,
			Callback = function(code)
				if not code then return end
				Locale.Set(code)
				set("language", code)
			end,
		})
		ui.scale = sec:Slider({
			Title = "UI scale", Desc = "Make the window smaller or bigger", Min = 0.6, Max = 1.4, Step = 0.05,
			Default = window.ScaleMultiplier or 1,
			Callback = function(v) window:SetScale(v) set("scale", v) end,
		})
		ui.transparency = sec:Slider({
			Title = "Window transparency", Desc = "See the game through the window", Min = 0, Max = 0.8, Step = 0.05,
			Default = window.Transparency or 0,
			Callback = function(v) window:SetTransparency(v) set("transparency", v) end,
		})
		ui.animation = sec:Dropdown({
			Title = "Animations", Values = ANIMATIONS, Default = animationName(Util.AnimationSpeed),
			Callback = function(name)
				if not name then return end
				lib:SetAnimationSpeed(ANIMATION_SPEED[name] or 1)
				set("animation", name)
			end,
		})
		ui.toggleKey = sec:Keybind({
			Title = "Toggle UI key", Default = window.ToggleKey and window.ToggleKey.Name or "RightShift", KeyList = false,
			ChangedCallback = function(key)
				if not key then return end
				window:SetToggleKey(key)
				set("toggleKey", key)
			end,
		})
		ui.watermark = sec:Toggle({
			Title = "Watermark", Desc = "FPS, ping and time bar (drag it anywhere)", Default = window._watermark ~= nil,
			FireOnStart = false,
			Callback = function(v) setWatermark(v) set("watermark", v) end,
		})
		ui.keyList = not Util.IsMobile() and sec:Toggle({
			Title = "Keybind list", Desc = "Your keys and which are on, on screen (drag it anywhere)", Default = window._keyList ~= nil,
			FireOnStart = false,
			Callback = function(v) setKeyList(v) set("keyList", v) end,
		})
	end

	if on("Sounds") then
		local sec = tab:Section({ Title = "Sounds", Icon = "volume-2" })
		ui.sounds = sec:Toggle({
			Title = "Sounds", Desc = "Turn every sound on or off", Default = Sounds.Enabled, FireOnStart = false,
			Callback = function(v)
				Sounds.Enabled = v
				if v then Sounds.Preload() end
				set("sounds", v)
			end,
		})
		ui.volume = sec:Slider({
			Title = "Volume", Min = 0, Max = 100, Step = 1, Suffix = "%", Default = math.floor(Sounds.Volume * 100 + 0.5),
			Callback = function(v) Sounds.SetVolume(v / 100) set("volume", v) end,
		})
		local values = { "Default" }
		for _, name in ipairs(Sounds.Presets) do
			if name ~= "Click" and name ~= "Toggle" then table.insert(values, name) end
		end
		ui.notifySound = sec:Dropdown({
			Title = "Notification sound", Desc = "Default uses a different sound for each type",
			Values = values, Default = prefs.notifySound or "Default",
			Callback = function(name)
				if not name then return end
				applyNotifySound(name)
				Sounds.Preload()
				local preview = name == "Default" and notifyDefaults.Info or name
				Sounds.Play(preview, Sounds.Notify.Volume)
				set("notifySound", name)
			end,
		})
		ui.uiSounds = sec:Toggle({
			Title = "Click sounds", Desc = "Buttons, toggles, dropdowns and tabs", Default = Sounds.UI.Enabled,
			FireOnStart = false,
			Callback = function(v) lib:SetUISounds(v) set("uiSounds", v) end,
		})
	end

	if on("Notifications") then
		local sec = tab:Section({ Title = "Notifications", Icon = "bell" })
		ui.notifyPosition = sec:Dropdown({
			Title = "Position", Values = POSITIONS, Default = spaced(Notify.Position),
			Callback = function(v)
				if not v then return end
				local position = v:gsub("%s", "")
				lib:SetNotifyPosition(position)
				set("notifyPosition", position)
			end,
		})
		local row = sec:Group()
		for _, kind in ipairs({ "Info", "Success", "Warning", "Error" }) do
			row:Button({
				Title = kind, Center = true,
				Callback = function()
					lib:Notify({ Title = T(kind), Content = T(SAMPLE_NOTIFY[kind]), Type = kind, Duration = 3 })
				end,
			})
		end
	end

	if on("Background") then
		local sec = tab:Section({ Title = "Window background", Icon = "image", Opened = false })
		local source = type(window._userBackground) == "string" and window._userBackground or ""
		local transparency = window._backgroundTransparency or 0.35
		ui.background = sec:Input({
			Title = "Image or GIF", Desc = "Asset ID, image / GIF link (Discord too) or workspace file",
			Placeholder = "https://...", Default = source,
			Callback = function(text) source = text end,
		})
		ui.backgroundTransparency = sec:Slider({
			Title = "Image transparency", Min = 0, Max = 1, Step = 0.05, Default = transparency,
			Callback = function(v)
				transparency = v
				window:SetBackgroundTransparency(v)
				set("backgroundTransparency", v)
			end,
		})
		local row = sec:Group()
		row:Button({
			Title = "Apply", Icon = "check", Variant = "Primary",
			Callback = function()
				if source == "" then return end
				window:SetBackground(source, transparency)
				set("background", source)
			end,
		})
		row:Button({
			Title = "Remove", Icon = "x", Center = true,
			Callback = function()
				window:SetBackground(nil)
				set("background", "")
			end,
		})
	end

	if on("Configs") then
		local CM = window.ConfigManager
		local sec = tab:Section({ Title = "Configs", Icon = "save", Opened = false })
		local where = sec:Paragraph({
			Title = CM.Persistent and "Saved to disk" or "Memory only",
			Desc = CM.Persistent and T("Configs are stored in %s.", "<b>" .. CM.ConfigFolder .. "</b>")
				or "This executor has no file functions; configs last until you leave.",
			Icon = CM.Persistent and "folder" or "triangle-alert",
			Color = CM.Persistent and "Success" or "Warning",
		})
		if CM.Persistent and where then
			function where:_localize(tr)
				self.Desc = tr("Configs are stored in %s.", "<b>" .. CM.ConfigFolder .. "</b>")
				self.DescLabel.Text = self.Desc
			end
			Locale.Apply(where)
		end
		local name = "default"
		sec:Input({ Title = "Config name", Placeholder = "default", Default = name, Callback = function(t)
			if t ~= "" then name = t end
		end })
		local list = sec:Dropdown({ Title = "Saved configs", Values = CM:List(), Callback = function(v)
			if v then name = v end
		end })
		local function refresh() list:Refresh(CM:List(), true) end
		local row = sec:Group()
		row:Button({ Title = "Save", Icon = "save", Variant = "Primary", Callback = function()
			local ok, res = CM:Save(name)
			refresh()
			lib:Notify({ Title = T(ok and "Config saved" or "Save failed"), Content = tostring(res), Type = ok and "Success" or "Error", Duration = 3 })
		end })
		row:Button({ Title = "Load", Icon = "download", Center = true, Callback = function()
			local ok, res = CM:Load(name)
			lib:Notify({
				Title = T(ok and "Config loaded" or "Load failed"),
				Content = ok and T("%s values applied", tostring(res)) or tostring(res),
				Type = ok and "Success" or "Error", Duration = 3,
			})
		end })
		row:Button({ Title = "Delete", Icon = "trash-2", Variant = "Danger", Callback = function()
			CM:Delete(name)
			refresh()
			lib:Notify({ Title = T("Config deleted"), Content = name, Type = "Warning", Duration = 3 })
		end })
		sec:Toggle({
			Title = "Auto load", Desc = "Load the selected config when the script runs", Default = CM:GetAutoLoad() ~= nil,
			FireOnStart = false,
			Callback = function(v) CM:SetAutoLoad(v and name or nil) end,
		})
	end

	-- reset --------------------------------------------------------------------
	local function syncControls()
		local function quiet(el, value) if el and value ~= nil then pcall(el.Set, el, value, true) end end
		quiet(ui.theme, Theme.CurrentName)
		quiet(ui.accent, Theme.Get("Accent"))
		quiet(ui.font, fontName(Util.FontFamily) or "Builder Sans")
		quiet(ui.scale, window.ScaleMultiplier or 1)
		quiet(ui.transparency, window.Transparency or 0)
		quiet(ui.animation, animationName(Util.AnimationSpeed))
		quiet(ui.toggleKey, window.ToggleKey and window.ToggleKey.Name)
		quiet(ui.watermark, window._watermark ~= nil)
		quiet(ui.keyList, window._keyList ~= nil)
		quiet(ui.sounds, Sounds.Enabled)
		quiet(ui.volume, math.floor(Sounds.Volume * 100 + 0.5))
		quiet(ui.notifySound, "Default")
		quiet(ui.uiSounds, Sounds.UI.Enabled)
		quiet(ui.notifyPosition, spaced(Notify.Position))
		quiet(ui.background, defaults.background)
		quiet(ui.backgroundTransparency, defaults.backgroundTransparency)
		quiet(ui.holidayStyle, defaults.holidayStyle)
		quiet(ui.decorations, decorated(window:GetDecorations()))
		quiet(ui.snow, snowLabel(window:GetDecorations() and window:GetDecorations().Snow))
		quiet(ui.lightMode, window:GetDecorations() and window:GetDecorations().Mode or "Twinkle")
		quiet(ui.language, Locale.Chosen() or "Auto")
	end

	tab:Button({
		Title = "Reset settings", Desc = "Back to the defaults of this script", Icon = "rotate-ccw", Variant = "Danger",
		Callback = function()
			window:Dialog({
				Title = T("Reset settings?"),
				Content = T("Theme, font, sounds and the other choices on this page go back to their defaults."),
				Icon = "rotate-ccw",
				Buttons = {
					{ Title = T("Cancel") },
					{ Title = T("Reset"), Variant = "Danger", Callback = function()
						prefs = {}
						apply(defaults)
						syncControls()
						if saveEnabled then FS.Delete(path) end
						lib:Notify({ Title = T("Settings reset"), Content = T("Defaults restored."), Type = "Success", Duration = 3 })
					end },
				},
			})
		end,
	})

	if opts.Unload ~= false then
		tab:Button({
			Title = "Unload script", Desc = "Close the menu and stop everything the script runs", Icon = "power", Variant = "Danger",
			Callback = function()
				window:Dialog({
					Title = T("Unload the script?"),
					Content = T("The menu closes and its features stop. Run the script again to bring it back."),
					Icon = "power",
					Buttons = {
						{ Title = T("Cancel") },
						{ Title = T("Unload"), Variant = "Danger", Callback = function() lib:Unload() end },
					},
				})
			end,
		})
	end

	return tab
end
end

__VMODULES["Window/Window"] = function(require)
-- VeltroxUI / Window
-- Window shell: topbar (controls, title, version badge, drag), sidebar
-- (search, collapsible categories, icon-badge tabs, profile card) and content pages.

local Util = require("Core/Util")
local Sounds = require("Core/Sounds")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Config = require("Core/Config")
local Assets = require("Core/Assets")
local Container = require("Elements/Container")
local Base = require("Elements/Base")
local Locale = require("Core/Locale")
local HttpService = game:GetService("HttpService")

local UIS = Util.Services.UserInputService
local RunService = Util.Services.RunService
local Players = Util.Services.Players

local Window = {}
Window.__index = Window

local TOPBAR_H = 50
local SIDEBAR_W = 214
local COMPACT_W = 66 -- the sidebar with icons only

-- set at once (time 0) or tween
local function put(inst, t, props)
	if t <= 0 then
		for k, v in pairs(props) do inst[k] = v end
	else
		Util.Tween(inst, t, props)
	end
end

-- Tab ----------------------------------------------------------------------
local Tab = {}
Tab.__index = function(t, k)
	return Tab[k] or Container.Methods[k]
end

function Tab:RegisterElement(el)
	table.insert(self.SearchIndex, el)
end
function Tab:UnregisterElement(el)
	for i, e in ipairs(self.SearchIndex) do
		if e == el then table.remove(self.SearchIndex, i) break end
	end
end
function Tab:Select() self.Window:SelectTab(self) end
function Tab:SetTitle(t)
	self.Title = t
	self.TitleLabel.Text = Locale.For(self)(t)
end
-- search finds the words the player sees (in their language) and the original ones
local function shows(obj, q)
	if obj.Title and tostring(obj.Title):lower():find(q, 1, true) then return true end
	local label = obj.TitleLabel
	return typeof(label) == "Instance" and label.Text:lower():find(q, 1, true) ~= nil
end
function Tab:Matches(q)
	if q == "" then return true end
	if shows(self, q) then return true end
	for _, el in ipairs(self.SearchIndex) do
		if shows(el, q) then return true end
	end
	return false
end
function Tab:Lock(msg)
	self.Locked = true
	self.TabButton.BackgroundTransparency = 1
	self.TitleLabel.TextTransparency = 0.5
	if msg then self.LockMessage = msg end
end
function Tab:Unlock()
	self.Locked = false
	self.TitleLabel.TextTransparency = 0
end

local function createTab(window, parentList, opts, category)
	opts = opts or {}
	window._tabOrder = window._tabOrder + 1
	local tab = setmetatable({
		Type = "Tab",
		Title = tostring(opts.Title or "Tab"),
		Icon = opts.Icon,
		Window = window,
		Library = window.Library,
		Category = category,
		SearchIndex = {},
		Index = window._tabOrder,
		Locked = opts.Locked == true,
	}, Tab)

	-- sidebar button
	local btn = Util.New("TextButton", {
		Name = tab.Title, Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 40), LayoutOrder = window._tabOrder,
		ThemeTag = { BackgroundColor3 = "Element" }, Parent = parentList,
	})
	Util.Corner(12, btn)
	local stroke = Util.Stroke(btn, "Stroke", 1)
	local x = 12
	if opts.Icon then
		if opts.IconColor then
			local badge = Util.New("Frame", {
				AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(28, 28),
				BackgroundColor3 = typeof(opts.IconColor) == "Color3" and opts.IconColor or Color3.new(1, 1, 1), Parent = btn,
			})
			if type(opts.IconColor) == "string" then Theme.Bind(badge, { BackgroundColor3 = opts.IconColor }) end
			Util.Corner(8, badge)
			Util.New("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200)),
				Parent = badge,
			})
			tab.IconInstance = Icons.Create(opts.Icon, {
				Size = 16, Color = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = badge,
			})
			x = 44
		else
			tab.IconInstance = Icons.Create(opts.Icon, {
				Size = 18, Color = "SubText", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = btn,
			})
			tab.PlainIcon = true
			x = 38
		end
	end
	tab.TitleLabel = Util.Label({
		Text = Locale.U(tab.Title), TextSize = 15, Color = "SubText", Weight = Enum.FontWeight.Medium,
		Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -(x + 8), 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = btn,
	})
	tab.TabButton = btn
	tab.Stroke = stroke
	Locale.Track(tab)

	-- compact sidebar: only the icon (or the first letter), centred; the name shows on hover
	local iconHolder = tab.IconInstance and (opts.IconColor and tab.IconInstance.Parent or tab.IconInstance) or nil
	local iconX = iconHolder and iconHolder.Position.X.Offset or 0
	local letter
	function tab._compact(on)
		tab.TitleLabel.Visible = not on
		if iconHolder then
			local w = iconHolder.Size.X.Offset
			if w <= 0 then w = 18 end
			iconHolder.Position = UDim2.new(0, on and math.floor((COMPACT_W - 20 - w) / 2) or iconX, 0.5, 0)
		elseif on and not letter then
			local title = tostring(tab.Title)
			local ok, stop = pcall(utf8.offset, title, 2)
			letter = Util.Label({
				Text = title:sub(1, ok and stop and stop - 1 or 1):upper(), TextSize = 16,
				Weight = Enum.FontWeight.Bold, Color = "SubText", Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center, Parent = btn,
			})
		end
		if letter then letter.Visible = on end
	end
	Base.AttachTooltip(window.Library.ScreenGui, btn, function()
		return window.Compact and tab.TitleLabel.Text or nil
	end, window.Connections)

	-- page
	local page = Util.New("ScrollingFrame", {
		Name = tab.Title, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
		ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false,
		ThemeTag = { ScrollBarImageColor3 = "SubText" }, Parent = window.Pages,
	})
	Util.Padding(page, 14, 16, 16, 14)
	Util.List(page, 8)
	tab.Page = page
	tab.Holder = page

	local function renderSel(instant)
		local sel = window.CurrentTab == tab
		local t = instant and 0 or 0.2
		Util.Tween(btn, t, { BackgroundTransparency = sel and 0 or 1 })
		Util.Tween(stroke, t, { Transparency = sel and 0.94 or 1 })
		tab.TitleLabel.TextColor3 = sel and Theme.Get("Text") or Theme.Get("SubText")
		if tab.PlainIcon then Icons.SetColor(tab.IconInstance, sel and "Accent" or "SubText") end
	end
	tab._render = renderSel
	renderSel(true)

	btn.MouseEnter:Connect(function()
		if window.CurrentTab ~= tab then Util.Tween(btn, 0.15, { BackgroundTransparency = 0.6 }) end
	end)
	btn.MouseLeave:Connect(function()
		if window.CurrentTab ~= tab then Util.Tween(btn, 0.15, { BackgroundTransparency = 1 }) end
	end)
	btn.MouseButton1Click:Connect(function()
		if tab.Locked then
			window.Library:Notify({ Title = tab.TitleLabel.Text, Content = tab.LockMessage or Locale.T("This tab is locked."), Type = "Warning", Icon = "lock", Duration = 3 })
			return
		end
		if window.CurrentTab ~= tab then Sounds.PlayUI("Tab") end
		window:SelectTab(tab)
	end)

	table.insert(window.Tabs, tab)
	if window.Compact then tab._compact(true) end
	if not window.CurrentTab and not tab.Locked then window:SelectTab(tab) end
	return tab
end

-- Category -----------------------------------------------------------------
local Category = {}
Category.__index = Category

function Category:Tab(opts)
	local tab = createTab(self.Window, self.List, opts, self)
	table.insert(self.Tabs, tab)
	return tab
end
function Category:Open()
	self.Opened = true
	self.List.Visible = true
	Util.Tween(self.Chevron, 0.2, { Rotation = 180 })
end
function Category:Close()
	self.Opened = false
	self.List.Visible = false
	Util.Tween(self.Chevron, 0.2, { Rotation = 0 })
end
-- compact sidebar: the heading becomes a thin line and every tab shows
function Category:_compact(on)
	self.Header.Size = UDim2.new(1, 0, 0, on and 11 or 32)
	self.Label.Visible = not on
	self.Chevron.Visible = not on
	self.Line.Visible = on
	self.List.Visible = on or self.Opened
end

-- Window -------------------------------------------------------------------
function Window.new(library, opts)
	opts = opts or {}
	local self = setmetatable({}, Window)
	self.Library = library
	self.Title = opts.Title or "Veltrox Hub"
	self.Icon = opts.Icon
	self.Tabs = {}
	self.Categories = {}
	self._tabOrder = 0
	self.Connections = {}
	self.Visible = true
	self.Minimized = false
	self.ToggleKey = opts.ToggleKey or Enum.KeyCode.RightShift
	self.SidebarWidth = math.clamp(tonumber(opts.SidebarWidth) or SIDEBAR_W, 150, 340)
	self.Compact = false
	self.Snapping = opts.Snapping ~= false
	self.UnlockMouse = opts.UnlockMouse ~= false
	self.GlobalSearch = opts.GlobalSearch ~= false

	local size = opts.Size or UDim2.fromOffset(700, 470)
	self.Size = UDim2.fromOffset(math.max(size.X.Offset, 420), math.max(size.Y.Offset, 300))
	self.ScaleMultiplier = tonumber(opts.Scale) or 1

	local main = Util.New("Frame", {
		Name = "VeltroxWindow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = self.Size,
		BackgroundTransparency = 1,
		Parent = library.ScreenGui,
	})
	self.Main = main
	local uiScale = Util.New("UIScale", { Scale = 0.94, Parent = main })
	self.UIScale = uiScale

	local bg = Util.New("Frame", {
		Name = "Background", Size = UDim2.fromScale(1, 1), ZIndex = 1,
		ThemeTag = { BackgroundColor3 = "Background" }, Parent = main,
	})
	-- soft shadow: Roblox's own where the client has it (it follows the rounded corners and the
	-- minimized bar), else a picture below the background so it never tints the window
	self.Shadow = Util.NativeShadow(bg, { Transparency = 0.42, Blur = 32, Y = 12 })
	if not self.Shadow then
		self.Shadow = Util.New("ImageLabel", {
			Name = "Shadow", BackgroundTransparency = 1, Image = "rbxassetid://6014261993",
			ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.5, ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(49, 49, 450, 450), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 70, 1, 70), ZIndex = 0, Parent = main,
		})
	end
	Util.Corner(18, bg)
	Util.Stroke(bg, "Stroke", 0.9)
	-- optional background image (window option or the theme's BackgroundImage)
	local bgImage = Util.New("ImageLabel", {
		Name = "BackgroundImage", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop,
		ImageTransparency = 1, Visible = false, Parent = bg,
	})
	Util.Corner(18, bgImage)
	self.BackgroundImage = bgImage
	self.BackgroundFrame = bg

	local clip = Util.New("Frame", {
		Name = "Clip", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 2, Parent = main,
	})
	Util.Corner(18, clip)
	self.Clip = clip

	-- Topbar -----------------------------------------------------------------
	local topbar = Util.New("Frame", {
		Name = "Topbar", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, TOPBAR_H), Parent = clip,
	})
	self.Topbar = topbar
	local dots = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(0, 60, 1, 0), Parent = topbar,
	})
	Util.List(dots, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local function dot(color, glyph, order, fn)
		local d = Util.New("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = color, Size = UDim2.fromOffset(13, 13),
			LayoutOrder = order, Parent = dots,
		})
		Util.Round(d)
		local g = Util.New("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = glyph, TextSize = 10,
			FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold),
			TextColor3 = Color3.fromRGB(80, 20, 20), TextTransparency = 1, Parent = d,
		})
		d.MouseEnter:Connect(function() for _, c in ipairs(dots:GetChildren()) do local l = c:FindFirstChildOfClass("TextLabel") if l then Util.Tween(l, 0.12, { TextTransparency = 0.2 }) end end end)
		d.MouseLeave:Connect(function() for _, c in ipairs(dots:GetChildren()) do local l = c:FindFirstChildOfClass("TextLabel") if l then Util.Tween(l, 0.12, { TextTransparency = 1 }) end end end)
		d.MouseButton1Click:Connect(fn)
		return d, g
	end
	dot(Color3.fromRGB(255, 95, 87), "×", 1, function() self:Close() end)
	dot(Color3.fromRGB(254, 188, 46), "−", 2, function() self:Minimize() end)
	dot(Color3.fromRGB(40, 200, 64), "+", 3, function() self:Maximize() end)

	local titleRow = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(92, 0), Size = UDim2.new(1, -140, 1, 0), Parent = topbar,
	})
	Util.List(titleRow, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	self.TitleRow = titleRow
	if opts.Icon then
		Icons.Create(opts.Icon, { Size = 20, Color = "Accent", LayoutOrder = 1, Parent = titleRow })
	end
	self.TitleLabel = Util.Label({
		Text = tostring(self.Title), TextSize = 17, Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = titleRow,
	})
	if opts.Author then
		Util.New("Frame", { Size = UDim2.fromOffset(2, 18), LayoutOrder = 3, ThemeTag = { BackgroundColor3 = "Text" }, Parent = titleRow })
		self.AuthorLabel = Util.Label({
			Text = tostring(opts.Author), TextSize = 16, Weight = Enum.FontWeight.Medium, Color = "SubText",
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 4, Parent = titleRow,
		})
	end
	if opts.Version then
		local badge = Util.New("Frame", {
			Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 5,
			ThemeTag = { BackgroundColor3 = "Element" }, Parent = titleRow,
		})
		Util.Round(badge)
		Util.Stroke(badge, "Stroke", 0.92)
		Util.Padding(badge, 0, 11, 0, 9)
		Util.List(badge, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		Icons.Create(opts.VersionIcon or "sparkles", { Size = 14, Color = "Accent", Parent = badge })
		self.VersionLabel = Util.Label({
			Text = tostring(opts.Version or "v1.0"), TextSize = 13, Weight = Enum.FontWeight.Bold,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = badge,
		})
	end

	-- let go near a screen edge or the middle: it snaps there
	for _, c in ipairs(Util.MakeDraggable(topbar, main, nil, function()
		task.delay(0.1, function() self:_snap() end)
	end)) do table.insert(self.Connections, c) end

	-- the button that folds the sidebar to icons (and back)
	if opts.CompactButton ~= false then
		local fold = Util.New("TextButton", {
			Name = "Compact", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 1,
			ThemeTag = { BackgroundColor3 = "Element" }, Parent = topbar,
		})
		Util.Corner(9, fold)
		self.CompactIcon = Icons.Create("chevrons-left", {
			Size = 17, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = fold,
		})
		fold.MouseEnter:Connect(function() Util.Tween(fold, 0.12, { BackgroundTransparency = 0 }) end)
		fold.MouseLeave:Connect(function() Util.Tween(fold, 0.15, { BackgroundTransparency = 1 }) end)
		fold.MouseButton1Click:Connect(function()
			Sounds.PlayUI("Click")
			self:SetCompact(not self.Compact)
		end)
		self.CompactButton = fold
	end

	-- Sidebar ------------------------------------------------------------------
	local sidebar = Util.New("Frame", {
		Name = "Sidebar", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, TOPBAR_H),
		Size = UDim2.new(0, self.SidebarWidth, 1, -TOPBAR_H), ClipsDescendants = true, Parent = clip,
	})
	self.Sidebar = sidebar

	local search = Util.New("Frame", {
		Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 0, 40),
		ThemeTag = { BackgroundColor3 = "Element" }, Parent = sidebar,
	})
	Util.Corner(12, search)
	Util.Stroke(search, "Stroke", 0.95)
	Icons.Create("search", { Size = 18, Color = "SubText", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Parent = search })
	local searchBox = Util.New("TextBox", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -70, 1, 0), Text = "",
		ClearTextOnFocus = false, FontFace = Util.Font(), TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		ThemeTag = { TextColor3 = "Text", PlaceholderColor3 = "SubText" }, Parent = search,
	})
	self.SearchBox = searchBox
	self.SearchFrame = search
	-- x clears the search
	local clear = Util.New("TextButton", {
		Name = "Clear", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(24, 24), Visible = false, Parent = search,
	})
	Icons.Create("x", { Size = 15, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = clear })
	clear.MouseButton1Click:Connect(function() searchBox.Text = "" end)
	self.SearchClear = clear
	-- compact: the search box is a button that opens the sidebar and starts a search
	local searchHit = Util.New("TextButton", {
		Name = "Open", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		Visible = false, ZIndex = 3, Parent = search,
	})
	searchHit.MouseButton1Click:Connect(function()
		self:SetCompact(false)
		task.delay(0.05, function() searchBox:CaptureFocus() end)
	end)
	self.SearchHit = searchHit

	local profileEnabled = not (type(opts.Profile) == "table" and opts.Profile.Enabled == false) and opts.Profile ~= false
	local bottomInset = profileEnabled and 76 or 8

	local tabScroll = Util.New("ScrollingFrame", {
		Name = "Tabs", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 1, -(50 + bottomInset)), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = sidebar,
	})
	Util.Padding(tabScroll, 2, 10, 8, 10)
	Util.List(tabScroll, 4)
	self.TabList = tabScroll

	if profileEnabled then
		self:_buildProfile(sidebar, type(opts.Profile) == "table" and opts.Profile or {})
	end

	-- Content ------------------------------------------------------------------
	local content = Util.New("Frame", {
		Name = "Content", Position = UDim2.fromOffset(self.SidebarWidth, TOPBAR_H),
		Size = UDim2.new(1, -(self.SidebarWidth + 10), 1, -(TOPBAR_H + 10)), ClipsDescendants = true,
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = clip,
	})
	Util.Corner(14, content)
	self.Content = content
	local pages = Util.New("Frame", { Name = "Pages", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = content })
	self.Pages = pages

	-- drag the line between the sidebar and the page to make the sidebar wider or narrower;
	-- dragged far enough left it folds to icons
	if opts.SidebarResize ~= false then
		local grip = Util.New("TextButton", {
			Name = "SidebarGrip", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
			Position = UDim2.fromOffset(self.SidebarWidth - 5, TOPBAR_H), Size = UDim2.new(0, 10, 1, -(TOPBAR_H + 10)),
			ZIndex = 6, Parent = clip,
		})
		local line = Util.New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 2, 0.3, 0),
			BackgroundTransparency = 1, ZIndex = 6, ThemeTag = { BackgroundColor3 = "Accent" }, Parent = grip,
		})
		Util.Round(line)
		local dragging, startX, startW = false, 0, 0
		grip.MouseEnter:Connect(function() Util.Tween(line, 0.15, { BackgroundTransparency = 0.35 }) end)
		grip.MouseLeave:Connect(function() if not dragging then Util.Tween(line, 0.2, { BackgroundTransparency = 1 }) end end)
		table.insert(self.Connections, grip.InputBegan:Connect(function(input)
			if not Util.IsClick(input) then return end
			dragging, startX, startW = true, input.Position.X, self:_sidebarW()
			local c
			c = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					c:Disconnect()
					Util.Tween(line, 0.2, { BackgroundTransparency = 1 })
					self:_saveSidebar()
				end
			end)
		end))
		table.insert(self.Connections, UIS.InputChanged:Connect(function(input)
			if not dragging or not Util.IsMove(input) then return end
			local scale = math.max(self.UIScale.Scale, 0.1)
			local w = startW + (input.Position.X - startX) / scale
			if w < 118 then
				if not self.Compact then self:SetCompact(true, false, true) end
			else
				local most = math.clamp(self.Main.AbsoluteSize.X / scale - 320, 150, 340)
				self.SidebarWidth = math.clamp(w, 150, most)
				if self.Compact then self:SetCompact(false, true, true) else self:_layoutSidebar(true) end
			end
		end))
		self.SidebarGrip = grip
	end

	-- Resize grip: two short diagonal lines tucked inside the rounded corner, faint until hovered
	if opts.Resizable ~= false then
		local grip = Util.New("TextButton", {
			Name = "ResizeGrip", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(24, 24), ZIndex = 10, Parent = main,
		})
		local lines = {}
		-- distance of each line's centre from the corner along the diagonal, and its length
		for i, l in ipairs({ { 8.5, 5 }, { 12.5, 11 } }) do
			local line = Util.New("Frame", {
				Name = "Line" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -l[1], 1, -l[1]),
				Size = UDim2.fromOffset(l[2], 2), Rotation = -45, BackgroundTransparency = 0.6, BorderSizePixel = 0,
				ZIndex = 10, ThemeTag = { BackgroundColor3 = "SubText" }, Parent = grip,
			})
			Util.Round(line)
			table.insert(lines, line)
		end
		local function shade(alpha)
			for _, line in ipairs(lines) do Util.Tween(line, 0.15, { BackgroundTransparency = alpha }) end
		end
		grip.MouseEnter:Connect(function() shade(0.1) end)
		grip.MouseLeave:Connect(function() shade(0.6) end)
		self.ResizeGrip = grip
		for _, c in ipairs(Util.MakeResizable(grip, main, Vector2.new(520, 340))) do table.insert(self.Connections, c) end
	end

	-- Floating open button (shown when window is closed)
	local opener = Util.New("TextButton", {
		Name = "VeltroxOpen", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X,
		Visible = false, ThemeTag = { BackgroundColor3 = "Background" }, Parent = library.ScreenGui,
	})
	Util.Round(opener)
	Util.Stroke(opener, "Accent", 0.4, 1.5)
	Util.Padding(opener, 0, 16, 0, 12)
	Util.List(opener, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	Icons.Create(opts.Icon or "zap", { Size = 18, Color = "Accent", Parent = opener })
	local openLabel = Util.Label({
		TextSize = 14, Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = opener,
	})
	Locale.Bind(openLabel, "Text", "Open %s", Locale.U(self.Title))
	local openerMoved = false
	Locale.Bind(searchBox, "PlaceholderText", "Search")
	for _, c in ipairs(Util.MakeDraggable(opener, opener, function(pos)
		openerMoved = true
		self:_savePosition("Open", pos)
	end)) do table.insert(self.Connections, c) end
	opener.MouseButton1Down:Connect(function() openerMoved = false end)
	opener.MouseButton1Click:Connect(function()
		if not openerMoved then self:Open() end
	end)
	self.Opener = opener

	-- Search behaviour: the tabs that match stay in the sidebar, and the page lists every setting
	-- that matches (click one, or press Enter for the first, to jump to it)
	table.insert(self.Connections, searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local q = searchBox.Text:lower()
		clear.Visible = q ~= "" and not self.Compact
		self:_filter(q)
		if self.GlobalSearch then self:_showResults(q) end
	end))
	table.insert(self.Connections, searchBox.FocusLost:Connect(function(enter)
		if enter and self._firstResult then self:Reveal(self._firstResult) end
	end))

	-- Toggle key
	-- gameProcessed is ignored on purpose: Roblox marks Shift keys as processed (shift lock),
	-- so only a focused TextBox blocks the toggle key.
	table.insert(self.Connections, UIS.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard or input.KeyCode ~= self.ToggleKey then return end
		if UIS:GetFocusedTextBox() then return end
		self:Toggle()
	end))

	-- Config manager
	local cfg = type(opts.Config) == "table" and opts.Config or {}
	self.ConfigManager = Config.new(library, cfg.Folder or opts.Folder or tostring(self.Title):gsub("[^%w%-%_ ]", ""))
	self:_restorePosition("Open", opener)

	-- background image: window option first, theme image as fallback
	self._userBackground = opts.Background
	self._userBackgroundTransparency = opts.BackgroundImageTransparency
	self._contentTransparency = opts.ContentTransparency
	local function applyThemeBackground()
		local t = Theme.Current
		if self._userBackground then return end
		if t.BackgroundImage then
			self:SetBackground(t.BackgroundImage, t.BackgroundImageTransparency, true)
		elseif self._themeBackground then
			self:SetBackground(nil, nil, true)
		end
	end
	if opts.Background then
		self:SetBackground(opts.Background, opts.BackgroundImageTransparency)
	else
		applyThemeBackground()
	end
	local themeConn = Theme.OnChanged(applyThemeBackground)
	table.insert(self.Connections, { Disconnect = themeConn.Disconnect })

	if opts.Transparency then self:SetTransparency(opts.Transparency) end
	-- Christmas decorations: on by default in season (Seasonal.Default), Decorations = false turns them off
	self:SetDecorations(opts.Decorations)

	-- intro splash, then open animation
	if opts.Intro then
		self:_intro(type(opts.Intro) == "table" and opts.Intro or {}, opts)
	else
		Util.Tween(uiScale, 0.45, { Scale = self:_fitScale() }, Enum.EasingStyle.Back)
	end

	-- keep the window inside the screen on phones, tablets and when the game window is resized
	local function watchViewport()
		local cam = workspace.CurrentCamera
		if not cam then return end
		table.insert(self.Connections, cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if self.Visible and self.Main.Visible then
				Util.Tween(self.UIScale, 0.2, { Scale = self:_fitScale() })
			end
		end))
	end
	watchViewport()
	table.insert(self.Connections, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchViewport))
	-- KeybindList = true (or its options): the list of bound keys on screen from the start
	if opts.KeybindList then self:KeybindList(type(opts.KeybindList) == "table" and opts.KeybindList or nil) end

	-- the sidebar as the player left it (width, folded), else Compact = true folds it from the start
	local saved = self:_loadSpot("Sidebar")
	if type(saved) == "table" and tonumber(saved[1]) then
		self.SidebarWidth = math.clamp(tonumber(saved[1]), 150, 340)
		self:_layoutSidebar(true)
		if saved[2] == 1 then self:SetCompact(true, true, true) end
	elseif opts.Compact then
		self:SetCompact(true, true, true)
	end

	self:_watchMouse()
	return self
end

-- First-person games and shift lock keep the mouse locked in the middle of the screen, so the window
-- can't be clicked. While it is open the mouse is free (UnlockMouse = false leaves it to the game).
-- Only a mouse locked in the middle is freed: holding the right button to turn the camera still works.
function Window:_watchMouse()
	local name = "VeltroxMouse" .. tostring(math.random(1, 1e9))
	local modal = Util.New("TextButton", {
		Name = "MouseUnlock", Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), Parent = self.Main,
	})
	local shown = false -- we turned the game's hidden mouse icon on
	local function step()
		local want = self.UnlockMouse and self.Visible and self.Main.Visible and self.Main.Parent ~= nil
		modal.Modal = want and true or false
		if want then
			if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then UIS.MouseBehavior = Enum.MouseBehavior.Default end
			if not UIS.MouseIconEnabled then
				UIS.MouseIconEnabled = true
				shown = true
			end
		elseif shown then
			shown = false
			UIS.MouseIconEnabled = false
		end
	end
	local ok = pcall(function()
		RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, step)
	end)
	if not ok then
		local c = RunService.RenderStepped:Connect(step)
		table.insert(self.Connections, c)
	end
	table.insert(self.Connections, { Disconnect = function()
		pcall(function() RunService:UnbindFromRenderStep(name) end)
		if shown then pcall(function() UIS.MouseIconEnabled = false end) end
	end })
end

function Window:SetUnlockMouse(on)
	self.UnlockMouse = on and true or false
end

-- Sidebar --------------------------------------------------------------------
function Window:_sidebarW()
	return self.Compact and COMPACT_W or self.SidebarWidth
end

function Window:_layoutSidebar(instant)
	local w = self:_sidebarW()
	local t = instant and 0 or 0.22
	local sb, cs = self.Sidebar.Size, self.Content.Size
	put(self.Sidebar, t, { Size = UDim2.new(0, w, sb.Y.Scale, sb.Y.Offset) })
	put(self.Content, t, { Position = UDim2.fromOffset(w, TOPBAR_H), Size = UDim2.new(1, -(w + 10), cs.Y.Scale, cs.Y.Offset) })
	if self.SidebarGrip then put(self.SidebarGrip, t, { Position = UDim2.fromOffset(w - 5, TOPBAR_H) }) end
end

function Window:_saveSidebar()
	self:_saveSpot("Sidebar", { math.floor(self.SidebarWidth + 0.5), self.Compact and 1 or 0 })
end

-- SetCompact(true): the sidebar shows only the tab icons (their names on hover); false: back to full
function Window:SetCompact(on, instant, nosave)
	on = on and true or false
	self.Compact = on
	for _, tab in ipairs(self.Tabs) do if tab._compact then tab._compact(on) end end
	for _, cat in ipairs(self.Categories) do cat:_compact(on) end
	self.SearchBox.Visible = not on
	self.SearchHit.Visible = on
	self.SearchClear.Visible = not on and self.SearchBox.Text ~= ""
	if on and self.SearchBox.Text ~= "" then self.SearchBox.Text = "" end
	if self.ProfileTexts then
		self.ProfileTexts.Visible = not on
		self.ProfileAvatar.Position = UDim2.new(0, on and 4 or 10, 0.5, 0)
	end
	if self.CompactIcon then Util.Tween(self.CompactIcon, instant and 0 or 0.25, { Rotation = on and 180 or 0 }) end
	self:_layoutSidebar(instant)
	if not nosave then self:_saveSidebar() end
end

function Window:IsCompact() return self.Compact end

-- SetSidebarWidth(150 - 340): the sidebar's width when it isn't folded
function Window:SetSidebarWidth(w)
	self.SidebarWidth = math.clamp(tonumber(w) or SIDEBAR_W, 150, 340)
	self:_layoutSidebar()
	self:_saveSidebar()
end
function Window:GetSidebarWidth() return self:_sidebarW() end

-- Snapping -------------------------------------------------------------------
-- let go of the window near a screen edge: it lines up with that edge; near the middle: it centres
function Window:_snap()
	if not self.Snapping or self._maximized or not self.Main.Parent then return end
	local gui = self.Library.ScreenGui
	local gp, gs = gui.AbsolutePosition, gui.AbsoluteSize
	local p, size = self.Main.AbsolutePosition - gp, self.Main.AbsoluteSize
	local inset = 0
	pcall(function() inset = Util.Services.GuiService:GetGuiInset().Y end)
	local margin, near = 10, tonumber(self.SnapDistance) or 26
	local function axis(pos, len, room, low)
		if len > room - low - margin * 2 then return 0 end
		if pos < low + margin + near then return low + margin - pos end
		if pos + len > room - margin - near then return room - margin - (pos + len) end
		local mid = pos + len / 2 - (low + room) / 2
		if math.abs(mid) < near then return -mid end
		return 0
	end
	local dx = axis(p.X, size.X, gs.X, 0)
	local dy = axis(p.Y, size.Y, gs.Y, inset)
	if dx == 0 and dy == 0 then return end
	local pos = self.Main.Position
	Util.Tween(self.Main, 0.28, { Position = UDim2.new(pos.X.Scale, pos.X.Offset + dx, pos.Y.Scale, pos.Y.Offset + dy) }, Enum.EasingStyle.Quart)
end

function Window:SetSnapping(on) self.Snapping = on and true or false end

-- Screen buttons and labels (Window/Screen.lua) --------------------------------
function Window:ScreenButton(opts) return require("Window/Screen").Button(self, opts) end
function Window:ScreenLabel(opts) return require("Window/Screen").Label(self, opts) end

-- SetBackground(source | nil, imageTransparency?) - any asset source (id, URL, Discord link, workspace file)
function Window:SetBackground(src, transparency, fromTheme)
	local img = self.BackgroundImage
	if not fromTheme then self._userBackground = src end
	self._themeBackground = fromTheme and src ~= nil or nil
	if src == nil or src == "" then
		self._backgroundSource, self._backgroundLoaded = nil, false
		Util.Tween(img, 0.3, { ImageTransparency = 1 })
		task.delay(0.3, function()
			if not self._userBackground and not self._themeBackground then
				img.Visible = false
				Assets.Stop(img) -- stop GIF playback, free its frames
			end
		end)
		self._backgroundActive = false
		Util.Tween(self.Content, 0.3, { BackgroundTransparency = self:_contentAlpha() })
		return
	end
	img.Visible = true
	local target = tonumber(transparency) or 0.35
	self._backgroundTransparency = target
	if self._backgroundSource == src and self._backgroundLoaded then
		Util.Tween(img, 0.25, { ImageTransparency = target })
	else
		self._backgroundSource, self._backgroundLoaded = src, false
		Assets.Apply(img, src, "Image", function(ok)
			if ok and self._backgroundSource == src then
				self._backgroundLoaded = true
				Util.Tween(img, 0.4, { ImageTransparency = self._backgroundTransparency or target })
			end
		end)
	end
	self._backgroundActive = true
	Util.Tween(self.Content, 0.3, { BackgroundTransparency = self:_contentAlpha() })
end

-- content panel transparency: lets a background image show through, combined with the window transparency
function Window:_contentAlpha()
	local base = self._backgroundActive and (self._contentTransparency or 0.18) or 0
	local v = self.Transparency or 0
	return 1 - (1 - base) * (1 - v)
end

-- SetTransparency(0 - 0.9): 0 = solid window, higher = the game shows through the window panels
function Window:SetTransparency(v)
	v = math.clamp(tonumber(v) or 0, 0, 0.9)
	self.Transparency = v
	Util.Tween(self.BackgroundFrame, 0.2, { BackgroundTransparency = v })
	Util.Tween(self.Content, 0.2, { BackgroundTransparency = self:_contentAlpha() })
end

-- Change only the background image transparency (no reload)
function Window:SetBackgroundTransparency(v)
	self._backgroundTransparency = tonumber(v) or 0.35
	if self.BackgroundImage.Visible and self._backgroundLoaded then
		Util.Tween(self.BackgroundImage, 0.2, { ImageTransparency = self._backgroundTransparency })
	end
end

-- Loading screen shown before the window opens.
-- intro: { Title, Subtitle, Steps = { "Loading assets", ... }, Duration, Image, Blur = true }
function Window:_intro(intro, opts)
	local gui = self.Library.ScreenGui
	self.Main.Visible = false
	self._introRunning = true
	local alive = true
	local root = Util.New("Frame", {
		Name = "VeltroxIntro", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		ThemeTag = { BackgroundColor3 = "Overlay" }, ZIndex = 200, Parent = gui,
	})
	local blur = nil
	if intro.Blur ~= false then
		pcall(function()
			blur = Instance.new("BlurEffect")
			blur.Name = "VeltroxIntroBlur"
			blur.Size = 0
			blur.Parent = workspace.CurrentCamera
		end)
	end
	local function cleanup()
		alive = false
		self._introRunning = false
		if blur then blur:Destroy() blur = nil end
		if root.Parent then root:Destroy() end
	end
	table.insert(self.Connections, { Disconnect = cleanup })

	local group = Util.New("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 330),
		BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 201, Parent = root,
	})
	local scale = Util.New("UIScale", { Scale = 0.9, Parent = group })
	local LOGO_Y = 100

	local glow = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, LOGO_Y), Size = UDim2.fromOffset(170, 170),
		BackgroundTransparency = 0.88, ThemeTag = { BackgroundColor3 = "Accent" }, Parent = group,
	})
	Util.Round(glow)
	local glowScale = Util.New("UIScale", { Parent = glow })
	local track = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, LOGO_Y), Size = UDim2.fromOffset(136, 136),
		BackgroundTransparency = 1, Parent = group,
	})
	Util.Round(track)
	Util.Stroke(track, "Stroke", 0.9, 3)
	local ring = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, LOGO_Y), Size = UDim2.fromOffset(136, 136),
		BackgroundTransparency = 1, Parent = group,
	})
	Util.Round(ring)
	local ringStroke = Util.Stroke(ring, "Accent", 0, 3)
	local ringGradient = Util.New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.15),
			NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = ringStroke,
	})

	local logoSrc = intro.Image or opts.Logo
	if logoSrc then
		local logo = Util.New("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, LOGO_Y), Size = UDim2.fromOffset(96, 96),
			BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, Parent = group,
		})
		Util.Corner(26, logo)
		Assets.Apply(logo, logoSrc)
	else
		local holder = Util.New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, LOGO_Y), Size = UDim2.fromOffset(96, 96),
			ThemeTag = { BackgroundColor3 = "Element" }, Parent = group,
		})
		Util.Corner(26, holder)
		Icons.Create(opts.Icon or "zap", {
			Size = 46, Color = "Accent", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = holder,
		})
	end

	-- holidays: the season's picture on the logo (a Santa hat, a pumpkin...) and snow behind the splash
	local festive = self:GetDecorations()
	if festive then
		local Seasonal = require("Core/Seasonal")
		Seasonal.Safe(function()
			if festive.Hat then
				local c = Seasonal.Corners[festive.Left or "santa-hat"] or Seasonal.Corners["santa-hat"]
				Seasonal.Picture(festive.Left or "santa-hat", {
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -42, 0, LOGO_Y - 46), Size = UDim2.fromOffset(c.Size, c.Size),
					Rotation = c.Tilt + 2, ZIndex = 5, Parent = group,
				})
			end
			if festive.Snow then Seasonal.Snowfall(root, 46, 1, festive.Falling) end
		end)
	end

	Util.Label({
		Text = tostring(intro.Title or self.Title), TextSize = 26, Weight = Enum.FontWeight.Bold,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 190), Size = UDim2.new(1, -20, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = group,
	})
	local steps = intro.Steps
	if type(steps) ~= "table" or #steps == 0 then
		steps = { intro.Subtitle or Locale.T("Preparing interface"), Locale.T("Loading assets"), Locale.T("Applying theme"), Locale.T("Almost ready") }
	end
	local status = Util.Label({
		Text = tostring(steps[1]), TextSize = 14, Color = "SubText",
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 224), Size = UDim2.new(1, -20, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = group,
	})
	local bar = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 264), Size = UDim2.fromOffset(230, 5),
		ThemeTag = { BackgroundColor3 = "Toggle" }, Parent = group,
	})
	Util.Round(bar)
	local fill = Util.New("Frame", { Size = UDim2.fromScale(0, 1), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = bar })
	Util.Round(fill)
	Util.New("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) }),
		Parent = fill,
	})
	local percent = Util.Label({
		Text = "0%", TextSize = 12, Color = "SubText", Weight = Enum.FontWeight.SemiBold,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 278), Size = UDim2.fromOffset(80, 16),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = group,
	})

	local duration = math.max(tonumber(intro.Duration) or 2.4, 0.6)
	local fitScale = self:_fitScale()
	Util.Tween(root, 0.35, { BackgroundTransparency = 0.35 })
	Util.Tween(group, 0.4, { GroupTransparency = 0 })
	Util.Tween(scale, 0.5, { Scale = math.min(fitScale + 0.1, 1) }, Enum.EasingStyle.Back)
	if blur then Util.Tween(blur, 0.4, { Size = 14 }) end

	task.spawn(function()
		local start = os.clock()
		local stepIndex = 1
		while alive do
			local t = os.clock() - start
			local p = math.clamp(t / duration, 0, 1)
			local eased = 1 - (1 - p) ^ 3
			fill.Size = UDim2.fromScale(eased, 1)
			percent.Text = math.floor(eased * 100 + 0.5) .. "%"
			ringGradient.Rotation = (t * 300) % 360
			glowScale.Scale = 1 + math.sin(t * 3) * 0.05
			local want = math.min(#steps, math.floor(eased * #steps) + 1)
			if want ~= stepIndex then
				stepIndex = want
				status.TextTransparency = 1
				status.Text = tostring(steps[stepIndex])
				Util.Tween(status, 0.25, { TextTransparency = 0 })
			end
			if p >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		if not alive then return end
		task.wait(0.15)
		Util.Tween(group, 0.3, { GroupTransparency = 1 })
		Util.Tween(scale, 0.3, { Scale = math.min(fitScale + 0.18, 1.1) })
		Util.Tween(root, 0.35, { BackgroundTransparency = 1 })
		if blur then Util.Tween(blur, 0.35, { Size = 0 }) end
		self._introRunning = false
		if self.Visible and self.Main.Parent then
			-- read the scale now: saved settings (SetScale) may have changed it during the splash
			local fit = self:_fitScale()
			self.Main.Visible = true
			self.UIScale.Scale = fit * 0.9
			Util.Tween(self.UIScale, 0.45, { Scale = fit }, Enum.EasingStyle.Back)
		end
		task.wait(0.36)
		cleanup()
	end)
end

-- button colours in a dialog: background, text (nil background = see-through), outline
local DIALOG_STYLES = {
	Primary = { "Accent", "AccentText" }, Danger = { "Danger", "Knob" }, Success = { "Success", "Background" },
	Warning = { "Warning", "Background" }, Ghost = { nil, "Accent" }, Outline = { nil, "Text", true },
	Default = { "Element", "Text" }, Secondary = { "Element", "Text" },
}

-- Modal dialog inside the window.
-- opts: Title, Content, Icon, Color, OutsideClick (a click beside it closes it),
--       Buttons = { { Title, Icon, Variant = "Primary" | "Danger" | "Success" | "Warning" | "Ghost" | "Outline",
--                     Wait = seconds (can't be pressed until then, a bar fills meanwhile), Callback } }
function Window:Dialog(opts)
	opts = opts or {}
	local overlay = Util.New("TextButton", {
		Name = "Dialog", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 50, Parent = self.Clip,
	})
	Util.Corner(18, overlay)
	local card = Util.New("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 0),
		AutomaticSize = Enum.AutomaticSize.Y, GroupTransparency = 1, ZIndex = 51, Active = true,
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = overlay,
	})
	Util.Corner(18, card)
	Util.Stroke(card, "Stroke", 0.88)
	Util.NativeShadow(card, { Transparency = 0.5, Blur = 28, Y = 10 })
	local scale = Util.New("UIScale", { Scale = 0.9, Parent = card })
	Util.Padding(card, 20, 20, 18, 20)
	Util.List(card, 12)

	local head = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), ZIndex = 52, Parent = card })
	local x = 0
	if opts.Icon then
		local box = Util.New("Frame", {
			Size = UDim2.fromOffset(36, 36), BackgroundTransparency = 0.82, ZIndex = 52,
			ThemeTag = { BackgroundColor3 = opts.Color or "Accent" }, Parent = head,
		})
		Util.Corner(11, box)
		Icons.Create(opts.Icon, {
			Size = 18, Color = opts.Color or "Accent", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 53, Parent = box,
		})
		x = 48
	end
	Util.Label({
		Text = opts.Title and tostring(opts.Title) or Locale.T("Are you sure?"), TextSize = 18, Weight = Enum.FontWeight.Bold,
		Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x, 1, 0), ZIndex = 52, Parent = head,
	})
	if opts.Content then
		Util.Label({
			Text = tostring(opts.Content), TextSize = 14, Color = "SubText", Weight = Enum.FontWeight.Regular,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = 2,
			ZIndex = 52, Parent = card,
		})
	end

	local dialog = { Closed = false, Frame = card }
	if opts.OutsideClick then
		overlay.MouseButton1Click:Connect(function() dialog:Close() end)
	end
	function dialog:Close()
		if self.Closed then return end
		self.Closed = true
		overlay.Name = "ClosingDialog" -- what looks for the open dialog doesn't find this one
		Util.Tween(card, 0.18, { GroupTransparency = 1 })
		Util.Tween(scale, 0.18, { Scale = 0.94 })
		Util.Tween(overlay, 0.2, { BackgroundTransparency = 1 })
		task.delay(0.22, function() overlay:Destroy() end)
	end

	local buttons = opts.Buttons or { { Title = "OK", Variant = "Primary" } }
	local row = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 3, ZIndex = 52, Parent = card })
	local n = #buttons
	Util.List(row, 8, Enum.FillDirection.Horizontal)
	dialog.Buttons = {}
	for i, b in ipairs(buttons) do
		local style = DIALOG_STYLES[b.Variant or "Default"] or DIALOG_STYLES.Default
		local bgKey, fgKey = style[1], style[2]
		local btn = Util.New("TextButton", {
			Text = "", AutoButtonColor = false, Size = UDim2.new(1 / n, -8 * (n - 1) / n, 1, 0), LayoutOrder = i, ZIndex = 52,
			BackgroundTransparency = bgKey and 0 or 1, ThemeTag = { BackgroundColor3 = bgKey or "Element" }, Parent = row,
		})
		Util.Corner(11, btn)
		if style[3] then Util.Stroke(btn, "Stroke", 0.55, 1) end
		local c = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 54, Parent = btn })
		Util.List(c, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		if b.Icon then Icons.Create(b.Icon, { Size = 15, Color = fgKey, ZIndex = 55, Parent = c }) end
		local title = b.Title and tostring(b.Title) or Locale.T("OK")
		local label = Util.Label({
			Text = title, TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = fgKey,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, ZIndex = 55, Parent = c,
		})
		local wait = tonumber(b.Wait) or 0
		local ready = wait <= 0
		if not ready then
			-- a bar fills the button while it waits, with the seconds left after its name
			local fill = Util.New("Frame", {
				Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0.78, BackgroundColor3 = Color3.new(1, 1, 1),
				ZIndex = 53, Parent = btn,
			})
			Util.Corner(11, fill)
			label.TextTransparency = 0.45
			Util.Tween(fill, wait, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Linear)
			task.spawn(function()
				local start = os.clock()
				while not dialog.Closed do
					local left = wait - (os.clock() - start)
					if left <= 0 then break end
					label.Text = string.format("%s (%d)", title, math.ceil(left))
					task.wait(0.1)
				end
				ready = true
				label.Text = title
				Util.Tween(label, 0.2, { TextTransparency = 0 })
				Util.Tween(fill, 0.25, { BackgroundTransparency = 1 })
			end)
		end
		btn.MouseButton1Click:Connect(function()
			if not ready or dialog.Closed then return end
			dialog:Close()
			Util.SafeCall(b.Callback)
		end)
		dialog.Buttons[i] = btn
	end

	Util.Tween(overlay, 0.2, { BackgroundTransparency = 0.45 })
	Util.Tween(card, 0.25, { GroupTransparency = 0 })
	Util.Tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	return dialog
end

function Window:_buildProfile(sidebar, popts)
	local lp = Players and Players.LocalPlayer
	local card = Util.New("Frame", {
		Name = "Profile", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10),
		Size = UDim2.new(1, -20, 0, 58), ThemeTag = { BackgroundColor3 = "Element" }, Parent = sidebar,
	})
	Util.Corner(14, card)
	Util.Stroke(card, "Stroke", 0.95)

	local hideAvatar = popts.Anonymous == true
	local avatar = Util.New("ImageLabel", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(38, 38),
		Image = (lp and not hideAvatar) and ("rbxthumb://type=AvatarHeadShot&id=" .. tostring(lp.UserId) .. "&w=150&h=150") or "",
		ThemeTag = { BackgroundColor3 = "Content" }, Parent = card,
	})
	Util.Round(avatar)
	self.ProfileAvatar = avatar
	if hideAvatar then
		Icons.Create("user", { Size = 20, Color = "SubText", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = avatar })
	end
	local statusDot = Util.New("Frame", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 1, 1, 1), Size = UDim2.fromOffset(11, 11),
		ThemeTag = { BackgroundColor3 = popts.StatusColor or "Success" }, ZIndex = 2, Parent = avatar,
	})
	Util.Round(statusDot)
	Util.New("UIStroke", { Thickness = 2, ThemeTag = { Color = "Element" }, Parent = statusDot })

	local anonymous = popts.Anonymous == true
	local display = anonymous and Locale.T("Anonymous") or (lp and lp.DisplayName or Locale.T("Player"))
	local username = anonymous and "@hidden" or ("@" .. (lp and lp.Name or "player"))

	local texts = Util.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(58, 0), Size = UDim2.new(1, -66, 1, 0), Parent = card,
	})
	self.ProfileTexts = texts
	Util.List(texts, 1, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	self.ProfileName = Util.Label({
		Text = display, TextSize = 15, Weight = Enum.FontWeight.SemiBold, Size = UDim2.new(1, 0, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = texts,
	})
	local sub = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 2, Parent = texts })
	Util.List(sub, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	Util.Label({
		Text = username, TextSize = 12, Color = "SubText", AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0), Parent = sub,
	})
	self.ProfileStatus = Util.Label({
		Text = popts.Status and tostring(popts.Status) or "", TextSize = 12, Weight = Enum.FontWeight.SemiBold,
		Color = popts.StatusColor or "Success", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0),
		LayoutOrder = 2, Parent = sub,
	})
	if not popts.Status then Locale.Bind(self.ProfileStatus, "Text", "Online") end
	self.ProfileCard = card
end

function Window:SetStatus(text, colorKey)
	if self.ProfileStatus then
		Locale.Unbind(self.ProfileStatus, "Text")
		self.ProfileStatus.Text = tostring(text)
		if colorKey then Theme.Bind(self.ProfileStatus, { TextColor3 = colorKey }) end
	end
end

function Window:_filter(q)
	for _, tab in ipairs(self.Tabs) do
		tab.TabButton.Visible = tab:Matches(q)
	end
	for _, cat in ipairs(self.Categories) do
		local any = false
		for _, tab in ipairs(cat.Tabs) do if tab.TabButton.Visible then any = true end end
		cat.Frame.Visible = q == "" or any
		if q ~= "" then
			cat.List.Visible = true
		else
			cat.List.Visible = cat.Opened
		end
	end
end

-- an element hidden by its section or group (ShowWhen) can't be shown, so search skips it;
-- closed sections and other sub-tabs are fine: jumping opens them
local function hiddenByOwner(el)
	local c = el.Container
	while c and c.Type ~= "Tab" do
		local f = c.OwnerFrame or c.Frame
		if typeof(f) == "Instance" and not f.Visible then return true end
		c = c.Parent
	end
	return false
end

local function textOf(label)
	return typeof(label) == "Instance" and label.Text or ""
end

-- "Tab > Section > Sub-tab" for a search result
local function trail(el)
	local parts, c = {}, el.Container
	while c do
		local t = textOf(c.TitleLabel)
		if t ~= "" then table.insert(parts, 1, t) end
		if c.Type == "Tab" then break end
		c = c.Parent
	end
	return table.concat(parts, "  ›  ")
end

function Window:_resultsPanel()
	if self._results then return self._results end
	local panel = Util.New("ScrollingFrame", {
		Name = "SearchResults", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
		ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false, ZIndex = 5,
		ThemeTag = { ScrollBarImageColor3 = "SubText" }, Parent = self.Content,
	})
	Util.Padding(panel, 14, 16, 16, 14)
	Util.List(panel, 6)
	self._results = panel
	return panel
end

-- the settings from every tab that match q (titles first, then descriptions)
function Window:Search(q)
	q = tostring(q or ""):lower()
	local first, second = {}, {}
	if q == "" then return first end
	for _, tab in ipairs(self.Tabs) do
		if not tab.Locked then
			for _, el in ipairs(tab.SearchIndex) do
				if el.Frame and el.Frame.Parent and el.Frame.Visible and not hiddenByOwner(el) then
					local title = (tostring(el.Title or "") .. "\n" .. textOf(el.TitleLabel)):lower()
					if title:find(q, 1, true) then
						table.insert(first, el)
					elseif (tostring(el.Desc or "") .. "\n" .. textOf(el.DescLabel)):lower():find(q, 1, true) then
						table.insert(second, el)
					end
				end
			end
		end
	end
	for _, el in ipairs(second) do table.insert(first, el) end
	return first
end

function Window:_showResults(q)
	local panel = self:_resultsPanel()
	for _, c in ipairs(panel:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	self._firstResult = nil
	if q == "" then
		panel.Visible = false
		self.Pages.Visible = true
		return
	end
	panel.Visible = true
	self.Pages.Visible = false
	panel.CanvasPosition = Vector2.zero
	local found = self:Search(q)
	self._firstResult = found[1]
	if #found == 0 then
		Util.Label({
			Text = Locale.T("No results"), TextSize = 15, Color = "SubText", Size = UDim2.new(1, 0, 0, 60),
			TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6, Parent = panel,
		})
		return
	end
	for i, el in ipairs(found) do
		if i > 40 then break end
		local tab = el.Container
		while tab and tab.Type ~= "Tab" do tab = tab.Parent end
		local row = Util.New("TextButton", {
			Name = "Result", Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = i, ZIndex = 6,
			ThemeTag = { BackgroundColor3 = "Element" }, Parent = panel,
		})
		Util.Corner(12, row)
		Icons.Create(tab and tab.Icon or "search", {
			Size = 18, Color = "Accent", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), ZIndex = 7, Parent = row,
		})
		Util.Label({
			Text = textOf(el.TitleLabel) ~= "" and textOf(el.TitleLabel) or tostring(el.Title or ""), TextSize = 15,
			Weight = Enum.FontWeight.SemiBold, Position = UDim2.fromOffset(44, 8), Size = UDim2.new(1, -84, 0, 20),
			TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 7, Parent = row,
		})
		Util.Label({
			Text = trail(el), TextSize = 12, Color = "SubText", Position = UDim2.fromOffset(44, 28), Size = UDim2.new(1, -84, 0, 16),
			TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 7, Parent = row,
		})
		Icons.Create(i == 1 and "corner-down-left" or "chevron-right", {
			Size = 15, Color = "SubText", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), ZIndex = 7, Parent = row,
		})
		row.MouseEnter:Connect(function() Util.Tween(row, 0.12, { BackgroundColor3 = Theme.Get("ElementHover") }) end)
		row.MouseLeave:Connect(function() Util.Tween(row, 0.15, { BackgroundColor3 = Theme.Get("Element") }) end)
		row.MouseButton1Click:Connect(function()
			Sounds.PlayUI("Tab")
			self:Reveal(el)
		end)
	end
end

-- a short accent ring around the setting search jumped to
local function flash(frame)
	if frame:FindFirstChildWhichIsA("UIGridStyleLayout") then return end
	local ring = Util.New("Frame", {
		Name = "Found", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 30, Parent = frame,
	})
	Util.Corner(14, ring)
	local stroke = Util.New("UIStroke", {
		Thickness = 2, Color = Theme.Get("Accent"), ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = ring,
	})
	task.delay(1.8, function()
		Util.Tween(stroke, 0.9, { Transparency = 1 })
		task.delay(0.95, function() ring:Destroy() end)
	end)
end

-- Reveal(element | flag name): opens its tab (and section, sub-tab), scrolls to it and marks it
function Window:Reveal(el)
	if type(el) == "string" then el = self.Library.Flags[el] end
	if type(el) ~= "table" or not el.Frame or not el.Frame.Parent then return false end
	local chain, c = {}, el.Container
	while c and c.Type ~= "Tab" do
		table.insert(chain, 1, c)
		c = c.Parent
	end
	if not c or c.Window ~= self or c.Locked then return false end
	if self.SearchBox.Text ~= "" then self.SearchBox.Text = "" end
	if not self.Visible then self:Open() end
	if self.Minimized then self:Minimize() end
	self:SelectTab(c)
	for _, k in ipairs(chain) do
		if k.Reveal then pcall(k.Reveal, k) end
	end
	local page = c.Page
	task.delay(0.08, function()
		if not el.Frame.Parent then return end
		local scale = math.max(self.UIScale.Scale, 0.1)
		local y = (el.Frame.AbsolutePosition.Y - page.AbsolutePosition.Y) / scale + page.CanvasPosition.Y - 16
		Util.Tween(page, 0.35, { CanvasPosition = Vector2.new(0, math.max(0, y)) })
		flash(el.Frame)
	end)
	return true
end

function Window:Category(opts)
	opts = opts or {}
	self._tabOrder = self._tabOrder + 1
	local cat = setmetatable({
		Window = self, Title = opts.Title or "Category", Tabs = {}, Opened = opts.Opened ~= false,
	}, Category)
	local frame = Util.New("Frame", {
		Name = "Category", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = self._tabOrder, Parent = self.TabList,
	})
	Util.List(frame, 4)
	local header = Util.New("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Parent = frame,
	})
	cat.Header = header
	cat.Label = Util.Label({
		Text = Locale.U(cat.Title), TextSize = 14, Weight = Enum.FontWeight.SemiBold, Color = "Placeholder",
		Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -36, 1, 0), Parent = header,
	})
	cat.TitleLabel = cat.Label -- follows the language like tab titles (VeltroxUI:AddTranslations)
	Locale.Track(cat)
	cat.Line = Util.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -12, 0, 1),
		BorderSizePixel = 0, BackgroundTransparency = 0.85, Visible = false, ThemeTag = { BackgroundColor3 = "SubText" }, Parent = header,
	})
	cat.Chevron = Icons.Create("chevron-down", {
		Size = 15, Color = "Placeholder", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Parent = header,
	})
	cat.Chevron.Rotation = cat.Opened and 180 or 0
	local list = Util.New("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2, Visible = cat.Opened, Parent = frame,
	})
	Util.List(list, 4)
	cat.Frame, cat.List = frame, list
	header.MouseButton1Click:Connect(function()
		if self.Compact then return end
		if cat.Opened then cat:Close() else cat:Open() end
	end)
	table.insert(self.Categories, cat)
	if self.Compact then cat:_compact(true) end
	return cat
end
Window.Section = Window.Category

function Window:Tab(opts)
	return createTab(self, self.TabList, opts, nil)
end

-- A ready-made settings page (theme, font, scale, sounds, notifications, background, configs).
-- What the player changes is saved and restored on the next run. See Window/Settings.lua.
function Window:SettingsTab(opts)
	return require("Window/Settings")(self, opts)
end

-- Holiday decorations: string lights, corner pictures and snow (see Core/Seasonal.lua).
-- SetDecorations("Auto" | "Christmas" | "NewYear" | "Halloween" | "Valentine" | { Style, Lights, Snow, ... } | false)
-- nil = the default
function Window:SetDecorations(spec)
	local Seasonal = require("Core/Seasonal")
	if spec == nil then spec = Seasonal.Default end
	self._decorationSpec = spec
	if self._decorations then Seasonal.Safe(self._decorations.Destroy, self._decorations) end
	if self._openerDecorations then Seasonal.Safe(self._openerDecorations.Destroy, self._openerDecorations) self._openerDecorations = nil end
	-- a decoration that fails only warns: the window itself always opens
	self._decorations = Seasonal.Safe(Seasonal.Apply, self, spec)
	local cfg = self._decorations and self._decorations.Config or nil
	if cfg then self._decorationBase = cfg end
	Seasonal.Current = cfg or false
	-- a little hat on the open button too
	if cfg and cfg.Hat and self.Opener then
		self._openerDecorations = Seasonal.Safe(Seasonal.DecorateCard, self.Opener, nil,
			Seasonal.CardStyle(cfg, { Hat = true, Lights = false, Holly = false, SnowCap = false }), { Scale = 0.5 })
	end
	if self._watermark and self._watermark.Decorate then Seasonal.Safe(self._watermark.Decorate) end
	if self._keyList and self._keyList.Decorate then Seasonal.Safe(self._keyList.Decorate) end
	return self._decorations
end

-- the active decoration settings, or nil when none are showing
function Window:GetDecorations()
	return self._decorations and self._decorations.Config or nil
end

-- the midnight fireworks show, any time (when the New Year decorations are on)
function Window:Celebrate(seconds)
	if self._decorations and self._decorations.Celebrate then self._decorations:Celebrate(seconds) end
end

function Window:SelectTab(tab)
	if type(tab) == "number" then tab = self.Tabs[tab] end
	if not tab or tab == self.CurrentTab then return end
	local prev = self.CurrentTab
	self.CurrentTab = tab
	if prev then
		prev.Page.Visible = false
		prev._render(false)
	end
	tab._render(false)
	local page = tab.Page
	page.Position = UDim2.fromOffset(0, 14)
	page.Visible = true
	Util.Tween(page, 0.35, { Position = UDim2.fromOffset(0, 0) })
end

-- Scale that fits the window on the current screen (phones, tablets, small game windows).
function Window:_fitScale()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	if vp.X < 2 or vp.Y < 2 then vp = Vector2.new(1280, 720) end
	if self._maximized then return 1 end
	local size = self.Size
	local w, h = math.max(size.X.Offset, 1), math.max(size.Y.Offset, 1)
	local mult = self.ScaleMultiplier or 1
	local room = math.min((vp.X - 20) / w, (vp.Y - 20) / h)
	return math.clamp(math.min(room, mult, math.min(room, 1) * mult), 0.4, 1.5)
end

-- User scale on top of the automatic screen fit (e.g. 0.8 smaller, 1.2 bigger)
function Window:SetScale(multiplier)
	self.ScaleMultiplier = math.clamp(tonumber(multiplier) or 1, 0.5, 1.5)
	if self.Visible then Util.Tween(self.UIScale, 0.2, { Scale = self:_fitScale() }) end
end

function Window:Open()
	self.Visible = true
	self.Main.Visible = true
	self.Opener.Visible = false
	local fit = self:_fitScale()
	self.UIScale.Scale = fit * 0.94
	Util.Tween(self.UIScale, 0.35, { Scale = fit }, Enum.EasingStyle.Back)
end

function Window:Close()
	self.Visible = false
	Util.Tween(self.UIScale, 0.18, { Scale = self:_fitScale() * 0.92 })
	task.delay(0.16, function()
		if not self.Visible then self.Main.Visible = false end
	end)
	self.Opener.Visible = true
	self.Library:Notify({
		Title = Locale.T("%s hidden", Locale.U(self.Title)),
		Content = Locale.T("Press %s or use the Open button to restore.", Util.ShortKey(self.ToggleKey.Name)),
		Icon = "eye-off", Duration = 4,
	})
end

function Window:Toggle()
	if self.Visible then self:Close() else self:Open() end
end

-- Minimized, only the title bar shows. The sidebar and the page keep their full height while the
-- window closes over them (and opens again), so nothing that sits at their bottom, like the
-- profile card, slides up over the title bar; once closed they are hidden, and so is the resize grip.
function Window:Minimize()
	self.Minimized = not self.Minimized
	self._minimizeStep = (self._minimizeStep or 0) + 1
	local step = self._minimizeStep
	local function after(tw, fn)
		if tw then
			tw.Completed:Connect(function()
				if self._minimizeStep == step then fn() end
			end)
		else
			fn()
		end
	end
	local function body(fixed, height)
		self._bodyFixed = fixed
		local w = self:_sidebarW()
		if fixed then
			self.Sidebar.Size = UDim2.new(0, w, 0, height - TOPBAR_H)
			self.Content.Size = UDim2.new(1, -(w + 10), 0, height - TOPBAR_H - 10)
		else
			self.Sidebar.Size = UDim2.new(0, w, 1, -TOPBAR_H)
			self.Content.Size = UDim2.new(1, -(w + 10), 1, -(TOPBAR_H + 10))
		end
	end
	if self.Minimized then
		local size = self.Main.Size
		-- remember the full size, not a half-open one (minimize pressed again while it opens)
		if not self._bodyFixed then self._restoreSize = size end
		body(true, (self._restoreSize or self.Size).Y.Offset)
		if self.ResizeGrip then self.ResizeGrip.Visible = false end
		local tw = Util.Tween(self.Main, 0.3, { Size = UDim2.fromOffset(size.X.Offset, TOPBAR_H) })
		after(tw, function()
			self.Sidebar.Visible = false
			self.Content.Visible = false
		end)
	else
		local target = self._restoreSize or self.Size
		body(true, target.Y.Offset)
		self.Sidebar.Visible = true
		self.Content.Visible = true
		local tw = Util.Tween(self.Main, 0.3, { Size = target })
		after(tw, function()
			body(false)
			if self.ResizeGrip then self.ResizeGrip.Visible = true end
		end)
	end
end

function Window:Maximize()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
	if self.Minimized then self:Minimize() return end
	if self._maximized then
		self._maximized = false
		Util.Tween(self.Main, 0.3, { Size = self._preMax or self.Size, Position = self._prePos or UDim2.fromScale(0.5, 0.5) })
		Util.Tween(self.UIScale, 0.3, { Scale = self:_fitScale() })
	else
		self._maximized = true
		self._preMax, self._prePos = self.Main.Size, self.Main.Position
		Util.Tween(self.Main, 0.3, {
			Size = UDim2.fromOffset(math.min(vp.X - 40, 1100), math.min(vp.Y - 40, 720)),
			Position = UDim2.fromScale(0.5, 0.5),
		})
		Util.Tween(self.UIScale, 0.3, { Scale = 1 })
	end
end

-- Small info bar: title, FPS, ping and time. Draggable.
-- opts: Text, Icon, FPS = true, Ping = true, Time = true, Position = "TopLeft" | "TopRight"
function Window:Watermark(opts)
	opts = opts or {}
	if self._watermark then self._watermark:Destroy() end
	local gui = self.Library.ScreenGui
	local inset = 0
	pcall(function() inset = Util.Services.GuiService:GetGuiInset().Y end)
	local right = opts.Position == "TopRight"
	local bar = Util.New("Frame", {
		Name = "VeltroxWatermark", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 32),
		AnchorPoint = Vector2.new(right and 1 or 0, 0),
		Position = right and UDim2.new(1, -12, 0, inset + 8) or UDim2.fromOffset(12, inset + 8),
		BackgroundTransparency = 0.06, ThemeTag = { BackgroundColor3 = "Background" }, ZIndex = 150, Parent = gui,
	})
	Util.Corner(10, bar)
	Util.Stroke(bar, "Stroke", 0.88)
	Util.Padding(bar, 0, 12, 0, 10)
	Util.List(bar, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local accent = Util.New("Frame", { Size = UDim2.fromOffset(3, 14), ThemeTag = { BackgroundColor3 = "Accent" }, Parent = bar })
	Util.Round(accent)
	local icon = opts.Icon or self.Icon
	if icon then Icons.Create(icon, { Size = 16, Color = "Accent", LayoutOrder = 1, Parent = bar }) end
	local label = Util.Label({
		Text = "", TextSize = 13, Weight = Enum.FontWeight.Medium, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 151, Parent = bar,
	})
	local text = tostring(opts.Text or self.Title)
	local frames, last = 0, os.clock()
	local wm = { Frame = bar }
	function wm.Decorate()
		if wm.Decorations then wm.Decorations:Destroy() wm.Decorations = nil end
		local cfg = self:GetDecorations()
		if cfg and cfg.Hat and bar.Parent then
			local Seasonal = require("Core/Seasonal")
			wm.Decorations = Seasonal.DecorateCard(bar, nil,
				Seasonal.CardStyle(cfg, { Hat = true, Lights = false, Holly = false, SnowCap = false }), { Scale = 0.42 })
		end
	end
	pcall(wm.Decorate) -- a decoration that fails never stops the watermark
	local sub = Theme.Get("SubText"):ToHex()
	local function render(fps)
		local parts = { "<b>" .. text .. "</b>" }
		if opts.FPS ~= false then table.insert(parts, fps .. " fps") end
		if opts.Ping ~= false then
			local ok, ping = pcall(function() return Players.LocalPlayer:GetNetworkPing() end)
			table.insert(parts, (ok and math.floor(ping * 1000) or 0) .. " ms")
		end
		if opts.Time ~= false then table.insert(parts, os.date("%H:%M")) end
		label.Text = table.concat(parts, ' <font color="#' .. sub .. '">|</font> ')
	end
	render(0)
	local conn = RunService.Heartbeat:Connect(function()
		frames = frames + 1
		local now = os.clock()
		if now - last >= 0.5 then
			render(math.floor(frames / (now - last) + 0.5))
			frames, last = 0, now
		end
	end)
	local themeConn = Theme.OnChanged(function() sub = Theme.Get("SubText"):ToHex() end)
	local drags = Util.MakeDraggable(bar, bar, function(pos) self:_savePosition("Watermark", pos) end)
	self:_restorePosition("Watermark", bar)
	function wm:SetText(t) text = tostring(t) end
	function wm:SetVisible(v) bar.Visible = v and true or false end
	local owner = self
	function wm:Destroy()
		conn:Disconnect()
		themeConn.Disconnect()
		Util.Disconnect(drags)
		bar:Destroy()
		if owner._watermark == wm then owner._watermark = nil end
	end
	self._watermark = wm
	table.insert(self.Connections, { Disconnect = function() if bar.Parent then wm:Destroy() end end })
	return wm
end

-- a small panel listing the bound keys (toggles with a Keybind, keybinds) and whether each is on;
-- opts: Title, Position, Width. KeybindList(false) removes it.
function Window:KeybindList(opts)
	if self._keyList then self._keyList:Destroy() end
	if opts == false then return nil end
	-- phones and tablets without a keyboard have no keys to list (Mobile = true shows it anyway)
	if Util.IsMobile() and not (type(opts) == "table" and opts.Mobile) then return nil end
	return require("Window/KeyList")(self, opts)
end

-- Spots players drag things to (the open button, the watermark, the keybind list) come back the
-- next time, saved in <Config.Folder>/positions.json.
function Window:_positions()
	if self._posCache then return self._posCache end
	local data = {}
	local path = (self.ConfigManager and self.ConfigManager.Folder or "VeltroxUI") .. "/positions.json"
	local raw = Config.FS.Read(path)
	if type(raw) == "string" and raw ~= "" then
		local ok, t = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(t) == "table" then data = t end
	end
	self._posCache = { Path = path, Data = data }
	return self._posCache
end

function Window:_loadSpot(name)
	local ok, cache = pcall(self._positions, self)
	return ok and cache.Data[name] or nil
end

function Window:_restorePosition(name, frame)
	local p = self:_loadSpot(name)
	if type(p) ~= "table" or #p ~= 4 then return end
	local old = frame.Position
	frame.Position = UDim2.new(tonumber(p[1]) or 0, tonumber(p[2]) or 0, tonumber(p[3]) or 0, tonumber(p[4]) or 0)
	-- on a smaller screen than last time it may be off screen: then back to the usual spot
	task.defer(function()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize
		if not vp or not frame.Parent then return end
		local a, s = frame.AbsolutePosition, frame.AbsoluteSize
		if a.X + s.X * 0.5 < 0 or a.Y + s.Y * 0.5 < 0 or a.X + s.X * 0.5 > vp.X or a.Y + s.Y * 0.5 > vp.Y then
			frame.Position = old
		end
	end)
end

function Window:_savePosition(name, pos)
	self:_saveSpot(name, { pos.X.Scale, pos.X.Offset, pos.Y.Scale, pos.Y.Offset })
end

-- any small thing to keep in positions.json (the sidebar, which toggles have a screen button)
function Window:_saveSpot(name, value)
	if not self.ConfigManager then return end
	local cache = self:_positions()
	cache.Data[name] = value
	if cache.Queued then return end
	cache.Queued = true
	task.delay(0.6, function()
		cache.Queued = false
		local ok, json = pcall(HttpService.JSONEncode, HttpService, cache.Data)
		if ok then Config.FS.Write(cache.Path, json) end
	end)
end

function Window:SetTitle(t)
	self.Title = t
	self.TitleLabel.Text = tostring(t)
end
function Window:SetVersion(v) if self.VersionLabel then self.VersionLabel.Text = tostring(v) end end
function Window:SetToggleKey(key)
	if typeof(key) == "EnumItem" then self.ToggleKey = key
	elseif type(key) == "string" and Enum.KeyCode[key] then self.ToggleKey = Enum.KeyCode[key] end
end
function Window:SetTheme(name) return self.Library:SetTheme(name) end
function Window:Notify(o) return self.Library:Notify(o) end

function Window:Destroy()
	if self._decorations then pcall(self._decorations.Destroy, self._decorations) self._decorations = nil end
	if self._screenItems then
		for item in pairs(self._screenItems) do pcall(item.Destroy, item) end
	end
	Util.Disconnect(self.Connections)
	for _, tab in ipairs(self.Tabs) do
		for _, el in ipairs(tab.SearchIndex) do
			if el.OnDestroy then pcall(el.OnDestroy, el) end
			if el.Connections then Util.Disconnect(el.Connections) end
			if el.ThemeConns then for _, c in ipairs(el.ThemeConns) do c.Disconnect() end end
		end
	end
	self.Opener:Destroy()
	self.Main:Destroy()
	for i, w in ipairs(self.Library.Windows) do
		if w == self then table.remove(self.Library.Windows, i) break end
	end
end

return Window
end

return __vrequire("init")
