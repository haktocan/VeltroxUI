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
