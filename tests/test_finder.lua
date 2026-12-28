-- The search, played by a robot that answers the truth, in games that die at the worst moments.
-- Only Core, Crash and Finder are loaded, and each file is compiled once: thousands of sessions are played.
local MINE = { ["Locale.lua"] = true, ["Core.lua"] = true, ["Crash.lua"] = true, ["Finder.lua"] = true, ["frFR_Finder.lua"] = true }
local realLoad, compiled = loadfile, {}
function loadfile(path)
	if path:find("/!WhoBrokeIt/") and not MINE[path:match("[^/]+$")] then return nil, "cannot open " .. path end
	compiled[path] = compiled[path] or realLoad(path)
	if not compiled[path] then return realLoad(path) end
	return compiled[path]
end

local US = "!WhoBrokeIt"

-- n addons. shape: "alone", or "families": some need others, one is off, one is too old, one loads on demand
local function Addons(n, shape)
	local list = {}
	for i = 1, n do
		local a = { name = ("A%02d"):format(i), title = "|cffff0000Addon|r " .. i }
		if shape == "families" then
			-- a chain of 3; the game doesn't mind the case
			if i % 5 == 2 then a.needs = { ("A%02d"):format(i - 1) } elseif i % 5 == 3 then a.needs = { ("a%02d"):format(i - 1) } end
			if i % 11 == 0 then a.enabled = false end
			if i % 13 == 0 then a.interface = 11200 end
			if i % 7 == 0 then a.onDemand = true end
		end
		list[i] = a
	end
	return list
end

local function Game(list, options)
	options = options or {}
	options.only, options.addons = true, list
	local G = NewGame(options)
	G.Start()
	return G
end

