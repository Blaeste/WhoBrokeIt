-- Alerts.lua: what the addon says by itself. Quiet: one line for a problem never seen before,
-- never in combat; and at login, only if there is something to finish or to know.

local addonName, ns = ...
local L = ns.L

local DELAY = 2				-- seconds: errors come in groups, one line for all of them
local MOST_NAMES = 3		-- in one line

local told = {}				-- told[addon] = its problem: once per session
local news = {}				-- the problems to talk about: { name, sure }
local isWaiting = false


----------------------------------------------------------------
-- What must wait for the end of the combat
----------------------------------------------------------------
local later = {}

local function WhenQuiet(fn)
	if InCombatLockdown() then later[#later + 1] = fn else fn() end
end

ns.On("PLAYER_REGEN_ENABLED", function()
	local list = later
	later = {}
	for _, fn in ipairs(list) do fn() end
end)


----------------------------------------------------------------
-- A new problem
----------------------------------------------------------------
local function TitleOf(name)
	local addon = ns.Addons.Get(name)
	return addon and (addon.plain or addon.title) or name
end


local function TellThese(problems, isSure, sentence)
	local list, count = {}, 0
	for _, problem in ipairs(problems) do
		if problem.sure == isSure then
			count = count + 1
			if count <= MOST_NAMES then list[count] = TitleOf(problem.name) end
		end
	end
	if count == 0 then return end
	local text = table.concat(list, ", ")
	if count > MOST_NAMES then text = L["%s and %d more"]:format(text, count - MOST_NAMES) end
	ns.Print(sentence:format(text))
end


local function Tell()
	isWaiting = false
	local problems = news
	news = {}
	if ns.db.ui.hideMessage then return end
	TellThese(problems, true, L["New problem with %s. Type /wbi to see what to do."])
	TellThese(problems, false, L["Maybe a problem with %s. Type /wbi to see what to do."])
end


ns.On("WBI_ERROR", function(entry, isNew)
	ns.Changed()
	local name = entry.addon
	if not isNew or not name or entry.sort == "typed" or entry.sort == "blizzard" then return end
	if name == "?" or name == "-" then return end			-- no addon to name: it waits in "Other errors"
	if not ns.Addons.Get(name) then return end			-- "?", or not installed: see "Other errors"
	if told[name] then
		told[name].sure = told[name].sure or entry.sure == true		-- not told yet: the sure one wins
		return
	end
	told[name] = { name = name, sure = entry.sure == true }
	news[#news + 1] = told[name]
	if not ns.IsPageShown("addons") then ns.SetMark(true) end
	if not isWaiting then
		isWaiting = true
		C_Timer.After(DELAY, function() WhenQuiet(Tell) end)
	end
end)


----------------------------------------------------------------
-- At login: a search to go on with, a session that ended badly, or the summary for who wants it
----------------------------------------------------------------
-- Opens by itself only once: after that it waits in the page "Addons" until "Got it".
-- "Once" counts only if it could be seen: still there after a moment. If not, the next load shows it.
local SEEN, RETRY = 1, 5		-- seconds
local opened					-- the bad end shown in this session
local isTrying = false

local function ShowCrash()
	local last = ns.Crash.Last()
	if ns.db.ui.hideLogin or not last or last.when == ns.db.ui.crashShown or last.when == opened then return end
	if ns.Finder.Prompt() then return end			-- one thing at a time
	if not UIParent:IsVisible() then				-- a film, or the interface is hidden
		if isTrying then return end
		isTrying = true
		C_Timer.After(RETRY, function() isTrying = false WhenQuiet(ShowCrash) end)
		return
	end
	opened = last.when
	ns.OpenPage("crash")
	C_Timer.After(SEEN, function()
		if ns.window and ns.window:IsVisible() then ns.db.ui.crashShown = last.when end
	end)
end


local function TellSummary()
	local text, _, _, numbers = ns.Headline()
	ns.Print(L["%s (%s). Type /wbi to know more."]:format(ns.Blindness() or text, numbers))
end


local isChecked = false
local isReady = false			-- not before: the game closes the windows when the world comes, and "once" would be spent
local isLate = false			-- the addons were not readable at the login: the search says so when they are

ns.On("PLAYER_ENTERING_WORLD", function(isLogin)	-- also sent at each loading screen
	if isChecked then return end
	isChecked = true
	C_Timer.After(1, function()						-- the other files have finished their own work
		if not (ns.Finder and ns.Crash) then return end
		isReady = true
		WhenQuiet(function()
			local prompt, why = ns.Finder.Prompt()
			if prompt then ns.OpenPage("find") return end	-- during a search the numbers mean nothing
			isLate = why == "unknown"
			if isLogin and ns.db.ui.summary then TellSummary() end
			ShowCrash()
		end)
	end)
end)

-- Found later: the server answers when it wants
ns.On("WBI_CRASH", function()
	if isReady then WhenQuiet(ShowCrash) end
end)
ns.On("WBI_FINDER", function()
	ns.Changed()
	if isReady then C_Timer.After(0, function() WhenQuiet(ShowCrash) end) end		-- it waited for the end of the search
	if not isLate then return end
	WhenQuiet(function()
		if not isLate or not ns.Finder.Prompt() then return end
		isLate = false
		ns.OpenPage("find")
	end)
end)
