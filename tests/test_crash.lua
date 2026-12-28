-- A bad end seen by each means, in the real situations.
-- The trust is turned on by a frame older than ours, at each login: an addon would be turned off by a search.
local FLAG, CHECK = "!WhoBrokeIt_Flag", "!WhoBrokeIt_Check"

local function Game(trust, options, noFlag)
	options = options or {}
	options.only = true
	local first = options.first
	options.first = function(G)
		if first then first(G) end
		G.crashes = 0
		local frame = CreateFrame("Frame")
		frame:RegisterEvent("PLAYER_LOGIN")
		frame:SetScript("OnEvent", function()
			for means in pairs({ flag = 1, played = 1 }) do G.ns.Crash.TRUST[means] = trust[means] == true end
			G.ns.On("WBI_CRASH", function() G.crashes = G.crashes + 1 end)
		end)
	end
	options.addons = {
		{ name = "Old", version = "1.0", title = "|cff00ff00Old|r one" },
		{ name = "Off", version = "2", enabled = false },
		{ name = "NoVersion" },
	}
	if not noFlag then			-- shipped off, see their .toc
		table.insert(options.addons, 1, { name = FLAG, title = "flag", onDemand = true, enabled = false })
		table.insert(options.addons, 1, { name = CHECK, title = "check", onDemand = true, enabled = false })
	end
	local G = NewGame(options)
	G.Start()
	return G
end