local function Text(on)
	local t = {}
	for name in pairs(on) do t[#t + 1] = name end
	table.sort(t)
	return table.concat(t, " ")
end

-- As the game would load them after a clean end; and as they are on the disk
local function Disk(G)
	local on = {}
	for name, state in pairs(G.disk.states) do if state then on[name] = true end end
	return Text(on)
end

-- The problem is there when all these are loaded
local function Needs(...)
	local names = { ... }
	return function(G)
		for _, name in ipairs(names) do
			if not C_AddOns.IsAddOnLoaded(name) then return false end
		end
		return true
	end
end

local function Phase(G)
	local s = G.ns.Finder.State()
	return s and s.phase
end

local function Press(G, n, thenKill)		-- the n-th button; the game may die before the reload
	G.ns.Finder.Prompt().buttons[n].onClick()
	if thenKill then G.Kill() G.Start() return end
	return G.Settle()
end

local function Find(G, text)
	for i, b in ipairs(G.ns.Finder.Prompt().buttons) do if b.text:find(text, 1, true) then return i end end
end

local QUESTION = { start = true, none = true, half = true, confirm = true }

-- Answers until the result. Gives the number of answers.
local function Play(G, isBroken, most)
	local n = 0
	while true do
		local phase = Phase(G)
		if phase == "done" or not phase then return n end
		if QUESTION[phase] then Press(G, isBroken(G) and 1 or 2) n = n + 1
		elseif phase == "again" or phase == "away" then Press(G, Find(G, "Go on"))
		elseif phase == "differs" then Press(G, 1)
		else error("stuck in " .. phase) end
		if n > (most or 60) then error("endless search") end
	end
end

local function Culprits(G)
	local s = G.ns.Finder.State()
	table.sort(s.culprits)
	return table.concat(s.culprits, " ")
end

local function NoErrors(G) eq(next(G.otherStates), nil, "states of other characters") end

-- A whole search: right culprits, everything back, for each end
local function Whole(list, names, options)
	local G = Game(list, options)
	local first = Disk(G)
	G.ns.Finder.Start()
	G.Settle()
	local what = #list .. " addons, " .. table.concat(names, "+")
	local tests = Play(G, Needs(unpack(names)))
	eq(Phase(G), "done", what)
	eq(Culprits(G), table.concat(names, " "), what)
	eq(Text(G.On()), first, what .. ": states at the result")
	Press(G, Find(G, "Keep everything"))
	eq(Text(G.On()), first, what .. ": states at the end")
	eq(next(G.db.finder), nil, what .. ": copy deleted")
	eq(G.ns.Finder.Prompt(), nil, what .. ": nothing more to show")
	NoErrors(G)
	return tests, G.reloads
end

----------------------------------------------------------------
for part = 1, 6 do Test("every single culprit among 1 to 40 addons, " .. part, function()
	for n = part, 40, 6 do
		for i = 1, n do Whole(Addons(n, "alone"), { ("A%02d"):format(i) }, { saveNow = i % 2 == 0 }) end
	end
end) end

local function CanLoad(list, i)
	local a = list[i]
	if a.enabled == false or a.interface or a.onDemand then return false end
	return not a.needs or CanLoad(list, i - 1)
end

for part = 1, 6 do Test("every single culprit with families, addons off, too old, on demand, " .. part, function()
	for n = part, 40, 6 do
		for i = 1, n do
			local list = Addons(n, "families")
			if CanLoad(list, i) then Whole(list, { list[i].name }, { saveNow = i % 2 == 0 }) end
		end
	end
end) end

-- 16, 23 and 40 passed too, both shapes: left out for the time they take
for _, shape in ipairs({ "alone", "families" }) do
	for _, sizes in ipairs(shape == "alone" and { { 2, 3, 4, 5, 6, 7, 8 }, { 9, 10 } } or { { 5, 6, 7, 8 }, { 9, 10 }, { 11, 12 }, { 35 } }) do
		for part = 0, sizes[1] == 35 and 3 or 0 do
			Test("every pair, " .. shape .. " " .. sizes[1] .. " " .. part, function()
				for _, n in ipairs(sizes) do
					local list = Addons(n, shape)
					for i = 1, n do
						for j = i + 1, n do
							-- one needs the other: then the second alone explains it
							if (n ~= 35 or (i + j) % 4 == part) and CanLoad(list, i) and CanLoad(list, j)
								and not (list[j].needs and j - i < 3 and math.ceil(i / 5) == math.ceil(j / 5)) then
								Whole(list, { list[i].name, list[j].name }, { saveNow = math.floor((i + j) / 4) % 2 == 0 })
							end
						end
					end
				end
			end)
		end
	end
end

Test("three together; two causes apart; nobody; a problem that comes and goes", function()
	Whole(Addons(20, "alone"), { "A03", "A11", "A19" })
	for i = 1, 11 do
		for j = i + 1, 12 do
			local G = Game(Addons(12, "alone"))
			local first = Disk(G)
			G.ns.Finder.Start() G.Settle()
			local a, b = Needs(("A%02d"):format(i)), Needs(("A%02d"):format(j))
			Play(G, function() return a() or b() end)
			eq(Culprits(G), ("A%02d A%02d"):format(i, j), "two causes")
			eq(Find(G, "Leave them off"), 1, "both must stay off")
			eq(Text(G.On()), first, "states")
			Press(G, 1)
			eq(a() or b(), false, "problem gone with both off")
		end
	end
	local G = Game(Addons(12, "families"))
	local first = Disk(G)
	G.ns.Finder.Start() G.Settle()
	Play(G, function() return true end)
	eq(G.ns.Finder.Prompt().title, "Your addons don't seem to be the cause", "nobody")
	eq(Culprits(G), "", "nobody named")
	Press(G, Find(G, "Close"))
	eq(Text(G.On()), first, "states")

	local x = 7
	for _ = 1, 200 do					-- answers at random: never stuck, never lost
		G.ns.Finder.Start() G.Settle()
		Play(G, function() x = (x * 1103 + 12345) % 65536 return x % 3 > 0 end)
		if Phase(G) then Press(G, #G.ns.Finder.Prompt().buttons) end
		eq(Text(G.On()), first, "random answers")
		eq(next(G.db.finder), nil, "random answers: closed")
	end
	G.ns.Finder.Start() G.Settle()
	local n = 0
	Play(G, function() n = n + 1 return n == 1 end)
	eq(G.ns.Finder.Prompt().title, "No clear suspect", "only seen once")
end)

Test("leave the culprit off", function()
	local G = Game(Addons(9, "alone"))
	G.ns.Finder.Start() G.Settle()
	Play(G, Needs("A02", "A08"))
	eq(G.ns.Finder.Prompt().buttons[1].text, "Leave Addon 2 off", "title without colors")
	eq(G.ns.Finder.Prompt().buttons[2].text, "Leave Addon 8 off", "or the other one")
	Press(G, 2)
	eq(Text(G.On()), "!WhoBrokeIt A01 A02 A03 A04 A05 A06 A07 A09", "only this one is off")
	eq(Phase(G), nil, "over")
end)

----------------------------------------------------------------
-- Kills. moment: "before" (a question is shown), "after" (just after a click, before the reload)
Test("a kill at every step, then the search goes on, or everything is put back", function()
	local count = 0
	for _, saveNow in ipairs({ true, false }) do
		for _, names in ipairs({ { "A01" }, { "A09" }, { "A04", "A10" }, { "A02", "A09" } }) do
			for _, moment in ipairs({ "before", "after" }) do
				for _, after in ipairs({ "goon", "back" }) do
					local step = 0
					while true do
						local G = Game(Addons(14, "families"), { saveNow = saveNow })
						local first = Disk(G)
						local what = ("%s, kill %s step %d, %s, saveNow %s"):format(table.concat(names, "+"), moment, step, after, tostring(saveNow))
						local isBroken, reached = Needs(unpack(names)), false
						G.ns.Finder.Start()
						if step == 0 then
							G.Kill() G.Start()
							eq(Disk(G), first, what)
							if moment == "before" then G.ns.Finder.Start() G.Settle() end
							reached = true
						else
							G.Settle()
							for i = 1, 60 do
								local phase = Phase(G)
								if i == step then
									reached = true
									if moment == "before" then G.Kill() G.Start()
									else Press(G, phase == "done" and #G.ns.Finder.Prompt().buttons or isBroken(G) and 1 or 2, true) end
									break
								end
								if phase == "done" then break end
								Press(G, isBroken(G) and 1 or 2)
							end
						end
						if not reached then break end
						count = count + 1
						if after == "back" then
							G.ns.Finder.Restore() G.Settle()
						elseif Phase(G) then
							Play(G, isBroken)
							eq(Culprits(G), table.concat(names, " "), what)
							Press(G, Find(G, "Keep everything"))
						end
						eq(Text(G.On()), first, what)
						eq(Phase(G), nil, what .. ": over")
						eq(next(G.db.finder), nil, what .. ": copy deleted")
						G.Kill() G.Start()				-- and once more when all is over
						if Phase(G) then G.ns.Finder.Restore() G.Settle() end
						eq(Text(G.On()), first, what .. ", then another kill")
						step = step + 1
					end
				end
			end
		end
	end
	eq(count > 200, true, "number of kills (" .. count .. ")")
end)

Test("a kill while putting back, and while the states are being written one by one", function()
	for _, saveNow in ipairs({ true, false }) do
		for click = 1, 12 do
			for written = 0, 14 do
				local G = Game(Addons(14, "families"), { saveNow = saveNow })
				local first = Disk(G)
				local isBroken = Needs("A09")
				G.ns.Finder.Start() G.Settle()
				for _ = 2, click do if QUESTION[Phase(G)] then Press(G, isBroken(G) and 1 or 2) end end
				-- from now on the disk receives each change, and only the first ones
				local n = 0
				for _, f in ipairs({ "EnableAddOn", "DisableAddOn" }) do
					local real = C_AddOns[f]
					C_AddOns[f] = function(id, who)
						real(id, who)
						n = n + 1
						if n <= written then G.disk.states[id] = f == "EnableAddOn" end
					end
				end
				C_AddOns.SaveAddOns = function() end
				if click % 2 == 0 then G.ns.Finder.Restore()
				else Press(G, Phase(G) == "done" and #G.ns.Finder.Prompt().buttons or isBroken(G) and 1 or 2) end
				if G.inWorld then G.Kill() G.Start() end
				local what = "click " .. click .. ", " .. written .. " states written"
				if Phase(G) then G.ns.Finder.Restore() G.Settle() end
				eq(Text(G.On()), first, what)
				eq(Phase(G), nil, what)
			end
		end
	end
end)

Test("a kill just after the last click of a restore", function()
	for _, saveNow in ipairs({ true, false }) do
		local G = Game(Addons(9, "alone"), { saveNow = saveNow })
		local first = Disk(G)
		G.ns.Finder.Start() G.Settle()
		Press(G, 1) Press(G, 2)
		eq(Text(G.On()) ~= first, true, "some addons are off")
		Press(G, Find(G, "Stop and put"), true)
		eq(Phase(G) ~= nil, true, "still open")
		G.ns.Finder.Restore() G.Settle()
		eq(Text(G.On()), first, "restored")
		G.Kill() G.Start()
		eq(Phase(G), nil, "restored, then a kill: nothing to say")
	end
end)

----------------------------------------------------------------
local function Middle(options, list)			-- a search in its second half test
	local G = Game(list or Addons(10, "families"), options)
	local first = Disk(G)
	G.ns.Finder.Start() G.Settle()
	Press(G, 1) Press(G, 2) Press(G, 2)
	eq(Phase(G), "half", "in the middle")
	return G, first
end

Test("nothing is changed before the copy is on the disk", function()
	local G = Game(Addons(6, "alone"))
	local first = Disk(G)
	G.ns.Finder.Start()
	eq(Text(G.On()), first, "Start changes nothing")
	G.ns.Finder.Answer(true)
	eq(Text(G.On()), first, "an answer before the reload is ignored")
	eq(Phase(G), "reload", "asks for the reload if it did not happen")
	G.ns.Finder.Restore()
	eq(Phase(G), nil, "given up")
	eq(G.db.finder[G.guid], nil, "nothing left")
	G.wantsReload = nil
	G.ns.Finder.Start() G.Settle()
	eq(Text(G.On()), first, "nothing changed at the first question")
	eq(G.disk.saved.finder[G.guid].copy.A01, true, "the copy is on the disk")
	Press(G, 2)
	eq(Phase(G), nil, "no problem now: no search")
	eq(Text(G.On()), first, "same states")
	eq(G.printed[#G.printed]:find("back as they were", 1, true) ~= nil, true, "said")
end)

Test("I'm not sure: the same test again", function()
	local G, first = Middle()
	local round, on = G.ns.Finder.State().round, Text(G.On())
	Press(G, 3)
	eq(G.ns.Finder.State().round, round, "same round")
	eq(Text(G.On()), on, "same addons")
	eq(G.ns.Finder.Prompt().text:find("Same test again", 1, true) ~= nil, true, "a word of advice")
	Play(G, Needs("A08"))
	eq(Culprits(G), "A08", "culprit")
end)

Test("two fast clicks count once", function()
	local G = Middle()
	local round = G.ns.Finder.State().round
	local p = G.ns.Finder.Prompt()
	p.buttons[1].onClick() p.buttons[1].onClick() p.buttons[2].onClick()
	G.Settle()
	eq(G.ns.Finder.State().round, round + 1, "one answer")
end)

Test("addons turned on by hand during the search", function()
	local G, first = Middle()
	local on = G.On()
	C_AddOns.EnableAddOn("A11", G.guid) C_AddOns.EnableAddOn("A01", G.guid) C_AddOns.EnableAddOn("A08", G.guid)
	C_AddOns.DisableAddOn("A06", G.guid)
	G.Reload()
	eq(Phase(G), "again", "the test is not valid any more")
	eq(G.ns.Finder.Prompt().buttons[1].text, "Put everything back", "first choice")
	local round = G.ns.Finder.State().round
	G.ns.Finder.Answer(true) G.Settle()
	eq(G.ns.Finder.State().round, round, "an answer about other addons doesn't count")
	eq(Text(G.On()), Text(on), "the test is loaded again")
	Play(G, Needs("A08"))
	eq(Culprits(G), "A08", "culprit")
	eq(Text(G.On()), first, "states")
end)

local function Says(G, text, prompt)
	return (prompt or G.ns.Finder.Prompt()).text:find(text, 1, true) ~= nil
end

local function KeepMine()					-- a search closed with two more addons on. The first selection is kept
	local G, first = Middle()
	C_AddOns.EnableAddOn("A01", G.guid) C_AddOns.EnableAddOn("A02", G.guid)
	G.Reload()
	Press(G, Find(G, "Keep my addons"))
	G.Reload()
	return G, first
end

Test("a kept selection: never lost, never put back without asking", function()
	local G, first = KeepMine()
	local F, now = G.ns.Finder, Text(G.On())
	eq(Phase(G), nil, "closed") eq(F.Prompt(), nil, "nothing opens by itself")
	local ok, why = F.CanStart()
	eq(ok, false, "no new search") eq(why:find("older selection", 1, true) ~= nil, true, "and why")
	eq(F.Start(), false, "Start refuses too")
	ok, why = F.Restore()
	eq(ok, false, "Restore asks first") eq(why, "kept", "why")
	eq(F.Restore("LeftButton"), false, "not by accident")
	G.Settle()
	eq(Text(G.On()), now, "nothing touched")
	eq(G.db.finder[G.guid].copy.A03, true, "still there")

	for _ = 1, 3 do G.Wait(86400 * 20) G.Kill() G.Start() end
	F = G.ns.Finder
	local kept = F.Kept()
	eq(kept.started < time() - 86400 * 50, true, "its date")
	eq(#kept.names > 2, true, "the differences") eq(kept.names[1], "Addon 3", "titles")
	local p = F.KeptPrompt()
	eq(#p.buttons, 2, "two buttons")
	eq(Says(G, os.date("!%Y-%m-%d", kept.started), p), true, "the date is told")
	eq(Says(G, "On in it, off now: Addon 3", p), true, "the differences are told")

	p.buttons[1].onClick() G.Kill() G.Start()			-- killed in the middle: still there
	eq(G.ns.Finder.Kept() ~= nil, true, "kept after a kill")
	G.ns.Finder.KeptPrompt().buttons[1].onClick() G.Settle()
	eq(Text(G.On()), first, "the first selection")
	eq(next(G.db.finder), nil, "and closed for good")
	eq(G.ns.Finder.Kept(), nil, "nothing kept") eq(G.ns.Finder.KeptPrompt(), nil, "nothing to show")
	ok, why = G.ns.Finder.Restore()
	eq(ok, false, "nothing to restore") eq(why, nil, "and it is sure")
end)

Test("each button says if it was refused, and why", function()
	local function Refused(G, prompt, only)
		local real = C_AddOns.GetNumAddOns
		C_AddOns.GetNumAddOns = nil
		for i, b in ipairs(prompt.buttons) do
			if not only or only[i] then
				local ok, why = b.onClick()
				eq(ok, false, b.text) eq(why, "unknown", b.text)
			end
		end
		C_AddOns.GetNumAddOns = real
		eq(G.wantsReload, nil, "no reload")
	end
	local function Works(G, button) eq(button.onClick(), true, button.text) return G.Settle() end

	local G = Middle()
	Refused(G, G.ns.Finder.Prompt())
	Works(G, G.ns.Finder.Prompt().buttons[3])
	C_AddOns.EnableAddOn("A01", G.guid) C_AddOns.EnableAddOn("A02", G.guid) G.Reload()
	Refused(G, G.ns.Finder.Prompt(), { true, true })			-- "Keep" changes no addon: never refused
	Works(G, G.ns.Finder.Prompt().buttons[3])
	local kept = G.ns.Finder.KeptPrompt()
	Refused(G, kept, { true })
	Works(G, kept.buttons[1])

	G.ns.Finder.Start() G.Settle()
	Play(G, Needs("A08"))
	Refused(G, G.ns.Finder.Prompt())
	Works(G, G.ns.Finder.Prompt().buttons[1])
	G.ns.Finder.Start() G.Settle()
	Works(G, G.ns.Finder.Prompt().buttons[2])				-- "No, not now"

	G = KeepMine()
	Works(G, G.ns.Finder.KeptPrompt().buttons[2])
end)

Test("a kept selection, forgotten", function()
	local G = KeepMine()
	local now = Text(G.On())
	G.ns.Finder.KeptPrompt().buttons[2].onClick()
	G.Settle()
	eq(next(G.db.finder), nil, "gone") eq(Text(G.On()), now, "nothing touched")
	eq(G.ns.Finder.CanStart(), true, "a new search is possible")
end)

Test("an addon installed during the search is left alone, and named", function()
	local list = Addons(10, "families")
	local G, first = Middle(nil, list)
	G.Quit()
	table.insert(G.addons, 3, { name = "New", title = "New" })
	G.Start()
	eq(Phase(G), "half", "same question")
	eq(Says(G, "on in every test: New"), true, "named")
	Play(G, Needs("A08"))
	eq(Culprits(G), "A08", "culprit")
	eq(Says(G, "on in every test: New"), true, "named with the result")
	Press(G, Find(G, "Keep everything"))
	eq(Text(G.On()), first .. " New", "states, and the new one still on")
end)

Test("an addon installed during the search is the culprit", function()
	for _, leave in ipairs({ true, false }) do
		local G = Game(Addons(6, "alone"))
		local first = Disk(G)
		G.ns.Finder.Start() G.Settle() G.Quit()
		table.insert(G.addons, { name = "New", title = "Newbie" })
		G.Start()
		Press(G, 1)
		eq(Phase(G), "none", "everything off")
		eq(Says(G, "installed during the search: Newbie"), true, "still on, and said")
		eq(Says(G, "All your addons are off"), false, "not all off")
		Press(G, 1)
		eq(Phase(G), "done", "result")
		eq(G.ns.Finder.Prompt().title, "One suspect", "a suspect")
		eq(Says(G, "Newbie"), true, "named") eq(Says(G, "the only one left on"), false, "no false word")
		Press(G, leave and 1 or Find(G, "Close"))
		eq(Text(G.On()), first .. (leave and "" or " New"), "states")
		eq(Phase(G), nil, "over")
	end
end)

Test("a clean end cut in two: the answer is written, the states are not", function()
	for step = 1, 6 do
		local G = Game(Addons(8, "alone"))
		local first, isBroken = Disk(G), Needs("A03")
		G.ns.Finder.Start() G.Settle()
		for _ = 2, step do Press(G, isBroken(G) and 1 or 2) end
		local old = {}
		for name, on in pairs(G.disk.states) do old[name] = on end
		G.ns.Finder.Prompt().buttons[isBroken(G) and 1 or 2].onClick()
		G.Logout() G.disk.states = old G.Start()
		local what = "step " .. step .. ": "
		if Phase(G) == "again" then
			eq(Says(G, "by hand"), false, what .. "nobody changed anything")
			eq(Says(G, "The game stopped"), true, what .. "said")
			eq(Find(G, "Keep my addons"), nil, what .. "no way to keep the states of a test")
		end
		Play(G, isBroken)
		eq(Culprits(G), "A03", what .. "culprit")
		eq(Text(G.On()), first, what .. "states")
	end
end)

Test("the character or the list is not known at the login", function()
	for _, how in ipairs({ "guid", "list" }) do
		for _, when in ipairs({ "timer", "asked" }) do
			local G, first = Middle({ first = function(G)
				if G.late == "list" then C_AddOns.GetNumAddOns = nil end
			end })
			local mine, real, count = G.guid, UnitGUID, C_AddOns.GetNumAddOns
			G.late = how
			if how == "guid" then G.guid = nil end
			G.Reload()
			local F, what = G.ns.Finder, how .. ", " .. when .. ": "
			local ok, why = F.Restore()
			eq(ok, false, what .. "can't restore") eq(why, "unknown", what .. "but there may be a search")
			ok, why = F.State()
			eq(ok, nil, what .. "no state") eq(why, "unknown", what .. "state unknown")
			ok, why = F.Prompt()
			eq(ok, nil, what .. "no prompt") eq(why, "unknown", what .. "prompt unknown")
			eq(F.CanStart(), false, what .. "no start")
			local told = 0
			G.ns.On("WBI_FINDER", function() told = told + 1 end)
			G.guid, C_AddOns.GetNumAddOns = mine, function() return #G.addons end
			if when == "timer" then
				G.Wait(20)
				eq(told > 0, true, what .. "told when it is known")
			end
			G.late = nil
			eq(Phase(G), "half", what .. "the search is back")
			eq(F.Restore(), true, what .. "restore") G.Settle()
			eq(Text(G.On()), first, what .. "states")
		end
	end
end)

Test("damaged saved data: no error, the copy is used", function()
	local G = Game(Addons(4, "alone"), { saved = { finder = { ["Player-1-TESTER"] = { copy = { A01 = false, A02 = true }, answers = 5 } } } })
	eq(Phase(G), "again", "the search is there")
	eq(G.ns.Finder.Restore(), true, "restore") G.Settle()
	eq(Text(G.On()), "!WhoBrokeIt A02 A03 A04", "states of the copy")
end)

local function Remove(G, name)
	for i, a in ipairs(G.addons) do if a.name == name then return table.remove(G.addons, i) end end
end

Test("an addon removed during the search, then installed again", function()
	for _, gone in ipairs({ "A01", "A02", "A06", "A08", "A10" }) do
		for _, culprit in ipairs({ "A04", "A08" }) do
			for _, comesBack in ipairs({ "during", "after", "restore" }) do
				local what = gone .. " removed, culprit " .. culprit .. ", back " .. comesBack
				local G, first = Middle()
				local isBroken = Needs(culprit)
				G.Quit()
				local a = Remove(G, gone)
				G.Start()
				if gone ~= "A08" then eq(Phase(G), "again", what .. ": starts again") end
				if comesBack == "during" then
					if QUESTION[Phase(G)] or Phase(G) == "again" then G.ns.Finder.Answer(isBroken(G)) G.Settle() end
					G.Quit() table.insert(G.addons, a) G.Start()
				elseif comesBack == "restore" then
					G.ns.Finder.Restore() G.Settle()
					eq(Phase(G), nil, what .. ": closed")
				end
				if comesBack ~= "restore" then
					if Phase(G) then
						Play(G, isBroken)
						if Phase(G) then
							eq(Culprits(G), (comesBack == "during" or gone ~= culprit) and culprit or "", what)
							Press(G, Find(G, "Keep everything") or Find(G, "Close"))
						end
					end
				end
				if comesBack ~= "during" then
					G.Quit() table.insert(G.addons, a) G.Start()
					if Phase(G) then
						eq(Phase(G), "differs", what)
						G.ns.Finder.Restore() G.Settle()
					end
				end
				eq(Text(G.On()), first, what .. ": states")
				eq(Phase(G), nil, what .. ": over")
				eq(next(G.db.finder), nil, what .. ": copy deleted")
			end
		end
	end
end)

Test("another character is never touched, and has its own search", function()
	local G, first = Middle()
	G.Logout()
	local mine, its = G.disk.states, {}
	for name in pairs(mine) do its[name] = name ~= "A05" end
	G.disk.states, G.guid = its, "Player-1-OTHER"
	G.Start()
	eq(Phase(G), nil, "no search here")
	eq(G.ns.Finder.Restore(), false, "nothing to put back here")
	local other = Text(G.On())
	G.ns.Finder.Start() G.Settle()
	Play(G, Needs("A09"))
	eq(Culprits(G), "A09", "its own culprit")
	Press(G, Find(G, "Keep everything"))
	eq(Text(G.On()), other, "its states")
	G.Logout()
	G.disk.states, G.guid = mine, "Player-1-TESTER"
	G.Start()
	eq(Phase(G), "half", "the first search is still there")
	Play(G, Needs("A08"))
	eq(Culprits(G), "A08", "culprit")
	eq(Text(G.On()), first, "states")
end)

Test("our addon turned off during a search, then on again", function()
	local G = Game(Addons(10, "families"))
	G.ns.Finder.Start() G.Settle()
	eq(G.ns.Finder.Prompt().text:find("Keep Who Broke It? on until the end", 1, true) ~= nil, true, "warned before the first round")
	for _, how in ipairs({ "list", "characters" }) do
		for _, byHand in ipairs({ false, true }) do
			for _, choice in ipairs({ "back", "goon" }) do
				local what = how .. (byHand and ", changes" or "") .. ", " .. choice
				local G, first = Middle()
				if how == "list" then C_AddOns.DisableAddOn(US, G.guid) G.Reload()
				else G.Logout() G.disk.states[US] = false G.Start() end
				eq(G.ns, nil, what .. ": we are off")
				if byHand then C_AddOns.EnableAddOn("A01", G.guid) end
				G.Reload()
				C_AddOns.EnableAddOn(US, G.guid)
				G.Reload()
				local p = G.ns.Finder.Prompt()
				if how == "list" then
					eq(p.title, "Who Broke It? is back", what)
					eq(p.text:find("turned off in the middle of a search", 1, true) ~= nil, true, what .. ": explained")
				end
				if how == "list" or byHand then
					eq(p.buttons[1].text, "Put everything back", what .. ": first choice")
					eq(p.buttons[1].main, true, what .. ": main choice")
				end
				if choice == "back" then G.ns.Finder.Restore() G.Settle()
				else
					Play(G, Needs("A08"))
					eq(Culprits(G), "A08", what)
					Press(G, Find(G, "Keep everything"))
				end
				eq(Text(G.On()), first, what .. ": states")
				eq(Phase(G), nil, what .. ": over")
			end
		end
	end
	-- turned off in the list, but the player clicks an answer before any reload: we stay on
	local G = Middle()
	C_AddOns.DisableAddOn(US, G.guid)
	Press(G, 1)
	eq(G.On()[US], true, "never left off")
end)

Test("a restore that the game refuses is told, and the copy stays", function()
	local G, first = Middle()
	local real = C_AddOns.EnableAddOn
	C_AddOns.EnableAddOn = function(id, who) if id ~= "A03" then real(id, who) end end
	Press(G, Find(G, "Stop and put"))
	eq(Phase(G), "differs", "not exact")
	eq(G.ns.Finder.Prompt().text:find("Addon 3.", 1, true) ~= nil, true, "named")
	eq(G.db.finder[G.guid].copy.A03, true, "copy kept")
	Press(G, 1)
	eq(Text(G.On()), first, "second try")
	eq(Phase(G), nil, "over")
end)

local function NotBack()
	local G = Game(Addons(3, "alone"))
	local first = Disk(G)
	local isBroken = Needs("A01")
	G.ns.Finder.Start() G.Settle()
	for _ = 1, 20 do
		if not QUESTION[Phase(G)] then break end
		local real = C_AddOns.EnableAddOn
		C_AddOns.EnableAddOn = function(id, who)
			local s = G.db.finder[G.guid]
			if id ~= "A01" or s.mode ~= "result" then real(id, who) end
		end
		Press(G, isBroken(G) and 1 or 2)
	end
	eq(Phase(G), "differs", "not exact, so said first")
	eq(Culprits(G), "A01", "the result is kept")
	eq(Says(G, "The problem comes with: Addon 1."), true, "and named")
	eq(G.db.finder[G.guid].copy.A01, true, "and the copy")
	return G, first
end

Test("the result is shown only when everything is really back", function()
	local G, first = NotBack()
	Press(G, 1)
	eq(Phase(G), "done", "then the result")
	eq(Text(G.On()), first, "states")

	for _, leave in ipairs({ true, false }) do
		G, first = NotBack()
		local now = Text(G.On())
		Press(G, Find(G, "Keep my addons"))
		eq(Culprits(G), "A01", "kept, and the result is still shown")
		eq(Says(G, "stay as they are now"), true, "nothing false about the states")
		eq(Says(G, "are back"), false, "nothing false about the states")
		G.Kill() G.Start()
		if Phase(G) == "differs" then Press(G, Find(G, "Keep my addons")) end
		Press(G, leave and 1 or 2)
		eq(Phase(G), nil, "closed")
		eq(G.ns.Finder.Kept() ~= nil, true, "the copy is still kept")
		G.ns.Finder.KeptPrompt().buttons[1].onClick() G.Settle()
		eq(Text(G.On()), first, "and good")
	end
end)

Test("the game says nothing, or secrets: no start, no change, no loss", function()
	local G = Game(Addons(4, "alone"))
	local real = C_AddOns.GetAddOnEnableState
	C_AddOns.GetAddOnEnableState = nil
	eq(G.ns.Finder.CanStart(), false, "states unknown")
	C_AddOns.GetAddOnEnableState = function() return G.Secret(2) end
	eq(G.ns.Finder.CanStart(), false, "states secret")
	C_AddOns.GetAddOnEnableState = real
	G.combat = true
	eq(G.ns.Finder.CanStart(), false, "in a fight")
	G.combat = false
	local ok, why, reloads = G.ns.Finder.CanStart()
	eq(ok, true, "can start") eq(why, nil, "no reason") eq(reloads, 7, "about 7 reloads for 4 addons")
	local empty = Game({})
	eq(empty.ns.Finder.CanStart(), false, "alone")
	-- the list can't be read in the middle of a search
	local G, first = Middle()
	C_AddOns.GetNumAddOns = function() return nil end
	eq(G.ns.Finder.Restore(), false, "refused")
	Press(G, 1)
	eq(G.db.finder[G.guid] ~= nil, true, "copy kept")
	G.wantsReload = nil
	G.Reload()
	G.ns.Finder.Restore() G.Settle()
	eq(Text(G.On()), first, "states")
end)

Test("the event, and the French texts", function()
	local G = Game(Addons(10, "families"), { locale = "frFR" })
	local n = 0
	G.ns.On("WBI_FINDER", function() n = n + 1 end)
	G.ns.Finder.Start()
	eq(n > 0, true, "WBI_FINDER")
	G.Settle()
	eq(G.ns.Finder.Prompt().title, "Le problème est-il là en ce moment ?", "French")
	eq(G.ns.Finder.Active(), true, "active")
	Play(G, Needs("A08"))
	eq(G.ns.Finder.Prompt().buttons[1].text, "Laisser Addon 8 désactivé", "French button")
end)

Test("a damaged search: the good part of the copy is put back", function()
	for i, damage in ipairs({
		function(s) s.copy[3] = true s.copy.A02 = "yes" end,
		function(s) s.mode, s.result = "result", { kind = "found" } end,
		function(s) s.mode, s.result = "result", { kind = "found", groups = "A01" } end,
		function(s) s.mode, s.result = "result", { kind = "unclear", groups = { "A01" } } end,
		function(s) s.mode, s.result = "kept", { kind = "found", groups = 1 } end,
		function(s) s.needs = { A01 = 7 } end,
	}) do
		local G, first = Middle()
		damage(G.db.finder[G.guid])
		G.Reload()
		G.ns.Finder.Prompt() G.ns.Finder.Kept()
		G.ns.Finder.Restore(true) G.Settle()
		eq(G.gameSaw or 0, 0, "no error, damage " .. i)
		if i > 1 then eq(Text(G.On()), first, "states, damage " .. i) end
	end
end)

Test("an addon whose title is only an icon keeps a name", function()
	local list = Addons(3, "alone")
	list[1].title = "|TInterface\\Icons\\X:16|t"
	local G = Game(list)
	eq(select(2, G.ns.Finder.Installed()).A01.title, "A01")
end)

----------------------------------------------------------------
-- 0.1.2: a wrong answer
----------------------------------------------------------------
local REDO, BACK = "I made a mistake", "My last answer was wrong"

Test("the real case: yes with all on, yes by mistake with all off, then the test again", function()
	for _, saveNow in ipairs({ true, false }) do
		local G = Game(Addons(35, "families"), { saveNow = saveNow })
		local first = Disk(G)
		G.ns.Finder.Start() G.Settle()
		eq(Says(G, "depends on your answers"), true, "said at the start")
		eq(Find(G, BACK), nil, "nothing to go back to")
		Press(G, 1)
		eq(Says(G, "\"Yes\" ends the search here"), true, "said before the answer")
		eq(G.ns.Finder.Prompt().buttons[1].text, "Yes, still there: end the search")
		Press(G, 1)
		eq(Phase(G), "done") eq(Text(G.On()), first, "all is back")
		local p = G.ns.Finder.Prompt()
		eq(#p.buttons, 2) eq(p.buttons[2].text, "Close") eq(p.buttons[2].main, true)
		G.Reload() G.Quit() G.Start()					-- even much later
		Press(G, Find(G, REDO))
		eq(Phase(G), "none") eq(Text(G.On()), "!WhoBrokeIt", "the same test")
		Play(G, Needs("A08"))
		eq(Culprits(G), "A08") eq(Text(G.On()), first, "states")
		Press(G, Find(G, "Keep everything"))
		eq(Text(G.On()), first) eq(next(G.db.finder), nil, "copy deleted")
	end
end)

Test("one wrong answer at each step, taken back at the next page", function()
	local redone = 0
	for _, names in ipairs({ { "A08" }, { "A01", "A09" }, { "A10" } }) do
		local isBroken, wrong = Needs(unpack(names)), 1
		while true do
			local G = Game(Addons(10, "families"), { saveNow = wrong % 2 == 0 })
			local first = Disk(G)
			G.ns.Finder.Start() G.Settle()
			local n, isOver = 0, true
			while Phase(G) ~= "done" do
				n = n + 1
				if n == wrong + 1 then						-- the first answer can't be wrong: "no" with all on ends it
					isOver = false
					local before, phase = Text(G.On()), Phase(G)
					Press(G, isBroken(G) and 2 or 1)
					Press(G, Find(G, BACK) or Find(G, REDO))
					eq(Text(G.On()), before, "the same test again") eq(Phase(G), phase)
					redone = redone + 1
				end
				Press(G, isBroken(G) and 1 or 2)
			end
			eq(Culprits(G), table.concat(names, " "), "found all the same, wrong answer " .. wrong)
			eq(Text(G.On()), first, "states")
			if isOver then break end
			wrong = wrong + 1
		end
	end
	eq(redone > 15, true, "tried " .. redone)
end)

Test("back to the very first question, and back from one question to the other", function()
	local G, first = Middle()
	local steps = 0
	while Find(G, BACK) do Press(G, Find(G, BACK)) steps = steps + 1 end
	eq(steps, 3) eq(Phase(G), "start") eq(Text(G.On()), first, "all on")
	eq(G.ns.Finder.Back(), false, "no further")
	Play(G, Needs("A08")) eq(Culprits(G), "A08") eq(Text(G.On()), first)
end)

Test("a kill just after the click: the selection is never lost", function()
	for _, saveNow in ipairs({ true, false }) do
		for _, later in ipairs({ false, true }) do
			for _, answer in ipairs({ "none", "found" }) do
				local G = Game(Addons(10, "families"), { saveNow = saveNow })
				local first = Disk(G)
				G.ns.Finder.Start() G.Settle()
				Play(G, answer == "none" and function() return true end or Needs("A08"))
				if later then G.Reload() end
				Press(G, Find(G, REDO), true)
				local what = answer .. (saveNow and " saved at once" or "") .. (later and " later" or "")
				if saveNow then
					local phase = later and "done" or "differs"
					eq(Phase(G), phase, what)
					G.Kill() G.Start() eq(Phase(G), phase, what .. ", killed again")
					eq(Says(G, "All your addons are back"), false, what .. ": no false word") eq(Says(G, "Not as they were"), true, what)
					eq(Find(G, REDO), nil, what)
					if answer == "none" then G.ns.Finder.Restore() G.Settle() else Press(G, Find(G, "Put everything back")) end
				end
				eq(Phase(G), "done", what) eq(Text(G.On()), first, what)
				Press(G, Find(G, REDO)) eq(Find(G, BACK) ~= nil, true, "it still works")
				Press(G, #G.ns.Finder.Prompt().buttons)
				eq(Text(G.On()), first, what .. ", stopped") eq(next(G.db.finder), nil, "closed")
			end
		end
	end
	-- In the middle of the search
	for _, saveNow in ipairs({ true, false }) do
		local G, first = Middle({ saveNow = saveNow })
		Press(G, Find(G, BACK), true)
		G.ns.Finder.Restore() G.Settle()
		eq(Text(G.On()), first, "middle")
	end
end)

Test("the addons were changed since the result: no going back, and nothing touched", function()
	local function Done()
		local G = Game(Addons(10, "families"))
		G.ns.Finder.Start() G.Settle()
		Play(G, function() return true end)
		return G
	end
	local G = Done()
	C_AddOns.DisableAddOn("A03", G.guid)
	eq(Find(G, REDO), nil, "changed, not reloaded yet") eq(G.ns.Finder.Back(), false)
	G.Reload()
	eq(Phase(G), "done") eq(Find(G, REDO), nil, "changed") eq(Says(G, "Not as they were before the search: Addon 3."), true)
	local now = Text(G.On())
	Press(G, Find(G, "Keep my addons"))
	eq(Text(G.On()), now, "the player's change stays")
	G = Done()
	for i, a in ipairs(G.addons) do if a.name == "A05" then table.remove(G.addons, i) break end end
	G.Reload()
	eq(Find(G, REDO), nil, "one is not installed any more")
	-- A result saved by 0.1.1 has no whole selection
	G = Done()
	G.db.finder[G.guid].before = nil
	G.Reload()
	eq(Find(G, REDO), nil) Press(G, Find(G, "Close"))
	eq(next(G.db.finder), nil)
end)

for part = 1, 4 do Test("random lives with answers taken back and kills: the selection always comes back, " .. part, function()
	local seed = part * 7919
	local function R(n) seed = (seed * 1103515245 + 12345) % 2147483648 return math.floor(seed / 65536) % n + 1 end
	local backs = 0
	for run = 1, 60 do
		local G = Game(Addons(R(14), "families"), { saveNow = run % 2 == 0 })
		local first = Disk(G)
		G.ns.Finder.Start() G.Settle()
		for _ = 1, 25 do
			local p = G.ns.Finder.Prompt()
			if not p then break end
			local i = Find(G, BACK) or Find(G, REDO)
			local isDone = Phase(G) == "done"
			if i and R(3) == 1 then backs = backs + 1
			elseif isDone then i = nil
			else i = QUESTION[Phase(G)] and R(3) or 1 end
			if i then Press(G, i, R(4) == 1) end
			if R(6) == 1 then G.Kill() G.Start() elseif R(6) == 1 then G.Quit() G.Start() end
			if Phase(G) == "done" and Text(G.On()) ~= first then
				eq(Says(G, "Not as they were"), true, "said, run " .. run)
				Press(G, Find(G, "Put everything back"))
				eq(Text(G.On()), first, "at the result, run " .. run)
			end
		end
		G.ns.Finder.Restore() G.Settle()
		if Phase(G) == "done" then Press(G, #G.ns.Finder.Prompt().buttons) end
		eq(Text(G.On()), first, "at the end, run " .. run)
		eq(next(G.db.finder), nil, "closed, run " .. run)
		NoErrors(G)
	end
	eq(backs > 50, true, "taken back " .. backs)
end) end

Test("a kill after \"redo\", then addons changed by hand: never \"all is back\"", function()
	for _, all in ipairs({ true, false }) do
		local G = Game(Addons(12, "families"), { saveNow = true })
		local first = Disk(G)
		G.ns.Finder.Start() G.Settle()
		Play(G, function() return true end) G.Reload()
		G.ns.Finder.Prompt().buttons[Find(G, REDO)].onClick() G.Kill()
		for i, a in ipairs(G.addons) do if a.name ~= US and (all or a.name == "A03") then G.disk.states[a.name] = true end end
		G.Start()
		eq(Text(G.On()) ~= first, true)
		eq(Says(G, "All your addons are back"), false) eq(Find(G, "Close"), nil) eq(Says(G, "it is forgotten"), true, "what the other button does")
		Press(G, Find(G, "Put everything back"))
		eq(Says(G, "All your addons are back"), true) eq(Text(G.On()), first, "the selection")
		eq(Find(G, REDO) ~= nil, true)
	end
end)

Test("the suspect turned off by hand instead of with the button", function()
	local G = Game(Addons(9, "alone"))
	G.ns.Finder.Start() G.Settle()
	Play(G, Needs("A08")) G.Reload()
	C_AddOns.DisableAddOn("A08", G.guid) G.Reload()
	local p = G.ns.Finder.Prompt()
	eq(p.title, "One suspect", "still the result") eq(p.buttons[Find(G, "Keep my addons")].main, true)
	Press(G, Find(G, "Keep my addons"))
	eq(Text(G.On()), "!WhoBrokeIt A01 A02 A03 A04 A05 A06 A07 A09") eq(next(G.db.finder), nil, "closed, a new search can start")
	eq((G.ns.Finder.CanStart()), true)
end)
