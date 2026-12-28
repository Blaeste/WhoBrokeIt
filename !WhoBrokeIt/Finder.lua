-- Finder.lua: finds the addon behind a problem, by halves, without ever losing the player's selection.
--
-- What the game keeps, and when: the saved data only at a clean end (reload, logout), the states of the addons at once
-- or at the clean end, nobody knows. After a kill, one can be ahead of the other. So:
--   - no state is changed before the copy of the selection was read back from the disk (Apply refuses);
--   - at each load the real states are compared with the ones the search expects, and an answer counts only if they match;
--   - nothing changes without a click, and the copy goes away only after a load where everything was read back equal.
-- The search itself is a pure function of the answers (Search): it is played again from the start each time.

local addonName, ns = ...
local L = ns.L

local Finder = {}
ns.Finder = Finder

-- search = ns.db.finder[guid] = {
--   mode = nil: searching			"back": putting back, then forget	"result": putting back, then show the result
--          "kept": closed by the player with other states. The copy goes away only by one of the buttons of KeptPrompt;
--                  no search can start before. With a result: it is shown first
--          "absent": closed, the copy holds only addons that were on and are not installed any more
--   copy = { [name] = true or false }		the selection		started = its date (epoch)
--   names = { name, ... }	needs = { [name] = { name, ... } }		the addons to test
--   answers = { true or false, ... }		"is the problem there?", from the first question
--   missing = { [name] = true }		addons to test that are not installed any more
--   unsure = true				the last answer was "I'm not sure"
--   gone = true				the problem was not there with everything on: said once all is back
--   off = true					the player turned this addon off during the search
--   result = { kind = "found" | "none" | "unclear", groups = { { names, ... }, ... } }		verified = true: all is back
--   before = { [name] = true or false }	once verified: the whole selection, until the result is closed. copy holds only what is missing then.
--                  To go back to the last test; and if the addons are not as in it (changed by hand, or a kill just after that click), it is said
--   new = { name, ... }			at the result: installed during the search, so on in every test
-- }
local RULES = 2				-- to raise when Search changes: old answers would mean something else
local MOST_PARTS = 3			-- a problem that needs more addons than that together is rather one that comes and goes
local MOST_GROUPS = 3

-- Why an addon that is on can't load at all: no use testing it
local NEVER_LOADS = {}
for _, why in ipairs({ "MISSING", "INTERFACE_VERSION", "BANNED", "CORRUPT", "INCOMPATIBLE" }) do
	NEVER_LOADS[why], NEVER_LOADS["DEP_" .. why] = true, true
end

local guid				-- nil until the login
local search				-- the search of this character, or nil
local onDisk				-- the search that was read from the disk at this load
local atLoad				-- the addons as this session loaded them (see Installed)
local pending				-- a reload was asked for, and has not happened yet
local loggedIn, tries = false, 0


----------------------------------------------------------------
-- The addons of the game
----------------------------------------------------------------
-- A title without its colors and icons
local function Plain(title)
	if ns.Plain then return ns.Plain(title) or title end
	return (title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""))
end


