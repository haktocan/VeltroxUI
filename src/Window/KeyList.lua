-- VeltroxUI / Window / KeyList
-- A small panel on screen with the keys that are bound: toggles with a Keybind and keybinds, with
-- whether each is on. Made by Window:KeybindList(opts); drag it anywhere.
-- opts: Title ("Keybinds"), Position (UDim2), Width (200)

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Watch = require("Core/Watch")

return function(window, opts)
	opts = opts or {}
	local lib = window.Library
	local gui = lib.ScreenGui
	local frame = Util.New("Frame", {
		Name = "VeltroxKeybinds", Size = UDim2.fromOffset(opts.Width or 200, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Position = opts.Position or UDim2.new(0, 12, 0.36, 0),
		BackgroundTransparency = 0.06, ThemeTag = { BackgroundColor3 = "Background" }, ZIndex = 150, Parent = gui,
	})
	Util.Corner(10, frame)
	Util.Stroke(frame, "Stroke", 0.88)
	Util.Padding(frame, 8, 10, 9, 10)
	Util.List(frame, 6)

	local header = Util.New("Frame", {
		Name = "Header", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), ZIndex = 151, Parent = frame,
	})
	Util.List(header, 7, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local accent = Util.New("Frame", { Size = UDim2.fromOffset(3, 14), ThemeTag = { BackgroundColor3 = "Accent" }, ZIndex = 151, Parent = header })
	Util.Round(accent)
	Icons.Create("keyboard", { Size = 15, Color = "Accent", LayoutOrder = 1, ZIndex = 151, Parent = header })
	local titleLabel = Util.Label({
		TextSize = 13, Weight = Enum.FontWeight.SemiBold,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 151, Parent = header,
	})
	if opts.Title then titleLabel.Text = Locale.U(opts.Title) else Locale.Bind(titleLabel, "Text", "Keybinds") end

	local rows = Util.New("Frame", {
		Name = "Rows", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2, ZIndex = 151, Parent = frame,
	})
	Util.List(rows, 4)
	local made = {}

	local function collect()
		local list = {}
		for _, el in ipairs(lib._keyed or {}) do
			if el._keyInfo and not el.Destroyed and el.Frame and el.Frame.Parent then
				local ok, info = pcall(el._keyInfo, el)
				if ok and type(info) == "table" and info.Key then table.insert(list, info) end
			end
		end
		return list
	end

	local function row(info, order)
		local r = Util.New("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = order, ZIndex = 151, Parent = rows,
		})
		local chip = Util.New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(46, 18),
			ThemeTag = { BackgroundColor3 = "Content" }, ZIndex = 151, Parent = r,
		})
		Util.Corner(5, chip)
		Util.Label({
			Text = Util.ShortKey(info.Key), TextSize = 11, Weight = Enum.FontWeight.Bold, Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 152, Parent = chip,
		})
		local hasState = info.On ~= nil
		Util.Label({
			Text = Locale.U(info.Title or ""), TextSize = 13, Color = (info.On == false) and "SubText" or "Text",
			Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, hasState and -102 or -54, 1, 0),
			TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 151, Parent = r,
		})
		if hasState then
			Util.Label({
				Text = Locale.T(info.On and "ON" or "OFF"), TextSize = 11, Weight = Enum.FontWeight.Bold,
				Color = info.On and "Accent" or "Placeholder", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0, 44, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 151, Parent = r,
			})
		end
		return r
	end

	local signature
	local function render(force)
		if not frame.Parent then return end
		local list = collect()
		local parts = {}
		for _, info in ipairs(list) do
			table.insert(parts, table.concat({ info.Key, tostring(info.Title), tostring(info.On) }, "\0"))
		end
		local sig = table.concat(parts, "\1")
		if sig == signature and not force then return end
		signature = sig
		for _, r in ipairs(made) do r:Destroy() end
		table.clear(made)
		if #list == 0 then
			table.insert(made, Util.Label({
				Text = Locale.T("No keys bound yet"), TextSize = 12, Color = "Placeholder", Size = UDim2.new(1, 0, 0, 18),
				ZIndex = 151, Parent = rows,
			}))
		else
			for i, info in ipairs(list) do table.insert(made, row(info, i)) end
		end
	end
	render(true)

	local kl = { Frame = frame }
	function kl.Decorate()
		if kl.Decorations then kl.Decorations:Destroy() kl.Decorations = nil end
		local cfg = window:GetDecorations()
		if cfg and cfg.Hat and frame.Parent then
			local Seasonal = require("Core/Seasonal")
			kl.Decorations = Seasonal.DecorateCard(frame, nil,
				Seasonal.CardStyle(cfg, { Hat = true, Lights = false, Holly = false, SnowCap = false }), { Scale = 0.42 })
		end
	end
	pcall(kl.Decorate) -- a decoration that fails never stops the list

	local listen = Watch.Listen(lib, function() render(false) end)
	local themeConn = Theme.OnChanged(function() render(true) end) -- the rows' colours
	local langConn = Locale.OnChanged(function() render(true) end) -- ON / OFF and the titles
	local drags = Util.MakeDraggable(frame, frame, function(pos) window:_savePosition("Keybinds", pos) end)
	window:_restorePosition("Keybinds", frame)

	function kl:Refresh() render(true) end
	function kl:SetVisible(v) frame.Visible = v and true or false end
	function kl:Destroy()
		listen.Disconnect()
		themeConn.Disconnect()
		langConn.Disconnect()
		Util.Disconnect(drags)
		if kl.Decorations then pcall(kl.Decorations.Destroy, kl.Decorations) kl.Decorations = nil end
		frame:Destroy()
		if window._keyList == kl then window._keyList = nil end
	end
	window._keyList = kl
	table.insert(window.Connections, { Disconnect = function() if frame.Parent then kl:Destroy() end end })
	return kl
end
