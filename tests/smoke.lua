--[[
VeltroxUI smoke test. Run it in an executor before every release:

    getgenv().VeltroxSmoke = {
        Source = "VertoxTest/main.lua",   -- a file or a link (default: dist/main.lua on GitHub)
        Assets = "VertoxTest/seasonal/",  -- optional: a local copy of assets/seasonal
        Keep = false,                     -- leave the test window open afterwards
    }
    loadstring(readfile("VertoxTest/smoke.lua"))()

It opens a test window, goes through the key screen, every element, the hub tools (ShowWhen,
toggle keys, the keybind list, player lists), notifications, minimize, the settings page,
languages, saved positions, the holiday styles, the date logic and unloading, then prints PASS / FAIL for each check and returns
{ Passed = n, Failed = n, Failures = { ... } }. A VeltroxUI hub that is running closes (loading
the library again always closes the copy before it).

Key presses in the test go only to the library's own listeners, never to the game.

The key screen check uses its own folder (VeltroxSmokeTest) and removes it at the end; the saved
key of a real hub is never read out or changed (the test only checks that it stays the same).
]]

local cfg = getgenv().VeltroxSmoke or {}
local LogService = game:GetService("LogService")

local passed, failed, failures = 0, 0, {}
local function check(name, ok, detail)
	if ok then
		passed = passed + 1
		print("[smoke] PASS  " .. name)
	else
		failed = failed + 1
		local line = name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or "")
		table.insert(failures, line)
		warn("[smoke] FAIL  " .. line)
	end
end
local function try(name, fn)
	local ok, err = pcall(fn)
	if not ok then check(name, false, err) end
end
local function waitFor(fn, timeout)
	local t0 = os.clock()
	repeat
		local ok, v = pcall(fn)
		if ok and v then return v end
		task.wait(0.05)
	until os.clock() - t0 > (timeout or 5)
	return nil
end
-- runs the Lua handlers of a button's click (firesignal does nothing in some executors)
local function press(button)
	if not button then return false end
	local n = 0
	if getconnections then
		for _, c in ipairs(getconnections(button.MouseButton1Click)) do
			if c.Function then
				task.spawn(c.Function)
				n = n + 1
			end
		end
	end
	return n > 0
end
local function findText(root, pattern, class)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA(class or "TextLabel") and d.Text:find(pattern) then return d end
	end
	return nil
end
local function buttonWithText(root, text)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text == text then
			local b = d:FindFirstAncestorWhichIsA("GuiButton")
			if b then return b end
		end
	end
	return nil
end

-- warnings and errors that come from the library (the chunk is named "VeltroxUI")
local logged = {}
local logConn = LogService.MessageOut:Connect(function(msg, kind)
	if msg:find("%[smoke%]") then return end
	if (kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning) and msg:find("Veltrox") then
		table.insert(logged, msg)
	end
end)

-- 1. Load ---------------------------------------------------------------------------------------
local function source()
	local s = cfg.Source or "https://raw.githubusercontent.com/haktocan/VeltroxUI/main/dist/main.lua"
	if s:match("^https?://") then return game:HttpGet(s) end
	return readfile(s)
end
local lib
try("library loads", function()
	lib = loadstring(source(), "=VeltroxUI")()
	check("library loads", type(lib) == "table" and type(lib.Version) == "string", lib and lib.Version)
end)
if not lib then
	logConn:Disconnect()
	return { Passed = passed, Failed = failed, Failures = failures }
end
print("[smoke] VeltroxUI " .. tostring(lib.Version))
-- the checks look for English text, whatever language the player's Roblox is set to
pcall(function() lib:SetLanguage("en") end)
local S = lib.Seasonal
if cfg.Assets then S.BaseURL = cfg.Assets end