-- { { name=, title=, on= }, ... } and the same by name. Nothing if the game can't be read.
-- Left out: Blizzard's addons, ours, and our two empty addons, which Crash.lua turns on and off.
function Finder.Installed()
	local who = ns.Me()
	if type(who) ~= "string" then return end
	local list, byName, ok = {}, {}, false
	for i = 1, ns.Readable(ns.Game("C_AddOns.GetNumAddOns")) or 0 do
		local name, title, _, _, reason, security = ns.Game("C_AddOns.GetAddOnInfo", i)
		name, title = ns.Readable(name), ns.Readable(title)
		if name == addonName then
			ok = true
		elseif not name then
			return						-- a hole in the list: an addon would look removed
		elseif name:sub(1, #addonName + 1) ~= addonName .. "_" and not name:find("^Blizzard_") and ns.Readable(security) ~= "SECURE" then
			local state = ns.Readable(ns.Game("C_AddOns.GetAddOnEnableState", name, who))
			if type(state) ~= "number" then return end
			local one = { name = name, title = Plain(title or name), on = state > 0, reason = ns.Readable(reason) }
			if one.title == "" then one.title = name end		-- only an icon
			list[#list + 1], byName[name] = one, one
		end
	end
	if ok then return list, byName end
end


-- "A, B, C and 5 more"
local function Names(names)
	local _, byName = Finder.Installed()
	local shown, most = {}, 10
	for i = 1, math.min(#names, most) do
		shown[i] = byName and byName[names[i]] and byName[names[i]].title or names[i]
	end
	local text = table.concat(shown, ", ")
	return #names > most and L["%s and %d more"]:format(text, #names - most) or text
end


-- The addons whose state is not the wanted one. Those that are not installed are skipped.
local function Differences(states, wanted)
	local names = {}
	for name, on in pairs(wanted) do
		if states[name] and states[name].on ~= on then names[#names + 1] = name end
	end
	table.sort(names)
	return names
end


local function Same(states, wanted)
	return #Differences(states, wanted) == 0
end


-- Gives these states to the addons, for this character only, and keeps ours on.
-- The caller changes the search first and reloads after.
local function Apply(wanted)
	local _, now = Finder.Installed()
	if not now or not search or search ~= onDisk or type(guid) ~= "string" then return false end
	for _, name in ipairs(Differences(now, wanted)) do
		ns.Game(wanted[name] and "C_AddOns.EnableAddOn" or "C_AddOns.DisableAddOn", name, guid)
	end
	ns.Game("C_AddOns.EnableAddOn", addonName, guid)
	ns.Game("C_AddOns.SaveAddOns")
	return true
end


local function Tell()
	ns.Send("WBI_FINDER")
	ns.Changed()
end


local function Reload()
	pending = true
	Tell()
	ns.Game("ReloadUI")
	return true
end


----------------------------------------------------------------
-- The search. A coroutine: it yields each test, and is resumed with the answer.
-- A "part" is a list of names that go together: a family at first, one addon in the end.
----------------------------------------------------------------
local function Join(...)
	local all = {}
	for i = 1, select("#", ...) do
		for _, one in ipairs((select(i, ...))) do all[#all + 1] = one end
	end
	return all
end


-- These addons and all they need, as { [name] = true }
local function WithNeeds(names, needs, found)
	found = found or {}
	for _, name in ipairs(names) do
		if not found[name] and needs[name] then
			found[name] = true
			WithNeeds(needs[name], needs, found)
		end
	end
	return found
end


-- The same addons, each one after those it needs
local function NeedsFirst(names, needs)
	local wanted, done, sorted = {}, {}, {}
	for _, name in ipairs(names) do wanted[name] = true end
	local function Add(name)
		if done[name] or not wanted[name] then return end
		done[name] = true
		for _, other in ipairs(needs[name]) do Add(other) end
		sorted[#sorted + 1] = name
	end
	for _, name in ipairs(names) do Add(name) end
	return sorted
end


-- Addons linked by what they need, both ways, stay together
local function Families(names, needs)
	local familyOf, families = {}, {}
	for _, name in ipairs(names) do familyOf[name] = { name } end
	for _, name in ipairs(names) do
		for _, other in ipairs(needs[name]) do
			local mine, its = familyOf[name], familyOf[other]
			if its and its ~= mine then
				for _, member in ipairs(its) do
					mine[#mine + 1] = member
					familyOf[member] = mine
				end
			end
		end
	end
	local seen = {}
	for _, name in ipairs(names) do
		local family = familyOf[name]
		if not seen[family] then
			seen[family] = true
			families[#families + 1] = NeedsFirst(family, needs)
		end
	end
	return families
end


-- About how many tests to find one part among n
local function Cost(n)
	return n > 1 and math.ceil(math.log(n) / math.log(2)) + 1 or 0
end


local function Search(names, needs)
	local known = {}
	local splits

	local function Broken(kind, parts, left)
		local on, list = {}, {}
		for _, part in ipairs(parts) do WithNeeds(part, needs, on) end
		for name in pairs(on) do list[#list + 1] = name end
		table.sort(list)
		local key = table.concat(list, "\n")
		if known[key] == nil then
			known[key] = coroutine.yield({ kind = kind, on = on, list = list, left = left })
		end
		return known[key]
	end

	local function Halves(parts)
		local a, b = {}, {}
		for i, part in ipairs(parts) do table.insert(i <= math.ceil(#parts / 2) and a or b, part) end
		return a, b
	end

	-- One part is enough most of the time: when a half is fine, take the other one without testing it.
	-- The part found is then tested alone, which tells if that was right.
	local function FindOne(parts, base, after)
		while #parts > 1 do
			local a, b = Halves(parts)
			parts = Broken("half", Join(base, a), after + Cost(#a)) and a or b
		end
		return Broken("half", Join(base, parts), after) and parts
	end

	-- The parts the problem needs, among these. It is there with base + parts, not with base alone.
	-- What FindOne has tested is known, and not asked again.
	local function Find(parts, base, after)
		if #parts == 1 then return parts end
		local one = FindOne(parts, base, after)
		if one then return one end
		local a, b = Halves(parts)
		local left = after + Cost(#a)
		if Broken("half", Join(base, a), left + 1) then return Find(a, base, after) end
		if Broken("half", Join(base, b), left) then return Find(b, base, after) end
		splits = splits + 1
		if splits >= MOST_PARTS then return end
		local first = Find(a, Join(base, b), after + Cost(#b))
		local second = first and Find(b, Join(base, first), after)
		return second and Join(first, second)
	end

	local families = Families(names, needs)
	if not Broken("all", families, Cost(#families) + 2) then return { kind = "gone" } end
	if Broken("none", {}, Cost(#families) + 1) then return { kind = "none" } end
	local groups = {}
	while true do
		splits = 0
		local found = Find(families, {}, 1)
		-- Inside each family found: which of its addons?
		for i = 1, found and #found or 0 do
			local others = {}
			for j, part in ipairs(found) do if j ~= i then others[#others + 1] = part end end
			local inside = {}
			for _, name in ipairs(found[i]) do inside[#inside + 1] = { name } end
			local exact = Find(inside, others, 1)
			if not exact then found = nil break end
			local all = {}
			for _, part in ipairs(exact) do all[#all + 1] = part[1] end
			found[i] = all
		end
		if not found then return { kind = "unclear", groups = groups } end
		groups[#groups + 1] = Join(unpack(found))
		-- All on except the suspects, and what can't load without them
		local rest = {}
		for _, name in ipairs(names) do
			local out, needed = false, WithNeeds({ name }, needs)
			for _, group in ipairs(groups) do
				for _, suspect in ipairs(group) do out = out or needed[suspect] end
			end
			if not out then rest[#rest + 1] = name end
		end
		families = Families(rest, needs)
		if not Broken("confirm", families, 0) then return { kind = "found", groups = groups } end
		if #groups == MOST_GROUPS then return { kind = "unclear", groups = groups } end
		-- Still there without them: there is another cause in the rest
	end
end


-- Where these answers lead: a test { kind, on, list, left }, or a result { kind, groups } and true
local function Step(answers)
	local names, needs = {}, {}
	for _, name in ipairs(search.names) do
		if not search.missing[name] then
			names[#names + 1] = name
			needs[name] = search.needs[name] or {}
		end
	end
	local run = coroutine.create(Search)
	local _, step = assert(coroutine.resume(run, names, needs))
	local function Next(answer)
		if coroutine.status(run) == "suspended" then _, step = assert(coroutine.resume(run, answer)) end
	end
	for _, answer in ipairs(answers) do Next(answer) end
	return step, coroutine.status(run) == "dead"
end


-- The states of a step: only the addons of the test are on
local function Wanted(step, isResult)
	if isResult or step.kind == "all" then return search.copy end
	local wanted = {}
	for name in pairs(search.copy) do wanted[name] = step.on[name] == true end
	return wanted
end


----------------------------------------------------------------
-- The end
----------------------------------------------------------------
-- The addons that were on and are not installed any more
local function Gone(copy, installed)
	local names = {}
	for name, on in pairs(copy) do
		if on and not installed[name] then names[#names + 1] = name end
	end
	table.sort(names)
	return names
end


-- Everything was read back equal: forget the copy, except for addons that are not there to be put back.
local function Forget(installed)
	local copy
	for _, name in ipairs(Gone(search.copy, installed)) do
		copy = copy or {}
		copy[name] = true
	end
	search = copy and { mode = "absent", copy = copy } or nil
	onDisk = search
	ns.db.finder[guid] = search
end


local function SayBack(installed)
	ns.Print(L["Your addons are back as they were before the search."])
	local gone = Gone(search.copy, installed)
	if #gone > 0 then ns.Print(L["Not installed any more, so not put back: %s."]:format(Names(gone))) end
end


-- After the result, the only thing left to change is the suspects
local function Close(names, on)
	local _, now = Finder.Installed()
	if not now then return false, "unknown" end
	if pending or not search then return false end
	local wanted = {}
	for _, name in ipairs(names) do wanted[name] = on end
	local change = not Same(now, wanted)
	if change and not Apply(wanted) then return false, "unknown" end
	if search.mode == "kept" then search.result = nil else Forget(now) end
	if change then Reload() else Tell() end
	return true
end


local function Suspects()
	local names = {}
	for _, group in ipairs(search.result.groups or {}) do
		for _, name in ipairs(group) do names[#names + 1] = name end
	end
	return names
end


-- On, and not in the copy: installed since the start. The search leaves them alone, so they are on in every test.
local function NewOnes()
	local names = {}
	for name, one in pairs(atLoad) do
		if one.on and search.copy[name] == nil then names[#names + 1] = name end
	end
	table.sort(names)
	return names
end


----------------------------------------------------------------
-- Each load: where are we?
----------------------------------------------------------------
local function IsResult(result)
	if type(result) ~= "table" then return false end
	if result.kind == "none" then return true end
	if type(result.groups) ~= "table" then return false end
	for _, group in ipairs(result.groups) do
		if type(group) ~= "table" then return false end
	end
	return true
end


-- What a damaged file may lack. The copy is what matters: the rest can be asked again.
local function Repair()
	for name, on in pairs(search.copy) do
		if type(name) ~= "string" or type(on) ~= "boolean" then search.copy[name] = nil end
	end
	for _, key in ipairs({ "names", "needs", "answers", "missing" }) do
		if type(search[key]) ~= "table" then search[key], search.rules = {}, nil end
	end
	for name, list in pairs(search.needs) do
		if type(list) ~= "table" then search.needs[name] = {} end
	end
	if #search.names == 0 then
		for name, on in pairs(search.copy) do if on then table.insert(search.names, name) end end
		table.sort(search.names)
	end
	if type(search.before) ~= "table" or not next(search.before) then search.before = nil end
	for name, on in pairs(search.before or {}) do
		if type(name) ~= "string" or type(on) ~= "boolean" then search.before = nil break end
	end
	local result = search.result
	if result ~= nil and not IsResult(result) then search.result = nil end
	if search.mode == "result" and not search.result then search.mode = "back" end
end


-- The answers without the last one
local function OneLess()
	local answers = {}
	for i = 1, #search.answers - 1 do answers[i] = search.answers[i] end
	return answers
end


-- Reads the search of this character. True when it is known whether there is one.
local function Begin()
	if atLoad then return true end
	if not loggedIn then return false end
	guid = ns.Me()
	local _, installed = Finder.Installed()
	if not installed then guid = nil return false end		-- not readable yet: tried again, see below
	atLoad = installed
	search = ns.db.finder[guid]
	if type(search) ~= "table" or type(search.copy) ~= "table" then search = nil return true end
	onDisk = search
	Repair()

	if not search.mode then
		-- The answers hold only for the same addons and the same rules
		local missing, changed = {}, search.rules ~= RULES
		for _, name in ipairs(search.names) do
			if not installed[name] then missing[name] = true end
			if missing[name] ~= search.missing[name] then changed = true end
		end
		if changed then search.answers, search.missing, search.rules = {}, missing, RULES end
	elseif search.mode == "back" then
		if Same(atLoad, search.copy) then
			if search.gone then
				ns.Print(L["The problem is not there with all your addons on: a reload may have been enough. Start again when it comes back."])
			end
			SayBack(atLoad)
			Forget(atLoad)
		end
	elseif search.mode == "result" then
		if not search.verified and Same(atLoad, search.copy) then
			SayBack(atLoad)
			search.verified = true
			local copy = {}
			for _, name in ipairs(Gone(search.copy, atLoad)) do copy[name] = true end
			search.before, search.copy = search.copy, copy
		end
	elseif search.mode == "absent" then
		for name in pairs(search.copy) do
			if atLoad[name] and atLoad[name].on then search.copy[name] = nil end
		end
		if not next(search.copy) then
			search, onDisk = nil, nil
			ns.db.finder[guid] = nil
		end
	end
	if search then Tell() end
	return true
end


-- The character or the list may not be readable at once
local function Retry()
	if Begin() or tries >= 10 then return end
	tries = tries + 1
	C_Timer.After(tries, Retry)
end

ns.On("PLAYER_LOGIN", function()
	loggedIn = true
	Retry()
end)
ns.On("PLAYER_ENTERING_WORLD", Begin)


-- Turned off by the player, in the list of addons: remembered, to say so when we are back.
-- Not seen when it is done from the list of the character screen.
ns.On("PLAYER_LOGOUT", function()
	if search and not search.mode and ns.Readable(ns.Game("C_AddOns.GetAddOnEnableState", addonName, guid)) == 0 then
		search.off = true
	end
end)


-- What is going on: phase, step, names of the addons that are not as they should
local function Look()
	if not Begin() then return nil, "unknown" end
	if pending then return "reload" end
	if not search then return end
	if search.mode == "kept" then return search.result and "done" or nil end
	if search.verified then return "done" end
	if search.mode then
		local names = Differences(atLoad, search.copy)
		if #names > 0 then return "differs", nil, names end
		return							-- "absent", and still absent
	end
	local step, isResult = Step(search.answers)
	local names = Differences(atLoad, Wanted(step, isResult))
	if search.off then return "away", step, names end
	if #names > 0 then return "again", step, names end
	return step.kind == "all" and "start" or step.kind, step
end


-- A search holds the addons of this character: what is on is not the player's choice.
-- Works before the login too (Crash.lua asks early).
function Finder.Active()
	local one = ns.db.finder[ns.Me() or ""]
	return type(one) == "table" and one.mode ~= "kept" and one.mode ~= "absent"
end


-- For Crash.lua, at the login and before Begin() here. Two values:
-- - was the session before this one a test? The search is written when a session ends well: after a kill it is as the killed
--   session found it. "back" and "result": the addons were already back in that session, a kill is a kill.
-- - is what is on now not the player's choice?
function Finder.AtLogin()
	if not Finder.Active() then return false, false end
	local one = ns.db.finder[ns.Me()]
	if one.mode ~= "back" and one.mode ~= "result" then return true, true end
	local wanted = one.before or one.copy
	local _, now = Finder.Installed()
	return false, not (now and type(wanted) == "table" and Same(now, wanted))
end


----------------------------------------------------------------
-- What the windows may call
----------------------------------------------------------------
-- State() and Prompt() give nil, "unknown" as long as the character or its addons can't be read
function Finder.State()
	local phase, step = Look()
	if not phase then return nil, step end
	local searching = search and not search.mode
	return {
		phase = phase,
		round = searching and #search.answers or 0,		-- 0: the first question, nothing was changed yet
		left = step and step.left or 0,
		testing = step and step.list or {},
		culprits = search and search.result and Suspects() or {},
	}
end


-- The addons to test: on, and able to load. With what each needs, among them.
local function Testable(list)
	local names, needs, byLower = {}, {}, {}
	for _, one in ipairs(list) do
		local loaded = ns.Readable(ns.Game("C_AddOns.IsAddOnLoaded", one.name))
		if one.on and (loaded or not NEVER_LOADS[one.reason or ""]) then
			names[#names + 1] = one.name
			byLower[one.name:lower()] = one.name
		end
	end
	for _, name in ipairs(names) do
		needs[name] = {}
		for _, other in ipairs({ ns.Game("C_AddOns.GetAddOnDependencies", name) }) do
			other = ns.Readable(other)
			other = other and byLower[other:lower()]
			if other and other ~= name then table.insert(needs[name], other) end
		end
	end
	return names, needs
end


-- true, nil, about how many reloads; or false and why
function Finder.CanStart()
	if Look() then return false, L["A search is already going on."] end
	if search and search.mode == "kept" then return false, L["An older selection is still saved. Put it back or forget it first."] end
	local list = atLoad and Finder.Installed()
	if not list then return false, L["The game doesn't give the list of addons."] end
	if ns.Readable(ns.Game("InCombatLockdown")) then return false, L["Not during a fight."] end
	local names, needs = Testable(list)
	if #names == 0 then return false, L["No other addon is on."] end
	return true, nil, Cost(#Families(names, needs)) + 4		-- the copy, everything off, the check, putting back
end


-- Writes the copy and reloads. Nothing else changes: the copy must be on the disk first.
function Finder.Start()
	local ok, why = Finder.CanStart()
	if not ok then return false, why end
	local list, installed = Finder.Installed()
	local copy = {}
	for _, one in ipairs(list) do copy[one.name] = one.on end
	if search then							-- "absent": do not forget what is not there
		for _, name in ipairs(Gone(search.copy, installed)) do copy[name] = true end
	end
	local names, needs = Testable(list)
	search = { rules = RULES, started = time(), copy = copy, names = names, needs = needs, answers = {}, missing = {} }
	ns.db.finder[guid] = search
	Reload()
	return true
end


-- true: the problem is there. false: it is not. nil: not sure, the same test is loaded again.
-- Gives true, or false and maybe "unknown", like Restore. So do the buttons of the pages.
local QUESTIONS = { start = true, none = true, half = true, confirm = true }
function Finder.Answer(stillBroken)
	local phase = Look()
	local isQuestion = QUESTIONS[phase or ""]
	if not isQuestion and phase ~= "again" and phase ~= "away" then return false end
	local _, now = Finder.Installed()
	if not now then return false, "unknown" end
	if isQuestion and stillBroken ~= nil then				-- else these are not the addons of the question
		search.answers[#search.answers + 1] = stillBroken
	end
	search.unsure = isQuestion and stillBroken == nil or nil
	search.off = nil
	local step, isResult = Step(search.answers)
	if isResult and step.kind == "gone" then
		search.gone = true
		return Finder.Restore()
	end
	local wanted = Wanted(step, isResult)
	if isResult then search.mode, search.result, search.new = "result", step, NewOnes() end
	Apply(wanted)
	Reload()
	return true
end


-- At a verified result: the addons that are not as in the selection. We can't know who changed them, so the page says it and asks.
local function Changed()
	if not search.verified or not search.before then return {} end
	local _, now = Finder.Installed()
	return Differences(now or atLoad, search.before)
end


-- From there: the selection again, then the same result
local function PutBack()
	local _, now = Finder.Installed()
	if not now then return false, "unknown" end
	if pending or not search or not search.verified or not search.before then return false end
	search.copy, search.before, search.verified = search.before, nil, nil
	Apply(search.copy)
	Reload()
	return true
end


-- Can the last answer be taken back? From a result, only if the addons are still exactly those of the selection.
local function CanGoBack()
	if pending or not search or search ~= onDisk or #search.answers == 0 then return false end
	if not search.mode then return true end
	if not search.verified or not search.before or search.rules ~= RULES then return false end
	local _, now = Finder.Installed()
	if not now or not Same(now, search.before) then return false end
	for _, name in ipairs(search.names) do
		if (now[name] == nil) ~= (search.missing[name] == true) then return false end		-- the search would start again
	end
	return true
end


-- Forgets the last answer and loads its test again. The whole selection is already on the disk, as copy or as before.
function Finder.Back()
	local phase = Look()
	if not QUESTIONS[phase or ""] and phase ~= "done" then return false end
	local _, now = Finder.Installed()
	if not now then return false, "unknown" end
	if not CanGoBack() then return false end
	search.answers = OneLess()
	if search.mode then
		search.copy = search.before
		search.mode, search.result, search.verified, search.before, search.new = nil, nil, nil, nil, nil
	end
	search.unsure, search.off = nil, nil
	Apply(Wanted(Step(search.answers)))
	Reload()
	return true
end


-- Everything as it was before the search, from any moment. True if it is on its way.
-- Else false, and "unknown" (can't be read now), "kept" (an older selection: ask with KeptPrompt first), or nil (nothing to put back).
-- keptToo = true: from the button of KeptPrompt only.
function Finder.Restore(keptToo)
	if not Begin() then return false, "unknown" end
	if not search then return false end
	if search.mode == "kept" and keptToo ~= true then return false, "kept" end
	local _, now = Finder.Installed()
	if not now then return false, "unknown" end
	if search ~= onDisk then						-- just started: nothing was changed by us
		search, pending = nil, nil
		ns.db.finder[guid] = nil
		Tell()
		return true
	end
	if search.verified and #Changed() > 0 then return PutBack() end
	if search.verified then return Close(Suspects(), true) end
	if search.mode == "absent" and not Look() then return false end
	search.mode = search.result and "result" or "back"
	Apply(search.copy)
	Reload()
	return true
end


-- The player prefers the addons as they are now. The copy stays, and what was found too.
local function Keep()
	if not search or pending then return false end
	if search.mode == "absent" then				-- only addons that came back: these are settled
		for name in pairs(search.copy) do
			if atLoad[name] then search.copy[name] = nil end
		end
		if not next(search.copy) then
			search, onDisk = nil, nil
			ns.db.finder[guid] = nil
		end
	else
		search.mode, search.gone = "kept", nil
		ns.Print(L["Search closed. The selection from before is still saved: /wbi restore shows it."])
	end
	Tell()
	return true
end


-- Are these the states of the search itself, on one side or the other of a kill? The saved data can be one answer late,
-- or one ahead.
local function AreOurs()
	if Same(atLoad, search.copy) then return true end
	local answers = {}
	for i, answer in ipairs(search.answers) do answers[i] = answer end
	local n = #answers
	for _, answer in ipairs({ true, false }) do
		answers[n + 1] = answer
		if Same(atLoad, Wanted(Step(answers))) then return true end
	end
	answers[n + 1], answers[n] = nil, nil
	return n > 0 and Same(atLoad, Wanted(Step(answers)))
end


----------------------------------------------------------------
-- What to show
----------------------------------------------------------------
local function Button(text, onClick, main)
	return { text = text, onClick = onClick, main = main }
end


local function Page(title, lines, buttons)
	return { title = title, text = table.concat(lines, "\n\n"), buttons = buttons }
end


-- What was found, one line for each cause
local function Causes()
	local lines = {}
	for _, group in ipairs(search.result.groups or {}) do
		lines[#lines + 1] = (#group == 1 and L["The problem comes with: %s."] or L["The problem comes when these are on together: %s."]):format(Names(group))
	end
	return lines
end


local function DonePage()
	local result, suspects = search.result, Suspects()
	local lines, buttons = {}, {}
	local title
	local kept = search.mode == "kept"			-- the addons are not as before the search, by choice
	local new = search.new or {}
	local function AsBefore() return Close(kept and {} or suspects, true) end
	if result.kind == "none" and #new > 0 then
		title = #new == 1 and L["One suspect"] or L["Several suspects"]
		lines[1] = L["The problem was still there with all the addons of your selection off. Look first at what was installed during the search, and stayed on: %s."]:format(Names(new))
		lines[2] = L["If it is not that, it comes from the game, its settings, or Who Broke It? itself."]
	elseif result.kind == "none" then
		title = L["Your addons don't seem to be the cause"]
		lines[1] = L["The problem was still there with all your addons off. It comes from the game, its settings, or Who Broke It? itself, the only one left on."]
	elseif result.kind == "unclear" then
		title = L["No clear suspect"]
		lines[1] = L["The answers don't lead to one addon: the problem may come and go, or have several causes."]
		if #suspects > 0 then lines[2] = L["To watch first: %s."]:format(Names(suspects)) end
	else
		title = #suspects == 1 and L["One suspect"] or L["Several suspects"]
		lines = Causes()
		lines[#lines + 1] = L["With the rest on, the problem was gone. That makes a suspect, not a proof: look for an update, or tell the author."]
	end
	if result.kind ~= "none" and #new > 0 then
		lines[#lines + 1] = L["Installed during the search, so on in every test: %s."]:format(Names(new))
	end
	local changed = Changed()
	if #changed > 0 then
		lines[#lines + 1] = L["Not as they were before the search: %s."]:format(Names(changed))
		lines[#lines + 1] = L["Your selection from before the search is still saved. If you keep your addons as they are now, it is forgotten."]
		local isSuspect, isOurs = {}, true
		for _, name in ipairs(suspects) do isSuspect[name] = true end
		for _, name in ipairs(changed) do isOurs = isOurs and isSuspect[name] == true end		-- only suspects: turned off on purpose
		buttons[1] = Button(L["Put everything back"], PutBack, not isOurs or nil)
		buttons[2] = Button(L["Keep my addons as they are now"], function() return Close({}, true) end, isOurs or nil)
		return Page(title, lines, buttons)
	end
	lines[#lines + 1] = kept and L["Your addons stay as they are now. The selection from before the search is still saved."]
		or L["All your addons are back as they were."]
	local redo = CanGoBack() and Button(L["I made a mistake: redo the last test"], Finder.Back) or nil
	if redo and result.kind == "none" then lines[#lines + 1] = L["If your last answer was a mistake, you can redo that test alone: the search goes on from there."] end
	if result.kind ~= "found" then
		if result.kind == "none" and #new > 0 then
			buttons[1] = Button(#new == 1 and L["Leave %s off"]:format(Names(new)) or L["Leave them off"], function() return Close(new, false) end, true)
		end
		local isMain = #buttons == 0 or nil
		buttons[#buttons + 1] = redo
		buttons[#buttons + 1] = Button(L["Close"], AsBefore, isMain)
		return Page(title, lines, buttons)
	end
	if #result.groups == 1 then				-- one of them off is enough
		for i, name in ipairs(suspects) do
			buttons[i] = Button(L["Leave %s off"]:format(Names({ name })), function() return Close({ name }, false) end, i == 1 or nil)
		end
	else
		buttons[1] = Button(L["Leave them off"], function() return Close(suspects, false) end, true)
	end
	buttons[#buttons + 1] = redo
	buttons[#buttons + 1] = Button(kept and L["Close"] or L["Keep everything as it was"], AsBefore)
	return Page(title, lines, buttons)
end


-- The addons on are not those of the test: a kill, a change by hand, an addon removed, or us turned off for a while
local function InterruptedPage(phase, names)
	local lines, buttons = {}, {}
	local missing = {}
	for name in pairs(search.missing) do missing[#missing + 1] = name end
	table.sort(missing)
	local ours = AreOurs()
	if phase == "away" then
		lines[1] = L["Who Broke It? was turned off in the middle of a search. Your addons stayed as the test had left them, so some of them may be off."]
	elseif #missing == 0 then
		lines[1] = ours and L["The game stopped before everything was saved. The test has to be loaded again."]
			or L["The addons on are not those of the test. They were changed by hand, or Who Broke It? was off for a while."]
	end
	if #missing > 0 then
		lines[#lines + 1] = L["Not installed any more: %s. The search starts again without it."]:format(Names(missing))
	elseif #names > 0 and not ours then
		lines[#lines + 1] = L["Different from the test: %s."]:format(Names(names))
	end
	lines[#lines + 1] = L["Your selection from before the search is still saved."]

	local again = Button(L["Go on with the search"], function() return Finder.Answer(nil) end)
	local back = Button(L["Put everything back"], Finder.Restore)
	if phase == "again" and (ours or #missing > 0) then
		again.main = true
		buttons = { again, back }
	else
		back.main = true
		buttons = { back, again }
	end
	if not ours and #missing == 0 then buttons[3] = Button(L["Keep my addons as they are now"], Keep) end
	return Page(phase == "away" and L["Who Broke It? is back"] or L["The search was interrupted"], lines, buttons)
end


local function QuestionPage(phase, step)
	local lines
	local new = NewOnes()
	local isStart = phase == "start"
	if isStart then
		lines = {
			L["Your selection is saved, and all your addons are still on. Do what usually shows the problem, then answer."],
			L["If it is there, the first test turns off everything except Who Broke It? itself. Your addons come back at the end."],
			L["The number of tests depends on your answers: the search can end after one or two, or go on until one addon is left."],
			L["Keep Who Broke It? on until the end. If it gets turned off, turn it on again in the list of addons: it will offer to put everything back."],
		}
	else
		lines = { step.left > 0 and L["Test %d, about %d more after it."]:format(#search.answers, step.left)
			or L["Test %d, probably the last one."]:format(#search.answers) }
		if phase == "none" then
			lines[2] = #new == 0 and L["All your addons are off, except Who Broke It? itself."]
				or L["All the addons of your selection are off. Still on: Who Broke It? itself, and what was installed during the search: %s."]:format(Names(new))
		elseif phase == "confirm" then
			local off = {}
			for _, name in ipairs(search.names) do
				if not step.on[name] and not search.missing[name] then off[#off + 1] = name end
			end
			lines[2] = L["To check, everything is on except: %s."]:format(Names(off))
		else
			lines[2] = L["On for this test (%d): %s."]:format(#step.list, Names(step.list))
		end
		lines[#lines + 1] = L["Do what usually shows the problem, then answer. Take your time: the question waits, even if you leave the game."]
	end
	if phase == "none" then lines[#lines + 1] = L["\"Yes\" ends the search here: the addons that are off can't be the cause. \"No\" goes on, to find which one it is."] end
	if search.unsure then lines[#lines + 1] = L["Same test again. If you can't tell, play a little longer before you answer."] end
	if #new > 0 and phase ~= "none" then
		lines[#lines + 1] = L["Installed during the search, so on in every test: %s."]:format(Names(new))
	end
	local buttons = {
		Button(isStart and L["Yes, it is there"] or phase == "none" and L["Yes, still there: end the search"] or L["Yes, still there"], function() return Finder.Answer(true) end),
		Button(isStart and L["No, not now"] or L["No, it is gone"], function() return Finder.Answer(false) end),
		Button(L["I'm not sure: load it again"], function() return Finder.Answer(nil) end),
		Button(L["Stop and put everything back"], Finder.Restore),
	}
	if CanGoBack() then table.insert(buttons, 4, Button(L["My last answer was wrong: go back to it"], Finder.Back)) end
	return Page(isStart and L["Is the problem there right now?"] or L["Is the problem still there?"], lines, buttons)
end


function Finder.Prompt()
	local phase, step, names = Look()
	if not phase then return nil, step end
	if phase == "done" then return DonePage() end
	if phase == "again" or phase == "away" then return InterruptedPage(phase, names) end
	if phase == "reload" then
		return Page(L["One more step"], { L["The interface has to be reloaded to go on."] }, { Button(L["Reload"], Reload, true) })
	end
	if phase == "differs" then
		local lines = search.result and Causes() or {}
		lines[#lines + 1] = L["Not as they were before the search: %s."]:format(Names(names))
		lines[#lines + 1] = L["Your selection from before the search is still saved."]
		return Page(L["Some addons are not back yet"], lines, {
			Button(L["Put everything back"], Finder.Restore, true),
			Button(L["Keep my addons as they are now"], Keep),
		})
	end
	return QuestionPage(phase, step)
end


----------------------------------------------------------------
-- An older selection, kept when the player closed a search with other addons on. Shown only when asked for.
----------------------------------------------------------------
-- nil, or { started (epoch), names = { titles of the addons that are not as in it } }. Then the names on in it and off now, and the others.
function Finder.Kept()
	if not Begin() or not search or search.mode ~= "kept" then return end
	local _, now = Finder.Installed()
	if not now then return end
	local titles, off, on = {}, {}, {}
	for i, name in ipairs(Differences(now, search.copy)) do
		titles[i] = now[name].title
		table.insert(search.copy[name] and off or on, name)
	end
	return { started = tonumber(search.started), names = titles }, off, on
end


local function ForgetKept()
	if pending or not search or search.mode ~= "kept" then return false end
	search, onDisk = nil, nil
	ns.db.finder[guid] = nil
	Tell()
	return true
end


function Finder.KeptPrompt()
	local kept, off, on = Finder.Kept()
	if not kept or pending then return end
	local lines = { kept.started and L["It was saved on %s, before a search that you closed with other addons on."]:format(ns.Date(kept.started):sub(1, 16))
		or L["It was saved before a search that you closed with other addons on."] }
	if #off > 0 then lines[#lines + 1] = L["On in it, off now: %s."]:format(Names(off)) end
	if #on > 0 then lines[#lines + 1] = L["Off in it, on now: %s."]:format(Names(on)) end
	if #kept.names == 0 then lines[#lines + 1] = L["Your addons are the same now."] end
	return Page(L["An older selection is still saved"], lines, {
		Button(L["Put the older selection back"], function() return Finder.Restore(true) end),
		Button(L["Forget the older selection"], ForgetKept),
	})
end
