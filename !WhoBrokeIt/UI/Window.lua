-- Window.lua: the window of /wbi: its tabs, and the page shown (see Pages.lua)

local addonName, ns = ...
local L = ns.L

local WIDTH, HEIGHT = 720, 500
local EDGE, TABS, PAGE = 10, 31, 58			-- the last two: how far from the top

local current, what = "addons", nil			-- the page, and what it is about (the name of an addon)

-- The tab lit up for the pages that have none
local TAB_OF = { detail = "addons", report = "addons", crash = "addons" }


local function BuildWindow()
	local window = ns.CreateMovable("WhoBrokeItWindow", "window", WIDTH, HEIGHT)
	window:SetFrameStrata("HIGH")
	local top = ns.Kit.Window(window, "Who Broke It?", ns.LOGO)
	ns.Kit.Close(top, function() window:Hide() end)

	window.tabs, window.pages = {}, {}
	local function Tab(name, width, text)
		local tab = ns.Kit.Button(top, width, 22, text, function() ns.OpenPage(name) end)
		window.tabs[name] = tab
		return tab
	end
	Tab("addons", 100, L["Addons"]):SetPoint("TOPLEFT", 66, -TABS)
	Tab("find", 160, L["Find the culprit"]):SetPoint("LEFT", window.tabs.addons, "RIGHT", 4, 0)
	Tab("others", 150, L["Other errors"]):SetPoint("LEFT", window.tabs.find, "RIGHT", 4, 0)
	Tab("options", 100, L["Options"]):SetPoint("TOPRIGHT", -EDGE, -TABS)
	return window
end


-- A page is built the first time it's asked for
local function PageOf(window, name)
	local page = window.pages[name]
	if not page then
		page = CreateFrame("Frame", nil, window)
		page:SetSize(ns.PAGE_WIDTH, ns.PAGE_HEIGHT)
		page:SetPoint("TOPLEFT", EDGE, -PAGE)
		page.Enter = function() end			-- the pages that need it have their own
		ns.PAGES[name](page)
		window.pages[name] = page
	end
	return page
end


ns.OnChange(function()
	local window = ns.window
	if window and window:IsShown() then PageOf(window, current):Redraw() end
end)


-- Shows a page of the window: "addons", "find", "others", "options",
-- "detail" (about = an addon), "report" (about = an addon, or nil for everything), "crash"
function ns.OpenPage(name, about)
	ns.window = ns.window or BuildWindow()
	local window = ns.window
	current, what = name, about
	window:Show()
	local page = PageOf(window, name)
	for other, frame in pairs(window.pages) do frame:SetShown(other == name) end
	for tab, button in pairs(window.tabs) do button:SetChosen(tab == (TAB_OF[name] or name)) end
	page:Enter(about)
	if name == "addons" then ns.SetMark(false) end
	page:Redraw()				-- last: a page with nothing to show opens another one
end


function ns.IsPageShown(name)
	return ns.window ~= nil and ns.window:IsShown() and current == name
end


-- The page that matters now: a search that is going on comes first
function ns.OpenWindow()
	ns.OpenPage(ns.Finder.Prompt() and "find" or "addons")
end


function ns.ToggleWindow()
	if ns.window and ns.window:IsShown() then ns.window:Hide() else ns.OpenWindow() end
end


-- The other style: the window is built again, the old one stays hidden until /reload
function ns.SetStyle(style)
	ns.db.ui.style = style
	ns.Kit.modern = style == "modern"
	local isOpen = ns.window and ns.window:IsShown()
	if ns.window then ns.window:Hide() end
	ns.window = nil
	if isOpen then ns.OpenPage(current, what) end
end


-- Escape closes the window: the game finds it by its name
ns.On("PLAYER_LOGIN", function() table.insert(UISpecialFrames, "WhoBrokeItWindow") end)


-- The addon's button in the menu under the minimap (see the .toc)
function WhoBrokeIt_OnCompartmentClick(_, mouseButton)
	if mouseButton == "RightButton" then ns.OpenPage("options") else ns.ToggleWindow() end
end