local function Last(G) return G.ns.Crash.Last() end
local function Me(G) return G.db.chars[G.guid] end
local function Signal(G) local s = Me(G).signals return s[#s] end
local function Find(G, name) for _, a in ipairs(G.addons) do if a.name == name then return a end end end

local BOTH = { { flag = true }, { played = true } }

Test("no signal trusted: recorded, nothing said", function()
	local G = Game({})
	eq(G.ns.Crash.TRUST.flag, false, "flag") eq(G.ns.Crash.TRUST.played, false, "played")
	G.Wait(600) G.Quit() G.Start()
	eq(Signal(G).flag, false, "clean end")
	eq(Signal(G).cvar, "0", "new process")
	G.Wait(3600) G.Kill() G.Start()
	eq(Last(G), nil, "quiet")
	eq(G.crashes, 0, "no event")
	eq(Signal(G).flag, true, "flag recorded")
	eq(G.askedPlayed, nil, "the played time is not asked: it would write in the chat")
	G.Fire("TIME_PLAYED_MSG", G.Secret(5), G.Secret(5))
	eq(Last(G), nil, "a secret total changes nothing")
	for _ = 1, 25 do G.Quit() G.Start() end
	eq(#Me(G).signals, 20, "the last 20")
end)

Test("each means: clean ends are healthy, a kill gives the suspects", function()
	for i, trust in ipairs(BOTH) do
		local what = i == 1 and "flag: " or "played: "
		local G = Game(trust)
		eq(Last(G), nil, what .. "first login")
		G.Wait(1000) G.Reload() eq(Last(G), nil, what .. "reload")
		G.Wait(1000) G.Logout() G.Start() eq(Last(G), nil, what .. "characters")
		G.Wait(1000) G.Quit() G.Start() eq(Last(G), nil, what .. "quit")
		eq(G.crashes, 0, what .. "no event")

		G.Quit()
		Find(G, "Old").version = "1.1"
		G.disk.states.Off = true
		table.insert(G.addons, { name = "Fresh", version = "0.1" })
		G.Start()
		eq(Last(G), nil, what .. "changes, but no crash")
		G.Wait(2500) G.Kill() G.Start()
		local crash = Last(G)
		eq(crash ~= nil, true, what .. "crash")
		eq(G.crashes, 1, what .. "one event")
		eq(#crash.suspects, 3, what .. "suspects")
		local fresh, off, old = unpack(crash.suspects)
		eq(fresh.name .. fresh.change .. fresh.to, "Freshnew0.1", what .. "new")
		eq(off.name .. off.change, "Offenabled", what .. "enabled")
		eq(old.name .. old.change .. old.from .. old.to, "Oldupdated1.01.1", what .. "updated")
		eq(old.title, "Old one", what .. "title without colors")
		eq(type(crash.when), "number", what .. "when")
		if trust.played then eq(crash.lost > 2400 and crash.lost < 2600, true, what .. "seconds lost: " .. tostring(crash.lost))
		else eq(crash.lost, nil, what .. "not known") end

		G.Reload()
		eq(#Last(G).suspects, 3, what .. "still there after a reload")
		eq(G.crashes, 0, what .. "not announced twice")
		G.ns.Crash.Dismiss()
		eq(Last(G), nil, what .. "dismissed")
		G.Reload() eq(Last(G), nil, what .. "for good")

		G.Wait(1000) G.Kill() G.Start()
		eq(#Last(G).suspects, 0, what .. "nothing changed since the last healthy session")
		eq(Last(G).unknown, nil, what .. "and we know it")
		G.Wait(1000) G.Kill() G.Start()
		eq(Last(G) ~= nil, true, what .. "two in a row")
	end
end)

Test("the first session is killed: nothing to compare with, nothing said", function()
	for _, trust in ipairs(BOTH) do
		local G = Game(trust)
		G.Wait(5000) G.Kill() G.Start()
		eq(Last(G), nil, "no mark of a clean end yet")
	end
end)

Test("the flag decides when it can tell; it gives the time lost when /played is known", function()
	local G = Game({ flag = true, played = true })
	G.Wait(100) G.Quit()
	G.played = G.played + 9000				-- played on another computer
	G.Start()
	eq(Signal(G).gap > 8000, true, "the gap is seen")
	eq(Last(G), nil, "but the flag says clean")
	G.Reload()
	G.Wait(1200) G.Kill() G.Start()
	eq(Last(G).lost > 1100 and Last(G).lost < 1300, true, "time lost")
	eq(#Last(G).suspects, 0, "no suspect")

	local G = Game({ flag = true, played = true }, nil, true)
	G.Quit() G.Start()
	G.Wait(1200) G.Kill() G.Start()
	eq(Last(G) ~= nil, true, "no flag addon: the played time decides")
	local G = Game({ played = true })
	G.Quit() G.Start() G.Wait(100) G.Kill() G.Start()
	eq(Last(G), nil, "a small gap says nothing")
	eq(Signal(G).gap > 90, true, "but is recorded")
end)

Test("states written only at a clean end: the flag is silent, never wrong", function()
	local G = Game({ flag = true }, { saveNow = false })
	G.Quit() G.Start()
	G.Wait(1000) G.Kill() G.Start()
	eq(Last(G), nil, "not seen")
end)

Test("the same process or not", function()
	local G = Game({})
	G.Logout() G.Start()
	eq(Signal(G).cvar, "2", "same process, clean end")
	local n = #Me(G).signals
	G.Reload()
	eq(#Me(G).signals, n, "a reload is not a login")
end)

Test("a kill during a search is not announced, and a test is not a healthy list", function()
	for _, trust in ipairs(BOTH) do
		local G = Game(trust)
		G.Quit() G.Start()
		local before = Me(G).healthyAt
		G.Wait(100)
		G.ns.Finder.Start() G.Settle()
		G.ns.Finder.Answer(true) G.Settle()
		eq(G.On().Old, nil, "everything off")
		G.Wait(2000) G.Kill() G.Start()
		eq(Last(G), nil, "quiet")
		eq(G.crashes, 0, "no event")
		eq(Signal(G).search, true, "recorded with the search")
		G.Quit() G.Start()
		eq(Me(G).healthy.Old.on, true, "the healthy list is the player's")
		G.ns.Finder.Restore() G.Settle()
		eq(G.On().Old, true, "all back")
		G.Reload() G.Reload()
		G.Wait(2000) G.Kill() G.Start()
		eq(Last(G) ~= nil, true, "after the search, a kill counts again")
		eq(#Last(G).suspects, 0, "and the search made no suspect")
	end
end)

Test("each character has its own", function()
	local G = Game({ played = true })
	G.Quit() G.Start() G.Wait(1000) G.Kill()
	G.guid = "Player-1-OTHER"
	G.Start()
	eq(Last(G), nil, "first login of the other one")
	G.Quit()
	G.guid = "Player-1-TESTER"
	G.Start()
	eq(Last(G) ~= nil, true, "the crash is seen when the first one comes back")
end)

Test("a game without these functions causes no error", function()
	local G = Game({ flag = true, played = true }, { first = function() C_CVar, RequestTimePlayed, GetSessionTime = nil, nil, nil end })
	G.Quit() G.Start()
	eq(G.ns.Crash.TRUST.flag, true, "loaded")
end)

----------------------------------------------------------------
-- The addon as it is shipped, with what the probe measured in game on 2026-12-26
----------------------------------------------------------------
local function Shipped(options)
	options = options or {}
	options.addons = {
		{ name = CHECK, onDemand = true, enabled = false }, { name = FLAG, onDemand = true, enabled = false },
		{ name = "Old", version = "1.0" }, { name = "Off", version = "2", enabled = false },
	}
	local G = NewGame(options)
	G.Start()
	return G
end

Test("in game: the five ways to leave", function()
	local G = Shipped()
	local function Next(what, bad)
		eq(Last(G) ~= nil, bad, what)
		if not bad then eq(Signal(G).flag, false, what .. ": flag") end
		if bad then G.ns.Crash.Dismiss() end
	end
	G.Wait(27) G.Reload() eq(Last(G), nil, "/reload")
	G.Wait(27) G.Logout() G.Start() Next("the characters", false)
	G.Wait(11) G.Quit(28) G.Start() Next("Exit Game", false)
	G.Wait(6) G.Quit(28) G.Start() Next("Alt+F4", false)
	G.Reload()
	G.Wait(210) G.Kill() G.Start() Next("ended in the Task Manager", true)
	eq(G.askedPlayed, nil, "nothing written in the chat")
	G.Reload() eq(Last(G), nil, "said once")
	eq(G.disk.states[FLAG], true, "on during the session, on the disk")
	G.Quit()
	eq(G.disk.states[FLAG], false, "off after") eq(G.disk.states[CHECK], false, "the control never moves")
	eq(next(G.otherStates), nil, "only this character")
end)

Test("in game: a clean end outside an inn is not a bad one for the played time either", function()
	local G = Game({ played = true })
	G.Wait(100) G.Quit(28.4) G.Start()
	eq(Last(G), nil, "28 seconds")
	G.Wait(100) G.Quit(120) G.Start()
	eq(Last(G), nil, "even two minutes, in combat")
end)

Test("Enable all, or the flag ticked by hand: no false alarm", function()
	local G = Shipped()
	G.Reload()
	G.Quit()
	G.disk.states[FLAG], G.disk.states[CHECK] = true, true		-- at the character screen
	G.Start()
	eq(Last(G), nil, "Enable all, new process")
	eq(Signal(G).flag, nil, "can't tell")
	G.Wait(500) G.Kill() G.Start()
	eq(Last(G) ~= nil, true, "and the next bad end is seen")
	G.ns.Crash.Dismiss()
	G.Logout()
	G.disk.states[FLAG] = true
	G.Start()
	eq(Last(G), nil, "ticked by hand, the game stayed open")
	G.Quit()
	G.disk.states[FLAG], G.disk.states[CHECK] = false, false	-- Disable all, then ours again
	G.Start()
	eq(Last(G), nil, "Disable all")
end)

Test("our addon off for a while, or an empty addon missing: silent", function()
	local G = Shipped()
	G.Reload() G.Quit()
	G.disk.states["!WhoBrokeIt"] = false
	G.Start() G.Wait(3000) G.Kill()
	G.disk.states["!WhoBrokeIt"] = true
	G.Start()
	eq(Last(G), nil, "a kill without us")
	for i, a in ipairs(G.addons) do if a.name == CHECK then table.remove(G.addons, i) break end end
	G.Reload() G.Wait(3000) G.Kill() G.Start()
	eq(Last(G), nil, "no control: we can't be sure")
end)

Test("the two empty addons are never shown, searched or suspected", function()
	local G = Shipped()
	G.Reload()
	G.Wait(100) G.Kill() G.Start()
	eq(#Last(G).suspects, 0, "suspects")
	for _, name in ipairs({ FLAG, CHECK }) do
		eq(G.ns.Addons.Get(name), nil, name)
		eq(Me(G).healthy[name], nil, name)
	end
	for _, one in ipairs((G.ns.Finder.Installed())) do eq(one.name:find("_"), nil, "searched") end
	eq(G.ns.Report():find("_Flag", 1, true), nil, "report")
	G.ns.Crash.Dismiss()
	G.ns.Finder.Start() G.Settle()
	G.ns.Finder.Answer(true) G.Settle()
	G.ns.Finder.Restore() G.Settle()
	G.Quit() G.Start()
	eq(Last(G), nil, "a search leaves no false alarm") eq(G.On().Old, true, "restored")
end)

Test("the character can't be read at the login: asked again", function()
	local G = Shipped()
	G.Reload() G.Wait(100) G.Kill()
	local guid = G.guid
	G.guid = nil
	G.Start()
	eq(Last(G), nil, "not known yet")
	G.guid = guid
	G.Wait(30)
	eq(Last(G) ~= nil, true, "seen a little later")
	eq(Signal(G).flag, true, "and recorded")
	G.ns.Crash.Dismiss()
	G.Quit() G.Start()
	eq(Last(G), nil, "closed as usual")
end)

Test("the .toc of the two empty addons", function()
	for _, name in ipairs({ FLAG, CHECK }) do
		local file = assert(io.open(ROOT .. "/" .. name .. "/" .. name .. ".toc"))
		local text = file:read("*a")
		file:close()
		eq(text:find("## DefaultState: disabled", 1, true) ~= nil, true, name .. " is off when installed")
		eq(text:find("## LoadOnDemand: 1", 1, true) ~= nil, true, name .. " never loads")
		eq(text:find("## Interface: 16001", 1, true) ~= nil, true, name)
	end
end)

Test("Enable all, then the played time comes: we don't take our own mark for a bad end", function()
	local G = Shipped()
	G.Reload() G.Quit()
	G.disk.states[FLAG], G.disk.states[CHECK] = true, true
	G.Start()
	G.Fire("TIME_PLAYED_MSG", 5000, 10)				-- /played, or an addon that asks for it
	eq(Last(G), nil, "nothing said") eq(Signal(G).flag, nil, "still can't tell")
	-- The same without anything to read at the login
	G = Shipped()
	G.Fire("TIME_PLAYED_MSG", 5000, 10)
	eq(Last(G), nil, "first launch")
end)

Test("a bad end, then another character first: said when this one comes back", function()
	local G = Shipped()
	G.Reload() G.Wait(100) G.Kill()
	local a, mine, b = G.disk.states, G.guid, {}
	for name, on in pairs(a) do b[name] = on end
	b[FLAG] = false
	G.guid, G.disk.states = "Player-1-OTHER", b
	G.Start()
	eq(Last(G), nil, "not the other's")
	G.Logout()
	b = G.disk.states
	G.guid, G.disk.states = mine, a
	G.Start()
	eq(Last(G) ~= nil, true, "said")
	-- and it goes away by itself after a session that went well, not after a reload
	G.Reload()
	eq(Last(G) ~= nil, true, "still there after a reload")
	G.Quit() G.Start()
	eq(Last(G), nil, "old news")
end)

-- The game writes the search at the reload that ends it: after a kill the disk still says "back", but the addons were back.
Test("a kill in the session just after a search counts, and that session can be healthy", function()
	local function Search(G, stop)
		G.Quit() G.Start() G.Wait(100)
		G.ns.Finder.Start() G.Settle()
		if stop then G.ns.Finder.Answer(true) G.Settle() G.ns.Finder.Restore() G.Settle() return end
		for _ = 1, 20 do
			if G.ns.Finder.State().phase == "done" then return end
			G.ns.Finder.Answer(G.On().Old == true) G.Settle()
		end
		error("no end")
	end
	for _, stop in ipairs({ true, false }) do
		local what = stop and "stopped: " or "result: "
		local G = Game({ flag = true })
		Search(G, stop)
		eq(G.On().Old, true, what .. "all back")
		G.Wait(2000) G.Kill() G.Start()
		eq(Signal(G).flag, true, what .. "flag")
		eq(Last(G) ~= nil, true, what .. "said")
		eq(#Last(G).suspects, 0, what .. "no suspect")
		eq(Signal(G).search, nil, what .. "not a test")

		G = Game({ flag = true })
		Search(G, stop)
		local before = Me(G).healthyAt
		G.Wait(2000) G.Quit()
		eq(Me(G).healthyAt ~= before, true, what .. "a clean end is healthy")
		eq(Me(G).healthy.Old.on, true, what .. "with the player's addons") eq(Me(G).healthy.Off.on, false, what .. "Off")
		G.Start()
		eq(Last(G), nil, what .. "no false alarm")
	end
end)

Test("addons not back after the search: that list is not healthy", function()
	local G = Game({ flag = true })
	G.Quit() G.Start() G.Wait(100)
	G.ns.Finder.Start() G.Settle()
	G.ns.Finder.Answer(true) G.Settle()
	G.ns.Finder.Restore() G.Kill()
	G.Start()
	eq(Last(G), nil, "killed in a test: quiet")
	G.ns.Finder.Restore() G.Settle()
	G.db.finder[G.guid] = { mode = "back", copy = { Old = true, Off = false, NoVersion = true } }
	G.Quit()
	local before = Me(G).healthyAt
	G.disk.states.Old = false
	G.Start() G.Wait(100) G.Quit()
	eq(Me(G).healthyAt, before, "Old is off, not by the player's choice")
end)
