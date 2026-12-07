-- VertoxUI / Core / Assets
-- Turns any media source into something Roblox can display or play:
--   12345 / "12345" / "rbxassetid://12345"        -> rbxassetid://12345
--   "rbxasset://", "rbxthumb://"                   -> unchanged
--   "https://..." (Discord CDN, GitHub raw, ...)   -> downloaded, cached, getcustomasset()
--   "MyFolder/song.mp3" (executor workspace file)  -> getcustomasset()
-- Remote and file sources need writefile + getcustomasset; without them Resolve returns nil.

local Assets = {}

Assets.Folder = "VertoxUI/assets"

local cache = {}     -- source -> content id
local pending = {}   -- source -> true while downloading

local function fn(name)
	local ok, v = pcall(function() return getfenv(0)[name] end)
	if ok and type(v) == "function" then return v end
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

local ExtByType = {
	["image/png"] = ".png", ["image/jpeg"] = ".jpg", ["image/jpg"] = ".jpg", ["image/gif"] = ".gif",
	["image/webp"] = ".webp", ["audio/mpeg"] = ".mp3", ["audio/mp3"] = ".mp3", ["audio/ogg"] = ".ogg",
	["application/ogg"] = ".ogg", ["audio/wav"] = ".wav", ["audio/x-wav"] = ".wav",
}

local function extension(url, contentType, kind)
	local path = url:gsub("[?#].*$", "")
	local ext = path:match("(%.%w%w?%w?%w?)$")
	if ext then return ext:lower() end
	if contentType then
		local t = contentType:lower():match("^[^;]+")
		if t and ExtByType[t] then return ExtByType[t] end
	end
	return kind == "audio" and ".mp3" or ".png"
end

local function download(url)
	local req = fn("request") or fn("http_request") or (syn and syn.request) or (http and http.request)
	if req then
		local ok, res = pcall(req, { Url = url, Method = "GET" })
		if ok and type(res) == "table" then
			local code = tonumber(res.StatusCode) or 200
			if code >= 200 and code < 300 and type(res.Body) == "string" and #res.Body > 0 then
				local headers = res.Headers or {}
				return res.Body, headers["Content-Type"] or headers["content-type"]
			end
			return nil, nil, "HTTP " .. tostring(res.StatusCode)
		end
	end
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if ok and type(body) == "string" and #body > 0 then return body end
	return nil, nil, "download failed"
end

-- Resolve(src, kind?) -> contentId | nil, error
-- kind: "image" | "audio" (only used to pick a file extension). May yield for remote sources.
function Assets.Resolve(src, kind)
	if src == nil or src == "" then return nil, "empty source" end
	if Assets.IsDirect(src) then return direct(src) end
	if type(src) ~= "string" then return nil, "unsupported source" end
	src = src:gsub("^%s+", ""):gsub("%s+$", "")
	if cache[src] then return cache[src] end

	local getcustomasset = fn("getcustomasset")
	if not getcustomasset then return nil, "this executor has no getcustomasset" end

	if pending[src] then
		local t = os.clock()
		while pending[src] and os.clock() - t < 20 do task.wait(0.05) end
		if cache[src] then return cache[src] end
		return nil, "download failed"
	end

	if Assets.IsRemote(src) then
		local writefile, isfile = fn("writefile"), fn("isfile")
		if not writefile then return nil, "this executor has no writefile" end
		pending[src] = true
		local path
		-- reuse a previous download of the same URL (signed Discord links keep their path)
		local key = src:gsub("[?#].*$", "")
		local okExisting = false
		for _, ext in ipairs({ ".png", ".jpg", ".mp3", ".ogg", ".wav", ".gif", ".webp" }) do
			local p = Assets.Folder .. "/" .. hash(key) .. ext
			if isfile and select(2, pcall(isfile, p)) == true then path, okExisting = p, true break end
		end
		if not okExisting then
			local body, ctype, err = download(src)
			if not body then
				pending[src] = nil
				return nil, err or "download failed"
			end
			path = Assets.Folder .. "/" .. hash(key) .. extension(src, ctype, kind)
			pcall(function()
				local mk, isf = fn("makefolder"), fn("isfolder")
				if mk then
					if not (isf and isf("VertoxUI")) then mk("VertoxUI") end
					if not (isf and isf(Assets.Folder)) then mk(Assets.Folder) end
				end
			end)
			local okW, errW = pcall(writefile, path, body)
			if not okW then
				pending[src] = nil
				return nil, "writefile failed: " .. tostring(errW)
			end
		end
		local okA, id = pcall(getcustomasset, path)
		pending[src] = nil
		if okA and type(id) == "string" and id ~= "" then
			cache[src] = id
			return id
		end
		return nil, "getcustomasset failed: " .. tostring(id)
	end

	-- local workspace file
	local isfile = fn("isfile")
	if isfile and select(2, pcall(isfile, src)) == true then
		local okA, id = pcall(getcustomasset, src)
		if okA and type(id) == "string" then
			cache[src] = id
			return id
		end
		return nil, "getcustomasset failed: " .. tostring(id)
	end
	return nil, "unknown source: " .. src
end

-- Apply a source to an ImageLabel/ImageButton property without blocking the caller.
function Assets.Apply(inst, src, prop, onDone)
	prop = prop or "Image"
	if Assets.IsDirect(src) then
		inst[prop] = direct(src)
		if onDone then onDone(true) end
		return
	end
	task.spawn(function()
		local id, err = Assets.Resolve(src, "image")
		if id and inst.Parent ~= nil then inst[prop] = id end
		if not id then warn("[VertoxUI] image '" .. tostring(src) .. "': " .. tostring(err)) end
		if onDone then onDone(id ~= nil, err) end
	end)
end

-- Animated image inside `frame` (Roblox cannot play GIFs, so animation is frame based):
--   { Frames = { src1, src2, ... }, FPS = 12 }                         -- separate images
--   { Sheet = src, Columns = 5, Rows = 4, Count = 20, FPS = 15 }       -- one spritesheet
-- Use tools/gif2sheet.py to turn a GIF into a spritesheet. Returns a controller with :Stop().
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

return Assets
