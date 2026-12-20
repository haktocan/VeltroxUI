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
