-- Addons.lua, Verdict.lua and Report.lua

local function Error(G, addon, line, stack)
	G.Error("Interface/AddOns/" .. addon .. "/Core.lua:" .. (line or 1) .. ": attempt to call a nil value",
		stack or "[Interface/AddOns/" .. addon .. "/Core.lua]:" .. (line or 1) .. ": in main chunk")
end

local function Game(addons, options)
	options = options or {}
	options.only, options.addons = true, addons
	local G = NewGame(options)
	G.Start()
	return G
end

local function Is(G, name, state, text, advice)
	local v = G.ns.Verdict(name)
	eq(v.state, state, name)
	for _, want in ipairs({ { v.text, text, "text" }, { v.advice, advice, "advice" } }) do
		if want[2] then eq(want[1]:find(want[2], 1, true) ~= nil, true, name .. ", " .. want[3] .. " \"" .. want[1] .. "\" has \"" .. want[2] .. "\"") end
	end
	eq(v.text:find("%%[sd]"), nil, "nothing left to fill in")
	eq(#v.advice > 0, true, "there is always an advice")
	return v
end


Test("the list of addons", function()
	local reads = 0
	local G = Game({
		{ name = "Questie", title = "|cFFFFFFFFQuestie|r |TInterface\\X:16|t |cffff0000v9|r", version = "9.1", needs = { "Lib", "Other" } },
		{ name = "Lib", interface = 11508, version = "" },
		{ name = "Off", enabled = false }, { name = "Later", onDemand = true },
	})
	local list = G.ns.Addons.List()
	eq(#list, 5, "with ours") eq(list[1].name, "!WhoBrokeIt", "the game's order")
	local q = G.ns.Addons.Get("Questie")
	eq(q.plain, "Questie v9", "plain") eq(q.version, "9.1") eq(q.enabled, true) eq(q.loaded, false) eq(q.reason, "DEP_INTERFACE_VERSION")
	eq(table.concat(q.needs, ","), "Lib,Other", "needs") eq(q.outOfDate, nil)
	eq(G.ns.Addons.Get("Lib").outOfDate, true) eq(G.ns.Addons.Get("Lib").version, nil, "an empty version is none")
	eq(G.ns.Addons.Get("Off").enabled, false) eq(G.ns.Addons.Get("Later").onDemand, true)
	eq(G.ns.Addons.Get("questie"), q, "any case") eq(G.ns.Addons.Get("None"), nil) eq(G.ns.Addons.Get(nil), nil) eq(G.ns.Addons.Get("?"), nil)
	-- Kept
	local real = C_AddOns.GetAddOnInfo
	C_AddOns.GetAddOnInfo = function(...) reads = reads + 1 return real(...) end
	G.ns.Addons.List() G.ns.Addons.Get("Lib")
	eq(reads, 0, "read once")
	G.Fire("ADDON_LOADED", "Later")
	G.ns.Addons.List() G.ns.Addons.List()
	eq(reads, 5, "read again after a load")
end)

Test("the states are the ones of this character", function()
	local G = Game({ { name = "Questie" } })
	local asked
	C_AddOns.GetAddOnEnableState = function(_, who) asked = who return who == G.guid and 2 or 0 end
	G.Fire("ADDON_LOADED", "x")
	eq(G.ns.Addons.Get("Questie").enabled, true) eq(asked, G.guid, "by GUID")
	-- Before the character is known, nothing is kept
	G.Fire("ADDON_LOADED", "x")
	UnitGUID = function() end
	eq(G.ns.Addons.Get("Questie").enabled, false)
	UnitGUID = function() return G.guid end
	eq(G.ns.Addons.Get("Questie").enabled, true, "asked again")
end)

Test("the time of an addon", function()
	local slow = { SessionAverageTime = 1.5, RecentAverageTime = 2, PeakTime = 300, CountTimeOver50Ms = 40 }
	local G = Game({ { name = "Slow", time = slow }, { name = "Later", onDemand = true, time = slow } })
	local t = G.ns.Addons.Time("Slow")
	eq(t.average, 1.5) eq(t.recent, 2) eq(t.peak, 300) eq(t.slow, 0, "the loading doesn't count")
	Is(G, "Slow", "fine")
	G.Wait(60)
	slow.CountTimeOver50Ms = 44
	eq(G.ns.Addons.Time("Slow").slow, 4, "a few frames in the first seconds are not hundreds per minute")
	Is(G, "Slow", "fine")
	G.Wait(120 - 6)
	slow.CountTimeOver50Ms = 40 + 24
	eq(math.floor(G.ns.Addons.Time("Slow").slow + 0.5), 12, "per minute")
	Is(G, "Slow", "fine")				-- two minutes: too early to say it
	G.Reload()
	eq(G.db.times, nil, "nor to keep it")
	slow.CountTimeOver50Ms = 40
	G.Wait(60 + 6 * 60)
	slow.CountTimeOver50Ms = 40 + 72
	Is(G, "Slow", "heavy", "It may slow the game down: about 12 slow frames per minute")
	G.Reload()
	eq(#G.db.times, 2, "kept, with ours, to choose the limit later") eq(G.db.times[1].name, "Slow") eq(G.db.times[1].minutes, 6)
	eq(math.floor(G.db.times[1].slow + 0.5), 12)
	G = Game({ { name = "Slow", time = slow } }, { noProfiler = true })
	eq(G.ns.Addons.Time("Slow"), nil, "not measured")
	Is(G, "Slow", "fine")
	C_AddOnProfiler = nil
	eq(G.ns.Addons.Time("Slow"), nil, "not even there")
end)

Test("broken", function()
	local G = Game({ { name = "Questie", version = "9.1" }, { name = "Old", interface = 11508 }, { name = "Lib", version = "1" }, { name = "Fine" } })
	Error(G, "Questie")
	local v = Is(G, "Questie", "broken", "It made an error, seen once, the last time on 2027-01-15.", "Look for an update")
	eq(#v.errors, 1) eq(v.count, 1) eq(v.title, "Questie")
	Error(G, "Questie") Error(G, "Questie", 2)
	G.Fire("ADDON_ACTION_BLOCKED", "Questie", "A()")
	v = Is(G, "Questie", "broken", "It made 3 errors, seen 4 times in all")
	eq(#v.errors, 3, "the blocked action is in the list") eq(v.count, 4)
	-- The nearest code only: not affirmed
	G.Error("division by zero", "[Interface/AddOns/Fine/A.lua]:1: in main chunk")
	Is(G, "Fine", "suspect", "Probably the cause of an error", "Not certain")
	G.Error("division by zero again", "[Interface/AddOns/Fine/A.lua]:1: in main chunk")
	Is(G, "Fine", "suspect", "Probably the cause of 2 errors")
	G.Fire("ADDON_ACTION_BLOCKED", "Fine", "A()")
	Is(G, "Fine", "blocked", ", once,")				-- the only thing that is sure
	Error(G, "Fine")
	Is(G, "Fine", "broken")
	G.Error("Interface/AddOns/Lib/Core.lua:3: Cannot find a library instance of \"AceDB-3.0\".", "[Interface/AddOns/Lib/Core.lua]:3: in main chunk")
	Is(G, "Lib", "broken", nil, "the library AceDB-3.0")
end)

Test("made for an older game", function()
	local G = Game({ { name = "Old" } })
	C_AddOns.GetAddOnInterfaceVersion = function() return 11508 end		-- "load out of date addons" is ticked: it is loaded
	G.Fire("ADDON_LOADED", "x")
	Is(G, "Old", "fine")
	Error(G, "Old")
	Is(G, "Old", "broken", nil, "older version of the game")
end)

Test("blocked", function()
	local G = Game({ { name = "Questie" } })
	for i = 1, 3 do G.Fire("ADDON_ACTION_BLOCKED", "Questie", "A()") end
	local v = Is(G, "Questie", "blocked", "3 times", "Often harmless")
	eq(v.count, 3)
	-- An error on something protected stops the addon's code: not harmless
	G.Error("Interface/AddOns/Questie/A.lua:1: attempt to compare a secret number value (execution tainted by 'Questie')", "")
	v = Is(G, "Questie", "blocked", "4 times", "Look for an update")
	eq(v.advice:find("harmless"), nil)
	-- Refused near an addon, but the game doesn't name it
	G.ns.Errors.Clear()
	G.Error("Action[SetPoint] failed because[no]: attempted from: X:SetPoint.", "[Interface/AddOns/Questie/A.lua]:1: in main chunk")
	Is(G, "Questie", "suspect")
end)

Test("another addon keeps the errors: never \"nothing seen\"", function()
	for _, case in ipairs({ { "BugGrabber", "BugGrabber keeps the errors", "Turn off BugGrabber" }, { nil, "another addon keeps the errors", "Look for an addon" } }) do
		local G = Game({ { name = "Questie" }, { name = "Lazy", onDemand = true }, { name = "Off", enabled = false } }, { first = function()
			BugGrabber = case[1] and {} or nil
			seterrorhandler(function() end)
			function seterrorhandler() end
		end })
		for _, name in ipairs({ "Questie", "Lazy" }) do
			local v = Is(G, name, "fine", case[2], case[3])
			eq(v.text:find("Nothing"), nil)
		end
		Is(G, "Off", "off", "Turned off")
		eq(G.ns.Report():find("keeps the Lua errors for itself", 1, true) ~= nil, true, "in the report too")
	end
	BugGrabber = nil
end)

Test("only the last 7 days, and the installed version", function()
	local now = 1800001000
	local function Entry(line, days, version)
		return { kind = "error", msg = "Interface/AddOns/Questie/A.lua:" .. line .. ": x", addon = "Questie", sort = "broken", sure = true, count = 1,
			last = now - days * 86400, time = "2027-01-01 10:00:00", version = version }
	end
	local function With(...) return Game({ { name = "Questie", version = "9.1" } }, { saved = { errors = { ... }, since = "2026-01-01 00:00:00" } }) end
	Is(With(Entry(1, 8, "9.1")), "Questie", "fine", "in the last 7 days")
	Is(With(Entry(1, 6, "9.1")), "Questie", "broken")
	Is(With(Entry(1, 1, "9.0")), "Questie", "fine", "before its update")
	Is(With(Entry(1, 1, nil)), "Questie", "broken")
	eq(#With(Entry(1, 1, "9.0"), Entry(2, 1, "9.1"), Entry(3, 9, "9.1")).ns.Verdict("Questie").errors, 1, "only one counts")
	-- Seen again with the new version: it counts again
	local G = With(Entry(1, 1, "9.0"))
	G.Error("Interface/AddOns/Questie/A.lua:1: x", "")
	Is(G, "Questie", "broken")
	-- An addon that gives no version
	G = Game({ { name = "Questie" } }, { saved = { errors = { Entry(1, 1, nil) } } })
	Is(G, "Questie", "broken")
end)

Test("does not load", function()
	local G = Game({
		{ name = "NoDep", needs = { "Gone" } }, { name = "OffDep", needs = { "Off" } }, { name = "Off", title = "|cff00ff00The Off|r", enabled = false },
		{ name = "Deep", needs = { "OffDep" } }, { name = "Old", interface = 11508 }, { name = "OldDep", needs = { "Old" } },
		{ name = "Bad", reason = "CORRUPT" }, { name = "Banned", reason = "BANNED" }, { name = "Odd", reason = "NEW_REASON" },
		{ name = "Lazy", onDemand = true }, { name = "LazyNoDep", onDemand = true, needs = { "Gone" } }, { name = "UsesLazy", needs = { "Lazy" } },
		{ name = "Loop1", needs = { "Loop2" }, reason = "DEP_CORRUPT" }, { name = "Loop2", needs = { "Loop1" }, reason = "DEP_CORRUPT" },
	})
	Is(G, "NoDep", "noload", "it needs Gone, which is not installed", "Install Gone")
	Is(G, "OffDep", "noload", "it needs The Off, which is turned off", "Turn on The Off")
	Is(G, "Deep", "noload", "it needs The Off, which is turned off")
	Is(G, "Old", "noload", "older version of the game", "Load out of date AddOns")
	Is(G, "OldDep", "noload", "it needs Old, which is made for an older version")
	Is(G, "Bad", "noload", "missing or damaged") Is(G, "Banned", "noload", "refuses it") Is(G, "Odd", "noload", "NEW_REASON")
	Is(G, "Lazy", "fine", "only when it is needed") Is(G, "LazyNoDep", "noload", "Gone")
	Is(G, "Loop1", "noload", "an addon it needs doesn't load")
	Is(G, "Off", "off", "Turned off")
	Is(G, "UsesLazy", "fine")
end)

Test("off, or on from the next reload", function()
	local G = Game({ { name = "Questie" }, { name = "Off", enabled = false } })
	Error(G, "Off")			-- it has errors, but it is off: it can't be what bothers now
	eq(#Is(G, "Off", "off").errors, 1, "its errors can still be read")
	C_AddOns.EnableAddOn("Off", G.guid) C_AddOns.DisableAddOn("Questie", G.guid)
	G.Fire("ADDON_LOADED", "x")
	Is(G, "Off", "off", "after a reload", "/reload")
	Error(G, "Questie")
	Is(G, "Questie", "broken")		-- still running
	eq(G.ns.Verdict("None"), nil, "not installed")
end)

Test("fine says since when", function()
	local G = Game({ { name = "Questie" } })
	Is(G, "Questie", "fine", "Nothing wrong seen since 2027-01-15.", "Nothing to do")
	G.Wait(8 * 86400)
	Is(G, "Questie", "fine", "in the last 7 days")
	G.ns.Errors.Clear()
	Is(G, "Questie", "fine", "since 2027-01-23.")
end)

Test("all of them, the numbers, and the errors of nobody", function()
	local G = Game({
		{ name = "Zfine", title = "alpha" }, { name = "Afine", title = "|cffffffffBeta|r" }, { name = "Off", enabled = false }, { name = "Heavy", time = { SessionAverageTime = 1 } },
		{ name = "Broken2", title = "B2" }, { name = "Broken1", title = "|cff000000b1|r" }, { name = "Blocked" }, { name = "Maybe" }, { name = "NoLoad", needs = { "Gone" } },
	})
	G.addons[5].time.CountTimeOver50Ms = 0
	G.Wait(60 + 5 * 60)
	G.addons[5].time.CountTimeOver50Ms = 100
	Error(G, "Broken1") Error(G, "Broken2") Error(G, "Gone")
	G.Wait(1)
	G.Fire("ADDON_ACTION_BLOCKED", "Blocked", "A()")
	G.Error("[string \"x\"]:1: oops", "[C]: in function 'RunScript'")
	G.Error("no file", "[Interface/AddOns/Maybe/A.lua]:1: in main chunk")
	G.Wait(1)
	G.Error("Interface/AddOns/Blizzard_X/A.lua:1: oops", "[Interface/AddOns/Blizzard_X/A.lua]:1: in main chunk")
	local names = {}
	for i, v in ipairs(G.ns.Verdicts()) do names[i] = v.name end
	eq(table.concat(names, " "), "Broken1 Broken2 Blocked Maybe NoLoad Heavy Zfine Afine !WhoBrokeIt Off", "the worst first, then by title")
	local s = G.ns.Summary()
	eq(("%d %d %d %d %d %d %d"):format(s.broken, s.blocked, s.suspect, s.noload, s.heavy, s.fine, s.off), "2 1 1 1 1 3 1", "numbers")
	local others = {}
	for i, e in ipairs(G.ns.OtherErrors()) do others[i] = e.sort .. " " .. e.addon end
	eq(table.concat(others, ", "), "blizzard Blizzard_X, typed -, broken Gone", "the errors of nobody")
end)

Test("our own errors are named like the others", function()
	local G = Game({ { name = "Questie" } })
	Error(G, "!WhoBrokeIt")
	Is(G, "!WhoBrokeIt", "broken", "It made an error")
end)

Test("in French", function()
	local G = Game({ { name = "Questie" }, { name = "NoDep", needs = { "Gone" } } }, { locale = "frFR" })
	Error(G, "Questie")
	Is(G, "Questie", "broken", "Il a fait une erreur, vue une fois, la dernière fois le 2027-01-15.", "Cherche une mise à jour")
	Is(G, "NoDep", "noload", "il a besoin de Gone")
	eq(G.ns.Report("Questie"):find("State: has errors", 1, true) ~= nil, true, "the report stays in English")
end)


----------------------------------------------------------------
-- The report
----------------------------------------------------------------
local function Has(text, wanted, isThere)
	eq(text:find(wanted, 1, true) ~= nil, isThere, "the report has \"" .. wanted .. "\": " .. text)
end

Test("the report of an addon", function()
	local G = Game({ { name = "Questie", title = "|cffffffffQuestie|r Forever", version = "9.1" }, { name = "Bagnon", version = "10" }, { name = "Off", enabled = false } },
		{ locale = "frFR" })
	GetRealmName = function() return "Some-Realm" end
	Error(G, "Questie") Error(G, "Questie")
	G.Error("Interface/AddOns/Questie/B.lua:2: bad |cffff0000color|r for Tester Secretname of Some-Realm, Player-1-TESTER, Player-1305-0A2B3C4D",
		("[Interface/AddOns/Questie/B.lua]:2: in function 'Tester'\n"):rep(60))
	Error(G, "Bagnon", 77)
	local r = G.ns.Report("Questie")
	Has(r, "Addon: Questie Forever (folder Questie), version 9.1", true)
	Has(r, "Game: 1.60.1, build 70000, interface 16001, frFR", true)
	Has(r, "State: has errors", true)
	Has(r, "[Lua error] seen 2 time(s), last on 2027-01-15", true)
	Has(r, "Interface/AddOns/Questie/Core.lua:1: attempt to call a nil value", true)
	Has(r, "[Interface/AddOns/Questie/Core.lua]:1: in main chunk", true)
	Has(r, "Other addons loaded (2): !WhoBrokeIt 0.1.3, Bagnon 10", true)
	Has(r, "||cffff0000color||r", true)
	Has(r, ":77:", false)
	Has(r, "Secretname", false) Has(r, "Some-Realm", false) Has(r, "TESTER", false) Has(r, "0A2B3C4D", false)
	Has(r, "bad ||cffff0000color||r for <character> of <realm>, <player>, <player>", true)
	eq(select(2, r:gsub("B.lua%]:2", "")), 25, "long stacks are cut")
	eq(r:gsub("||", ""):find("|", 1, true), nil, "no | alone")
end)

Test("a character whose name is a word of the code", function()
	local G = Game({ { name = "Questie" } })
	UnitName = function() return "Core" end
	G.Error("Interface/AddOns/Questie/CoreFrames.lua:2: HardCore hello Core!", "")
	Has(G.ns.Report("Questie"), "CoreFrames.lua:2: HardCore hello <character>!", true)
	UnitName = function() return "Élan%" end
	G.Error("Interface/AddOns/Questie/A.lua:2: hello ÉlAN%! hello Élan%!", "")
	Has(G.ns.Report("Questie"), "hello <character>!", true)
	UnitName = function() return G.Secret("x") end
	GetRealmName = function() error("not now") end
	Has(G.ns.Report("Questie"), "hello", true)
end)

Test("the report of everything, of an addon that is gone, of nothing", function()
	local G = Game({ { name = "Questie", version = "9.1" }, { name = "NoDep", needs = { "Gone" } } })
	Has(G.ns.Report(), "No error of an installed addon now.", true)
	Has(G.ns.Report("Questie"), "No error recorded.", true)
	for i = 1, 30 do Error(G, "Questie", i) end
	Error(G, "Removed")
	local r = G.ns.Report()
	Has(r, "Addons: 1 broken, 0 blocked, 0 suspect, 1 not loading, 0 slow, 1 fine, 0 off", true)
	Has(r, "- Questie 9.1: has errors", true) Has(r, "- NoDep: enabled but does not load (DEP_MISSING)", true)
	Has(r, "... and 15 more", true)
	Has(r, "Addons loaded (2)", true)
	r = G.ns.Report("Removed")
	Has(r, "Addon: Removed, not installed now", true) Has(r, "AddOns/Removed/Core.lua:1", true)
	Has(G.ns.Report("NoDep"), "State: enabled but does not load (DEP_MISSING)", true)
end)

Test("the names of the player and of others, whatever their shape", function()
	local G = Game({ { name = "Questie" }, { name = "Auto-Seller", version = "2" } })
	GetRealmName = function() return "Kel'Thuzad" end
	local function Line(text)
		G.ns.Errors.Clear()
		G.Error("Interface/AddOns/Questie/a.lua:1: " .. text, "[Interface/AddOns/Questie/Pretty-Wide.lua]:1: in main chunk")
		return G.ns.Report("Questie"):match("a%.lua:1: ([^\n]*)")
	end
	eq(Line("profile Altname - Kel'Thuzad"), "profile <character> - <realm>")
	eq(Line("from Altname-Kel'Thuzad!"), "from <character>-<realm>!")
	eq(Line("TESTER SECRETNAME, tester secretname"), "<character>, <character>")
	eq(Line("BNet Foo#1234, Zoé#12345."), "BNet <battletag>, <battletag>.")
	eq(Line("whisper from Otherguy-Silvermoon"), "whisper from <player>")
	eq(Line("\"Élodie-Ysondre\" (Bob-Kel'Zed)"), "\"<player>\" (<player>)")
	for _, text in ipairs({ "Cannot find a library instance of \"LibOpenRaid-1.0\"", "Auto-Seller is missing", "in Auto-Load.lua", "AceDB-3.0, DBM-Core, Prat-3.0",
		"bad argument #1 to 'x'", "Interface/AddOns/Mini-Map/Core.lua", "Foo#12 0x1234 item:1234", "v1.2-Beta-Final", "read-only x-Axis" }) do
		eq(Line(text), text, "left alone")
	end
	Has(G.ns.Report("Questie"), "Pretty-Wide.lua", true)
	Has(G.ns.Report("Questie"), "Auto-Seller 2", true)
	UnitName = function() return "Questie" end
	Has(G.ns.Report("Questie"), "Interface/AddOns/Questie/a.lua:1:", true)
end)

Test("ns.Plain", function()
	local G = Game({})
	for text, wanted in pairs({ ["|cffFF0000Red|r"] = "Red", ["|CFFFF0000Red|R x"] = "Red x", ["|cnRED_FONT_COLOR:Red|r"] = "Red", ["|TInterface\\X:16:16|t Icon"] = "Icon",
		["|A:atlas:16:16|a  Two  words "] = "Two words", ["|Hitem:1|h[Link]|h"] = "[Link]", ["Plain: |cffaabbccA|r: b"] = "Plain: A: b", [""] = "",
		["|cffFF6FA3Who Broke It?|r |cffCAA76Aby Blaeste|r"] = "Who Broke It? by Blaeste", ["Questie|cFF00FF00 v12.22.1|r"] = "Questie v12.22.1", ["|cffff0000Never closed"] = "Never closed",
		["|TInterface\\X:16"] = "", ["A |cff12"] = "A", ["A |Hitem:1"] = "A", ["A||B|nC|"] = "A/B C", ["|cffffe00a<|r|cffff7d0aDBM Core|r|cffffe00a>|r |cff69ccf0Noyau|r"] = "<DBM Core> Noyau" }) do
		eq(G.ns.Plain(text), wanted, text)
	end
end)

Test("the name of the player next to a slash, a line or a dot", function()
	local G = Game({ { name = "Questie" } })
	UnitName = function() return "Blorb" end
	GetRealmName = function() return "Some Realm" end
	GetNormalizedRealmName = function() return "SomeRealm" end
	local function Line(text)
		G.ns.Errors.Clear()
		G.Error("Interface/AddOns/Questie/a.lua:1: " .. text, "")
		return G.ns.Report("Questie"):match("a%.lua:1: ([^\n]*)")
	end
	for text, wanted in pairs({
		["key SomeRealm-Blorb"] = "key <realm>-<character>", ["key SomeRealm/Blorb"] = "key <realm>/<character>", ["key SomeRealm_Blorb"] = "key <realm>_<character>",
		["key Some Realm - Blorb"] = "key <realm> - <character>", ["key Blorb_SomeRealm"] = "key <character>_<realm>", ["key SomeRealm/Blorb.lua"] = "key <realm>/<character>.lua",
		["unit Blorb/pet"] = "unit <character>/pet", ["field Blorb.level"] = "field <character>.level", ["field db_Blorb"] = "field db_<character>",
		["in WTF/Account/123#1/Some Realm/Blorb/SavedVariables/Questie.lua"] = "in WTF/Account/<private>/SavedVariables/Questie.lua",
		["in WTF\\Account\\123#1\\SavedVariables\\Questie.lua"] = "in WTF\\Account\\<private>\\SavedVariables\\Questie.lua",
		["in Interface/AddOns/Blorb/x.lua and Blorb/y.xml"] = "in Interface/AddOns/Blorb/x.lua and Blorb/y.xml",
	}) do
		eq(Line(text), wanted, text)
	end
end)

Test("only what is certain is affirmed", function()
	local G = Game({ { name = "Questie" } })
	Error(G, "Questie")
	G.Error("division by zero", "[Interface/AddOns/Questie/A.lua]:1: in main chunk")
	G.Error("division by zero again", "[Interface/AddOns/Questie/A.lua]:1: in main chunk")
	local v = Is(G, "Questie", "broken", "It made an error, seen once,")
	eq(#v.errors, 3, "the others are still in the list")
end)

Test("a needed addon that is off here but on for another character", function()
	local G = Game({ { name = "Main", needs = { "Lib" } }, { name = "Lib", enabled = false, elsewhere = true }, { name = "Deep", needs = { "Main" } } })
	for _, name in ipairs({ "Main", "Deep" }) do
		local v = G.ns.Verdict(name)
		if not G.ns.Addons.Get(name).loaded then Is(G, name, "noload", "it needs Lib, which is turned off", "Turn on Lib") end
		eq(v.text:find("only after a reload", 1, true), nil, "never said for ever")
	end
	eq(G.ns.Addons.Get("Main").loaded, false, "the case is the real one")
	-- Turned on just now: true this time
	G = Game({ { name = "Main", needs = { "Lib" }, enabled = false }, { name = "Lib", enabled = false } })
	C_AddOns.EnableAddOn("Main", G.guid) C_AddOns.EnableAddOn("Lib", G.guid)
	G.Fire("ADDON_LOADED", "x")
	Is(G, "Main", "off", "only after a reload")
end)

Test("first name and surname, given as two texts or as one", function()
	local G = Game({ { name = "Questie" } })
	local function Line(text)
		G.ns.Errors.Clear()
		G.Error("Interface/AddOns/Questie/a.lua:1: " .. text, "")
		return G.ns.Report("Questie"):match("a%.lua:1: ([^\n]*)")
	end
	for _, names in ipairs({ { "Élodie", "Stoneaxe" }, { "Élodie Stoneaxe" } }) do
		UnitName = function() return unpack(names) end
		for text, wanted in pairs({
			["hi Élodie Stoneaxe!"] = "hi <character>!", ["hi élodie-stoneaxe!"] = "hi <character>!", ["hi ÉlodieStoneaxe!"] = "hi <character>!",
			["hi Stoneaxe, Élodie"] = "hi <character>, <character>", ["Stoneaxes stay"] = "Stoneaxes stay",
			["in ...t/1/93/Élodie-Stoneaxe/SavedVariables/A02.lua"] = "in ...<private>/SavedVariables/A02.lua",
			["in ...ome Realm/Other/SavedVariables/A02.lua"] = "in ...<private>/SavedVariables/A02.lua",
		}) do
			eq(Line(text), wanted, text)
		end
	end
end)


----------------------------------------------------------------
-- 0.1.1: what is past accuses nobody. The entries have the shape of the real ones, imported from !ErrorLog on 2026-12-27.
----------------------------------------------------------------
local function Imported(kind, addon, sort, days, count, msg)
	local last = 1800000000 - days * 86400
	return { kind = kind, addon = addon, sort = sort, sure = true, old = true, count = count, msg = msg, stack = "[C]: ?", last = last,
		time = os.date("!%Y-%m-%d %H:%M:%S", last), first = os.date("!%Y-%m-%d %H:%M:%S", last), session = os.date("!%Y-%m-%d %H:%M:%S", last - 900) }
end
local SLASH = "Interface/AddOns/FlyAndForge/Slash.lua:440: bad argument #1 to 'SetCreature' (Usage: self:SetCreature(id))"
local function Real(options)
	local errors = { Imported("error", "FlyAndForge", "broken", 4, 12, SLASH), Imported("error", "FlyAndForge", "broken", 13, 16, "Interface/AddOns/FlyAndForge/Panels.lua:254: attempt to call a nil value") }
	for i, func in ipairs({ "IsUserOAuthed()", "GetGuildLinkStatus()", "UpdateDiscordServers()", "UpdateGuildLobby()" }) do
		errors[#errors + 1] = Imported("blocked", "MiniMeterForever", "blocked", 4 + i / 1e5, 1, "MiniMeterForever tried to call " .. func)
	end
	for i = 1, 13 do errors[#errors + 1] = Imported("error", "-", "typed", i / 5, 1, "[string \"PPT(" .. i .. ")\"]:1: attempt to call a nil value") end
	errors[#errors + 1] = Imported("error", "Blizzard_AchievementUI", "blizzard", 3, 43, "...rd_AchievementUI/Blizzard_AchievementUI.lua:882: Usage")
	errors[#errors + 1] = Imported("error", "Auctionator", "broken", 20, 1, "...terface/AddOns/Auctionator/Suffixes.lua:116: attempt to concatenate a nil value")
	options = options or {}
	options.saved = { errors = errors, imported = { ErrorLog = "2027-01-15 00:00:02" } }
	return Game({ { name = "FlyAndForge", version = "1.4" }, { name = "MiniMeterForever", version = "0.22.2" } }, options)
end

Test("imported errors accuse nobody, until they come back", function()
	local G = Real()
	for _, name in ipairs({ "FlyAndForge", "MiniMeterForever" }) do
		local v = Is(G, name, "fine", "before Who Broke It? was installed", "Nothing to do")
		eq(#v.errors, 0) eq(#v.past > 0, true, "still readable")
	end
	local s = G.ns.Summary()
	eq(s.broken + s.blocked + s.suspect, 0, "the summary is about now")
	local got
	G.ns.On("WBI_ERROR", function(entry, isNew) got = isNew end)
	G.Error(SLASH, "[Interface/AddOns/FlyAndForge/Slash.lua]:440: in main chunk")
	G.Wait(2)
	eq(got, true, "told like a new one")
	local v = Is(G, "FlyAndForge", "broken", "seen once")
	eq(v.errors[1].version, "1.4") eq(v.errors[1].old, nil) eq(#v.past, 1, "the other one stays past")
	G.Reload()
	Is(G, "FlyAndForge", "broken")
	G.Fire("ADDON_ACTION_BLOCKED", "MiniMeterForever", "UpdateGuildLobby()")
	Is(G, "MiniMeterForever", "blocked", ", once,")
	Is(Real({ locale = "frFR" }), "FlyAndForge", "fine", "Un problème a été noté le 2027-01-11")
end)

Test("the report: now first, then the history in short, no typed command", function()
	local G = Real()
	Error(G, "MiniMeterForever")
	G.Error("Interface/AddOns/Blizzard_X/A.lua:1: oops", "[Interface/AddOns/Blizzard_X/A.lua]:1: in main chunk")
	local r = G.ns.Report()
	Has(r, "PPT(", false)
	Has(r, "Left out: 13 error(s) of commands typed by the player", true)
	Has(r, "Addons: 1 broken, 0 blocked, 0 suspect", true) Has(r, "- MiniMeterForever 0.22.2: has errors", true) Has(r, "- FlyAndForge 1.4", false)
	local places = {}
	for i, text in ipairs({ "Problems (1):", "MiniMeterForever/Core.lua:1:", "Not from an installed addon (1):", "Blizzard_X", "History, not a problem of now (8):", "FlyAndForge, Lua error:", "Left out", "Addons loaded" }) do
		places[i] = r:find(text, 1, true) or error("not there: " .. text .. "\n" .. r)
		if i > 1 then eq(places[i] > places[i - 1], true, text .. " comes after") end
	end
	eq(select(2, r:gsub("\n", "")) < 35, true, "short")
	-- For the author
	r = G.ns.Report("FlyAndForge")
	Has(r, "State: no problem now, see the history", true) Has(r, "History, not a problem of now (2):", true) Has(r, "Problems (", false)
	Has(r, "(version not known, noted before Who Broke It? was installed)", true) Has(r, "PPT", false) Has(r, "MiniMeterForever tried", false)
	-- A name at the place of the cut
	G.ns.Errors.Clear()
	for cut = 95, 125 do
		G.db.errors[1] = Imported("error", "FlyAndForge", "broken", 1, 1, ("x"):rep(cut) .. " Secretname and more text to be cut")
		Has(G.ns.Report(), "Sec", false)
	end
end)

Test("an error that doesn't come back: past after 3 long sessions", function()
	local function Broken(options)
		local G = Game({ { name = "Questie", version = "9.1" }, { name = "Bagnon", version = "10" } }, options)
		Error(G, "Questie")
		G.Reload()
		return G
	end
	local G = Broken()
	for _ = 1, 10 do G.Wait(60) G.Reload() end
	Is(G, "Questie", "broken")						-- ten reloads in ten minutes prove nothing
	for i = 1, 3 do Is(G, "Questie", "broken") G.Wait(700) if i == 2 then G.Quit() G.Start() else G.Reload() end end
	Is(G, "Questie", "fine", "A problem was noted on 2027-01-15. It did not come back in the last 3 long sessions")
	Has(G.ns.Report("Questie"), "(did not come back in the last sessions)", true)
	Error(G, "Questie")
	Is(G, "Questie", "broken", "seen 2 times")
	eq(G.ns.Verdict("Questie").errors[1].quiet, nil, "from zero")
	-- Only when it could have come back
	G = Broken()
	C_AddOns.DisableAddOn("Questie", G.guid) G.Reload()
	for _ = 1, 4 do G.Wait(700) G.Reload() end
	C_AddOns.EnableAddOn("Questie", G.guid) G.Reload()
	Is(G, "Questie", "broken")
	G = Broken()
	for _ = 1, 4 do G.Wait(700) G.Kill() G.Start() end
	Is(G, "Questie", "broken")
end)

Test("what was past and comes back is told, once", function()
	local G = Game({ { name = "Questie", version = "1" } })
	local told = 0
	local function Listen() G.ns.On("WBI_ERROR", function(_, isNew) if isNew then told = told + 1 end end) end
	Listen() Error(G, "Questie") G.Wait(2) eq(told, 1, "new")
	G.Reload() Listen() Error(G, "Questie") G.Wait(2) eq(told, 1, "known")
	G.addons[2].version = "2"
	G.Reload() Listen()
	Is(G, "Questie", "fine", "before its update")
	for _ = 1, 5 do Error(G, "Questie") G.Wait(2) end
	eq(told, 2, "the update did not correct it")
	G.Reload()
	for _ = 1, 3 do G.Wait(700) G.Reload() end
	Is(G, "Questie", "fine", "did not come back")
	Listen() Error(G, "Questie") G.Wait(2)
	eq(told, 3, "back after a quiet time")
end)

Test("the sessions of another character don't excuse an error", function()
	local G = Game({ { name = "Questie" } })
	Error(G, "Questie") G.Logout()
	local mine, other = G.guid, "Player-1-OTHER"
	G.guid = other G.Start()
	for _ = 1, 4 do G.Wait(700) G.Reload() end
	Is(G, "Questie", "broken") G.Logout()
	G.guid = mine G.Start()
	for _ = 1, 3 do Is(G, "Questie", "broken") G.Wait(700) G.Reload() end
	Is(G, "Questie", "fine")
	eq(G.ns.Report("Questie"):find("Player-1", 1, true), nil, "not in the report")
end)

Test("the errors of an addon that is off or doesn't load are not called history", function()
	local G = Game({ { name = "Main", needs = { "Lib" } }, { name = "Lib" }, { name = "Lazy", onDemand = true, version = "2" } },
		{ saved = { errors = { { kind = "error", msg = "Interface/AddOns/Lazy/A.lua:1: x", addon = "Lazy", sort = "broken", sure = true, count = 1, last = 1800000000 - 86400,
			time = "2027-01-14 10:00:00", version = "1" } } } })
	Is(G, "Lazy", "fine", "before its update")
	Error(G, "Main")
	C_AddOns.DisableAddOn("Lib", G.guid) G.Reload()
	local r = G.ns.Report()
	Has(r, "Of addons that are off or don't load now (1):", true) Has(r, "Main/Core.lua:1", true) Has(r, "History, not a problem of now (1):", true)
end)

Test("colored titles: clean in the verdicts, the sort, the report; the ones of our .toc files", function()
	local function Toc(folder)
		local f = assert(io.open(ROOT .. "/" .. folder .. "/" .. folder .. ".toc", "rb"))
		local text = f:read("*a") f:close()
		return text:match("\n## Title: ([^\r\n]*)")
	end
	eq(Toc("!WhoBrokeIt"), "|cffFF6FA3Who Broke It?|r |cffCAA76Aby Blaeste|r")
	eq(Toc("!WhoBrokeIt_Check"), "|cffFF6FA3Who Broke It?|r (control)")
	eq(Toc("!WhoBrokeIt_Flag"), "|cffFF6FA3Who Broke It?|r (session mark)")
	local G = Game({
		{ name = "Z1", title = "|cffffffffbeta|r |cffCAA76Aby Blaeste|r", version = "|cff00ff001.2|r" }, { name = "Z2", title = "Alpha|cFF00FF00 v2|r" },
		{ name = "Z3", title = "|cff000000|TInterface\\X:16|t Gamma" }, { name = "Need", title = "|cffff0000Needed", enabled = false }, { name = "User", needs = { "Need" } },
	})
	local titles = {}
	for i, v in ipairs(G.ns.Verdicts()) do titles[i] = v.title end
	eq(table.concat(titles, ", "), "User, Alpha v2, beta by Blaeste, Gamma, Who Broke It? by Blaeste, Needed", "sorted on what is read")
	Is(G, "User", "noload", "it needs Needed, which is turned off")
	Error(G, "Z1")
	for _, name in ipairs({ "Z1", "Z2", "Z3", "all" }) do
		local r = G.ns.Report(name ~= "all" and name or nil)
		eq(r:find("|", 1, true), nil, name .. ": " .. r)
	end
	Has(G.ns.Report("Z1"), "Addon: beta by Blaeste (folder Z1), version 1.2", true)
end)

Test("the character has the name of an author: titles and folders stay, the name is hidden everywhere else", function()
	local G = Game({
		{ name = "BagRat", title = "|cffFF6FA3Bag Rat|r |cffCAA76Aby Blaeste|r", version = "1" }, { name = "Blaeste", title = "Blaeste Tools", version = "2" },
		{ name = "Blaeste_Off", title = "x", enabled = false },
	})
	local ns = G.ns
	UnitName = function() return "Blaeste" end
	Error(G, "BagRat", "hello Blaeste, Bag Rat by Blaeste, WTF/Account/1/Realm/Blaeste/SavedVariables/x.lua")
	Error(G, "Blaeste", "again Blaeste!")
	local r = ns.Report("BagRat")
	Has(r, "Addon: Bag Rat by Blaeste (folder BagRat), version 1", true)
	Has(r, "hello <character>, Bag Rat by <character>,", true)
	Has(r, "Blaeste 2", true)
	Has(ns.Report("Blaeste"), "Addon: Blaeste Tools (folder Blaeste), version 2", true)
	r = ns.Report()
	Has(r, "- Blaeste 2: has errors", true) Has(r, "again <character>!", true)
	Has(r, " Blaeste, seen 1 time", true)
	eq(r:find("%c", 1) and r:gsub("\n", ""):find("%c"), nil, "no mark left")
end)

Test("control characters of a message don't go in the report, nor pass for our marks", function()
	local G = Game({ { name = "Questie", title = "Questie" } })
	Error(G, "Questie", "a\1\15\1b\1c\0d\127")
	for _, r in ipairs({ G.ns.Report(), G.ns.Report("Questie"), G.ns.Report("not\1\15\1here") }) do eq((r:gsub("[\n\t]", "")):find("%c"), nil) end
	Has(G.ns.Report("Questie"), "abcd", true)
end)
