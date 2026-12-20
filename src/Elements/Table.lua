-- VeltroxUI / Elements / Table
-- Rows and columns, e.g. a player list, stats or a shop.
-- opts: Title, Desc, Icon,
--       Columns = { "Name", "Level" } or { { Title = "Name", Width = 0.5 }, ... } (Width: share of the row),
--       Rows = { { "Alex", 12 }, ... } or { { Name = "Alex", Level = 12 }, ... } (keys = column titles),
--       MaxRows = 8 (more scroll), Sortable = true (click a column title), Callback(row, index) on a row click
-- Methods: SetRows(rows), AddRow(row), RemoveRow(index), UpdateRow(index, row), Clear(), GetRows(), Sort(column, descending)

local Util = require("Core/Util")
local Locale = require("Core/Locale")
local Theme = require("Core/Theme")
local Icons = require("Core/Icons")
local Base = require("Elements/Base")

local ROW_H = 32

return function(container, opts)
	opts = opts or {}
	local hasHeader = opts.Title ~= nil or opts.Desc ~= nil
	local self = Base.new(container, { Title = opts.Title or "", Desc = opts.Desc, Icon = opts.Icon }, "Table")
	if not hasHeader then self.Header.Visible = false end
	self.Callback = opts.Callback

	-- columns and their widths (the ones without a Width share what is left)
	local columns = {}
	local taken, free = 0, 0
	for _, c in ipairs(opts.Columns or { "" }) do
		local col = type(c) == "table" and { Title = tostring(c.Title or ""), Width = tonumber(c.Width) } or { Title = tostring(c) }
		if col.Width then taken = taken + col.Width else free = free + 1 end
		table.insert(columns, col)
	end
	for _, col in ipairs(columns) do
		if not col.Width then col.Width = free > 0 and math.max(1 - taken, 0) / free or 0 end
	end
	self.Columns = columns

	local rows = {}
	local sortCol, sortDesc = nil, false
	local maxRows = math.max(tonumber(opts.MaxRows) or 8, 1)

	local body = self:AddBody()
	Util.List(body, 4)

	-- column titles
	local head = Util.New("Frame", { Name = "Columns", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), Parent = body })
	local arrows = {}
	local x = 0
	for i, col in ipairs(columns) do
		local cell = Util.New("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.new(x, 0, 0, 0),
			Size = UDim2.new(col.Width, 0, 1, 0), Parent = head,
		})
		Util.Padding(cell, 0, 8, 0, 10)
		local row = Util.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = cell })
		Util.List(row, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		local label = Util.Label({
			Text = Locale.U(col.Title), TextSize = 12, Weight = Enum.FontWeight.Bold, Color = "SubText",
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
		})
		Util.New("UISizeConstraint", { MaxSize = Vector2.new(400, 26), Parent = label })
		arrows[i] = Icons.Create("chevron-down", { Size = 12, Color = "Accent", LayoutOrder = 2, Parent = row })
		arrows[i].Visible = false
		if opts.Sortable ~= false then
			table.insert(self.Connections, cell.MouseButton1Click:Connect(function()
				if self.Locked then return end
				if sortCol == i then sortDesc = not sortDesc else sortCol, sortDesc = i, false end
				self:_render()
			end))
		end
		x = x + col.Width
	end

	local list = Util.New("ScrollingFrame", {
		Name = "Rows", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, ROW_H), LayoutOrder = 2,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
		ScrollingDirection = Enum.ScrollingDirection.Y, ThemeTag = { ScrollBarImageColor3 = "SubText" }, Parent = body,
	})
	Util.List(list, 2)
	local empty = Util.Label({
		Text = Locale.T("Nothing to show"), TextSize = 13, Color = "SubText", Size = UDim2.new(1, 0, 0, ROW_H),
		TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 3, Visible = false, Parent = body,
	})

	-- a row's value in column i: by position, or by the column's title
	local function cellOf(row, i)
		if type(row) ~= "table" then return i == 1 and row or nil end
		local v = row[i]
		if v == nil then v = row[columns[i].Title] end
		return v
	end

	local function less(a, b)
		local na, nb = tonumber(a), tonumber(b)
		if na and nb then return na < nb end
		return tostring(a or ""):lower() < tostring(b or ""):lower()
	end

	function self:_render()
		for _, c in ipairs(list:GetChildren()) do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		local order = {}
		for i in ipairs(rows) do order[i] = i end
		if sortCol then
			table.sort(order, function(a, b)
				local va, vb = cellOf(rows[a], sortCol), cellOf(rows[b], sortCol)
				if sortDesc then return less(vb, va) end
				return less(va, vb)
			end)
		end
		for i, arrow in ipairs(arrows) do
			arrow.Visible = sortCol == i
			arrow.Rotation = sortDesc and 0 or 180
		end
		for n, index in ipairs(order) do
			local data = rows[index]
			local row = Util.New("TextButton", {
				Name = "Row", Text = "", AutoButtonColor = false, Size = UDim2.new(1, -4, 0, ROW_H), LayoutOrder = n,
				BackgroundTransparency = n % 2 == 1 and 0 or 1, ThemeTag = { BackgroundColor3 = "Content" }, Parent = list,
			})
			Util.Corner(8, row)
			local cx = 0
			for i, col in ipairs(columns) do
				local v = cellOf(data, i)
				local cell = Util.Label({
					Text = v ~= nil and tostring(v) or "", TextSize = 13, Weight = i == 1 and Enum.FontWeight.Medium or Enum.FontWeight.Regular,
					Position = UDim2.new(cx, 10, 0, 0), Size = UDim2.new(col.Width, -18, 1, 0),
					TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
				})
				cell.Name = "Cell" .. i
				cx = cx + col.Width
			end
			if self.Callback then
				local base = n % 2 == 1 and 0 or 1
				row.MouseEnter:Connect(function()
					row.BackgroundColor3 = Theme.Get("ElementHover")
					Util.Tween(row, 0.12, { BackgroundTransparency = 0 })
				end)
				row.MouseLeave:Connect(function()
					row.BackgroundColor3 = Theme.Get("Content")
					Util.Tween(row, 0.15, { BackgroundTransparency = base })
				end)
				row.MouseButton1Click:Connect(function()
					if not self.Locked then Util.SafeCall(self.Callback, data, index) end
				end)
			end
		end
		local count = #rows
		list.Size = UDim2.new(1, 0, 0, math.min(math.max(count, 0), maxRows) * (ROW_H + 2))
		list.Visible = count > 0
		empty.Visible = count == 0
	end

	function self:SetRows(t)
		rows = {}
		for i, r in ipairs(type(t) == "table" and t or {}) do rows[i] = r end
		self:_render()
	end
	function self:AddRow(r)
		table.insert(rows, r)
		self:_render()
		return #rows
	end
	function self:RemoveRow(i)
		i = tonumber(i)
		if i and rows[i] ~= nil then table.remove(rows, i) self:_render() end
	end
	function self:UpdateRow(i, r)
		i = tonumber(i)
		if i and rows[i] ~= nil then rows[i] = r self:_render() end
	end
	function self:Clear() self:SetRows({}) end
	function self:GetRows() return rows end
	function self:Sort(col, descending)
		if type(col) == "string" then
			for i, c in ipairs(columns) do if c.Title == col then col = i break end end
		end
		sortCol, sortDesc = tonumber(col), descending and true or false
		self:_render()
	end
	function self:SetCallback(fn) self.Callback = fn self:_render() end

	self:SetRows(opts.Rows)
	return self
end
