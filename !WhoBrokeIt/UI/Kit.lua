-- Kit.lua: the look of the windows: stone, metal frames, buttons, scroll bars, texts. Taken from
-- the author's other addons (Bag Rat, AuraGrid, DryStreak).
-- There are two styles. "classic" uses the images of the game; "modern" is dark and flat.
-- An image that the game doesn't have is replaced by the flat one: never an error.

local addonName, ns = ...

local Kit = { modern = false }		-- set with the saved data, from ns.db.ui.style
ns.Kit = Kit

local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROCK = "Interface\\FrameGeneral\\UI-Background-Rock"
local BRONZE, STEEL = { 0.45, 0.33, 0.18 }, { 0.24, 0.25, 0.29 }


ns.GOLD = { 1, 0.82, 0 }
ns.GREEN = { 0.3, 0.9, 0.4 }
ns.RED = { 1, 0.4, 0.32 }
ns.ORANGE = { 1, 0.62, 0.25 }
ns.AMBER = { 1, 0.78, 0.42 }
ns.YELLOW = { 0.95, 0.88, 0.45 }
ns.GREY = { 0.65, 0.65, 0.68 }
ns.WHITE = { 1, 1, 1 }


ns.Ready(function()
	Kit.modern = ns.db.ui.style == "modern"
end)


-- Puts a part of an image of the game (from 0 to 1) on a texture. False if we don't have it.
function Kit.Crop(texture, atlas, x1, x2, y1, y2)
	if Kit.modern then return false end
	local info = ns.Game("C_Texture.GetAtlasInfo", atlas)
	local file = info and (info.file or info.filename)
	if not (file and info.leftTexCoord and info.rightTexCoord and info.topTexCoord and info.bottomTexCoord) then
		return false
	end
	local left, top = info.leftTexCoord, info.topTexCoord
	local width, height = info.rightTexCoord - left, info.bottomTexCoord - top
	texture:SetTexture(file)
	texture:SetTexCoord(left + width * (x1 or 0), left + width * (x2 or 1), top + height * (y1 or 0), top + height * (y2 or 1))
	return true
end
local Crop = Kit.Crop


