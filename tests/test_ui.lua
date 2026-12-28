-- The windows, the alerts and the commands, with the made-up answers of sim/sample.lua.
-- The last test uses the real files, when they are all there.
local Sample = dofile(ROOT .. "/sim/sample.lua")
local html = dofile(ROOT .. "/sim/html.lua")

local function Start(data, options)
	options = options or {}
	options.only = true
	data = data or Sample.Big(options.locale == "frFR")
	Sample.Hook(data)
	local G = NewGame(options)
	G.Start()
	return G, data, G.ns
end

local function Has(G, widget, text)
	local all = G.Texts(widget)
	if not all:find(text, 1, true) then error('"' .. text .. '" is not shown. The texts are:\n' .. all, 2) end
	CHECKS = CHECKS + 1
end
local function HasNot(G, widget, text)
	if G.Texts(widget):find(text, 1, true) then error('"' .. text .. '" is shown', 2) end
	CHECKS = CHECKS + 1
end
local function Row(list, text)
	for _, row in ipairs(list.rows) do
		if row:IsVisible() and row.name:GetText():find(text, 1, true) then return row end
	end
	error('no row "' .. text .. '"', 2)
end
local function Press(G, text)
	local button = G.Button(G.ns.window, text)
	if not button then error('no button "' .. text .. '"', 2) end
	return G.Click(button)
end
local function Calm(isFrench)
	local data = Sample.Big(isFrench)
	for _, v in ipairs(data.verdicts) do if v.state ~= "off" then v.state = "fine" end end
	data.others = {}
	return data
end
local function Printed(G, text)
	local n = 0
	for _, line in ipairs(G.printed) do if line:find(text, 1, true) then n = n + 1 end end
	return n
end
local function Problem(ns, addon, isNew, sort, isUnsure)
	ns.Send("WBI_ERROR", { addon = addon, sort = sort or "broken", msg = "x", count = 1, sure = not isUnsure or nil }, isNew ~= false)
end


