-- Addons.lua: the installed addons, and how much time they take.
--
-- ns.Addons.List()		in the order of the game (don't change it, it is kept until something changes):
--	{ name, title (as the game gives it: never shown), plain (without colors and pictures: this one is), version, enabled (for this character), loaded, reason, onDemand,
--	  needs = { names }, outOfDate = true|nil }
-- ns.Addons.Get(name)		one of them, or nil when it isn't installed
-- ns.Addons.Time(name)		{ average, recent, peak (milliseconds per frame), slow (frames over 50 ms per minute,
--	  without the first minute after loading), minutes (how long it was counted) }, or nil when the game doesn't measure
-- ns.db.times			saved when leaving after 5 minutes or more: the slowest ones, to set the limit of "heavy" from real numbers
-- ns.Plain(title)			a text without its colors, pictures and links. No "|" is left: nothing can change what is written after it

local addonName, ns = ...

local FIRST_MINUTE = 60			-- everything is slow just after a load: not counted

ns.Addons = {}

local list, byName


function ns.Plain(title)
	title = title:gsub("||", "/"):gsub("|n", " "):gsub("|[cC]%x%x%x%x%x%x%x%x", ""):gsub("|[cC]n[^:|]*:", ""):gsub("|[rR]", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
		:gsub("|H.-|h", ""):gsub("|h", "")
		:gsub("|[TAH].*$", ""):gsub("|[cC]%x*", ""):gsub("|%a?", "")		-- cut or damaged codes
	return (title:gsub("[ \t\r\n]+", " "):gsub("^ ", ""):gsub(" $", ""))
end


local function Text(value)
	value = ns.Readable(value)
	return type(value) == "string" and value ~= "" and value or nil
end


local function Read()
	local me = ns.Me()
	local _, _, _, gameVersion = ns.Game("GetBuildInfo")
	list, byName = {}, {}
	for i = 1, ns.Game("C_AddOns.GetNumAddOns") or 0 do
		local name, title, _, _, reason = ns.Game("C_AddOns.GetAddOnInfo", i)
		if Text(name) and not name:find("^Blizzard_") and name:sub(1, #addonName + 1) ~= addonName .. "_" then		-- nor our two empty ones
			local interface = tonumber(ns.Readable(ns.Game("C_AddOns.GetAddOnInterfaceVersion", name)))
			local _, loaded = ns.Game("C_AddOns.IsAddOnLoaded", name)
			local addon = {
				name = name, title = Text(title) or name, version = Text(ns.Game("C_AddOns.GetAddOnMetadata", name, "Version")),
				enabled = (ns.Game("C_AddOns.GetAddOnEnableState", name, me) or 0) > 0,
				loaded = loaded == true, reason = Text(reason),
				onDemand = ns.Game("C_AddOns.IsAddOnLoadOnDemand", name) == true,
				needs = { ns.Game("C_AddOns.GetAddOnDependencies", name) },
				outOfDate = interface and gameVersion and interface > 0 and interface < gameVersion or nil,
			}
			addon.plain = ns.Plain(addon.title)
			if addon.plain == "" then addon.plain = name end
			list[#list + 1], byName[name], byName[name:lower()] = addon, addon, byName[name:lower()] or addon
		end
	end
	local result, names = list, byName
	if not me then list, byName = nil, nil end		-- too early for the states of this character: ask again later
	return result, names
end


function ns.Addons.List()
	if list then return list end
	return (Read())
end


function ns.Addons.Get(name)
	if type(name) ~= "string" then return end
	local names = byName
	if not list then names = select(2, Read()) end
	return names[name] or names[name:lower()]
end


local function Changed() list, byName = nil, nil end


----------------------------------------------------------------
-- The time they take. The game measures by itself: nothing runs here, we only read.
----------------------------------------------------------------
local start = {}				-- [name] = { slow = frames already slow at the end of its first minute, at = when }

local function Metric(name, metric)
	local id = Enum and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric[metric]
	return id and tonumber(ns.Readable(ns.Game("C_AddOnProfiler.GetAddOnMetric", name, id)))
end


local function StartCounting(name)
	start[name] = { slow = Metric(name, "CountTimeOver50Ms") or 0, at = GetTime() }
end


function ns.Addons.Time(name)
	if ns.Game("C_AddOnProfiler.IsEnabled") ~= true then return end
	local average = Metric(name, "SessionAverageTime")
	if not average then return end
	local from, slow, minutes = start[name], 0, 0
	if from then
		-- During the first minute counted, the frames themselves: one slow frame after a second is not 60 per minute
		minutes = (GetTime() - from.at) / 60
		slow = ((Metric(name, "CountTimeOver50Ms") or 0) - from.slow) / math.max(1, minutes)
	end
	return { average = average, recent = Metric(name, "RecentAverageTime") or 0, peak = Metric(name, "PeakTime") or 0, slow = math.max(0, slow),
		minutes = minutes }
end


local isIn = false

ns.On("ADDON_LOADED", function(name)
	Changed()
	if isIn then C_Timer.After(FIRST_MINUTE, function() StartCounting(name) end) end	-- loaded on demand
end)

ns.On("PLAYER_LOGIN", function()
	Changed()
	isIn = true
	C_Timer.After(FIRST_MINUTE, function()
		for _, addon in ipairs(ns.Addons.List()) do
			if addon.loaded then StartCounting(addon.name) end
		end
	end)
end)


ns.On("PLAYER_LOGOUT", function()
	local times = {}
	for _, addon in ipairs(ns.Addons.List()) do
		local spent = addon.loaded and ns.Addons.Time(addon.name)
		if spent and spent.minutes >= 5 then
			times[#times + 1] = { name = addon.name, slow = spent.slow, average = spent.average, peak = spent.peak, minutes = math.floor(spent.minutes) }
		end
	end
	if not times[1] then return end
	table.sort(times, function(a, b)
		if a.slow ~= b.slow then return a.slow > b.slow end
		return a.average > b.average
	end)
	for i = #times, 11, -1 do times[i] = nil end
	ns.db.times = times
end)
