-- VeltroxUI / Elements / Container
-- Mixin that gives tabs, sections and groups every element constructor.
-- A container must provide: Holder (Frame), Window, Library.

local Locale = require("Core/Locale")
local Container = {}

local Button = require("Elements/Button")
local Toggle = require("Elements/Toggle")
local Slider = require("Elements/Slider")
local Dropdown = require("Elements/Dropdown")
local Input = require("Elements/Input")
local Keybind = require("Elements/Keybind")
local ColorPicker = require("Elements/ColorPicker")
local Paragraph = require("Elements/Paragraph")
local Layout = require("Elements/Section")
local Banner = require("Elements/Banner")
local MusicPlayer = require("Elements/MusicPlayer")
local Extra = require("Elements/Extra")
local Table = require("Elements/Table")
local Watch = require("Core/Watch")

local Methods = {}

local order = 0
local function track(container, el, opts)
	container.Children = container.Children or {}
	table.insert(container.Children, el)
	order = order + 1
	if el and el.Frame then el.Frame.LayoutOrder = order end
	if el and type(opts) == "table" and opts.Tooltip and el.SetTooltip then el:SetTooltip(opts.Tooltip) end
	if type(el) == "table" and container._builtin then Locale.Builtin(el) end
	if type(el) == "table" then
		-- sections, groups and the other layout pieces get ShowWhen too
		if el.ShowWhen == nil then
			el.ShowWhen = function(s, cond) return Watch.ShowWhen(container.Library, s, cond) end
		end
		if type(opts) == "table" and opts.ShowWhen ~= nil then Watch.ShowWhen(container.Library, el, opts.ShowWhen) end
	end
	return el
end

function Methods:Button(opts) return track(self, Button(self, opts), opts) end
function Methods:Toggle(opts) return track(self, Toggle(self, opts), opts) end
function Methods:Checkbox(opts)
	opts = opts or {}
	opts.Type = "Checkbox"
	return track(self, Toggle(self, opts), opts)
end
function Methods:Slider(opts) return track(self, Slider(self, opts), opts) end
function Methods:Dropdown(opts) return track(self, Dropdown(self, opts), opts) end
function Methods:Input(opts) return track(self, Input(self, opts), opts) end
function Methods:Keybind(opts) return track(self, Keybind(self, opts), opts) end
function Methods:Colorpicker(opts) return track(self, ColorPicker(self, opts), opts) end
Methods.ColorPicker = Methods.Colorpicker
function Methods:Paragraph(opts) return track(self, Paragraph(self, opts), opts) end
function Methods:Section(opts) return track(self, Layout.Section(self, opts), opts) end
function Methods:Group(opts) return track(self, Layout.Group(self, opts), opts) end
function Methods:Divider(opts) return track(self, Layout.Divider(self, opts), opts) end
function Methods:Space(opts) return track(self, Layout.Space(self, opts), opts) end
function Methods:Label(opts) return track(self, Layout.Label(self, opts), opts) end
function Methods:Banner(opts) return track(self, Banner.Banner(self, opts), opts) end
function Methods:StatGrid(opts) return track(self, Banner.StatGrid(self, opts), opts) end
function Methods:MusicPlayer(opts) return track(self, MusicPlayer(self, opts), opts) end
function Methods:Code(opts) return track(self, Extra.Code(self, opts), opts) end
function Methods:Image(opts) return track(self, Extra.Image(self, opts), opts) end
function Methods:Progress(opts) return track(self, Extra.Progress(self, opts), opts) end
function Methods:Discord(opts) return track(self, Extra.Discord(self, opts), opts) end
function Methods:Viewport(opts) return track(self, Extra.Viewport(self, opts), opts) end
function Methods:Video(opts) return track(self, Extra.Video(self, opts), opts) end
function Methods:Table(opts) return track(self, Table(self, opts), opts) end
function Methods:Tabbox(opts) return track(self, Layout.Tabbox(self, opts), opts) end
-- local left, right = Tab:Columns() / Tab:Columns(3) / Tab:Columns({ Count = 2, MinWidth = 260 })
function Methods:Columns(opts)
	local row = track(self, Layout.Columns(self, opts), type(opts) == "table" and opts or nil)
	return table.unpack(row.Columns)
end

Container.Methods = Methods

function Container.Extend(obj)
	for name, fn in pairs(Methods) do
		if obj[name] == nil then obj[name] = fn end
	end
	return obj
end

return Container
