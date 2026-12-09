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
