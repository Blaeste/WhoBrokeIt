-- Verdict.lua: the state of each addon, in one plain sentence, and what to do.
--
-- ns.Verdict(name)	{ name, title (plain), state, text, advice, errors = { entries that count, the last seen first }, count (times they were seen),
--			past = { its other entries: history, never a reason to accuse it } }
--			nil when the addon isn't installed
-- ns.Verdicts()	all of them, the worst first, then by title
-- ns.Summary()		{ broken = n, blocked = n, suspect = n, noload = n, heavy = n, fine = n, off = n }
-- ns.WhyPast(entry)	nil when it tells something about now, else "old" (noted before we were installed), "days", "update" or "quiet"
-- ns.OtherErrors()	the entries that belong to no installed addon, the last seen first
--
-- state, the worst first: "broken", "blocked", "suspect" (errors, but none is surely its own), "noload" (enabled, but does not load), "heavy", "fine", "off"
-- Honest: the errors are facts, their owner is sometimes only the most likely one, and "fine" means "nothing seen".

local addonName, ns = ...
local L = ns.L

local DAYS = 7			-- older errors don't count
local QUIET = 3			-- nor those that did not come back in so many sessions of 10 minutes or more
local HEAVY = 5			-- slow frames per minute. Provisional: ns.db.times will give real numbers
local LONG_ENOUGH = 5		-- minutes counted before we dare to say it
local RANK = { broken = 1, blocked = 2, suspect = 3, noload = 4, heavy = 5, fine = 6, off = 7 }


----------------------------------------------------------------
-- The errors of each addon
----------------------------------------------------------------
-- An error is a problem of now when it was seen with the version that is installed, in the last days, and came back in
-- one of the last sessions of its character. Else it is history. addon: nil when it belongs to no installed one.
local function WhyPast(entry, addon)
	if entry.old then return "old" end					-- its version is not known: maybe corrected since
	if addon and entry.version and addon.version and entry.version ~= addon.version then return "update" end
	if (entry.last or 0) < time() - DAYS * 86400 then return "days" end
	if (tonumber(entry.quiet) or 0) >= QUIET then return "quiet" end
end

function ns.WhyPast(entry) return WhyPast(entry, ns.Addons.Get(entry.addon)) end