-- An image cut in 9: the corners keep their size, the sides and the center stretch.
-- x1, x2, y1, y2: the useful part of the image. part: the size of a corner in the image,
-- from 0 to 1. size: the same on the screen. Returns the textures, nil without the image.
function Kit.Nine(frame, atlas, x1, x2, y1, y2, part, size, layer)
	local xs, ys = { x1, x1 + part, x2 - part, x2 }, { y1, y1 + part, y2 - part, y2 }
	local pieces = {}
	for row = 1, 3 do
		for column = 1, 3 do
			local piece = frame:CreateTexture(nil, layer or "BACKGROUND")
			if not Crop(piece, atlas, xs[column], xs[column + 1], ys[row], ys[row + 1]) then
				for _, other in ipairs(pieces) do other:Hide() end
				piece:Hide()
				return nil
			end
			local function Corner(c, r)		-- the corner (c, r) of the grid, as a point of the frame
				return (r <= 2 and "TOP" or "BOTTOM") .. (c <= 2 and "LEFT" or "RIGHT"),
					c == 2 and size or c == 3 and -size or 0, r == 2 and -size or r == 3 and size or 0
			end
			local point, x, y = Corner(column, row)
			piece:SetPoint("TOPLEFT", frame, point, x, y)
			point, x, y = Corner(column + 1, row + 1)
			piece:SetPoint("BOTTOMRIGHT", frame, point, x, y)
			pieces[#pieces + 1] = piece
		end
	end
	return pieces
end


-- A plain border around a frame
function Kit.Border(frame, color, size)
	color, size = color or Kit.modern and STEEL or BRONZE, size or 1
	local function Side(from, to, isWide)
		local side = frame:CreateTexture(nil, "BORDER")
		side:SetColorTexture(color[1], color[2], color[3], 1)
		side:SetPoint(from)
		side:SetPoint(to)
		if isWide then side:SetHeight(size) else side:SetWidth(size) end
	end
	Side("TOPLEFT", "TOPRIGHT", true)
	Side("BOTTOMLEFT", "BOTTOMRIGHT", true)
	Side("TOPLEFT", "BOTTOMLEFT", false)
	Side("TOPRIGHT", "BOTTOMRIGHT", false)
end


-- The inside of a list: dark, with a thin border
function Kit.Panel(frame)
	local back = frame:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	if Kit.modern then back:SetColorTexture(0.055, 0.06, 0.075, 1) else back:SetColorTexture(0.043, 0.039, 0.035, 0.92) end
	Kit.Border(frame)
end


----------------------------------------------------------------
-- The window: its stone, and the metal around it
----------------------------------------------------------------
local CORNER, BOTTOM = 95, 100		-- the size of the images, at the top and at the bottom
local SIDE = 44						-- the part of them that we keep


local function MetalFrame(window)
	local metal = CreateFrame("Frame", nil, window)
	metal:SetAllPoints()
	metal:SetFrameLevel(window:GetFrameLevel() + 10)
	local complete = true
	local function Piece(atlas, x1, x2, y1, y2)
		local piece = metal:CreateTexture(nil, "BORDER")
		complete = Crop(piece, atlas, x1, x2, y1, y2) and complete
		return piece
	end
	local function Corner(atlas, point, x, y, width, height, ...)
		local piece = Piece(atlas, ...)
		piece:SetSize(width, height)
		piece:SetPoint(point, metal, point, x, y)
		return piece
	end
	local topLeft = Corner("UI-Frame-PortraitMetal-CornerTopLeft", "TOPLEFT", -13, 16, CORNER, CORNER)
	local topRight = Corner("UI-Frame-Metal-CornerTopRight", "TOPRIGHT", 4, 16, SIDE, CORNER, 1 - SIDE / CORNER, 1)
	local bottomLeft = Corner("UI-Frame-Metal-CornerBottomLeft", "BOTTOMLEFT", -13, -3, SIDE, SIDE,
		0, SIDE / CORNER, 1 - SIDE / BOTTOM, 1)
	local bottomRight = Corner("UI-Frame-Metal-CornerBottomRight", "BOTTOMRIGHT", 4, -3, SIDE, SIDE,
		1 - SIDE / CORNER, 1, 1 - SIDE / BOTTOM, 1)
	local left = Piece("!UI-Frame-Metal-EdgeLeft", 0, SIDE / CORNER)
	left:SetPoint("TOPLEFT", topLeft, "BOTTOMLEFT")
	left:SetPoint("BOTTOMRIGHT", bottomLeft, "TOPRIGHT")
	local right = Piece("!UI-Frame-Metal-EdgeRight", 1 - SIDE / CORNER, 1)
	right:SetPoint("TOPLEFT", topRight, "BOTTOMLEFT")
	right:SetPoint("BOTTOMRIGHT", bottomRight, "TOPRIGHT")
	local bottom = Piece("_UI-Frame-Metal-EdgeBottom", 0, 1, 1 - SIDE / BOTTOM, 1)
	bottom:SetPoint("TOPLEFT", bottomLeft, "TOPRIGHT")
	bottom:SetPoint("BOTTOMRIGHT", bottomRight, "BOTTOMLEFT")

	-- The top is repeated, not stretched: its wood has a grain
	local width, used = window:GetWidth() + 17 - CORNER - SIDE, 0
	while used < width do
		local part = math.min(128, width - used)
		local top = Piece("_UI-Frame-Metal-EdgeTop", 0, part / 128)
		top:SetPoint("TOPLEFT", topLeft, "TOPRIGHT", used, 0)
		top:SetSize(part, CORNER)
		used = used + part
	end
	return metal, complete
end


-- Dresses a window. logo: an image, round, for its top left corner.
-- Returns the frame that is above everything: the title and the buttons go there.
function Kit.Window(window, titleText, logo)
	local metal, isClassic
	if not Kit.modern then
		metal, isClassic = MetalFrame(window)
		if not isClassic then metal:Hide() end
	end
	if not isClassic then
		metal = CreateFrame("Frame", nil, window)
		metal:SetAllPoints()
		metal:SetFrameLevel(window:GetFrameLevel() + 10)
	end

	local back = window:CreateTexture(nil, "BACKGROUND")
	if isClassic then
		back:SetPoint("TOPLEFT", 2, 0)
		back:SetPoint("BOTTOMRIGHT", -2, 5)
		back:SetTexture(ROCK)
		back:SetTexCoord(0, math.min(1, window:GetWidth() / 1024), 0, math.min(1, window:GetHeight() / 1024))
		back:SetVertexColor(0.62, 0.62, 0.62, 1)
	else
		back:SetAllPoints()
		back:SetColorTexture(0.085, 0.09, 0.11, 0.98)
		local band = window:CreateTexture(nil, "BORDER")
		band:SetPoint("TOPLEFT")
		band:SetPoint("TOPRIGHT")
		band:SetHeight(24)
		band:SetColorTexture(0.055, 0.06, 0.075, 1)
		local line = window:CreateTexture(nil, "ARTWORK")		-- the raspberry of the logo
		line:SetPoint("TOPLEFT", band, "BOTTOMLEFT")
		line:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT")
		line:SetHeight(1)
		line:SetColorTexture(0.77, 0.2, 0.41, 1)
		Kit.Border(window)
	end

	local title = metal:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOP", 0, -5)
	title:SetText(titleText)

	local portrait = metal:CreateTexture(nil, isClassic and "BACKGROUND" or "ARTWORK")
	portrait:SetTexture(logo)
	if isClassic then
		portrait:SetSize(60, 60)
		portrait:SetPoint("TOPLEFT", -5, 8)
	else
		portrait:SetSize(38, 38)
		portrait:SetPoint("TOPLEFT", 10, -12)
	end
	return metal
end


----------------------------------------------------------------
-- Buttons
----------------------------------------------------------------

function Kit.Close(parent, onClick)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(24, 24)
	button:SetPoint("TOPRIGHT", 1, 1)
	button:SetScript("OnClick", onClick)
	local cross = button:CreateTexture(nil, "ARTWORK")
	cross:SetAllPoints()
	if Crop(cross, "128-RedButton-Exit") then
		button:SetHighlightTexture(WHITE)
		button:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.12)
	else
		cross:Hide()
		button:SetNormalFontObject("GameFontHighlight")
		button:SetHighlightFontObject("GameFontNormal")
		button:SetText("x")
	end
	return button
