-- List.lua: a list that scrolls, with the mouse wheel or its bar
--
-- ns.CreateList(parent, width, height, rowHeight) gives a list; list:SetRows(rows) fills it:
--   row = { name, color, right, rightColor, sub, strip, header, chosen, tip, height, onClick }
--     sub      a second line, grey
--     strip    a color, drawn at the left edge
--     tip      the whole text, shown under the mouse: a row cuts what is too long
--     height   if it's not the one of the list

local addonName, ns = ...

local PADDING = 10
local BAR = 14			-- the room of the scroll bar, at the right


local function FillRow(widget, row, list)
	widget.row = row
	widget:SetHeight((row.height or list.rowHeight) - 1)
	local up = row.sub and list.rowHeight / 5 or 0		-- leaves room for a second line
	widget.name:SetText(row.name)
	ns.Paint(widget.name, row.color or row.header and ns.GOLD or ns.WHITE)
	widget.name:SetPoint("LEFT", PADDING, up)
	widget.name:SetPoint("RIGHT", widget.right, "LEFT", -8, up)
	widget.right:SetText(row.right or "")
	ns.Paint(widget.right, row.rightColor or ns.GREY)
	widget.sub:SetText(row.sub or "")
	widget.sub:SetPoint("LEFT", PADDING, -list.rowHeight / 5)
	widget.sub:SetPoint("RIGHT", widget.right, "LEFT", -8, -list.rowHeight / 5)

	local strip = row.strip
	widget.strip:SetShown(strip ~= nil)
	if strip then widget.strip:SetColorTexture(strip[1], strip[2], strip[3], 1) end
	if row.chosen then
		widget.back:SetColorTexture(1, 0.82, 0, 0.16)
	else
		widget.back:SetColorTexture(1, 1, 1, row.header and 0.08 or strip and 0.03 or 0)
	end
	widget:Show()
end


local function CreateRow(list)
	local row = CreateFrame("Button", nil, list)
	row:SetSize(list.width - BAR, list.rowHeight - 1)
	row.back = row:CreateTexture(nil, "BACKGROUND")
	row.back:SetAllPoints()
	row.strip = row:CreateTexture(nil, "ARTWORK")
	row.strip:SetPoint("TOPLEFT")
	row.strip:SetPoint("BOTTOMLEFT")
	row.strip:SetWidth(4)
	row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
	row:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.06)

	row.right = ns.CreateText(row, "GameFontHighlightSmall", "RIGHT")
	row.right:SetPoint("RIGHT", -PADDING, 0)
	row.name = ns.CreateText(row, "GameFontHighlightSmall")
	row.sub = ns.CreateText(row, "GameFontHighlightSmall")
	ns.Paint(row.sub, ns.GREY)

	row:SetScript("OnClick", function(self)
		if self.row.onClick then self.row.onClick() end
	end)
	row:SetScript("OnEnter", function(self)
		if not self.row.tip then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.row.tip, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	return row
end


local function HeightOf(list, i)
	return list.data[i].height or list.rowHeight
end


-- The first row must not go further than this: from there, the last one is in sight
local function LastOffset(list)
	local room, i = list.height, #list.data
	while i > 0 and room >= HeightOf(list, i) do
		room = room - HeightOf(list, i)
		i = i - 1
	end
	return i
end


local function Redraw(list)
	local last = LastOffset(list)
	list.offset = math.max(0, math.min(list.offset, last))
	local y, used = 0, 0
	for i = list.offset + 1, #list.data do
		local height = HeightOf(list, i)
		if y + height > list.height then break end
		used = used + 1
		list.rows[used] = list.rows[used] or CreateRow(list)
		FillRow(list.rows[used], list.data[i], list)
		list.rows[used]:SetPoint("TOPLEFT", 0, -y)
		y = y + height
	end
	for i = used + 1, #list.rows do list.rows[i]:Hide() end
	list.bar:SetRange(last, list.offset)
end


-- The list has its own panel around it: place list.panel
function ns.CreateList(parent, width, height, rowHeight)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetSize(width, height)
	ns.Kit.Panel(panel)
	local list = CreateFrame("Frame", nil, panel)
	list:SetPoint("TOPLEFT", 2, -2)
	list:SetSize(width - 4, height - 4)
	list.panel = panel
	list.width, list.height, list.rowHeight = width - 4, height - 4, rowHeight
	list.rows, list.data, list.offset = {}, {}, 0
	list.bar = ns.Kit.ScrollBar(list, function(value)
		list.offset = value
		Redraw(list)
	end)
	list.bar:SetPoint("TOPRIGHT", -2, -2)
	list.bar:SetPoint("BOTTOMRIGHT", -2, 2)

	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(self, delta)
		self.offset = self.offset - delta * 3
		Redraw(self)
	end)

	function list:SetRows(data)
		self.data = data
		Redraw(self)
	end

	function list:Resize(newHeight)
		panel:SetHeight(newHeight)
		self:SetHeight(newHeight - 4)
		self.height = newHeight - 4
	end

	function list:ScrollToTop()
		self.offset = 0
	end
	return list
end
