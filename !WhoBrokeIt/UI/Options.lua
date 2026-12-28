-- Options.lua: the page of the options, and the button around the minimap

local addonName, ns = ...
local L = ns.L

-- { key in ns.db.ui, text, isOnKey }. isOnKey: the key says "shown"; else it says "hidden",
-- so that nothing saved means the default
local CHOICES = {
	{ "hideMessage", L["When a new problem appears, one line in the chat"] },
	{ "hideLogin", L["At login, say if the last session ended badly"], needsTrust = true },
	{ "summary", L["Summary at each login, one line in the chat"], true },
	{ "hideMinimap", L["Button around the minimap"] },
}


-- No signal of a bad end is trusted yet (see Crash.lua): an option about it would be a promise we can't keep
local function IsOffered(choice)
	return not choice.needsTrust or ns.Crash.TRUST.flag or ns.Crash.TRUST.played
end


local function IsOn(choice)
	return (ns.db.ui[choice[1]] == true) == (choice[3] == true)
end


function ns.PAGES.options(page)
	local panel = CreateFrame("Frame", nil, page)
	panel:SetSize(ns.PAGE_WIDTH, ns.PAGE_HEIGHT)
	panel:SetPoint("TOPLEFT")
	ns.Kit.Panel(panel)

	page.checks = {}
	local choices = {}
	for _, choice in ipairs(CHOICES) do
		if IsOffered(choice) then choices[#choices + 1] = choice end
	end
	for i, choice in ipairs(choices) do
		local check = ns.Kit.Check(panel, choice[2], 520, function()
			ns.db.ui[choice[1]] = not ns.db.ui[choice[1]] or nil
			ns.UpdateMinimapButton()
			page:Redraw()
		end)
		check:SetPoint("TOPLEFT", 16, -16 - (i - 1) * 26)
		page.checks[i] = check
	end

	local top = -16 - #choices * 26 - 16
	local label = ns.CreateText(panel, "GameFontNormal")
	label:SetPoint("TOPLEFT", 16, top - 4)
	label:SetText(L["Look of the window"])
	page.classic = ns.Kit.Button(panel, 110, 22, L["Classic"], function() ns.SetStyle(nil) end)
	page.classic:SetPoint("TOPLEFT", 220, top)
	page.modern = ns.Kit.Button(panel, 110, 22, L["Modern"], function() ns.SetStyle("modern") end)
	page.modern:SetPoint("LEFT", page.classic, "RIGHT", 4, 0)

	-- Two clicks: what is forgotten doesn't come back
	page.clear = ns.Kit.Button(panel, 324, 22, "", function()
		if page.isSure then ns.ClearErrors() end
		page.isSure = not page.isSure
		page:Redraw()
	end)
	page.clear:SetPoint("TOPLEFT", 16, top - 42)

	local note = ns.CreateParagraph(panel, "GameFontHighlightSmall", ns.PAGE_WIDTH - 32)
	note:SetPoint("BOTTOMLEFT", 16, 14)
	ns.Paint(note, ns.GREY)
	note:SetText(L["\"Fine\" means that nothing was seen, not that an addon has no bug. Only the errors of the last 7 days count."])

	function page:Enter() self.isSure = false end

	function page:Redraw()
		for i, choice in ipairs(choices) do self.checks[i].tick:SetShown(IsOn(choice)) end
		self.classic:SetChosen(ns.db.ui.style ~= "modern")
		self.modern:SetChosen(ns.db.ui.style == "modern")
		self.clear:SetText(self.isSure and L["Sure? Click again to forget them"] or L["Forget all the errors"])
	end
end


----------------------------------------------------------------
-- The button around the minimap. Its name ends with "MinimapButton": MiniDock and others
-- find it that way.
----------------------------------------------------------------
local button
local isMarked = false


local function PlaceButton()
	local angle = math.rad(ns.db.ui.minimapAngle or 200)
	local radius = Minimap:GetWidth() / 2 + 10
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end


local function FollowMouse()
	local x, y = Minimap:GetCenter()
	local mouseX, mouseY = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	ns.db.ui.minimapAngle = math.deg(math.atan2(mouseY / scale - y, mouseX / scale - x))
	PlaceButton()
end


local function ShowTooltip(self)
	local text, color = ns.Headline()
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("Who Broke It?")
	GameTooltip:AddLine(text, color[1], color[2], color[3])
	local why = ns.Blindness()
	if why then GameTooltip:AddLine(why, 1, 1, 1, true) end
	GameTooltip:AddLine(L["Left-click: which addon, and what to do"], 1, 1, 1)
	GameTooltip:AddLine(L["Right-click: options"], 1, 1, 1)
	GameTooltip:Show()
end


local function CreateMinimapButton()
	button = CreateFrame("Button", "WhoBrokeItMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetTexture(ns.LOGO)
	button.icon:SetSize(21, 21)
	button.icon:SetPoint("TOPLEFT", 6, -5)
	local ring = button:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	ring:SetSize(53, 53)
	ring:SetPoint("TOPLEFT")

	-- The mark: a red "!" that says "something new"
	button.mark = CreateFrame("Frame", nil, button)
	button.mark:SetSize(12, 14)
	button.mark:SetPoint("TOPRIGHT", 1, 1)
	local back = button.mark:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.85, 0.1, 0.05, 1)
	local sign = ns.CreateText(button.mark, "GameFontHighlightSmall", "CENTER")
	sign:SetPoint("CENTER")
	sign:SetText("!")

	button:SetScript("OnClick", WhoBrokeIt_OnCompartmentClick)
	button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", FollowMouse) end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", ShowTooltip)
	button:SetScript("OnLeave", GameTooltip_Hide)
	PlaceButton()
end


function ns.UpdateMinimapButton()
	if not button and not ns.db.ui.hideMinimap and Minimap then CreateMinimapButton() end
	if not button then return end
	button:SetShown(not ns.db.ui.hideMinimap)
	button.mark:SetShown(isMarked)
end


-- Something new to look at, or it has been seen
function ns.SetMark(marked)
	isMarked = marked
	ns.UpdateMinimapButton()
end

ns.On("PLAYER_LOGIN", ns.UpdateMinimapButton)