----------------------------------------------------------------
-- The first page
----------------------------------------------------------------
Test("addons: the state in one line, the worst first", function()
	local G, _, ns = Start()
	eq(ns.window, nil, "nothing opens by itself")
	eq(#G.printed, 0, "nothing in the chat")
	G.Type("")
	local page = ns.window.pages.addons
	Has(G, page, "4 addons have a problem")
	Has(G, page, "1 broken, 1 blocked, 1 suspect, 1 not loaded, 1 slow, 60 fine, 6 off")
	eq(page.list.rows[1].name:GetText():find("Quest Helper", 1, true) ~= nil, true, "the broken one is first")
	eq(page.list.rows[1].right:GetText(), "Broken", "state")
	eq(page.title.textColor[1], ns.RED[1], "red")
	Has(G, page, "It does not load: it needs LibExtra-2.0")
	HasNot(G, page, "TrackerLineBuilder")			-- no technical text here
	Has(G, page, "Nothing seen (60)")
	page.list:GetScript("OnMouseWheel")(page.list, -100)
	Has(G, page, "Turned off (6)")
	Has(G, page, "Sleeping Addon 6")				-- the last of the 70 can be reached
	HasNot(G, page, "Quest Helper")
	G.Type("")
	eq(ns.window:IsShown(), false, "the command closes it too")
end)

Test("addons: one problem, and none", function()
	local data = Calm()
	local G, _, ns = Start(data)
	G.Type("")
	Has(G, ns.window, "Nothing wrong seen")
	Has(G, ns.window, "65 fine, 6 off")
	Has(G, ns.window, 'Try "Find the culprit"')
	data.verdicts[1].state = "blocked"
	ns.Changed()
	G.Wait(1)
	Has(G, ns.window, "1 addon has a problem")
	eq(ns.window.pages.addons.title.textColor[2], ns.ORANGE[2], "orange")
end)


----------------------------------------------------------------
-- The detail and the report
----------------------------------------------------------------
Test("detail: what happens, what to do, then the error", function()
	local G, data, ns = Start()
	G.Type("")
	G.Click(Row(ns.window.pages.addons.list, "Quest Helper"))
	local page = ns.window.pages.detail
	eq(ns.window.pages.addons:IsShown(), false, "the list is hidden")
	Has(G, page, "What to do")
	Has(G, page, "Update it.")
	Has(G, page, "v12.4.1")
	Has(G, page, "64 times, 2026-12-26 20:48")
	local content = page.errors.box.content
	eq(content:find("lua:1882", 1, true) ~= nil, true, "the newest is chosen")
	eq(content:find("||cffff0000", 1, true) ~= nil, true, "the codes are shown, not obeyed")
	eq(content:find("UpdateObjectiveLine", 1, true) ~= nil, true, "stack")
	G.Click(page.errors.list.rows[2])
	eq(page.errors.box.content:find("lua:1782", 1, true) ~= nil, true, "another one")
	table.insert(data.verdicts[1].errors, { msg = "a new one", last = 1900000000, count = 1, time = "2026-12-27 10:00:00" })
	ns.Changed()
	G.Wait(1)
	Has(G, page, "a new one")
	eq(page.errors.box.content:find("lua:1782", 1, true) ~= nil, true, "a new error doesn't change what is read")

	Press(G, "Copy a report")
	Has(G, ns.window, "Read it before you send it: the name of your character is removed")
	eq(ns.window.pages.report.box.edit:GetText():find("QuestHelperDeluxe", 1, true) ~= nil, true, "its report")
	Press(G, "< Back")
	eq(page:IsVisible(), true, "back to the detail")
	Press(G, "< All addons")
	eq(ns.window.pages.addons:IsVisible(), true, "back to the list")
	Press(G, "Copy a report")
	eq(ns.window.pages.report.box.content:find("everything", 1, true) ~= nil, true, "the whole report")
	Press(G, "< Back")
	eq(ns.window.pages.addons:IsVisible(), true, "back to the list again")
end)

Test("detail: without error, without advice, and an addon that is gone", function()
	local G, data, ns = Start()
	ns.OpenPage("detail", "BagSorter")
	eq(ns.window.pages.detail.errors:IsShown(), false, "no error")
	ns.OpenPage("detail", "Good1")
	eq(ns.window.pages.detail.advice:IsShown(), false, "no advice")
	data.verdicts = { data.verdicts[1] }
	ns.Changed()
	G.Wait(1)
	eq(ns.window.pages.addons:IsVisible(), true, "gone: the list")
	eq(ns.window.pages.detail:IsShown(), false, "alone")
end)

Test("the text to copy can't be changed, and the same text is not written again", function()
	local G, _, ns = Start()
	ns.OpenPage("report")
	local box = ns.window.pages.report.box
	local text = box.edit:GetText()
	box.edit.text = "oops"
	box.edit:GetScript("OnTextChanged")(box.edit, true)
	eq(box.edit:GetText(), text, "put back")
	box.edit.text = "mark"
	box:SetText(text)
	eq(box.edit:GetText(), "mark", "not written again")
end)

Test("a secret or missing value of an error is no problem", function()
	local G, data, ns = Start()
	data.others = { { sort = "typed", msg = G.Secret("hidden"), count = 2 }, { kind = "error" } }
	ns.OpenPage("others")
	Has(G, ns.window, "Origin not known")
	data.others = {}
	ns.Changed()
	G.Wait(1)
	Has(G, ns.window, "No other error")
	eq(ns.window.pages.others.logo:IsShown(), true, "the owl keeps the empty page")
end)

Test("other errors", function()
	local G, _, ns = Start()
	ns.OpenPage("others")
	local page = ns.window.pages.others
	Has(G, page, "Errors not linked to an addon")
	Has(G, page, "Typed by you: /run or a macro")
	Has(G, page, "Probably the game itself")
	eq(page.logo:IsShown(), false, "no owl")
	G.Click(Row(page.errors.list, "the game itself"))
	eq(page.errors.box.content:find("ChatFrame.lua:4021", 1, true) ~= nil, true, "its text")
end)


----------------------------------------------------------------
-- The search
----------------------------------------------------------------
Test("find: the start page, then what the search says", function()
	local G, data, ns = Start()
	G.Type("find")
	Has(G, ns.window, "Count about 10 reloads")
	Press(G, "Start the search")
	eq(data.calls.Start, 1, "started")
	data.prompt = Sample.LongPrompt()
	local answer
	data.prompt.buttons[2].onClick = function() answer = "no" end
	ns.Send("WBI_FINDER")
	G.Wait(1)
	HasNot(G, ns.window, "Start the search")
	Press(G, "No, everything is fine now")
	eq(answer, "no", "the button is the one of the search")
	local page = ns.window.pages.find
	eq(page.scroll.bar:IsShown(), true, "a long text scrolls")
	page.scroll:GetScript("OnMouseWheel")(page.scroll, -100)
	eq(page.scroll.at > 0, true, "down")
	eq(page.scroll.at + page.scroll:GetHeight() <= page.scroll.child:GetHeight() + 1, true, "not too far")
	data.prompt = { title = "Found", text = "Short.", buttons = { { text = "One", onClick = function() end } } }
	ns.Send("WBI_FINDER")
	G.Wait(1)
	eq(page.scroll.at, 0, "a new text starts at its top")
	eq(page.scroll.bar:IsShown(), false, "no bar")
	HasNot(G, ns.window, "No, everything is fine now")
end)

Test("find: a kept selection is shown on its page, and never acts by itself", function()
	local data = Sample.Big()
	data.kept = Sample.Kept()
	local G, _, ns = Start(data)
	eq(ns.window, nil, "nothing opens by itself")
	G.Type("")
	eq(ns.window.pages.addons:IsVisible(), true, "/wbi shows the addons")
	G.Click(ns.window.tabs.find)
	Has(G, ns.window, "An older selection is still saved")
	eq(G.Button(ns.window, "Start the search"), nil, "instead of the start page")
	ns.window:Hide()
	G.Type("restore")
	eq(data.calls.Restore, nil, "the command changes nothing")
	eq(ns.window.pages.find:IsVisible(), true, "it opens the page")
	eq(Printed(G, "as you left them"), 0, "nothing false is said")
	data.kept = nil
	ns.Send("WBI_FINDER")
	G.Wait(1)
	Has(G, ns.window, "Start the search")
end)

Test("find: a refusal is said", function()
	local G, data, ns = Start()
	data.refuses = "unknown"
	G.Type("restore")
	eq(Printed(G, "try again in a moment"), 1, "command")
	eq(Printed(G, "as you left them"), 0, "not known, so not said")
	data.prompt = { title = "T", text = "x", buttons = { { text = "Back", onClick = ns.Finder.Restore } } }
	G.Type("find")
	Press(G, "Back")
	eq(Printed(G, "try again in a moment"), 2, "button")
end)

Test("find: when it can't start, it says why", function()
	local data = Sample.Big()
	data.cannotStart = "You are in combat."
	local G, _, ns = Start(data)
	G.Type("find")
	Has(G, ns.window, "You are in combat.")
	eq(G.Button(ns.window, "Start the search"), nil, "no button")
end)

Test("login: a search that is going on opens the window, after the combat", function()
	local data = Sample.Big()
	data.prompt, data.crash = Sample.LongPrompt(), Sample.Crash()
	local G, _, ns = Start(data)
	eq(ns.window.pages.find:IsVisible(), true, "open on the search")
	eq(ns.window.pages.crash, nil, "not on the suspects")
	ns.window:Hide()
	G.Type("")
	eq(ns.window.pages.find:IsVisible(), true, "/wbi too")
	ns.window:Hide()
	G.Fire("PLAYER_ENTERING_WORLD", false, false)
	G.Wait(5)
	eq(ns.window:IsShown(), false, "a loading screen doesn't open it again")

	G = NewGame({ only = true })
	G.combat = true
	G.Start()
	eq(G.ns.window, nil, "not in combat")
	G.combat = false
	G.Fire("PLAYER_REGEN_ENABLED")
	eq(G.ns.window.pages.find:IsVisible(), true, "after it")
end)


----------------------------------------------------------------
-- A session that ended badly
----------------------------------------------------------------
Test("bad end: the suspects, once", function()
	local data = Sample.Big()
	data.crash = Sample.Crash()
	local G, _, ns = Start(data)
	local page = ns.window.pages.crash
	eq(page:IsVisible(), true, "shown at login")
	Has(G, page, "About 42 min of play were not saved.")
	Has(G, page, "The suspects")
	Has(G, page, "Updated from v12.4.0-release-1 to v12.4.1-release-3-g55aa")
	Has(G, page, "Turned on again")
	HasNot(G, page, "guilty")
	ns.window:Hide()
	ns.Send("WBI_CRASH")
	eq(ns.window:IsShown(), false, "it doesn't come back by itself")
	G.Reload()
	ns = G.ns
	eq(ns.window, nil, "not after a reload either")
	G.Type("")
	Has(G, ns.window, "Click to see the suspects.")
	G.Click(Row(ns.window.pages.addons.list, "A session of this character"))
	Press(G, "Got it")
	eq(data.calls.Dismiss, 1, "dismissed")
	HasNot(G, ns.window, "A session of this character")
end)

Test("bad end: no change, option off, found later", function()
	local data = Sample.Big()
	data.crash = { suspects = {}, when = 1 }
	local G, _, ns = Start(data)
	Has(G, ns.window, "No suspect")
	HasNot(G, ns.window, "min of play")
	data.crash.unknown = true
	ns.Changed()
	G.Wait(1)
	Has(G, ns.window, "nothing to compare it with")
	HasNot(G, ns.window, "no addon changed")
	data.crash.unknown = nil
	G = Start(data, { saved = { ui = { hideLogin = true } } })
	eq(G.ns.window, nil, "the option is off")
	Has(G, (function() G.Type("") return G.ns.window end)(), "A session of this character")

	data.crash = nil
	G = Start(data)
	eq(G.ns.window, nil, "nothing yet")
	data.crash = Sample.Crash()
	G.ns.Send("WBI_CRASH")
	eq(G.ns.window.pages.crash:IsVisible(), true, "the server answered")
end)


----------------------------------------------------------------
-- The alerts
----------------------------------------------------------------
Test("alerts: one line for a new problem, once per addon", function()
	local G, _, ns = Start()
	local mark = WhoBrokeItMinimapButton.mark
	eq(mark:IsShown(), false, "no mark")
	Problem(ns, "QuestHelperDeluxe")
	Problem(ns, "QuestHelperDeluxe")
	eq(mark:IsShown(), true, "mark")
	G.Wait(3)
	eq(#G.printed, 1, "one line")
	eq(Printed(G, "New problem with Quest Helper Deluxe. Type /wbi"), 1, "its plain name")
	Problem(ns, "QuestHelperDeluxe")
	G.Wait(3)
	eq(#G.printed, 1, "once per session")
	G.Type("")
	eq(mark:IsShown(), false, "seen")
	Problem(ns, "BagSorter")
	eq(mark:IsShown(), false, "in sight: no mark")
	ns.OpenPage("options")
	Problem(ns, "Good1")
	eq(mark:IsShown(), true, "the window is open on another page")
end)

Test("alerts: silent for what is known, typed or from the game", function()
	local G, _, ns = Start()
	Problem(ns, "BagSorter", false)
	Problem(ns, "BagSorter", true, "typed")
	Problem(ns, "BagSorter", true, "blizzard")
	ns.Send("WBI_ERROR", { sort = "broken", msg = "x" }, true)
	Problem(ns, "?")
	Problem(ns, "Uninstalled")
	Problem(ns, "?")					-- no addon to name: "Other errors" keeps it
	Problem(ns, "-")
	G.Wait(3)
	eq(#G.printed, 0, "nothing")
	eq(WhoBrokeItMinimapButton.mark:IsShown(), false, "no mark")
end)

Test("alerts: an entry that isn't sure says maybe", function()
	local G, _, ns = Start()
	Problem(ns, "BagSorter", true, "broken", true)
	Problem(ns, "DamageGraphs")
	Problem(ns, "RaidFramesPlus", true, "broken", true)
	Problem(ns, "RaidFramesPlus")				-- sure before it was told
	G.Wait(3)
	eq(#G.printed, 2, "two lines")
	eq(Printed(G, "New problem with Damage Graphs, RaidFramesPlus. Type /wbi"), 1, "sure")
	eq(Printed(G, "Maybe a problem with Bag Sorter. Type /wbi"), 1, "not sure")
	Problem(ns, "BagSorter")
	G.Wait(3)
	eq(#G.printed, 2, "once per session, even when it becomes sure")
end)

Test("suspect: counted apart, softer than broken", function()
	local data = Calm()
	data.verdicts[1].state, data.verdicts[1].text = "suspect", "Probably the cause of an error."
	local G, _, ns = Start(data)
	G.Type("")
	Has(G, ns.window, "1 addon may have a problem")
	Has(G, ns.window, "1 suspect, 64 fine")
	eq(ns.window.pages.addons.title.textColor[2], ns.AMBER[2], "headline")
	local row = ns.window.pages.addons.list.rows[1]
	eq(row.right:GetText(), "Suspect", "word")
	eq(row.right.textColor[2], ns.AMBER[2], "color")
	eq(row.sub:GetText(), "Probably the cause of an error.", "sentence")
	data.verdicts[10].state = "broken"
	ns.Changed()
	G.Wait(1)
	Has(G, ns.window, "1 addon has a problem")
	Has(G, ns.window, "1 broken, 1 suspect, 63 fine")
	eq(ns.window.pages.addons.list.rows[1].right:GetText(), "Broken", "the broken one first")
end)

Test("blind: nothing says that all is well", function()
	for _, blind in ipairs({ "Good1", "Ghost", true }) do
		local data = Calm()
		data.blind = blind
		local G, _, ns = Start(data, { saved = { ui = { summary = true } } })
		local why = blind == true and "Another addon takes all the errors" or (blind == "Good1" and "Good Addon 01" or "Ghost") .. " takes all the errors"
		eq(Printed(G, why), 1, "the summary says why")
		eq(Printed(G, "Nothing wrong") + Printed(G, " fine"), 0, "the summary doesn't say fine")
		G.Type("")
		local page = ns.window.pages.addons
		eq(page.title:GetText(), "Errors can't be seen", "headline")
		eq(page.title.textColor[2], ns.ORANGE[2], "orange")
		Has(G, page, why)
		Has(G, page, "65 not known, 6 off")
		Has(G, page, "Not known (65)")
		HasNot(G, page, "Fine")
		HasNot(G, page, "Nothing")
		G.Click(page.list.rows[1])
		if blind == true then eq(page:IsVisible(), true, "nobody to show")
		elseif blind == "Good1" then
			local detail = ns.window.pages.detail
			Has(G, detail, "Not known")
			Has(G, detail, "turn off Good Addon 01")
			HasNot(G, detail, "Nothing seen")
		end
		ns.OpenPage("others")
		Has(G, ns.window.pages.others, "Errors can't be seen")
		HasNot(G, ns.window.pages.others, "No other error")
		eq(ns.window.pages.others.logo:IsShown(), false, "no calm owl")
		local button = WhoBrokeItMinimapButton
		button:GetScript("OnEnter")(button)
		eq(GameTooltip.lines[2], "Errors can't be seen", "tooltip")
		eq(GameTooltip.lines[3]:find(why, 1, true), 1, "and why")
		data.blind = nil
		ns.OpenPage("addons")
		Has(G, page, "Nothing wrong seen")
	end
	local G, data, ns = Start()
	data.blind = true
	G.Type("")
	Has(G, ns.window, "1 broken, 1 blocked")		-- what is known stays
	eq(ns.window.pages.addons.title:GetText(), "Errors can't be seen", "but the headline warns")
end)

Test("alerts: many at once make one line; never in combat", function()
	local G, _, ns = Start()
	G.combat = true
	for i = 1, 5 do Problem(ns, "Good" .. i) end
	G.Wait(10)
	eq(#G.printed, 0, "silent in combat")
	G.combat = false
	G.Fire("PLAYER_REGEN_ENABLED")
	G.Wait(3)
	eq(#G.printed, 1, "one line")
	eq(Printed(G, "Good Addon 01, Good Addon 02, Good Addon 03 and 2 more"), 1, "names")
	G.Fire("PLAYER_REGEN_ENABLED")
	eq(#G.printed, 1, "not again")

	G = Start(nil, { saved = { ui = { hideMessage = true } } })
	Problem(G.ns, "BagSorter")
	G.Wait(3)
	eq(#G.printed, 0, "the option is off")
	eq(WhoBrokeItMinimapButton.mark:IsShown(), true, "the mark stays")
end)

Test("summary: only if wanted, at a login and not after a reload", function()
	local G = Start(nil, { saved = { ui = { summary = true } } })
	eq(#G.printed, 1, "at login")
	eq(Printed(G, "4 addons have a problem (1 broken, 1 blocked, 1 suspect, 1 not loaded, 1 slow, 60 fine, 6 off). Type /wbi"), 1, "text")
	eq(G.ns.window, nil, "no window")
	G.Reload()
	eq(#G.printed, 1, "not after a reload")
	G.Logout()
	G.Start()
	eq(#G.printed, 2, "the next login")
end)


----------------------------------------------------------------
-- The options, the minimap button, the commands
----------------------------------------------------------------
Test("options: each box, kept by a reload; the default leaves nothing", function()
	local G, _, ns = Start()
	G.Type("options")
	local page = ns.window.pages.options
	local ticks = {}
	for i, check in ipairs(page.checks) do ticks[i] = tostring(check.tick:IsShown()) end
	eq(table.concat(ticks, " "), "true true false true", "by default")
	for _, check in ipairs(page.checks) do G.Click(check) end
	eq(G.db.ui.summary, true, "summary")
	eq(G.db.ui.hideMinimap, true, "minimap")
	eq(WhoBrokeItMinimapButton:IsShown(), false, "button hidden")
	eq(page.checks[3].tick:IsShown(), true, "tick")
	G.Reload()
	eq(G.ns.window, nil, "closed")
	eq(WhoBrokeItMinimapButton == nil or not WhoBrokeItMinimapButton:IsShown() or G.db.ui.hideMinimap, true, "still hidden")
	G.Type("options")
	for _, check in ipairs(G.ns.window.pages.options.checks) do G.Click(check) end
	eq(next(G.db.ui), nil, "nothing saved")
	eq(WhoBrokeItMinimapButton:IsShown(), true, "button back")
end)

Test("options: nothing about a bad end while no signal is trusted", function()
	local data = Sample.Big()
	data.trust = { flag = false, played = false }
	local G, _, ns = Start(data)
	G.Type("options")
	HasNot(G, ns.window, "ended badly")
	eq(#ns.window.pages.options.checks, 3, "three options")
	eq(ns.window.pages.options.checks[2].tick:IsShown(), false, "the summary is off")
	eq(ns.window.pages.options.checks[3].tick:IsShown(), true, "the button is on")
	G.Click(ns.window.pages.options.checks[2])
	eq(G.db.ui.summary, true, "the box under the text is the right one")
	data.trust.played = true
	G.Reload()
	G.Type("options")
	Has(G, G.ns.window, "ended badly")
	for line in io.lines(ROOT .. "/!WhoBrokeIt/!WhoBrokeIt.toc") do
		if line:find("^## Notes") then eq(line:find("crash") or line:find("plantage"), nil, "no promise in the .toc") end
	end
end)

Test("options: forgetting needs two clicks", function()
	local G, data, ns = Start()
	G.Type("options")
	Press(G, "Forget all the errors")
	eq(data.calls.Clear, nil, "not yet")
	Press(G, "Sure? Click again to forget them")
	eq(data.calls.Clear, 1, "forgotten")
	Press(G, "Forget all the errors")
	G.Click(ns.window.tabs.addons)
	G.Click(ns.window.tabs.options)
	Press(G, "Forget all the errors")
	eq(data.calls.Clear, 1, "leaving the page cancels")
end)

Test("style: changed at once, and kept", function()
	local G, _, ns = Start()
	G.Type("options")
	local first = ns.window
	Press(G, "Modern")
	eq(first:IsShown(), false, "the old window")
	eq(ns.window:IsShown(), true, "the new one")
	eq(WhoBrokeItWindow, ns.window, "Escape closes the new one")
	eq(ns.window.pages.options:IsVisible(), true, "same page")
	eq(ns.window.pages.options.modern.chosen, true, "chosen")
	G.Reload()
	eq(G.ns.Kit.modern, true, "kept")
	eq(UISpecialFrames[1], "WhoBrokeItWindow", "Escape")
	G.Type("options")
	Press(G, "Classic")
	eq(G.db.ui.style, nil, "the default")
end)

Test("the window keeps its place", function()
	local G, _, ns = Start()
	G.Type("")
	ns.window:ClearAllPoints()
	ns.window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 30, -40)
	ns.window:GetScript("OnDragStop")(ns.window)
	G.Reload()
	G.Type("")
	local point, _, _, x, y = G.ns.window:GetPoint()
	eq(point .. x .. y, "TOPLEFT30-40", "place")
end)

Test("minimap button: clicks, tooltip, drag", function()
	local G, _, ns = Start()
	local button = WhoBrokeItMinimapButton
	eq(button.icon.file, "Interface\\AddOns\\!WhoBrokeIt\\Media\\Logo", "the owl")
	G.Click(button)
	eq(ns.window.pages.addons:IsVisible(), true, "left: the window")
	G.Click(button)
	eq(ns.window:IsShown(), false, "left again: closed")
	G.Click(button, "RightButton")
	eq(ns.window.pages.options:IsVisible(), true, "right: options")
	WhoBrokeIt_OnCompartmentClick("!WhoBrokeIt", "LeftButton")
	eq(ns.window:IsShown(), false, "compartment")
	button:GetScript("OnEnter")(button)
	eq(GameTooltip.lines[2], "4 addons have a problem", "tooltip")
	button:GetScript("OnDragStart")(button)
	button:GetScript("OnUpdate")(button)
	button:GetScript("OnDragStop")(button)
	eq(button:GetScript("OnUpdate"), nil, "nothing per frame after the drag")
	eq(type(G.db.ui.minimapAngle), "number", "angle")
end)

Test("commands", function()
	local G, data, ns = Start()
	G.Type("  REPORT ")
	eq(ns.window.pages.report:IsVisible(), true, "report")
	G.Type("clear")
	eq(data.calls.Clear, 1, "clear")
	eq(Printed(G, "forgotten"), 1, "said")
	G.Type("restore")
	eq(Printed(G, "no search is going on"), 1, "nothing to restore: said")
	data.prompt = Sample.LongPrompt()
	G.Type("restore")
	eq(data.calls.Restore, 1, "restored")
	eq(Printed(G, "no search is going on"), 1, "not said again")
	local before = #G.printed
	G.Type("what?")
	eq(#G.printed - before, 7, "help")
end)


----------------------------------------------------------------
-- Nothing is cut, nothing overlaps: every page, both styles, both languages
----------------------------------------------------------------

-- Every text and button in sight: { what, left, right, bottom, top }. Not inside what scrolls: it is made to be cut.
local function Boxes(window)
	local boxes, cut = {}, {}
	local function Add(widget, what, width)
		local r = html.Rect(widget)
		local left, right = r.left, r.left + r.width
		if width then
			local justify = widget.justifyH
			if justify == "RIGHT" then left = right - width
			elseif justify == "CENTER" then left = left + (r.width - width) / 2 right = left + width
			else right = left + width end
		end
		boxes[#boxes + 1] = { what = what, left = left, right = right, bottom = r.bottom, top = r.bottom + r.height }
	end
	local function Walk(widget, isRow)
		if not widget.shown or widget.kind == "ScrollFrame" then return end
		isRow = isRow or widget.row ~= nil
		for _, region in ipairs(widget.regions) do
			if region.kind == "FontString" and region.shown and (region.text or "") ~= "" then
				local font = region.fontPath and region or region.fontObject
				local plain = region.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
				local width, room = html.TextWidth(plain, font), html.Rect(region).width
				if region.wordWrap then width = room
				elseif width > room + 1 then
					if not (isRow and widget.row.tip) then cut[#cut + 1] = plain end		-- a row gives the whole text under the mouse
					width = room
				end
				Add(region, plain:sub(1, 50), width)
			end
		end
		if widget.kind == "Button" and widget.fontString then
			Add(widget, "[" .. (widget:GetText() or "") .. "]")
			if html.TextWidth(widget:GetText() or "", widget.fontObject) > widget:GetWidth() - 12 then cut[#cut + 1] = widget:GetText() end
		end
		for _, child in ipairs(widget.children) do Walk(child, isRow) end
	end
	Walk(window)
	return boxes, cut
end

local function CheckLayout(G, where)
	G.Wait(1)
	local window = G.ns.window
	local boxes, cut = Boxes(window)
	eq(table.concat(cut, " / "), "", where .. ": cut")
	eq(#boxes > 5, true, where .. ": something is drawn")
	local frame = html.Rect(window)
	for i, a in ipairs(boxes) do
		if a.left < frame.left or a.right > frame.left + frame.width + 1 or a.bottom < frame.bottom + 6 or a.top > frame.bottom + frame.height + 1 then
			error(where .. ": out of the window: " .. a.what)
		end
		for j = i + 1, #boxes do
			local b = boxes[j]
			if a.left < b.right - 1 and b.left < a.right - 1 and a.bottom < b.top - 2 and b.bottom < a.top - 2 then
				error(where .. ": " .. a.what .. " is over " .. b.what)
			end
		end
	end
	-- What scrolls and the panels stay inside too
	local function Walk(widget)
		if not widget.shown then return end
		if widget.kind == "ScrollFrame" then
			local r = html.Rect(widget)
			if r.height < 40 or r.bottom < frame.bottom + 6 then error(where .. ": no room for the text, " .. r.height) end
			return
		end
		for _, child in ipairs(widget.children) do Walk(child) end
	end
	Walk(window)
end

for _, locale in ipairs({ "enUS", "frFR" }) do
	for _, style in ipairs({ "classic", "modern" }) do
		Test("layout: " .. locale .. ", " .. style, function()
			local G, data, ns = Start(Sample.Big(locale == "frFR"), { locale = locale, saved = { ui = { style = style } } })
			local function Check(page, about)
				ns.OpenPage(page, about)
				CheckLayout(G, page .. " " .. (about or ""))
			end
			Check("addons")
			for _, v in ipairs(data.verdicts) do if v.state ~= "fine" and v.state ~= "off" then Check("detail", v.name) end end
			Check("report", "QuestHelperDeluxe")
			Check("find")
			data.prompt = Sample.LongPrompt(locale == "frFR")
			Check("find", "question")
			data.prompt = nil
			Check("others")
			Check("options")
			G.Click(ns.window.pages.options.clear)
			CheckLayout(G, "options, sure?")
			data.crash = Sample.Crash()
			Check("crash")
			Check("addons", "after a bad end")
			data.crash = { suspects = {}, lost = 600 }
			Check("crash", "no suspect")
			data.verdicts, data.others, data.crash = Calm(locale == "frFR").verdicts, {}, nil
			Check("addons", "calm")
			Check("others", "none")
			for _, blind in ipairs({ true, "Quest" }) do
				data.blind = blind
				data.verdicts[1].name, data.verdicts[1].plain = "Quest", "Quest Helper Deluxe Forever Edition, Unofficial Continuation"
				Check("addons", "blind")
				Check("detail", "Quest")
				Check("others", "blind")
			end
			data.blind, data.kept = nil, Sample.Kept(locale == "frFR")
			Check("find", "kept")
			data.trust.flag = false
			ns.SetStyle(style == "modern" and "modern" or nil)
			Check("options", "no signal")
		end)
	end
end

Test("French: the windows speak French", function()
	local G, _, ns = Start(Sample.Big(true), { locale = "frFR" })
	G.Type("")
	Has(G, ns.window, "4 addons ont un problème")
	Has(G, ns.window, "Trouver le coupable")
	Has(G, ns.window, "En erreur")
end)


----------------------------------------------------------------
-- With the real files
----------------------------------------------------------------
local isComplete = true
for _, file in ipairs({ "Sort", "Capture", "Addons", "Verdict", "Report", "Crash", "Finder" }) do
	local f = io.open(ROOT .. "/!WhoBrokeIt/" .. file .. ".lua")
	if f then f:close() else isComplete = false end
end

if isComplete then
	Test("with the real files: a session that ended badly, once its signal is trusted", function()
		Sample.Hook(nil)
		local real = loadfile
		function loadfile(path)
			local fn, err = real(path)
			if not (fn and path:find("/Crash.lua", 1, true)) then return fn, err end
			return function(addonName, ns) fn(addonName, ns) ns.Crash.TRUST.played = true end
		end
		local G = NewGame({ addons = { { name = "Alpha", version = "1" }, { name = "Beta", version = "1" } } })
		G.Start() G.Wait(4000) G.Quit()
		G.addons[3].version = "2"
		G.Start()
		eq(G.ns.window, nil, "a good end: nothing")
		G.Wait(3000) G.Kill()
		G.Start()
		loadfile = real
		eq(G.ns.window and G.ns.window.pages.crash:IsVisible(), true, "the suspects")
		CheckLayout(G, "crash, real")
		Has(G, G.ns.window, "Updated from 1 to 2")
		HasNot(G, G.ns.window, "Alpha")
		Press(G, "Got it")
		eq(G.ns.Crash.Last(), nil, "dismissed")
	end)

	Test("with the real files: another addon takes the errors", function()
		Sample.Hook(nil)
		local G = NewGame({ addons = { { name = "BugGrabber" } }, first = function()		-- as when it keeps the errors for itself
			BugGrabber = {}
			function seterrorhandler() end
		end })
		G.Start()
		BugGrabber = nil
		eq(G.ns.Errors.Blind(), "BugGrabber", "blind")
		G.Type("")
		Has(G, G.ns.window, "Errors can't be seen")
		Has(G, G.ns.window, "BugGrabber takes all the errors")
		HasNot(G, G.ns.window, "Nothing wrong seen")
		CheckLayout(G, "blind, real")
	end)

	Test("with the real files: a selection kept, then put back from its page only", function()
		Sample.Hook(nil)
		local addons = {}
		for i = 1, 6 do addons[i] = { name = "Other" .. i, version = "1" } end
		local G = NewGame({ addons = addons })
		G.Start()
		G.Type("find")
		Press(G, "Start the search")
		Press(G, "Yes, it is there")
		eq(G.On().Other1, nil, "all off")
		C_AddOns.EnableAddOn("Other1", G.guid)
		G.Reload()
		Press(G, "Keep my addons as they are now")
		G.Reload()
		eq(G.ns.window, nil, "nothing opens any more")
		G.Type("restore")
		eq(G.On().Other2, nil, "the command changes nothing")
		CheckLayout(G, "find, kept, real")
		Press(G, "Put the older selection back")
		for i = 1, 6 do eq(G.On()["Other" .. i], true, "back " .. i) end
	end)

	Test("with the real files: an error, its detail, a search from start to end", function()
		for _, locale in ipairs({ "enUS", "frFR" }) do
			Sample.Hook(nil)
			local addons = { { name = "Broken", title = "|cffff0000Broken|r One", version = "1.0" }, { name = "Lonely", needs = { "Missing" } }, { name = "Asleep", enabled = false } }
			for i = 1, 6 do addons[#addons + 1] = { name = "Other" .. i, version = "1" } end
			local G = NewGame({ addons = addons, locale = locale })
			G.Start()
			eq(G.ns.window, nil, "nothing opens")
			G.Error("Interface/AddOns/Broken/Main.lua:12: attempt to index a nil value", "[Interface/AddOns/Broken/Main.lua]:12: in function 'Go'")
			G.Wait(5)
			eq(Printed(G, "Broken One"), 1, "one line in the chat")
			eq(WhoBrokeItMinimapButton.mark:IsShown(), true, "mark")
			G.Type("")
			CheckLayout(G, "addons, real")
			local list = G.ns.window.pages.addons.list
			G.Click(Row(list, "Broken"))
			CheckLayout(G, "detail, real")
			eq(G.ns.window.pages.detail.errors.box.content:find("Main.lua:12", 1, true) ~= nil, true, "message")
			G.ns.OpenPage("detail", "Lonely")
			CheckLayout(G, "detail, not loaded")
			G.ns.OpenPage("report", "Broken")
			eq(G.ns.window.pages.report.box.content:find("Main.lua:12", 1, true) ~= nil, true, "report")
			eq(G.ns.window.pages.report.box.content:find("Secretname", 1, true), nil, "no name in the report")

			local before = G.On()
			G.Type("find")
			CheckLayout(G, "find, real")
			G.Click(G.ns.window.pages.find.buttons[1])
			for _ = 1, 60 do			-- "yes" only while Broken is on; at the end, the first choice each time
				if not G.ns.Finder.Prompt() then break end
				eq(G.ns.window.pages.find:IsVisible(), true, "open at each login")
				CheckLayout(G, "find, question")
				local state, buttons = G.ns.Finder.State(), G.ns.window.pages.find.buttons
				local asks = state and state.phase and #G.ns.Finder.Prompt().buttons > 2
				G.Click(buttons[asks and not G.On().Broken and 2 or 1])
				if not G.wantsReload then G.Wait(1) end
			end
			eq(G.ns.Finder.Prompt(), nil, "the search ends")
			local after = G.On()
			for name in pairs(before) do if name ~= "Broken" then eq(after[name], true, name .. " is back") end end
		end
	end)
end

Test("a search found late, after the login, opens too, once", function()
	local calm = Calm()
	calm.why = "unknown"
	local G, data, ns = Start(calm)
	G.Wait(5)
	eq(ns.window, nil, "nothing yet")
	ns.Send("WBI_FINDER") G.Wait(5)
	eq(ns.window, nil, "still not known")
	data.why, data.prompt = nil, Sample.LongPrompt()
	ns.Send("WBI_FINDER") G.Wait(5)
	eq(ns.IsPageShown("find"), true, "opened")
	ns.window:Hide()
	ns.Send("WBI_FINDER") G.Wait(5)
	eq(ns.window:IsShown(), false, "not again")
end)

Test("the history of an addon: after its problems, in grey", function()
	local calm = Calm()
	local v = calm.verdicts[1]
	v.errors = { { msg = "now one", last = 10, time = "2027-01-15 10:00:00" } }
	v.past = { { msg = "old one", last = 90, time = "2026-12-23 10:00:00" } }
	local G, _, ns = Start(calm)
	ns.OpenPage("detail", v.name)
	local rows = ns.window.pages.detail.errors.list.rows
	eq(rows[1].name:GetText(), "now one") eq(rows[2].name:GetText(), "Before: old one")
	Has(G, ns.window.pages.detail.errors.box, "now one")
end)

Test("/wbi report Name", function()
	local G, data, ns = Start()
	local v = data.verdicts[1]
	for _, name in ipairs({ v.name, ns.Addons.List()[1].title:lower() .. "  " }) do
		ns.OpenPage("addons")
		G.Type("report " .. name)
		eq(ns.window.pages.report.addon, v.name, name)
	end
	G.Type("report Nobody Here")
	eq(Printed(G, "no addon is called Nobody Here"), 1)
end)

Test("colored titles: nothing of the codes in the window and the chat; /wbi report takes the start of a name", function()
	Sample.Hook(nil)
	local addons = {
		{ name = "FlyAndForge", title = "|cff6FD3DBFly & Forge|r |cffCAA76Aby Blaeste|r", version = "1" },
		{ name = "PaperPlates", title = "|cff6FB4FFPaper Plates|r |cffCAA76Aby Blaeste|r" }, { name = "PaperPlates_Options", title = "|cff6FB4FFPaper Plates Options|r |cffCAA76Aby Blaeste|r" },
		{ name = "FishFry", title = "|cff88DDBBFishFry|r |cffcaa76aby GildedVellum" }, { name = "Off", title = "|TInterface\\X:16|t |cffff0000Never closed", enabled = false },
	}
	local G = NewGame({ only = true, addons = addons })
	G.Start()
	local ns = G.ns
	G.Error("Interface/AddOns/FlyAndForge/A.lua:1: x", "[Interface/AddOns/FlyAndForge/A.lua]:1: in main chunk")
	G.Wait(20)
	eq(Printed(G, "New problem with Fly & Forge by Blaeste."), 1, "chat")
	ns.OpenPage("addons")
	local list = ns.window.pages.addons.list
	for _, row in ipairs(list.rows) do
		if row:IsVisible() then eq(row.name:GetText():find("|", 1, true), nil, row.name:GetText()) end
	end
	Row(list, "Fly & Forge by Blaeste") Row(list, "FishFry by GildedVellum") Row(list, "Never closed")
	ns.OpenPage("detail", "FlyAndForge")
	eq(ns.window.pages.detail.title:GetText(), "Fly & Forge by Blaeste")
	for text, folder in pairs({ ["flyandforge"] = "FlyAndForge", ["Fly & Forge"] = "FlyAndForge", ["fly & forge by blaeste"] = "FlyAndForge", ["fly"] = "FlyAndForge",
		["Paper Plates"] = "PaperPlates", ["Paper Plates Opt"] = "PaperPlates_Options", ["|cff88DDBBFishFry|r"] = "FishFry", ["Who Broke It?"] = "!WhoBrokeIt" }) do
		ns.OpenPage("addons")
		G.Type("report " .. text)
		eq(ns.window.pages.report.addon, folder, text)
	end
	G.Type("report pap")
	eq(Printed(G, "several addons start with pap: Paper Plates by Blaeste, Paper Plates Options by Blaeste"), 1)
	G.Type("report %d[x")
	eq(Printed(G, "no addon is called %d[x"), 1)
end)

-- Blizzard's UIParent closes the windows of UISpecialFrames at PLAYER_ENTERING_WORLD, after PLAYER_LOGIN
Test("the page about a bad end is still open after the game closed the windows at the login", function()
	Sample.Hook(nil)
	local G = NewGame({ only = true, addons = {
		{ name = "!WhoBrokeIt_Check", onDemand = true, enabled = false }, { name = "!WhoBrokeIt_Flag", onDemand = true, enabled = false }, { name = "Old" } },
		first = function()
			local frame = CreateFrame("Frame")
			frame:RegisterEvent("PLAYER_ENTERING_WORLD")
			frame:SetScript("OnEvent", function()
				for _, name in ipairs(UISpecialFrames) do if _G[name] then _G[name]:Hide() end end
			end)
		end })
	G.Start() G.Wait(100) G.Quit() G.Start() G.Wait(100) G.Kill() G.Start()
	G.Wait(5)
	eq(G.ns.Crash.Last() ~= nil, true, "seen")
	eq(G.ns.IsPageShown("crash"), true, "still open")
	G.ns.window:Hide()
	G.Reload() G.Wait(5)
	eq(G.ns.IsPageShown("crash"), false, "once only")
end)

Test("the page about a bad end is noted as shown only if it could be seen", function()
	Sample.Hook(nil)
	local function Killed(atLoad)
		local isKilled
		local G = NewGame({ only = true, addons = {
			{ name = "!WhoBrokeIt_Check", onDemand = true, enabled = false }, { name = "!WhoBrokeIt_Flag", onDemand = true, enabled = false }, { name = "Old" } },
			first = function() if isKilled then atLoad() isKilled = false end end })
		G.Start() G.Wait(100) G.Quit() G.Start() G.Wait(100) G.Kill()
		isKilled = true
		G.Start()
		return G
	end
	local G = Killed(function() UIParent:Hide() end)		-- a film, or the interface hidden
	G.Wait(20)
	eq(G.db.ui.crashShown, nil, "not seen")
	UIParent:Show() G.Wait(10)
	eq(G.ns.IsPageShown("crash"), true, "later")
	eq(G.db.ui.crashShown, G.ns.Crash.Last().when, "seen")
	G.ns.window:Hide() G.Wait(30)
	eq(G.ns.IsPageShown("crash"), false, "once only")

	local wasOpen
	G = Killed(function()				-- closed at once by something else
		C_Timer.After(1.5, function() wasOpen = WhoBrokeItWindow:IsShown() WhoBrokeItWindow:Hide() end)
	end)
	eq(wasOpen, true)
	G.Wait(20)
	eq(G.db.ui.crashShown, nil, "too short to be read") eq(G.ns.IsPageShown("crash"), false, "but not twice in a session")
	G.Reload() G.Wait(5)
	eq(G.ns.IsPageShown("crash"), true, "again at the next load")
end)

Test("killed while the result of a search waited: the result first, then the page about the bad end", function()
	Sample.Hook(nil)
	local G = NewGame({ only = true, addons = {
		{ name = "!WhoBrokeIt_Check", onDemand = true, enabled = false }, { name = "!WhoBrokeIt_Flag", onDemand = true, enabled = false }, { name = "Old" }, { name = "Two" } } })
	G.Start() G.Wait(100) G.Quit() G.Start() G.Wait(100)
	G.ns.Finder.Start() G.Settle()
	for _ = 1, 20 do
		if G.ns.Finder.State().phase == "done" then break end
		G.ns.Finder.Answer(G.On().Old == true) G.Settle()
	end
	G.Wait(100) G.Kill() G.Start()
	eq(G.ns.IsPageShown("find"), true, "the result first") eq(G.db.ui.crashShown, nil)
	local buttons = G.ns.Finder.Prompt().buttons
	for _, b in ipairs(buttons) do if b.text:find("Keep everything", 1, true) then b.onClick() break end end
	eq(G.wantsReload, nil, "no reload") eq(G.ns.Finder.Prompt(), nil, "closed")
	G.Wait(5)
	eq(G.ns.IsPageShown("crash"), true, "then the bad end") eq(G.db.ui.crashShown, G.ns.Crash.Last().when)
end)