-- [name of the addon] = { counted = {...}, past = {...} }, and the entries of nobody
local function Group()
	local groups, others = {}, {}
	for _, entry in ipairs(ns.Errors.List()) do
		local addon = entry.sort ~= "typed" and entry.sort ~= "blizzard" and ns.Addons.Get(entry.addon)
		if addon then
			local group = groups[addon.name] or { counted = {}, past = {} }
			groups[addon.name] = group
			table.insert(WhyPast(entry, addon) and group.past or group.counted, entry)
		else
			others[#others + 1] = entry
		end
	end
	return groups, others
end


----------------------------------------------------------------
-- Sentences
----------------------------------------------------------------
local function Times(n)
	return n == 1 and L["once"] or L["%d times"]:format(n)
end


local function Day(text)
	return tostring(text or "?"):sub(1, 10)
end


local function ErrorText(errors, count, isSuspect)
	local n, last = #errors, Day(errors[1].time)
	if isSuspect then
		if n == 1 then return L["Probably the cause of an error, seen %s, the last time on %s."]:format(Times(count), last) end
		return L["Probably the cause of %d errors, seen %s in all, the last time on %s."]:format(n, Times(count), last)
	end
	if n == 1 then return L["It made an error, seen %s, the last time on %s."]:format(Times(count), last) end
	return L["It made %d errors, seen %s in all, the last time on %s."]:format(n, Times(count), last)
end


local function LibraryOf(entry)
	return entry.msg:match("Cannot find a library instance of \"([^\"]+)\"")
end


local function BrokenAdvice(addon, errors)
	for _, e in ipairs(errors) do
		if e.sort == "library" then
			return L["It needs the library %s and doesn't find it. Install the addon again, with all its files. If that is not enough, tell its author."]
				:format(LibraryOf(e) or "?")
		end
	end
	if addon.outOfDate then
		return L["It was made for an older version of the game: look for an update. If there is none, copy the report and send it to its author."]
	end
	return L["Look for an update. If you already have the last version, copy the report and send it to its author."]
end


-- Which needed addon stops it, and why. The needed addon may itself be stopped by another one.
local function Blocker(addon, seen)
	seen = seen or {}
	seen[addon.name] = true
	for _, need in ipairs(addon.needs) do
		local other = ns.Addons.Get(need)
		if not other then
			if not need:find("^Blizzard_") then return need, "MISSING" end
		elseif not seen[other.name] and not other.loaded then
			local name, why = Blocker(other, seen)
			if name then return name, why end
			if not other.enabled then return other.plain, "DISABLED" end
			if other.reason and other.reason ~= "DEMAND_LOADED" then return other.plain, other.reason end
		end
	end
end


local function NoLoadTexts(addon)
	local reason = addon.reason or "?"
	-- No reason: the needed addon is off here but on for another character, and the game calls that fine
	if reason:find("^DEP_") or not addon.reason then
		local need, why = Blocker(addon)
		if why == "MISSING" then
			return L["It doesn't load: it needs %s, which is not installed."]:format(need), L["Install %s, or turn this addon off."]:format(need)
		elseif why == "DISABLED" then
			return L["It doesn't load: it needs %s, which is turned off."]:format(need), L["Turn on %s in the list of addons, then reload."]:format(need)
		elseif why == "INTERFACE_VERSION" then
			return L["It doesn't load: it needs %s, which is made for an older version of the game."]:format(need),
				L["Update %s. If there is no update, tick \"Load out of date AddOns\" in the list of addons."]:format(need)
		end
		return L["It doesn't load: an addon it needs doesn't load."], L["Look at the addons it needs: update them, or install them again."]
	elseif reason == "INTERFACE_VERSION" then
		return L["It doesn't load: it is made for an older version of the game."],
			L["Update it. If there is no update, tick \"Load out of date AddOns\" in the list of addons: it may work, or make errors."]
	elseif reason == "MISSING" or reason == "CORRUPT" then
		return L["It doesn't load: its files are missing or damaged."], L["Install it again."]
	elseif reason == "BANNED" or reason == "INSECURE" then
		return L["It doesn't load: the game refuses it."], L["Look for another version of it, or remove it."]
	end
	return L["It is turned on, but it didn't load. The game says: %s."]:format(reason), L["Install it again. If that is not enough, tell its author."]
end


-- Another addon keeps the errors for itself: "nothing seen" would be a lie
local function BlindTexts(blind)
	if blind == true then
		return L["Can't tell: another addon keeps the errors for itself, so they are not seen here."],
			L["Look for an addon that shows or hides errors, turn it off, then reload."]
	end
	return L["Can't tell: %s keeps the errors for itself, so they are not seen here."]:format(blind), L["Turn off %s, then reload."]:format(blind)
end


local function FineText(addon, group)
	local last = group.past[1]
	local why = last and WhyPast(last, addon)
	if why == "update" then return L["It had problems before its update. None seen since."] end
	if why == "quiet" then return L["A problem was noted on %s. It did not come back in the last %d long sessions of the character that had it."]:format(Day(last.time), last.quiet) end
	if why == "old" and (last.last or 0) >= time() - DAYS * 86400 then
		return L["A problem was noted on %s, before Who Broke It? was installed: the version of this addon at that time is not known. Not seen since."]:format(Day(last.time))
	end
	if not addon.loaded and addon.onDemand then return L["It loads only when it is needed. Nothing wrong seen."] end
	local since = ns.db.since or ns.Date()
	if since < ns.Date(time() - DAYS * 86400) then return L["Nothing wrong seen in the last %d days."]:format(DAYS) end
	return L["Nothing wrong seen since %s."]:format(Day(since))
end


----------------------------------------------------------------
-- The verdict
----------------------------------------------------------------
-- An addon of the kind "load when needed" that waits is fine, whatever it is waiting with
local function IsWaiting(addon)
	return addon.onDemand and (addon.reason == nil or addon.reason == "DEMAND_LOADED" or addon.reason == "DEP_DEMAND_LOADED")
end


local function Judge(addon, group)
	local v = { name = addon.name, title = addon.plain, errors = group.counted, past = group.past, count = 0 }
	local isBroken, blocked, times, isHarmless = false, nil, 0, true		-- what is surely its own
	local surely, seen = {}, 0
	for _, e in ipairs(v.errors) do
		v.count = v.count + (e.count or 1)
		if e.sure then surely[#surely + 1], seen = e, seen + (e.count or 1) end
		if e.sure and e.sort == "blocked" then
			blocked, times = blocked or e, times + (e.count or 1)
			isHarmless = isHarmless and e.kind ~= "error"		-- an error stops the addon's code, a refused action doesn't
		elseif e.sure then
			isBroken = true
		end
	end

	-- What it is now comes before what it did: an addon that is off or doesn't load can't be what bothers the player
	if not addon.loaded and not addon.enabled then
		v.state, v.text, v.advice = "off", L["Turned off for this character."], L["Nothing to do. If you miss it, turn it on in the list of addons."]
	elseif not addon.loaded and not addon.reason and not addon.onDemand and not Blocker(addon) then
		v.state, v.text, v.advice = "off", L["Turned on, but it will load only after a reload."], L["Type /reload when you want it."]
	elseif not addon.loaded and not IsWaiting(addon) then
		v.state = "noload"
		v.text, v.advice = NoLoadTexts(addon)
	elseif isBroken then
		v.state, v.text, v.advice = "broken", ErrorText(surely, seen), BrokenAdvice(addon, surely)
	elseif blocked then
		v.state = "blocked"
		v.text = L["Blizzard refused something it tried to do, %s, the last time on %s."]:format(Times(times), Day(blocked.time))
		v.advice = isHarmless and L["Often harmless. If a button or a window doesn't react, type /reload out of combat. If it comes back, update the addon or send the report to its author."]
			or BrokenAdvice(addon, surely)
	elseif #v.errors > 0 then
		v.state, v.text = "suspect", ErrorText(v.errors, v.count, true)
		v.advice = L["Not certain: it may only be close to the error. Look for an update. If it comes back, try a while without this addon, or send the report to its author."]
	else
		local spent = addon.loaded and ns.Addons.Time(addon.name)
		if spent and spent.minutes >= LONG_ENOUGH and spent.slow >= HEAVY then
			v.state = "heavy"
			v.text = L["It may slow the game down: about %d slow frames per minute."]:format(math.floor(spent.slow + 0.5))
			v.advice = L["Turn off what you don't use in its options. If the game still stutters, try a while without it."]
		else
			v.state = "fine"
			local blind = ns.Errors.Blind()
			if blind then v.text, v.advice = BlindTexts(blind) else v.text, v.advice = FineText(addon, group), L["Nothing to do."] end
		end
	end
	return v
end


function ns.Verdict(name)
	local addon = ns.Addons.Get(name)
	if not addon then return end
	return Judge(addon, Group()[addon.name] or { counted = {}, past = {} })
end


function ns.Verdicts()
	local groups, all, keys = Group(), {}, {}
	for _, addon in ipairs(ns.Addons.List()) do
		local v = Judge(addon, groups[addon.name] or { counted = {}, past = {} })
		all[#all + 1], keys[v] = v, addon.plain:lower() .. "\n" .. addon.name
	end
	table.sort(all, function(a, b)
		if a.state ~= b.state then return RANK[a.state] < RANK[b.state] end
		return keys[a] < keys[b]
	end)
	return all
end


function ns.Summary()
	local summary = {}
	for state in pairs(RANK) do summary[state] = 0 end
	for _, v in ipairs(ns.Verdicts()) do summary[v.state] = summary[v.state] + 1 end
	return summary
end


function ns.OtherErrors()
	local _, others = Group()
	return others
end
