--[[
VeltroxUI smoke test. Run it in an executor before every release:

    getgenv().VeltroxSmoke = {
        Source = "VertoxTest/main.lua",   -- a file or a link (default: dist/main.lua on GitHub)
        Assets = "VertoxTest/seasonal/",  -- optional: a local copy of assets/seasonal
        Keep = false,                     -- leave the test window open afterwards
    }
    loadstring(readfile("VertoxTest/smoke.lua"))()

It opens a test window, goes through the key screen, every element, notifications, minimize,
the settings page, the holiday styles and the date logic, then prints PASS / FAIL for each check
and returns { Passed = n, Failed = n, Failures = { ... } }.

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
local S = lib.Seasonal
if cfg.Assets then S.BaseURL = cfg.Assets end

-- 2. Holiday dates ------------------------------------------------------------------------------
try("holiday dates", function()
	local cases = {
		{ 10, 23, nil }, { 10, 24, "Halloween" }, { 10, 31, "Halloween" }, { 11, 1, "Halloween" }, { 11, 2, nil },
		{ 12, 1, "Christmas" }, { 12, 25, "Christmas" }, { 12, 31, "NewYear" }, { 1, 1, "NewYear" },
		{ 1, 2, "Christmas" }, { 1, 6, "Christmas" }, { 1, 7, nil },
		{ 2, 9, nil }, { 2, 10, "Valentine" }, { 2, 14, "Valentine" }, { 2, 15, "Valentine" }, { 2, 16, nil }, { 7, 15, nil },
	}
	local wrong = {}
	for _, c in ipairs(cases) do
		local got = S.Season({ year = 2026, month = c[1], day = c[2] })
		if got ~= c[3] then table.insert(wrong, ("%d/%d=%s"):format(c[2], c[1], tostring(got))) end
	end
	check("holiday on each date (" .. #cases .. " dates)", #wrong == 0, table.concat(wrong, ", "))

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
			Profile = false, Intro = false, Decorations = cfg.Decorations, KeySystem = keyOpts,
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
	-- pick "Halloween" in the Season dropdown like a player would
	local page = tab.Page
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

-- 8. Holiday decorations ------------------------------------------------------------------------
try("decorations", function()
	local gui = lib.ScreenGui
	for _, style in ipairs({ "Christmas", "NewYear", "Halloween", "Valentine" }) do
		local ctl = win:SetDecorations(style)
		local d = win:GetDecorations()
		check(style .. ": on", ctl ~= nil and d and d.Style == style)
		if ctl then
			check(style .. ": corner pictures", ctl.Hat and ctl.Hat.Parent and ctl.Holly and ctl.Holly.Parent)
			check(style .. ": snowfall", ctl.Snow ~= nil and ctl.Snow.Parent ~= nil)
			local bulbs = waitFor(function()
				local n = 0
				for _, x in ipairs(ctl.Root:GetDescendants()) do
					if x:IsA("ImageLabel") and x.ImageRectSize == Vector2.new(40, 64) then n = n + 1 end
				end
				return n > 0 and n
			end, 4)
			check(style .. ": bulbs", bulbs ~= nil, "no bulb pictures (atlas not loaded?)")
			check(style .. ": fireworks only at New Year", (gui:FindFirstChild("VeltroxFireworks") ~= nil) == (style == "NewYear"))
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

-- 9. Errors -------------------------------------------------------------------------------------
task.wait(0.5)
check("no VeltroxUI errors or warnings", #logged == 0, table.concat(logged, " | "))
logConn:Disconnect()

if not cfg.Keep then pcall(function() lib:Destroy() end) end
local summary = ("[smoke] %d passed, %d failed"):format(passed, failed)
if failed > 0 then warn(summary) else print(summary) end
return { Passed = passed, Failed = failed, Failures = failures }
