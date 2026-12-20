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
