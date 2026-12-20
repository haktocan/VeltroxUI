-- VeltroxUI / Core / Watch
-- Reacting to element changes. Every element calls Watch.Changed(library) when its value changes;
-- once per frame at most, the library then
--   * shows or hides elements that have a ShowWhen condition
--   * runs its listeners (the keybind list)
--
-- ShowWhen conditions:
--   toggle                       shown while the toggle is on (any element: while it has a value)
--   "Flag"                       the same, for the element with that Flag (it may be made later)
--   { dropdown, "Teleport" }     shown while the value is "Teleport" (a multi dropdown: contains it)
--   { dropdown, { "A", "B" } }   shown while the value is any of these
--   { toggle, false }            shown while the toggle is off
--   { slider, function(v) return v > 50 end }
--   function() return ... end    any test of your own (checked again when an element changes)

local Watch = {}

local function valueOf(ref, lib)
	if type(ref) == "string" then ref = lib and lib.Flags[ref] end
	if type(ref) ~= "table" then return nil end
	return ref.Value
end

local function truthy(v)
	if type(v) == "table" then return next(v) ~= nil end
	return v ~= nil and v ~= false and v ~= "" and v ~= 0
end

local function equals(v, expected)
	if type(expected) == "function" then
		local ok, r = pcall(expected, v)
		return ok and r and true or false
	end
	if type(v) == "table" then
		for _, x in ipairs(v) do if x == expected then return true end end
		return false
	end
	return v == expected
end

function Watch.Met(cond, lib)
	local t = type(cond)
	if t == "function" then
		local ok, r = pcall(cond)
		return ok and r and true or false
	elseif t == "boolean" then
		return cond
	elseif t == "string" then
		return truthy(valueOf(cond, lib))
	elseif t == "table" then
		if cond[1] == nil then return truthy(cond.Value) end -- an element
		local v = valueOf(cond[1], lib)
		if #cond == 1 then return truthy(v) end
		local expected = cond[2]
		if type(expected) == "table" then
			for _, e in ipairs(expected) do if equals(v, e) then return true end end
			return false
		end
		return equals(v, expected)
	end
	return true
end

local function setShown(el, shown)
	if el.SetVisible then
		pcall(el.SetVisible, el, shown)
	elseif el.Frame then
		el.Frame.Visible = shown
	end
end

local function apply(item, lib)
	local shown = Watch.Met(item.Condition, lib)
	if item.Shown == shown then return end
	item.Shown = shown
	setShown(item.Element, shown)
end

-- show el only while cond is met (cond nil: always shown again)
function Watch.ShowWhen(lib, el, cond)
	if not lib or type(el) ~= "table" then return el end
	lib._watchItems = lib._watchItems or {}
	for i, item in ipairs(lib._watchItems) do
		if item.Element == el then table.remove(lib._watchItems, i) break end
	end
	if cond == nil then
		setShown(el, true)
		return el
	end
	local item = { Element = el, Condition = cond }
	table.insert(lib._watchItems, item)
	apply(item, lib)
	return el
end

function Watch.Refresh(lib)
	local items = lib._watchItems
	if items then
		for i = #items, 1, -1 do
			local item = items[i]
			local frame = item.Element.Frame
			if typeof(frame) == "Instance" and not frame.Parent then
				table.remove(items, i) -- destroyed
			else
				apply(item, lib)
			end
		end
	end
	if lib._watchListeners then
		for _, fn in ipairs(table.clone(lib._watchListeners)) do
			local ok, err = pcall(fn)
			if not ok then warn("[VeltroxUI] " .. tostring(err)) end
		end
	end
end

function Watch.Changed(lib)
	if type(lib) ~= "table" or lib.Destroyed or lib._watchQueued then return end
	lib._watchQueued = true
	task.defer(function()
		lib._watchQueued = false
		if not lib.Destroyed then Watch.Refresh(lib) end
	end)
end

-- fn() runs after elements change; returns a handle with :Disconnect()
function Watch.Listen(lib, fn)
	lib._watchListeners = lib._watchListeners or {}
	table.insert(lib._watchListeners, fn)
	return {
		Disconnect = function()
			local list = lib._watchListeners
			if not list then return end
			for i, f in ipairs(list) do
				if f == fn then table.remove(list, i) break end
			end
		end,
	}
end

-- elements with a key (toggles with a Keybind, keybinds), for the keybind list
function Watch.AddKeyed(lib, el)
	if not lib then return end
	lib._keyed = lib._keyed or {}
	table.insert(lib._keyed, el)
	Watch.Changed(lib)
end

function Watch.RemoveKeyed(lib, el)
	if not lib or not lib._keyed then return end
	for i, e in ipairs(lib._keyed) do
		if e == el then table.remove(lib._keyed, i) break end
	end
	Watch.Changed(lib)
end

return Watch
