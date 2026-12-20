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
