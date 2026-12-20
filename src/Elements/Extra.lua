-- VeltroxUI / Elements / Extra
-- Code block, Image, Progress bar and Discord invite card.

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

return Extra