-- 2. Holiday dates ------------------------------------------------------------------------------
try("holiday dates", function()
	local cases = {
		{ 10, 23, nil }, { 10, 24, "Halloween" }, { 10, 31, "Halloween" }, { 11, 1, "Halloween" }, { 11, 2, nil },
		{ 12, 1, "Christmas" }, { 12, 25, "Christmas" }, { 12, 31, "NewYear" }, { 1, 1, "NewYear" },
		{ 1, 2, "Christmas" }, { 1, 6, "Christmas" }, { 1, 7, nil },
		{ 2, 9, nil }, { 2, 10, "Valentine" }, { 2, 14, "Valentine" }, { 2, 15, "Valentine" }, { 2, 16, "LunarNewYear" }, { 7, 15, nil },
	}
	local wrong = {}
	for _, c in ipairs(cases) do
		local got = S.Season({ year = 2026, month = c[1], day = c[2] })
		if got ~= c[3] then table.insert(wrong, ("%d/%d=%s"):format(c[2], c[1], tostring(got))) end
	end
	check("holiday on each date (" .. #cases .. " dates)", #wrong == 0, table.concat(wrong, ", "))

	-- holidays that move each year: Easter is worked out, the others come from Seasonal.Dates
	local moving = {
		{ 2026, 4, 1, nil }, { 2026, 4, 2, "Easter" }, { 2026, 4, 6, "Easter" }, { 2026, 4, 7, nil },
		{ 2027, 3, 25, "Easter" }, { 2027, 3, 29, "Easter" }, { 2027, 3, 30, nil },
		{ 2026, 2, 23, "LunarNewYear" }, { 2026, 2, 24, nil },
		{ 2027, 2, 5, "LunarNewYear" }, { 2027, 2, 12, "LunarNewYear" }, { 2027, 2, 13, "Valentine" },
		{ 2026, 3, 18, nil }, { 2026, 3, 19, "EidFitr" }, { 2026, 3, 22, "EidFitr" }, { 2026, 3, 23, nil },
		{ 2026, 5, 25, nil }, { 2026, 5, 26, "EidAdha" }, { 2026, 5, 30, "EidAdha" }, { 2026, 5, 31, nil },
		{ 2029, 2, 14, "EidFitr" }, { 2033, 1, 1, "NewYear" }, { 2033, 1, 3, "EidFitr" }, { 2033, 1, 5, "Christmas" },
		{ 2034, 12, 12, "EidFitr" }, { 2034, 12, 20, "Christmas" },
	}
	wrong = {}
	for _, c in ipairs(moving) do
		local got = S.Season({ year = c[1], month = c[2], day = c[3] })
		if got ~= c[4] then table.insert(wrong, ("%d-%d-%d=%s"):format(c[1], c[2], c[3], tostring(got))) end
	end
	check("moving holidays (" .. #moving .. " dates)", #wrong == 0, table.concat(wrong, ", "))
	local easter = {}
	for _, y in ipairs({ 2026, 2027, 2028, 2030, 2038 }) do
		local m, d = S.Easter(y)
		table.insert(easter, m .. "/" .. d)
	end
	easter = table.concat(easter, " ")
	check("Easter dates", easter == "4/5 3/28 4/16 4/21 4/25", easter)

	-- the countdown reaches 0 exactly at local midnight
	local now = S.Now()
	local left, _, newYearDay = S.NewYearClock(now)
	local d = os.date("*t", now)
	local midnight = newYearDay and now - (d.hour * 3600 + d.min * 60 + d.sec) or now + left
	local before = S.NewYearClock(midnight - 5 * 3600)
	local m = os.date("*t", midnight)
	check("countdown: 5 hours before midnight", math.abs(before - 5 * 3600) <= 1, before)
	check("countdown ends at 00:00 on 1 January", m.month == 1 and m.day == 1 and m.hour == 0 and m.min == 0,
		("%d/%d %02d:%02d"):format(m.day, m.month, m.hour, m.min))
	local _, _, after = S.NewYearClock(midnight + 60)
	check("greeting after midnight", after == true)

	-- styles and older settings tables
	local h = S.Normalize("Halloween")
	check("Halloween style", h and h.Left == "pumpkin" and h.Right == "web" and h.Falling == "leaves" and h.Bats == true)
	local v = S.Normalize("Valentine")
	check("Valentine's style", v and v.Left == "heart-bow" and v.Falling == "hearts")
	local n = S.Normalize("NewYear")
	check("New Year style", n and n.Fireworks and n.Countdown and n.Left == "santa-hat")
	local e = S.Normalize("Easter")
	check("Easter style", e and e.Left == "egg" and e.Right == "bunny" and e.Falling == "petals" and e.Theme == "Spring")
	local l = S.Normalize("LunarNewYear")
	check("Lunar New Year style", l and l.Left == "lantern" and l.Right == "blossom" and l.Fireworks == true and l.Theme == "Lunar")
	local f, a = S.Normalize("EidFitr"), S.Normalize("EidAdha")
	check("Eid styles", f and a and f.Left == "crescent" and a.Right == "fanoos" and a.Falling == "stars" and f.Theme == "Eid")
	check("1.5.0 'all off' table stays off", S.Normalize({ Lights = false, Hat = false, Holly = false, Snow = false }) == nil)
	check("Decorations = false", S.Normalize(false) == nil)
end)

-- 3. Key screen (own folder) --------------------------------------------------------------------
local KEY_FOLDER = "VeltroxSmokeTest"
local KEY_FILE = KEY_FOLDER .. "/key.txt"
local OTHER_KEYS = { "VeltroxUI/key.txt", "VeltroxHub/key.txt" }
local function snapshot()
	local t = {}
	for _, path in ipairs(OTHER_KEYS) do t[path] = isfile(path) and readfile(path) or false end
	return t
end
local keysBefore = snapshot()
if isfile(KEY_FILE) then delfile(KEY_FILE) end

local win
local keyOpts = { Key = { "SMOKE-KEY" }, SaveKey = true, Folder = KEY_FOLDER, Note = "Smoke test" }
task.spawn(function()
	local ok, err = pcall(function()
		win = lib:CreateWindow({
			Title = "Smoke Test", Author = "VeltroxUI", Icon = "flask-conical", Size = UDim2.fromOffset(640, 420),
			Profile = false, Intro = false, Decorations = cfg.Decorations, KeySystem = keyOpts, Folder = KEY_FOLDER,
		})
	end)
	if not ok then check("CreateWindow", false, err) end
end)
try("key screen", function()
	local overlay = waitFor(function() return lib.ScreenGui:FindFirstChild("VeltroxKeySystem") end, 5)
	check("key screen opens", overlay ~= nil)
	if not overlay then return end
	if S.Resolve(cfg.Decorations) then
		check("key screen decorations", waitFor(function() return overlay:FindFirstChild("VeltroxDecorations", true) end, 2) ~= nil)
	end
	local box = overlay:FindFirstChildWhichIsA("TextBox", true)
	local verify = buttonWithText(overlay, "Verify")
	check("key box and Verify button", box ~= nil and verify ~= nil)
	if not (box and verify) then return end
	box.Text = "WRONG-KEY"
	check("Verify can be pressed", press(verify), "getconnections is missing")
	check("wrong key is refused", waitFor(function() return findText(overlay, "[Ii]nvalid") end, 3) ~= nil and overlay.Parent ~= nil)
	check("wrong key is not saved", not isfile(KEY_FILE))
	box.Text = "SMOKE-KEY"
	press(verify)
	check("right key opens the window", waitFor(function() return win end, 6) ~= nil)
	check("key screen closes", waitFor(function() return overlay.Parent == nil end, 3) ~= nil)
	check("key saved in the test folder", isfile(KEY_FILE) and readfile(KEY_FILE) == "SMOKE-KEY")

	-- the next run accepts the saved key without asking
	local result
	task.spawn(function() result = { lib:KeySystem(keyOpts) } end)
	local asked = waitFor(function() return lib.ScreenGui:FindFirstChild("VeltroxKeySystem") end, 1.5)
	check("saved key is accepted without asking", not asked and result and result[1] == true)
	if asked then
		local close = asked:FindFirstChild("Close", true)
		if close and close:IsA("GuiButton") then press(close) end
	end
end)
pcall(function()
	if isfile(KEY_FILE) then delfile(KEY_FILE) end
	if isfolder(KEY_FOLDER) and delfolder then delfolder(KEY_FOLDER) end
end)
do
	local now, same = snapshot(), true
	for _, path in ipairs(OTHER_KEYS) do
		if now[path] ~= keysBefore[path] then same = false end
	end
	check("saved keys of other hubs untouched", same)
end
if not win then
	check("test window", false, "no window, the remaining checks are skipped")
	logConn:Disconnect()
	pcall(function() lib:Destroy() end)
	return { Passed = passed, Failed = failed, Failures = failures }
end

-- 4. Elements -----------------------------------------------------------------------------------
try("elements", function()
	local tab = win:Tab({ Title = "Smoke", Icon = "flask-conical" })
	local sec = tab:Section({ Title = "Elements", Icon = "box" })
	local got = {}
	local btn = sec:Button({ Title = "Button", Callback = function() got.button = (got.button or 0) + 1 end })
	press(btn.Hit)
	check("button click", waitFor(function() return got.button == 1 end, 1))
	btn:Fire()
	check("button :Fire()", waitFor(function() return got.button == 2 end, 1))

	local tg = sec:Toggle({ Title = "Toggle", Default = false, Callback = function(v) got.toggle = v end })
	tg:Set(true)
	check("toggle :Set", got.toggle == true and tg:Get() == true)
	press(tg.Hit)
	check("toggle click", waitFor(function() return got.toggle == false end, 1) and tg:Get() == false)

	local sl = sec:Slider({ Title = "Slider", Min = 0, Max = 100, Default = 10, Callback = function(v) got.slider = v end })
	sl:Set(55)
	check("slider :Set", got.slider == 55 and sl:Get() == 55)
	sl:Set(500)
	check("slider stays in range", sl:Get() == 100, sl:Get())

	local dd = sec:Dropdown({ Title = "Dropdown", Values = { "A", "B", "C" }, Default = "A", Callback = function(v) got.dropdown = v end })
	dd:Set("B")
	check("dropdown :Set", got.dropdown == "B" and dd:Get() == "B")
	local md = sec:Dropdown({ Title = "Multi", Values = { "A", "B", "C" }, Multi = true, Default = {} })
	md:Set({ "A", "C" })
	local mv = md:Get()
	check("multi dropdown", type(mv) == "table" and #mv == 2 and mv[1] == "A" and mv[2] == "C")

	local inp = sec:Input({ Title = "Input", Callback = function(v) got.input = v end })
	inp:Set("hello")
	check("input :Set", got.input == "hello" and inp:Get() == "hello")
	local kb = sec:Keybind({ Title = "Keybind", Default = "F" })
	kb:Set("G")
	check("keybind :Set", kb:Get() == "G", kb:Get())
	local cp = sec:Colorpicker({ Title = "Color", Default = Color3.fromRGB(255, 0, 0) })
	cp:Set(Color3.fromRGB(0, 255, 0))
	local c = cp:Get()
	check("colorpicker :Set", typeof(c) == "Color3" and c.G > 0.9 and c.R < 0.1)
	local para = sec:Paragraph({ Title = "Paragraph", Content = "Text" })
	check("paragraph", para ~= nil)
	win:SelectTab(tab)
	check("select tab", win.CurrentTab == tab)
end)

-- 4b. Hub tools ---------------------------------------------------------------------------------
-- fake key presses for the library's own listeners only (the game never sees them)
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
local function libraryHandlers(signal)
	local out = {}
	if not getconnections then return out end
	for _, c in ipairs(getconnections(signal)) do
		local f = c.Function
		if f then
			local ok, src = pcall(debug.info, f, "s")
			if ok and src == "VeltroxUI" then table.insert(out, f) end
		end
	end
	return out
end
local function pressKey(key, down)
	local input = { UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode[key],
		UserInputState = down and Enum.UserInputState.Begin or Enum.UserInputState.End }
	for _, f in ipairs(libraryHandlers(down and UIS.InputBegan or UIS.InputEnded)) do pcall(f, input, false) end
end
local function tap(key) pressKey(key, true) pressKey(key, false) end

try("hub tools", function()
	local tab = win:Tab({ Title = "Hub", Icon = "wrench" })
	-- ShowWhen
	local fly = tab:Toggle({ Title = "Smoke Fly", Flag = "SmokeFly", Keybind = "F8" })
	local speed = tab:Slider({ Title = "Smoke speed", Min = 1, Max = 10, Default = 5, ShowWhen = fly })
	local mode = tab:Dropdown({ Title = "Smoke mode", Values = { "Walk", "Teleport" }, Default = "Walk" })
	local tpb = tab:Button({ Title = "Smoke teleport", ShowWhen = { mode, "Teleport" } })
	local extras = tab:Section({ Title = "Smoke extras", ShowWhen = "SmokeFly" })
	local custom = tab:Label({ Title = "Smoke custom", ShowWhen = function() return speed:Get() > 7 end })
	check("ShowWhen: hidden while the toggle is off", not speed.Frame.Visible and not extras.Frame.Visible)
	check("ShowWhen: hidden until the dropdown matches", not tpb.Frame.Visible)
	fly:Set(true)
	check("ShowWhen: shown with the toggle (and by flag name)", waitFor(function() return speed.Frame.Visible and extras.Frame.Visible end, 1))
	mode:Set("Teleport")
	check("ShowWhen: shown when the dropdown matches", waitFor(function() return tpb.Frame.Visible end, 1))
	speed:Set(9)
	check("ShowWhen: a function", waitFor(function() return custom.Frame.Visible end, 1))

	-- toggle keys
	if UIS.KeyboardEnabled then check("toggle shows its key", fly.Frame:FindFirstChild("Key") ~= nil) end
	tap("F8")
	check("toggle key switches it", waitFor(function() return fly:Get() == false end, 1))
	check("ShowWhen follows the key", waitFor(function() return not speed.Frame.Visible end, 1))
	local hold = tab:Toggle({ Title = "Smoke hold", Keybind = "F9", KeybindMode = "Hold" })
	pressKey("F9", true)
	check("hold key: on while held", hold:Get() == true)
	pressKey("F9", false)
	check("hold key: off when released", hold:Get() == false)
	local pick = tab:Toggle({ Title = "Smoke pick", Keybind = true })
	check("Keybind = true starts without a key", pick:GetKeybind() == nil)
	local pill = pick.Frame:FindFirstChild("Key")
	if pill then
		press(pill)
		task.wait()
		tap("F10")
		check("key picked from the pill", pick:GetKeybind() == "F10", pick:GetKeybind())
	end
	pick:SetKeybind("F7")
	tap("F7")
	check("SetKeybind", pick:Get() == true)
	local keyFlag = lib.Flags["SmokeFly/Key"]
	check("configs keep the key", keyFlag ~= nil and keyFlag:Get() == "F8")

	-- keybind list
	local kl = win:KeybindList()
	local function rowFor(title)
		for _, r in ipairs(kl.Frame.Rows:GetChildren()) do
			if r:IsA("Frame") and findText(r, "^" .. title .. "$") then return r end
		end
	end
	check("keybind list shows the keys", waitFor(function() return rowFor("Smoke Fly") and rowFor("Smoke hold") and rowFor("Smoke pick") end, 1))
	fly:Set(true)
	check("keybind list shows the state", waitFor(function()
		local r = rowFor("Smoke Fly")
		return r and findText(r, "^ON$") ~= nil
	end, 1))
	win:KeybindList(false)
	check("keybind list removed", win._keyList == nil and kl.Frame.Parent == nil)

	-- player and team lists
	local everyone = tab:Dropdown({ Title = "Smoke players", Values = "Players", IncludeSelf = true })
	check("player list", #everyone.Values == #Players:GetPlayers(), #everyone.Values)
	everyone:Set(Players.LocalPlayer.Name)
	check("player list: GetPlayer", everyone:GetPlayer() == Players.LocalPlayer)
	local others = tab:Dropdown({ Title = "Smoke others", Values = "Players" })
	check("player list leaves you out", #others.Values == #Players:GetPlayers() - 1)
	local teams = tab:Dropdown({ Title = "Smoke teams", Values = "Teams" })
	check("team list", #teams.Values == #game:GetService("Teams"):GetTeams())
end)

-- 5. Notifications ------------------------------------------------------------------------------
try("notifications", function()
	local holder = lib.ScreenGui:FindFirstChild("Notifications", true)
	local before = holder and #holder:GetChildren() or 0
	local toast = lib:Notify({ Title = "Smoke test", Content = "Notification check", Type = "Success", Duration = 2 })
	check("notification shows", toast ~= nil and holder ~= nil and waitFor(function() return #holder:GetChildren() > before end, 1))
	if S.Current then
		check("notification decorations", waitFor(function() return holder:FindFirstChild("VeltroxDecorations", true) end, 2) ~= nil)
	end
	check("notification closes by itself", waitFor(function() return #holder:GetChildren() <= before end, 5) ~= nil)
end)

-- 6. Minimize -----------------------------------------------------------------------------------
try("minimize", function()
	local size = win.Main.Size
	win:Minimize()
	check("minimize to the title bar", waitFor(function() return win.Main.Size.Y.Offset <= 50 and not win.Content.Visible end, 2))
	check("resize grip hidden while minimized", not win.ResizeGrip.Visible)
	win:Minimize()
	check("restore", waitFor(function() return win.Main.Size == size and win.Content.Visible end, 2))
	check("resize grip back", waitFor(function() return win.ResizeGrip.Visible end, 1))
	win:Minimize()
	task.wait(0.05)
	win:Minimize()
	task.wait(0.7)
	check("quick double press keeps the size", win.Main.Size == size and win.Content.Visible, tostring(win.Main.Size))
end)

-- 7. Settings page ------------------------------------------------------------------------------
try("settings", function()
	local tab = win:SettingsTab({ Save = false })
	check("settings page", tab ~= nil)
	lib:SetTheme("Midnight")
	check("theme change", lib:GetCurrentTheme() == "Midnight")
	win:SelectTab(tab)
	local page = tab.Page
	check("settings: keybind list switch", page and findText(page, "^Keybind list$") ~= nil)
	check("settings: unload button", page and findText(page, "^Unload script$") ~= nil)
	-- pick "Halloween" in the Season dropdown like a player would
	local label = page and findText(page, "^Season$")
	local element = label and label.Parent
	while element and element ~= page and not element:FindFirstChild("Hit") do element = element.Parent end
	local hit = element and element:FindFirstChild("Hit")
	check("Season dropdown found", hit ~= nil)
	if hit then
		press(hit)
		task.wait(0.3)
		local option = waitFor(function() return buttonWithText(element, "Halloween") end, 1)
		check("holiday dropdown opens", option ~= nil)
		if option then
			press(option)
			check("holiday picked in settings", waitFor(function()
				local d = win:GetDecorations()
				return d and d.Style == "Halloween"
			end, 2))
			check("theme follows the holiday only when it came from it", lib:GetCurrentTheme() == "Midnight")
		end
	end
end)

-- 7b. Languages ---------------------------------------------------------------------------------
try("languages", function()
	local langs = lib:GetLanguages()
	local codes = {}
	for _, l in ipairs(langs) do codes[l.Code] = l.Name end
	check("built-in languages", #langs >= 11 and codes.en and codes.tr and codes.ru and codes.vi, #langs)
	local search
	for _, d in ipairs(win.Main:GetDescendants()) do
		if d:IsA("TextBox") and d.PlaceholderText == "Search" then search = d break end
	end
	check("search box found", search ~= nil)
	local fired = 0
	local conn = lib:OnLanguageChanged(function() fired = fired + 1 end)
	lib:AddTranslations("tr", { Smoke = "Duman" })
	lib:SetLanguage("tr")
	check("SetLanguage", lib:GetLanguage() == "tr", lib:GetLanguage())
	local word = lib:Translate("Search")
	check("library text in Turkish", word ~= "Search" and search and search.PlaceholderText == word, search and search.PlaceholderText)
	check("hub's own translations", findText(win.Main, "^Duman$") ~= nil)
	check("placeholders kept", lib:Translate("%s hidden", "Hub"):find("Hub", 1, true) ~= nil)
	check("settings page follows", findText(win.Main, "^Keybind list$") == nil)
	lib:SetLanguage("en")
	check("language change event", fired >= 2, fired)
	if conn and conn.Disconnect then conn:Disconnect() end
	check("back to English", lib:Translate("Search") == "Search" and search and search.PlaceholderText == "Search"
		and findText(win.Main, "^Smoke$") ~= nil and findText(win.Main, "^Keybind list$") ~= nil)
end)

-- 7c. Saved positions and the window shadow -----------------------------------------------------
try("saved positions", function()
	local HttpService = game:GetService("HttpService")
	local path = KEY_FOLDER .. "/positions.json" -- the test folder, never a real hub's
	win._posCache = { Path = path, Data = {} }
	win:_savePosition("Smoke", UDim2.new(0, 123, 1, -45))
	local raw = waitFor(function()
		local r = isfile(path) and readfile(path)
		return r and r:find("Smoke") and r
	end, 2)
	check("dragged spot saved", raw ~= nil)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw or "")
	win._posCache = { Path = path, Data = ok and data or {} }
	local a = Instance.new("Frame")
	a.Size = UDim2.fromOffset(60, 40)
	a.Parent = lib.ScreenGui
	win:_restorePosition("Smoke", a)
	task.wait(0.1)
	check("spot comes back next time", a.Position == UDim2.new(0, 123, 1, -45), tostring(a.Position))
	win._posCache.Data.Far = { 0, 99999, 0, 99999 }
	local b = Instance.new("Frame")
	b.Size, b.Position = UDim2.fromOffset(60, 40), UDim2.fromOffset(10, 10)
	b.Parent = lib.ScreenGui
	win:_restorePosition("Far", b)
	task.wait(0.1)
	check("off-screen spot goes back to the default", b.Position == UDim2.fromOffset(10, 10), tostring(b.Position))
	a:Destroy()
	b:Destroy()
	win._posCache = nil
	local native = pcall(Instance.new, "UIShadow")
	check("window shadow", win.Shadow ~= nil and win.Shadow.ClassName == (native and "UIShadow" or "ImageLabel"),
		win.Shadow and win.Shadow.ClassName)
end)
-- 7d. Layout, search, sidebar, screen items, dialogs and the newer elements -----------------------
try("layout and search", function()
	win._posCache = { Path = KEY_FOLDER .. "/positions.json", Data = {} } -- saves go to the test folder
	local tab = win:Tab({ Title = "Smoke layout", Icon = "layout-grid" })
	local left, right = tab:Columns()
	check("Columns gives two columns", type(left) == "table" and type(right) == "table" and left.Holder ~= right.Holder)
	local lt = left:Toggle({ Title = "Smoke left toggle" })
	right:Slider({ Title = "Smoke right slider", Min = 0, Max = 10, Default = 3 })
	check("elements go into their column", lt.Frame.Parent == left.Holder)
	local box = tab:Tabbox({ Title = "Smoke box" })
	local one = box:Tab({ Title = "One" })
	local two = box:Tab({ Title = "Two" })
	one:Button({ Title = "Smoke first" })
	local hidden = two:Toggle({ Title = "Smoke zebra toggle", Desc = "in the second sub-tab" })
	check("Tabbox shows its first tab", box.Current == one and one.Holder.Visible and not two.Holder.Visible)
	local closed = tab:Section({ Title = "Smoke closed", Opened = false })
	local deep = closed:Toggle({ Title = "Smoke walrus toggle" })

	local found = win:Search("zebra")
	check("search finds a setting in another sub-tab", found[1] == hidden, #found)
	check("search looks at descriptions too", win:Search("second sub-tab")[1] == hidden)
	win.SearchBox.Text = "zebra"
	check("search lists results on the page", waitFor(function()
		return win._results.Visible and not win.Pages.Visible and win._results:FindFirstChild("Result") ~= nil
	end, 1) ~= nil)
	win.SearchBox.Text = "no such setting here"
	check("search says when nothing matches", waitFor(function() return findText(win._results, "No results") end, 1) ~= nil)
	win.SearchBox.Text = "zebra"
	press(waitFor(function() return win._results:FindFirstChild("Result") end, 1))
	check("a result opens its tab and sub-tab", waitFor(function()
		return win.CurrentTab == tab and box.Current == two and win.SearchBox.Text == "" and win.Pages.Visible
	end, 1) ~= nil)
	check("the setting found is marked", waitFor(function() return hidden.Frame:FindFirstChild("Found") end, 1) ~= nil)
	check("Reveal opens a closed section", win:Reveal(deep) and closed.Opened == true)
	hidden:ShowWhen(function() return false end)
	check("search skips hidden settings", #win:Search("zebra") == 0)
	hidden:ShowWhen(nil)

	-- compact and resizable sidebar
	local before = win:GetSidebarWidth()
	win:SetCompact(true, true)
	check("compact sidebar", win:GetSidebarWidth() == 66 and win.Sidebar.Size.X.Offset == 66 and not tab.TitleLabel.Visible)
	win:SetCompact(false, true)
	check("full sidebar again", win:GetSidebarWidth() == before and tab.TitleLabel.Visible)
	local grip = win.SidebarGrip
	local ended = Instance.new("BindableEvent")
	local down = { UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(300, 200, 0),
		UserInputState = Enum.UserInputState.Begin, Changed = ended.Event }
	for _, f in ipairs(libraryHandlers(grip.InputBegan)) do pcall(f, down) end
	local function move(x)
		for _, f in ipairs(libraryHandlers(UIS.InputChanged)) do
			pcall(f, { UserInputType = Enum.UserInputType.MouseMovement, Position = Vector3.new(x, 200, 0) })
		end
	end
	move(330)
	local wider = win.SidebarWidth
	move(100)
	local folded = win.Compact
	down.UserInputState = Enum.UserInputState.End
	ended:Fire()
	check("dragging the sidebar edge", wider > before and folded, ("%s -> %s, folded %s"):format(before, wider, tostring(folded)))
	check("the sidebar is remembered", waitFor(function()
		return isfile(win._posCache.Path) and readfile(win._posCache.Path):find("Sidebar")
	end, 2) ~= nil)
	win:SetCompact(false, true)
	win:SetSidebarWidth(before)

	-- snapping: let go near the left edge
	local gui = lib.ScreenGui
	local size = win.Main.AbsoluteSize
	win.Main.Position = UDim2.new(0.5, -(gui.AbsoluteSize.X / 2) + size.X / 2 + 18, 0.5, 0)
	task.wait(0.05)
	win:_snap()
	check("the window snaps to the edge", waitFor(function()
		return math.abs((win.Main.AbsolutePosition - gui.AbsolutePosition).X - 10) < 1.5
	end, 1) ~= nil)
	win.Main.Position = UDim2.fromScale(0.5, 0.5)

	-- a mouse locked in the middle (first person, shift lock) is free while the window is open
	local was = UIS.MouseBehavior
	UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
	check("the mouse is free while the window is open", waitFor(function()
		return UIS.MouseBehavior == Enum.MouseBehavior.Default
	end, 1) ~= nil)
	UIS.MouseBehavior = was
	win._posCache = nil
end)

try("screen items, dialogs and new elements", function()
	win._posCache = { Path = KEY_FOLDER .. "/positions.json", Data = {} }
	local tab = win:Tab({ Title = "Smoke new", Icon = "sparkles" })
	local got = {}
	-- screen button for a toggle
	local tg = tab:Toggle({ Title = "Smoke pinned", ScreenButton = "Always", Callback = function(v) got.pinned = v end })
	local sb = tg._screenButton
	check("ScreenButton puts a button on the screen", sb ~= nil and sb.Frame.Parent == lib.ScreenGui)
	if sb then
		press(sb.Frame)
		check("the screen button flips its toggle", waitFor(function() return got.pinned == true and sb.On end, 1) ~= nil)
		tg:Set(false)
		check("the screen button follows the toggle", sb.On == false)
	end
	tg:SetScreenButton(false)
	check("SetScreenButton(false) removes it", tg._screenButton == nil and (not sb or sb.Frame.Parent == nil))
	local clicked = 0
	local free = win:ScreenButton({ Title = "Smoke free", Callback = function() clicked = clicked + 1 end })
	press(free.Frame)
	check("Window:ScreenButton", waitFor(function() return clicked == 1 end, 1) ~= nil)
	local label = win:ScreenLabel({ Text = "Smoke {players} players at {time}" })
	local text = label.Frame:FindFirstChildWhichIsA("TextLabel", true)
	check("ScreenLabel fills in {players} and {time}", text and text.Text:match("^Smoke %d+ players at %d+:%d+$") ~= nil, text and text.Text)

	-- see-through colours
	local cp = tab:Colorpicker({ Title = "Smoke glass", Default = "#FF0000", Transparency = 0.25, Flag = "SmokeGlass",
		Callback = function(c, t) got.color, got.alpha = c, t end })
	check("colour picker keeps the transparency", cp:GetTransparency() == 0.25)
	cp:Set("#00FF0080")
	check("an 8-digit colour sets the transparency", math.abs(cp:GetTransparency() - 128 / 255) < 0.01 and got.alpha == cp:GetTransparency())
	local json = win.ConfigManager:Serialize()
	check("configs save the transparency", json:find('"#00FF0080"') ~= nil)
	cp:Set({ Color = Color3.new(0, 0, 1), Transparency = 0 })
	win.ConfigManager:Apply(json)
	check("configs load the transparency", math.abs(cp:GetTransparency() - 128 / 255) < 0.01 and cp:Get().G > 0.9)
	lib.Flags.SmokeGlass = nil

	-- dialog that makes you wait, button that asks first, hold button
	local d = win:Dialog({ Title = "Smoke wait", Buttons = { { Title = "Go", Wait = 0.5, Callback = function() got.go = true end } } })
	press(d.Buttons[1])
	task.wait(0.1)
	check("a waiting button can't be pressed yet", got.go == nil and not d.Closed)
	task.wait(0.6)
	press(d.Buttons[1])
	check("it can be pressed after the wait", waitFor(function() return got.go == true and d.Closed end, 1) ~= nil)
	local ask = tab:Button({ Title = "Smoke ask", Confirm = true, Callback = function() got.asked = true end })
	press(ask.Hit)
	local dlg = waitFor(function() return win.Clip:FindFirstChild("Dialog") end, 1)
	check("Confirm asks first", dlg ~= nil and got.asked == nil)
	if dlg then
		press(buttonWithText(dlg, "Smoke ask"))
		check("confirming runs it", waitFor(function() return got.asked == true end, 1) ~= nil)
	end
	local held = tab:Button({ Title = "Smoke hold", Hold = 0.3, Callback = function() got.held = (got.held or 0) + 1 end })
	for _, c in ipairs(getconnections(held.Hit.MouseButton1Down)) do task.spawn(c.Function) end
	check("Hold runs after holding", waitFor(function() return got.held == 1 end, 1.5) ~= nil)
	local ghost = tab:Button({ Title = "Smoke ghost", Variant = "Ghost" })
	local outline = tab:Button({ Title = "Smoke outline", Variant = "Outline" })
	check("Ghost and Outline buttons", ghost.Frame.BackgroundTransparency == 1 and outline.Frame.BackgroundTransparency == 1)

	-- table
	local t = tab:Table({ Title = "Smoke table", Columns = { "Name", "Level" }, Rows = { { "Alex", 12 }, { "Sam", 40 }, { Name = "Kai", Level = 7 } },
		Callback = function(row) got.row = row end })
	local function firstCell()
		local rows = {}
		for _, r in ipairs(t.Body:FindFirstChild("Rows"):GetChildren()) do if r:IsA("TextButton") then table.insert(rows, r) end end
		table.sort(rows, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
		return rows[1] and rows[1].Cell1.Text, #rows, rows[1]
	end
	local name, count = firstCell()
	check("table rows (also by column name)", name == "Alex" and count == 3)
	t:Sort("Level", true)
	local top, _, row = firstCell()
	check("table sorts by a column", top == "Sam", top)
	press(row)
	check("a row click", waitFor(function() return got.row and got.row[1] == "Sam" end, 1) ~= nil)
	t:AddRow({ "Zed", 1 })
	t:RemoveRow(1)
	check("AddRow and RemoveRow", #t:GetRows() == 3 and t:GetRows()[1].Name == nil and t:GetRows()[1][1] == "Sam")

	-- 3D preview and video
	local part = Instance.new("Part")
	part.Size = Vector3.new(4, 2, 2)
	local vp = tab:Viewport({ Title = "Smoke preview", Object = part, Height = 150 })
	check("Viewport shows a copy", vp.Object ~= nil and vp.Object ~= part and vp.Object:IsDescendantOf(vp.ViewportFrame))
	local cf = vp.Camera.CFrame
	vp:Rotate(45, 0)
	check("Viewport turns", vp.Camera.CFrame ~= cf)
	part:Destroy()
	local video = tab:Video({ Title = "Smoke video", Height = 120, Volume = 0.3 })
	check("Video element", video.VideoFrame ~= nil and math.abs(video.VideoFrame.Volume - 0.3) < 0.01)

	label:Destroy()
	free:Destroy()
	win._posCache = nil
end)

pcall(function()
	if isfolder(KEY_FOLDER) and delfolder then delfolder(KEY_FOLDER) end
end)

-- 8. Holiday decorations ------------------------------------------------------------------------
try("decorations", function()
	local gui = lib.ScreenGui
	for _, style in ipairs({ "Christmas", "NewYear", "Halloween", "Valentine", "Easter", "LunarNewYear", "EidFitr", "EidAdha" }) do
		local ctl = win:SetDecorations(style)
		local d = win:GetDecorations()
		check(style .. ": on", ctl ~= nil and d and d.Style == style)
		if ctl then
			check(style .. ": corner pictures", ctl.Hat and ctl.Hat.Parent and ctl.Holly and ctl.Holly.Parent)
			check(style .. ": snowfall", ctl.Snow ~= nil and ctl.Snow.Parent ~= nil)
			local under = S.Presets[style].SnowCap and "SnowCap" or "Garland"
			check(style .. ": the light wire lies on the " .. (under == "SnowCap" and "snow" or "garland"),
				waitFor(function() return win.Main:FindFirstChild(under, true) end, 2) ~= nil)
			local bulbs = waitFor(function()
				local n = 0
				for _, x in ipairs(ctl.Root:GetDescendants()) do
					if x:IsA("ImageLabel") and x.ImageRectSize == Vector2.new(40, 64) then n = n + 1 end
				end
				return n > 0 and n
			end, 4)
			check(style .. ": bulbs", bulbs ~= nil, "no bulb pictures (atlas not loaded?)")
			check(style .. ": fireworks when the style has them", (gui:FindFirstChild("VeltroxFireworks") ~= nil) == (S.Presets[style].Fireworks == true))
			check(style .. ": bats only at Halloween", (gui:FindFirstChild("VeltroxBats") ~= nil) == (style == "Halloween"))
			if style == "NewYear" then
				local text = ctl.Countdown and ctl.Countdown:FindFirstChildWhichIsA("TextLabel", true)
				check("New Year: countdown in the title bar", text and text.Text:find("%d") ~= nil, text and text.Text)
				check("New Year: Window:Celebrate", pcall(win.Celebrate, win, 2))
			end
		end
		task.wait(0.4)
	end
	win:SetDecorations(false)
	check("decorations off", win:GetDecorations() == nil and not gui:FindFirstChild("VeltroxFireworks") and not gui:FindFirstChild("VeltroxBats")
		and not win.Main:FindFirstChild("VeltroxDecorations"))
	win:SetDecorations(nil)
	check("back to the default (Auto)", (win:GetDecorations() ~= nil) == (S.Season() ~= nil))
end)

-- 9. Unload -------------------------------------------------------------------------------------
if not cfg.Keep then
	try("unload", function()
		local got = { unload = 0, loops = 0, beats = 0 }
		lib:OnUnload(function() got.unload = got.unload + 1 end)
		lib:Loop(0.05, function() got.loops = got.loops + 1 end)
		lib:Connect(game:GetService("RunService").Heartbeat, function() got.beats = got.beats + 1 end)
		task.wait(0.3)
		check("Loop and Connect run", got.loops > 0 and got.beats > 0)
		local gui = lib.ScreenGui
		lib:Unload()
		local loops, beats = got.loops, got.beats
		task.wait(0.3)
		check("OnUnload runs", got.unload == 1)
		check("unload stops loops and connections", got.loops == loops and got.beats == beats)
		check("unload removes the GUI and the key listeners", gui.Parent == nil and #libraryHandlers(UIS.InputBegan) == 0)
		-- running the script again unloads the copy before it
		local first = loadstring(source(), "=VeltroxUI")()
		local ran = false
		first:OnUnload(function() ran = true end)
		local second = loadstring(source(), "=VeltroxUI")()
		check("running again unloads the old copy", waitFor(function() return ran end, 1) and first.Unloaded == true)
		second:Destroy()
	end)
end

-- 10. Errors ------------------------------------------------------------------------------------
task.wait(0.5)
check("no VeltroxUI errors or warnings", #logged == 0, table.concat(logged, " | "))
logConn:Disconnect()

if not cfg.Keep then pcall(function() lib:Destroy() end) end
-- nothing left behind: the test folder holds the window's configs and saved spots too
task.wait(0.8)
pcall(function()
	if isfolder(KEY_FOLDER) and delfolder then delfolder(KEY_FOLDER) end
end)
local summary = ("[smoke] %d passed, %d failed"):format(passed, failed)
if failed > 0 then warn(summary) else print(summary) end
return { Passed = passed, Failed = failed, Failures = failures }
