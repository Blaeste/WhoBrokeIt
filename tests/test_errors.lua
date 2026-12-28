-- Capture.lua: what is caught, counted, saved and imported. The sorting itself is in test_errors_sort.lua

local LUA = "Interface/AddOns/Questie/Map.lua:%d: attempt to index a nil value"
local STACK = "[Interface/AddOns/Questie/Map.lua]:12: in function 'Draw'\n[C]: ?"
local ADDONS = { { name = "Questie", version = "9.1" }, { name = "Bagnon", version = "10" } }

local function Game(options)
	options.only = true
	options.addons = options.addons or ADDONS
	return NewGame(options)
end

local function Listen(G)
	local got = {}
	G.ns.On("WBI_ERROR", function(entry, isNew) got[#got + 1] = { entry = entry, isNew = isNew, at = GetTime() } end)
	return got
end

local function Find(G, text)
	for _, e in ipairs(G.ns.Errors.List()) do if e.msg:find(text, 1, true) then return e end end
end


Test("an error is kept, with everything", function()
	local G = Game({})
	G.Start()
	local got = Listen(G)
	G.Error(LUA:format(12), STACK)
	eq(G.gameSaw, 1, "the game's handler still gets it")
	eq(#got, 0, "nobody is told from inside the handler")
	G.Wait(1)
	eq(#got, 1, "told a moment later")
	eq(got[1].isNew, true, "new")
	local e = G.ns.Errors.List()[1]
	eq(e, G.db.errors[1], "the saved entry")
	eq(e.kind, "error") eq(e.addon, "Questie") eq(e.sort, "broken") eq(e.sure, true) eq(e.count, 1)
	eq(e.version, "9.1", "version") eq(e.stack, STACK, "stack")
	eq(e.time, date("%Y-%m-%d %H:%M:%S", e.last), "time and last") eq(e.first, e.time, "first")
	eq(e.old, nil, "not imported")
	G.Reload()
	eq(#G.ns.Errors.List(), 1, "saved")
	local session = e.session
	got = Listen(G)
	G.Error(LUA:format(12), STACK)
	G.Wait(1)
	eq(got[1].isNew, false, "known from before")
	e = G.ns.Errors.List()[1]
	eq(e.count, 2, "counted")
	eq(e.session ~= session, true, "another session")
end)

Test("errors before the saved data, and at the load of other addons", function()
	local saved = { errors = { { kind = "error", msg = LUA:format(12), stack = STACK, addon = "Questie", sort = "broken", sure = true,
		count = 5, first = "2026-12-01 10:00:00", time = "2026-12-01 10:00:00", last = 1799996400, session = "x", version = "9.1" } } }
	local onLoad
	local G = Game({ saved = saved, addons = { { name = "Questie", version = "9.1", onLoad = function(G) onLoad(G) end } } })
	-- The first event after our files is ADDON_LOADED with another name: our data isn't there yet
	local real = loadfile
	local events = {}
	function loadfile(path)
		local fn, err = real(path)
		if not (fn and path:find("Capture.lua", 1, true)) then return fn, err end
		return function(name, ns)
			fn(name, ns)
			geterrorhandler()(LUA:format(12))		-- known in the saved data
			geterrorhandler()(LUA:format(13))
			G.Fire("ADDON_ACTION_BLOCKED", "Bagnon", "Frame:Show()")
			eq(ns.db, nil, "really before the saved data")
			eq(#ns.Errors.List(), 3, "already listed")
			ns.On("WBI_ERROR", function(entry, isNew) events[#events + 1] = (isNew and "new " or "old ") .. entry.msg eq(ns.db ~= nil, true, "never before ns.db") end)
		end
	end
	onLoad = function(G) G.Error(LUA:format(14), STACK) end
	G.Start()
	loadfile = real
	eq(#G.db.errors, 4, "all saved, once")
	eq(Find(G, ":12:").count, 6, "added to the saved one")
	eq(Find(G, ":12:").version, "9.1", "with its version of now")
	eq(Find(G, ":12:").first, "2026-12-01 10:00:00", "first")
	eq(Find(G, ":14:").count, 1, "at the load of an addon")
	eq(Find(G, "Bagnon").sort, "blocked", "blocked")
	table.sort(events)
	eq(table.concat(events, "|"), "new Bagnon tried to call Frame:Show()|new " .. LUA:format(13) .. "|new " .. LUA:format(14) .. "|old " .. LUA:format(12), "events")
end)

Test("an error that repeats is cheap", function()
	local G = Game({})
	G.Start()
	local got = Listen(G)
	local stacks, sorts, dates, timers = 0, 0, 0, 0
	local realStack, realSort, realDate, realAfter = debugstack, G.ns.Sort, date, C_Timer.After
	debugstack = function(...) stacks = stacks + 1 return realStack(...) end
	G.ns.Sort = function(...) sorts = sorts + 1 return realSort(...) end
	date = function(...) dates = dates + 1 return realDate(...) end
	C_Timer.After = function(...) timers = timers + 1 return realAfter(...) end
	for i = 1, 1000 do G.Error(LUA:format(12), STACK) end
	eq(Find(G, ":12:").count, 1000, "all counted")
	eq(stacks, 1, "one stack") eq(sorts, 1, "sorted once") eq(timers, 1, "one timer") eq(dates < 5, true, "dates")
	for i = 1, 1000 do G.Fire("ADDON_ACTION_BLOCKED", "Bagnon", "Frame:Show()") end
	eq(Find(G, "Bagnon").count, 1000, "blocked, all counted")
	eq(stacks, 2, "one stack for the blocked action")
	G.Wait(0.5)
	eq(#got, 2, "told once each")
	-- 10 seconds, 50 errors per second
	got = Listen(G)
	for i = 1, 500 do G.Error(LUA:format(12), STACK) G.Wait(0.02) end
	eq(#got >= 9 and #got <= 11, true, "at most once per second, got " .. #got)
	for i = 2, #got do eq(got[i].at - got[i - 1].at >= 0.99, true, "a second between two") end
	G.Wait(2)
	eq(got[#got].entry.count, 1500, "the last count is told too")
end)

Test("the same error with other numbers is one error, another line is not", function()
	local G = Game({})
	G.Start()
	for i = 1, 400 do G.Error("Interface/AddOns/Questie/Db.lua:7: item " .. i .. " not found (table: 0x" .. i .. "af)", STACK) end
	eq(#G.ns.Errors.List(), 1, "one")
	eq(G.ns.Errors.List()[1].count, 400, "count")
	G.Error("Interface/AddOns/Questie/Db.lua:8: item 1 not found (table: 0x1af)", STACK)
	eq(#G.ns.Errors.List(), 2, "another line")
	-- After a reload too
	G.Reload()
	G.Error("Interface/AddOns/Questie/Db.lua:7: item 9999 not found (table: 0x2)", STACK)
	eq(#G.ns.Errors.List(), 2, "still")
end)

Test("a message that names no file: one entry per addon", function()
	local G = Game({})
	G.Start()
	for i = 1, 3 do
		G.Error("division by zero", "[Interface/AddOns/Questie/A.lua]:1: in function 'f'")
		G.Wait(1)
		G.Error("division by zero", "[Interface/AddOns/Bagnon/B.lua]:1: in function 'g'")
		G.Wait(1)
	end
	eq(#G.ns.Errors.List(), 2, "two")
	eq(G.ns.Errors.List()[1].count, 3, "count") eq(G.ns.Errors.List()[2].count, 3, "count")
	G.Reload()
	G.Error("division by zero", "[Interface/AddOns/Bagnon/B.lua]:1: in function 'g'")
	eq(#G.ns.Errors.List(), 2, "still two")
	eq(G.ns.Errors.List()[1].addon, "Bagnon") eq(G.ns.Errors.List()[1].count, 4)
end)

Test("300 at most, the ones not seen for the longest time go", function()
	local G = Game({})
	G.Start()
	for i = 1, 300 do G.Error(LUA:format(i), STACK) G.Wait(1) end
	G.Error(LUA:format(1), STACK)			-- the first one is seen again
	for i = 301, 310 do G.Error(LUA:format(i), STACK) end
	eq(#G.db.errors, 300, "300")
	eq(Find(G, ":1:").count, 2, "seen again: kept")
	eq(Find(G, ":2:"), nil, "the oldest is gone")
	eq(Find(G, ":11:"), nil) eq(Find(G, ":12:") ~= nil, true)
	G.Error(LUA:format(2), STACK)
	eq(Find(G, ":2:").count, 1, "forgotten: starts again")
	eq(#G.db.errors, 300)
end)

Test("secret and strange messages", function()
	local G = Game({})
	G.Start()
	for i = 1, 2 do
		G.Error(G.Secret("Tester did it"), "[Interface/AddOns/Questie/A.lua]:1: in function 'f'")
		G.Error(nil, "[Interface/AddOns/Questie/A.lua]:1: in function 'f'")
		G.Error({ 1 }, "[Interface/AddOns/Questie/A.lua]:1: in function 'f'")
		G.Error(setmetatable({}, { __tostring = function() error("no") end }), STACK)
		G.Error(LUA:format(5), G.Secret("stack"))
	end
	G.Fire("ADDON_ACTION_BLOCKED", G.Secret("Questie"), G.Secret("x"))
	G.Fire("ADDON_ACTION_FORBIDDEN", nil, nil)
	eq(G.gameSaw, 10, "the game gets them all")
	eq(Find(G, "keeps this message secret").count, 2, "secret") eq(Find(G, "secret").addon, "Questie")
	eq(Find(G, ":5:").stack, nil, "secret stack")
	eq(Find(G, "nil").count, 2)
	G.Error(LUA:format(6) .. ("x"):rep(9000), ("y"):rep(20000))
	eq(#Find(G, ":6:").msg, 2000, "long message") eq(#Find(G, ":6:").stack, 6000, "long stack")
	G.Reload()								-- the simulator refuses to save a secret
end)

Test("blocked actions and macros", function()
	local G = Game({})
	G.Start()
	G.Fire("ADDON_ACTION_FORBIDDEN", "Questie", "UseItemByName()")
	G.Fire("ADDON_ACTION_BLOCKED", "*** ForceTaint_Strong ***", "Jump()")
	G.Fire("MACRO_ACTION_FORBIDDEN", "Jump()")
	G.Fire("MACRO_ACTION_BLOCKED", "Jump()")
	local e = Find(G, "Questie")
	eq(e.kind, "forbidden") eq(e.sort, "blocked") eq(e.addon, "Questie") eq(e.func, "UseItemByName()") eq(e.sure, true)
	eq(#G.ns.Errors.List(), 3, "a macro is a macro, whoever says it")
	e = Find(G, "macro")
	eq(e.sort, "typed") eq(e.addon, "-")
	eq(#G.ns.OtherErrors(), 2, "not an addon's")
end)


----------------------------------------------------------------
-- The other handlers
----------------------------------------------------------------
Test("a handler before ours and one after, both called, nothing counted twice", function()
	local before, after = 0, 0
	local G
	G = Game({
		first = function()
			local previous = geterrorhandler()
			seterrorhandler(function(msg) before = before + 1 return previous(msg) end)
		end,
		addons = { { name = "Questie", version = "9.1" }, { name = "Zed", onLoad = function()
			local previous = geterrorhandler()
			seterrorhandler(function(msg) after = after + 1 return previous(msg) end)
		end } },
	})
	local loaded
	G.addons[3].onLoad, loaded = (function(old) return function(g) old(g) G.Error(LUA:format(1), STACK) end end)(G.addons[3].onLoad)
	G.Start()
	eq(Find(G, ":1:").count, 1, "before the login, through the other one")
	for i = 1, 5 do G.Error(LUA:format(1), STACK) end
	eq(Find(G, ":1:").count, 6, "once each")
	eq(before, 6, "the one before") eq(after, 6, "the one after") eq(G.gameSaw, 6, "the game")
end)

Test("an addon that takes the place without calling us", function()
	local after = 0
	local G = Game({ addons = { { name = "Zed", onLoad = function() seterrorhandler(function() after = after + 1 end) end } } })
	G.Start()
	G.Error(LUA:format(1), STACK) G.Error(LUA:format(1), STACK)
	eq(Find(G, ":1:").count, 2, "we are in front again") eq(after, 2, "it still gets them")
	-- Later, seen at the next loading screen; and it doesn't go on forever
	for i = 1, 20 do
		seterrorhandler(function() after = after + 1 end)
		G.Fire("PLAYER_ENTERING_WORLD", false, false)
	end
	G.Error(LUA:format(2), STACK)
end)

Test("a handler that calls back the current one, or fails: no loop, no error", function()
	local calls = 0
	local G = Game({ addons = { { name = "Zed", onLoad = function()
		seterrorhandler(function(msg) calls = calls + 1 geterrorhandler()(msg) end)
	end } } })
	G.Start()
	G.Error(LUA:format(1), STACK) G.Error(LUA:format(1), STACK)
	eq(Find(G, ":1:").count, 2, "once each") eq(calls, 2, "no loop")

	G = Game({ addons = { { name = "Zed", onLoad = function() seterrorhandler(function() error("broken handler") end) end } } })
	G.Start()
	G.Error(LUA:format(1), STACK) G.Error(LUA:format(1), STACK)
	eq(Find(G, ":1:").count, 2, "and it goes on after it")
end)

Test("our own lines are not in the stack", function()
	local G = Game({})
	G.Start()
	G.Error("division by zero", "[Interface/AddOns/!WhoBrokeIt/Capture.lua]:9: in function <Interface/AddOns/!WhoBrokeIt/Capture.lua:7>\n"
		.. "[C]: in function 'pcall'\n[Interface/AddOns/!WhoBrokeIt/Capture.lua]:99: in function <x>\n[C]: ?\n" .. STACK)
	eq(G.ns.Errors.List()[1].stack, "[C]: ?\n" .. STACK, "stack") eq(G.ns.Errors.List()[1].addon, "Questie")
end)

Test("a failure of ours stays silent", function()
	local G = Game({})
	G.Start()
	G.ns.Sort = function() error("bug in Sort") end
	G.Error(LUA:format(1), STACK)
	eq(G.gameSaw, 1, "the game still gets the error")
end)

Test("clear", function()
	local G = Game({})
	G.Start()
	local got = Listen(G)
	G.Error(LUA:format(1), STACK)
	G.ns.Errors.Clear()
	G.Wait(2)
	eq(#got, 0, "nothing told about a cleared error")
	eq(#G.db.errors, 0)
	G.Error(LUA:format(1), STACK)
	eq(G.ns.Errors.List()[1].count, 1, "starts again")
	G.Reload()
	eq(#G.db.errors, 1, "still the saved table")
end)


----------------------------------------------------------------
-- The import of !ErrorLog
----------------------------------------------------------------
-- A small copy of what it does: loads before us, catches, counts by message
local function FakeErrorLog(entries)
	return function(G)
		ErrorLogDB = { errors = entries }
		local session = date("%Y-%m-%d %H:%M:%S")
		local function Add(kind, msg, stack)
			for _, e in ipairs(entries) do
				if e.msg == msg and e.kind == kind then e.count, e.time, e.session = e.count + 1, date("%Y-%m-%d %H:%M:%S"), session return end
			end
			entries[#entries + 1] = { kind = kind, msg = msg, stack = stack, addon = "?", time = date("%Y-%m-%d %H:%M:%S"), session = session, count = 1 }
		end
		local previous = geterrorhandler()
		seterrorhandler(function(msg) Add("error", msg, debugstack()) return previous(msg) end)
		local f = CreateFrame("Frame")
		f:RegisterEvent("ADDON_ACTION_BLOCKED")
		f:SetScript("OnEvent", function(_, _, a, b) Add("blocked", a .. " a tenté d'appeler " .. b) end)
	end
end

local function Old(kind, msg, count, time, stack)
	return { kind = kind, msg = msg, stack = stack, addon = "Blizzard_ChatFrameBase", time = time or "2026-12-20 10:00:00", session = "2026-12-20 09:00:00", count = count }
end

Test("import: sorted again, only once, never written", function()
	local entries = {
		Old("error", LUA:format(1), 365, nil, STACK),
		Old("forbidden", "Questie a tenté d'appeler UseItemByName()", 15),
		Old("error", "[string \"x\"]:1: attempt", 2, nil, "[C]: in function 'RunScript'\n[Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua]:1: in function '?'"),
		{ msg = 12 }, "nonsense", Old("error", "no date", 1, "yesterday"),
	}
	local G = Game({ first = FakeErrorLog(entries) })
	G.Start()
	eq(#G.db.errors, 3, "the three good ones")
	local e = Find(G, ":1: attempt to index")
	eq(e.count, 365) eq(e.addon, "Questie") eq(e.old, true) eq(e.version, nil, "version not known")
	eq(e.time, "2026-12-20 10:00:00") eq(date("%Y-%m-%d %H:%M:%S", e.last), e.time, "last is the same moment")
	e = Find(G, "Questie tried to call")
	eq(e.msg, "Questie tried to call UseItemByName()", "our words") eq(e.func, "UseItemByName()") eq(e.addon, "Questie") eq(e.count, 15)
	eq(Find(G, "string").sort, "typed")
	eq(#entries, 6, "nothing written") eq(entries[1].addon, "Blizzard_ChatFrameBase")
	eq(type(G.db.imported.ErrorLog), "string", "done")
	G.Reload()
	eq(Find(G, ":1: attempt to index").count, 365, "not again")
	eq(#G.db.errors, 3)
	G.Fire("ADDON_ACTION_FORBIDDEN", "Questie", "UseItemByName()")
	e = Find(G, "Questie tried")
	eq(e.count, 1, "seen again: counted from here") eq(e.old, nil) eq(e.version, "9.1") eq(#G.db.errors, 3, "the same entry")
end)

Test("import: what both caught in this session counts once", function()
	local entries = { Old("error", LUA:format(1), 10, nil, STACK), Old("blocked", "Questie a tenté d'appeler A()", 4) }
	local first = FakeErrorLog(entries)
	local G
	G = Game({ first = function(g)
		first(g)
		G.Error(LUA:format(1), STACK)			-- before our files: only !ErrorLog has it
	end })
	local real = loadfile
	function loadfile(path)
		local fn, err = real(path)
		if not (fn and path:find("Capture.lua", 1, true)) then return fn, err end
		return function(...)
			fn(...)
			for i = 1, 2 do G.Error(LUA:format(1), STACK) end	-- both have them
			G.Error(LUA:format(2), STACK)
			G.Fire("ADDON_ACTION_BLOCKED", "Questie", "A()")
		end
	end
	G.Start()
	loadfile = real
	eq(entries[1].count, 13, "!ErrorLog") eq(Find(G, ":1:").count, 13, "10 + 1 + 2")
	eq(Find(G, ":1:").version, "9.1", "seen now: version known")
	eq(Find(G, ":2:").count, 1, "a new one, once") eq(Find(G, "A()").count, 5, "blocked")
	eq(#G.db.errors, 3)
	G.Error(LUA:format(1), STACK)
	eq(Find(G, ":1:").count, 14, "then we go on alone")
end)

Test("import: later, when !ErrorLog comes back; our older counts stay", function()
	local options = {}
	local G = Game(options)
	G.Start()
	G.Error(LUA:format(1), STACK)
	eq(G.db.imported.ErrorLog, nil, "nothing to import: not marked")
	G.Quit()
	options.first = FakeErrorLog({ Old("error", LUA:format(1), 10, nil, STACK) })
	G.Start()
	eq(Find(G, ":1:").count, 11, "added")
	eq(Find(G, ":1:").old, nil, "ours")
	eq(type(G.db.imported.ErrorLog), "string")
end)

Test("import: with an entry of ours from an older session, seen again by both before the saved data", function()
	local entries = { Old("error", LUA:format(1), 10, nil, STACK) }
	local G = Game({ first = FakeErrorLog(entries), saved = { errors = { { kind = "error", msg = LUA:format(1), stack = STACK, addon = "Questie",
		sort = "broken", count = 5, last = 1796119200, time = "2026-12-01 10:00:00", first = "2026-12-01 10:00:00" } } } })
	local real = loadfile
	function loadfile(path)
		local fn, err = real(path)
		if not (fn and path:find("Capture.lua", 1, true)) then return fn, err end
		return function(...) fn(...) for i = 1, 2 do G.Error(LUA:format(1), STACK) end end
	end
	G.Start()
	loadfile = real
	eq(entries[1].count, 12) eq(Find(G, ":1:").count, 17, "5 + 10 + 2")
	eq(Find(G, ":1:").first, "2026-12-01 10:00:00", "first")
end)


----------------------------------------------------------------
-- From the review
----------------------------------------------------------------
Test("an addon after us makes seterrorhandler do nothing", function()
	local G = Game({ addons = { { name = "Zed", onLoad = function()
		seterrorhandler(function() end)
		function seterrorhandler() end
	end } } })
	G.Start()
	for i = 1, 5 do G.Error(LUA:format(1), STACK) end
	eq(Find(G, ":1:").count, 5, "we still have the real one") eq(G.ns.Errors.Blind(), nil)
end)

Test("an addon before us keeps the errors: we say it", function()
	local function Taken(name)
		return function()
			BugGrabber = name and {} or nil
			seterrorhandler(function() end)
			function seterrorhandler() end
		end
	end
	local G = Game({ first = Taken() })
	G.Start()
	for i = 1, 20 do G.Error(LUA:format(1), STACK) G.Fire("PLAYER_ENTERING_WORLD", false, false) end
	eq(#G.ns.Errors.List(), 0) eq(G.ns.Errors.Blind(), true, "blind, unknown addon")
	G.Fire("ADDON_ACTION_BLOCKED", "Questie", "A()")
	eq(#G.ns.Errors.List(), 1, "the blocked actions still come")
	G = Game({ first = Taken("BugGrabber") })		-- an old one, that announces nothing we know
	G.Start()
	eq(G.ns.Errors.Blind(), "BugGrabber", "named")
	BugGrabber = nil
	G = Game({})
	G.Start()
	eq(G.ns.Errors.Blind(), nil, "alone")
end)

Test("BugGrabber before us: it tells us its errors", function()
	local errors, callbacks = {}, {}
	local G = Game({ first = function()
		callbacks = {}
		EventRegistry = { RegisterCallback = function(self, event, fn, owner) callbacks[event] = function(...) fn(owner, ...) end end }
		BugGrabber = { GetErrorByID = function(_, id) return errors[id] end }
		seterrorhandler(function(msg)
			errors[#errors + 1] = { message = msg, stack = debugstack(), counter = 1 }
			if callbacks["BugGrabber.BugGrabbed"] then callbacks["BugGrabber.BugGrabbed"](#errors) end
		end)
		function seterrorhandler() end
	end })
	G.Start()
	eq(G.ns.Errors.Blind(), nil, "not blind")
	for i = 1, 3 do G.Error(LUA:format(1), STACK) end
	G.Error("division by zero", STACK)
	G.Error("[ADDON_ACTION_BLOCKED] AddOn 'Questie' tried to call the protected function 'A()'.", STACK)
	G.Error("LUA_WARNING: something", STACK)
	G.Error(G.Secret("x"), STACK)
	callbacks["BugGrabber.BugGrabbed"](999)
	eq(#G.ns.Errors.List(), 2, "the errors only")
	eq(Find(G, ":1:").count, 3) eq(Find(G, ":1:").stack, STACK, "its stack") eq(Find(G, "zero").addon, "Questie")
	G.Fire("PLAYER_ENTERING_WORLD", false, false)
	G.Error(LUA:format(1), STACK)
	eq(Find(G, ":1:").count, 4, "registered once")
	BugGrabber, EventRegistry = nil, nil
end)

Test("a noisy addon can't erase the others", function()
	local G = Game({})
	G.Start()
	G.Error("Interface/AddOns/Bagnon/a.lua:1: real problem", "")
	G.Wait(1)
	for i = 1, 400 do
		G.Error("Interface/AddOns/Questie/x.lua:12: no unit " .. ("a"):rep(i % 20) .. string.char(65 + i / 20), STACK)
		G.Wait(0.1)
	end
	eq(#G.db.errors, 300)
	eq(Find(G, "real problem") ~= nil, true, "still there")
	eq(Find(G, "no unit " .. "A"), nil, "its own oldest went")
end)

Test("a message without a file is cheap too", function()
	local G = Game({})
	G.Start()
	local stacks, sorts = 0, 0
	local realStack, realSort = debugstack, G.ns.Sort
	debugstack = function(...) stacks = stacks + 1 return realStack(...) end
	G.ns.Sort = function(...) sorts = sorts + 1 return realSort(...) end
	for i = 1, 1000 do G.Error("no file here", STACK) G.Error(G.Secret("x"), STACK) end
	eq(Find(G, "no file here").count, 1000) eq(Find(G, "secret").count, 1000)
	eq(stacks, 202, "one stack in 10") eq(sorts, 202, "sorted as often")
	G.Wait(1)
	G.Error("no file here", "[Interface/AddOns/Bagnon/B.lua]:1: in function 'g'")
	eq(#G.ns.Errors.List(), 3, "a second later, looked at again")
	G.ns.Errors.Clear()
	G.Error("no file here", STACK)
	eq(#G.ns.Errors.List(), 1, "cleared: not counted on the lost entry")
end)

Test("a new version of the addon: the count starts again", function()
	local G = Game({ addons = { { name = "Questie", version = "9.1" } } })
	G.Start()
	for i = 1, 300 do G.Error(LUA:format(1), STACK) end
	local first = Find(G, ":1:").first
	G.Reload()
	G.Error(LUA:format(1), STACK)
	eq(Find(G, ":1:").count, 301, "same version") eq(Find(G, ":1:").first, first)
	G.Quit()
	G.addons[2].version = "9.2"
	G.Start()
	G.Error(LUA:format(1), STACK) G.Error(LUA:format(1), STACK)
	eq(Find(G, ":1:").count, 2, "new version") eq(Find(G, ":1:").version, "9.2") eq(Find(G, ":1:").first ~= first, true, "first")
	-- The same when it breaks before the saved data
	G.Quit()
	G.addons[2].version = "9.3"
	local real = loadfile
	function loadfile(path)
		local fn, err = real(path)
		if not (fn and path:find("Capture.lua", 1, true)) then return fn, err end
		return function(...) fn(...) G.Error(LUA:format(1), STACK) end
	end
	G.Start()
	loadfile = real
	eq(Find(G, ":1:").count, 1, "before the saved data too") eq(Find(G, ":1:").version, "9.3")
end)

Test("the same words from two addons in the same second: both are seen", function()
	local G = Game({})
	G.Start()
	for _ = 1, 15 do
		G.Error("division by zero", "[Interface/AddOns/Questie/A.lua]:1: in function 'f'")
		G.Error("division by zero", "[Interface/AddOns/Bagnon/B.lua]:1: in function 'g'")
		G.Error("division by zero", "[Interface/AddOns/Bagnon/B.lua]:1: in function 'g'")
	end
	local count, addons = 0, {}
	for _, e in ipairs(G.ns.Errors.List()) do count, addons[e.addon] = count + e.count, true end
	eq(addons.Questie, true) eq(addons.Bagnon, true) eq(count, 45, "none is lost")
end)

Test("an addon that always goes in front of us, and calls us: not blind", function()
	local G = Game({})
	G.Start()
	for i = 1, 10 do
		local before = geterrorhandler()
		seterrorhandler(function(msg) return before(msg) end)
		G.Fire("PLAYER_ENTERING_WORLD", false, false)
		eq(G.ns.Errors.Blind(), nil, "loading screen " .. i)
	end
	G.Error(LUA:format(1), STACK)
	eq(Find(G, ":1:").count, 1, "seen, once")
	BugGrabber = {}
	G.Fire("PLAYER_ENTERING_WORLD", false, false)
	eq(G.ns.Errors.Blind(), "BugGrabber", "this one is known to call nobody")
	BugGrabber = nil
end)

Test("an entry imported in this very second comes back: told", function()
	local G = Game({ first = FakeErrorLog({ Old("error", LUA:format(1), 10, nil, STACK) }) })
	G.Start()
	G.db.errors[1].session = date("%Y-%m-%d %H:%M:%S", 1800000000)
	local got = Listen(G)
	G.Error(LUA:format(1), STACK) G.Wait(1) G.Error(LUA:format(1), STACK) G.Wait(2)
	eq(got[1].isNew, true) eq(got[2].isNew, false, "once")
end)