end


-- A button. button:SetChosen(true) lights it up, for the choices that stay.
function Kit.Button(parent, width, height, text, onClick)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(width, height)
	if not Kit.Nine(button, "common-dropdown-c-button", 0.17, 0.83, 0.17, 0.83, 0.17, 6) then
		local back = button:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0.13, 0.135, 0.16, 1)
		Kit.Border(button)
	end
	button.glow = button:CreateTexture(nil, "ARTWORK")
	button.glow:SetPoint("TOPLEFT", 1, -1)
	button.glow:SetPoint("BOTTOMRIGHT", -1, 1)
	button.glow:SetColorTexture(1, 0.82, 0, 0.24)
	button:SetHighlightTexture(WHITE)
	button:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.08)
	button:SetNormalFontObject("GameFontNormalSmall")
	button:SetText(text or "")
	button:SetScript("OnClick", onClick)

	function button:SetChosen(chosen)
		self.chosen = chosen and true or false
		self.glow:SetShown(self.chosen)
		self:SetNormalFontObject(self.chosen and "GameFontHighlightSmall" or "GameFontNormalSmall")
	end
	button:SetChosen(false)
	return button
end


-- A box to tick, with its text at the right. The text is part of the button.
function Kit.Check(parent, text, width, onClick)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(width, 20)
	local box = button:CreateTexture(nil, "BACKGROUND")
	box:SetSize(17, 17)
	box:SetPoint("LEFT")
	if not Crop(box, "checkbox-minimal") then box:SetColorTexture(0.2, 0.2, 0.23, 1) end
	button.tick = button:CreateTexture(nil, "ARTWORK")
	button.tick:SetPoint("CENTER", box)
	if Crop(button.tick, "checkmark-minimal") then
		button.tick:SetSize(17, 17)
	else
		button.tick:SetSize(9, 9)
		button.tick:SetColorTexture(1, 0.82, 0, 1)
	end
	local label = ns.CreateText(button, "GameFontHighlightSmall")
	label:SetPoint("LEFT", 24, 0)
	label:SetText(text)
	button:SetHighlightTexture(WHITE)
	button:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.05)
	button:SetScript("OnClick", onClick)
	return button
end


----------------------------------------------------------------
-- The scroll bar: bar:SetRange(max, value), and onScroll(value) when the player moves it
----------------------------------------------------------------
function Kit.ScrollBar(parent, onScroll)
	local bar = CreateFrame("Slider", nil, parent)
	bar:SetOrientation("VERTICAL")
	bar:SetWidth(8)
	bar:SetValueStep(1)
	bar:EnableMouse(true)
	local track = bar:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints()
	track:SetColorTexture(1, 1, 1, 0.06)
	bar:SetThumbTexture(WHITE)
	local thumb = bar:GetThumbTexture()
	thumb:SetSize(8, 34)
	if Kit.modern then thumb:SetVertexColor(0.45, 0.47, 0.53, 1) else thumb:SetVertexColor(0.55, 0.45, 0.3, 1) end

	local isSetting = false
	bar:SetScript("OnValueChanged", function(_, value)
		if not isSetting then onScroll(math.floor(value + 0.5)) end
	end)
	function bar:SetRange(max, value)
		isSetting = true
		self:SetMinMaxValues(0, math.max(1, max))
		self:SetValue(value)
		isSetting = false
		self:SetShown(max > 0)
	end
	return bar
