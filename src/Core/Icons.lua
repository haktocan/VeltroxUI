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