end


----------------------------------------------------------------
-- Texts
----------------------------------------------------------------

-- One line, cut with "..." when it's too long
function ns.CreateText(parent, font, justify)
	local text = parent:CreateFontString(nil, "OVERLAY", font)
	text:SetJustifyH(justify or "LEFT")
	text:SetWordWrap(false)
	return text
end


-- Several lines
function ns.CreateParagraph(parent, font, width)
	local text = ns.CreateText(parent, font)
	text:SetJustifyV("TOP")
	text:SetWordWrap(true)
	text:SetWidth(width)
	return text
end


function ns.Paint(text, color)
	text:SetTextColor(color[1], color[2], color[3])
end


-- A text of the game or of another addon: its "|" must be shown, not obeyed
function ns.Escape(text)
	return (tostring(ns.Readable(text) or "?"):gsub("|", "||"))
end


----------------------------------------------------------------
-- What is too tall for its place: scroll.child scrolls inside, with the wheel or the bar.
-- kind: the kind of frame of the child. scroll:Fit() after each change of a height.
----------------------------------------------------------------
local BAR = 14			-- the room of the scroll bar, at the right

function Kit.Scroll(parent, width, height, kind)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	scroll:SetSize(width - BAR, height)
	scroll.at = 0
	local child = CreateFrame(kind or "Frame", nil, scroll)
	child:SetSize(width - BAR, 10)
	child:SetPoint("TOPLEFT")
	scroll:SetScrollChild(child)
	scroll.child = child
	scroll.bar = Kit.ScrollBar(parent, function(value)
		scroll.at = value
		scroll:SetVerticalScroll(value)
	end)
	scroll.bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 4, 0)
	scroll.bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 4, 0)

	function scroll:Fit()
		local range = math.max(0, math.ceil(child:GetHeight() - self:GetHeight()))
		self.at = math.max(0, math.min(self.at, range))
		self.bar:SetRange(range, self.at)
		self:SetVerticalScroll(self.at)
	end
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		self.at = self.at - delta * 36
		self:Fit()
	end)
	-- The game measures the text of an edit box a moment after SetText: it tells it here
	scroll:SetScript("OnScrollRangeChanged", scroll.Fit)
	return scroll
end


-- A text to select and copy, that can't be changed. box:SetText(text), box:SelectAll(), box:Resize(height)
function Kit.TextBox(parent, width, height)
	local box = CreateFrame("Frame", nil, parent)
	box:SetSize(width, height)
	Kit.Panel(box)
	local scroll = Kit.Scroll(box, width - 10, height - 12, "EditBox")
	scroll:SetPoint("TOPLEFT", 6, -6)
	local edit = scroll.child
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject("GameFontHighlightSmall")
	edit:EnableMouse(true)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	edit:SetScript("OnTextChanged", function(self, byPlayer)
		if byPlayer then
			self:SetText(box.content)
			self:HighlightText()
		end
	end)
	box.scroll, box.edit, box.content = scroll, edit, ""

	-- The same text again changes nothing: the player may be selecting it
	function box:SetText(text)
		if text == self.content then return end
		self.content = text
		edit:SetText(text)
		scroll.at = 0
		scroll:Fit()
	end

	function box:SelectAll()
		edit:SetFocus()
		edit:HighlightText()
	end

	function box:Resize(newHeight)
		self:SetHeight(newHeight)
		scroll:SetHeight(newHeight - 12)
		scroll:Fit()
	end
	return box
end


----------------------------------------------------------------
-- A frame that the player can drag. Its place is saved in ns.db.ui[key].
----------------------------------------------------------------
function ns.CreateMovable(name, key, width, height)
	local panel = CreateFrame("Frame", name, UIParent)
	panel:SetSize(width, height)
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	panel:EnableMouse(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
	panel:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relativePoint, x, y = self:GetPoint()
		ns.db.ui[key] = { point, relativePoint, x, y }
	end)
	panel:Hide()

	local place = ns.db.ui[key]
	if type(place) == "table" and place[4] then
		panel:SetPoint(place[1], UIParent, place[2], place[3], place[4])
	else
		panel:SetPoint("CENTER")
	end
	return panel
end
