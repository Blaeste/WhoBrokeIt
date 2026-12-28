-- sample.lua: made-up answers of the other files (Verdict, Finder, Crash...), for tests/test_ui.lua and sim/render.lua.
--
--   local Sample = dofile(ROOT .. "/sim/sample.lua")
--   Sample.Hook(data)      from now on, each start of the game gets these answers instead of the real ones
--   Sample.Hook(nil)       the real ones again
--
-- data = { blind = true or a name, kept = a prompt, trust = { flag=, played= }, refuses = "unknown",
--          verdicts = {...}, others = {...}, prompt = {...} or nil, why = "unknown", crash = {...} or nil, cannotStart = "why" or nil, calls = {} }
-- It can change while the game runs. data.calls counts what the windows asked for: calls.Start, calls.Restore, ...
local Sample = {}

local RANK = { broken = 1, blocked = 2, suspect = 3, noload = 4, heavy = 5, fine = 6, off = 7 }

local function Install(ns, data)
	data.calls = data.calls or {}
	data.trust = data.trust or { flag = true, played = false }
	local function Put(name, functions)
		ns[name] = ns[name] or {}
		for key, fn in pairs(functions) do ns[name][key] = fn end
	end
	local function Called(name) return function(...) data.calls[name] = (data.calls[name] or 0) + 1 data.last = ... end end

	local function Find(name)
		for _, v in ipairs(data.verdicts) do if v.name == name then return v end end
	end
	ns.Verdict = Find
	ns.Verdicts = function()
		table.sort(data.verdicts, function(a, b)
			if a.state ~= b.state then return RANK[a.state] < RANK[b.state] end
			return a.title < b.title
		end)
		return data.verdicts
	end
	ns.Summary = function()
		local summary = { broken = 0, blocked = 0, suspect = 0, noload = 0, heavy = 0, fine = 0, off = 0 }
		for _, v in ipairs(data.verdicts) do summary[v.state] = summary[v.state] + 1 end
		return summary
	end
	ns.OtherErrors = function() return data.others or {} end
	ns.Report = function(name) return "Who Broke It? report\n" .. (name or "everything") .. (data.report or "") end
	Put("Errors", { List = function() return {} end, Clear = Called("Clear"), Blind = function() return data.blind end })
	Put("Addons", {
		List = function()
			local list = {}
			for i, v in ipairs(data.verdicts) do list[i] = { name = v.name, title = v.title, plain = v.plain or v.title, enabled = v.state ~= "off" } end
			return list
		end,
		Get = function(name)
			local v = Find(name)
			return v and { name = name, title = v.title, plain = v.plain or v.title, version = v.version }
		end,
	})
	Put("Finder", {
		State = function() return data.prompt and { phase = "test" } or nil end,
		Prompt = function() return data.prompt, data.why end,
		CanStart = function() return data.cannotStart == nil, data.cannotStart, not data.cannotStart and 10 or nil end,
		Start = Called("Start"), Kept = function() return data.kept and { started = "2026-12-20 20:00:00", names = {} } end, KeptPrompt = function() return data.kept end,
		Restore = function() if data.refuses then return false, data.refuses end if data.prompt then Called("Restore")() return true end return false end, Answer = Called("Answer"),
	})
	Put("Crash", {
		TRUST = data.trust,
		Last = function() return data.crash end,
		Dismiss = function() data.crash = nil Called("Dismiss")() end,
	})
end

local realLoadfile = loadfile
function Sample.Hook(data)
	loadfile = realLoadfile
	if not data then return end
	function loadfile(path)
		local fn, err = realLoadfile(path)
		if not (fn and path:find("UI/Kit.lua", 1, true)) then return fn, err end
		return function(addonName, ns)		-- just before the windows, after the real files
			Install(ns, data)
			return fn(addonName, ns)
		end
	end
end


----------------------------------------------------------------
-- A big interface: 70 addons, the long texts of a real one
----------------------------------------------------------------
local STACK = "[Interface/AddOns/QuestHelperDeluxe/Modules/Tracker/TrackerLineBuilder.lua]:1482: in function 'UpdateObjectiveLine'\n"
	.. "[Interface/AddOns/QuestHelperDeluxe/Modules/Tracker/TrackerLineBuilder.lua]:911: in function <...rDeluxe/Modules/Tracker/TrackerLineBuilder.lua:870>\n"
	.. "[C]: in function 'xpcall'\n[Interface/AddOns/QuestHelperDeluxe/Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua]:109: in function <...>\n"

local function Entry(i, sort, addon, msg)
	return { kind = sort == "blocked" and "blocked" or "error", sort = sort, addon = addon, msg = msg, stack = STACK:rep(3),
		time = ("2026-12-26 2%d:4%d:10"):format(i % 4, i % 10), last = 1800000000 + i, count = i * i }
end

function Sample.Big(isFrench)
	local broken, advice = "It made 3 errors since its last update, the last one today at 22:40.",
		"Update it. If the errors come back, copy the report below its page: the author needs it to repair the addon."
	if isFrench then
		broken = "Il a fait 3 erreurs depuis sa dernière mise à jour, dont la dernière aujourd'hui à 22h40 : certaines de ses fonctions ne marchent sans doute plus."
		advice = "Mets-le à jour. Si les erreurs reviennent, copie le rapport et colle-le dans les commentaires de sa page : l'auteur en a besoin pour réparer. "
			.. "En attendant, tu peux le désactiver dans la liste des addons de l'écran des personnages, le reste de ton interface n'en a pas besoin."
	end
	local errors = {}
	for i = 1, 8 do
		errors[i] = Entry(i, "broken", "QuestHelperDeluxe", "Interface/AddOns/QuestHelperDeluxe/Modules/Tracker/TrackerLineBuilder.lua:1" .. i
			.. "82: attempt to index field 'objectiveLine' (a nil value) |cffff0000")
	end
	local blocked = { Entry(1, "blocked", "RaidFramesPlus", "[ADDON_ACTION_BLOCKED] AddOn 'RaidFramesPlus' tried to call the protected function 'Frame:SetPoint()'.") }
	blocked[1].func = "Frame:SetPoint()"
	local verdicts = {
		{ name = "QuestHelperDeluxe", title = "|cff33ff99Quest Helper|r Deluxe |cffffffffForever Edition, Unofficial Continuation|r", plain = "Quest Helper Deluxe",
			version = "v12.4.1-release-3-g55aa", state = "broken", text = broken, advice = advice, errors = errors, count = 204 },
		{ name = "RaidFramesPlus", title = "RaidFramesPlus", version = "2.0", state = "blocked", advice = advice, errors = blocked, count = 1,
			text = isFrench and "Le jeu a bloqué une de ses actions en combat : un bouton ou un cadre n'a peut-être pas réagi." or "The game blocked one of its actions in combat." },
		{ name = "BagSorter", title = "Bag Sorter", state = "noload", errors = {}, count = 0, advice = isFrench and "Installe LibExtra-2.0, ou désactive cet addon." or "Install LibExtra-2.0, or turn this addon off.",
			text = isFrench and "Il ne se charge pas : il a besoin de LibExtra-2.0, qui n'est pas installé." or "It does not load: it needs LibExtra-2.0, which is not installed." },
		{ name = "DamageGraphs", title = "Damage Graphs", version = "8", state = "heavy", errors = {}, count = 0, advice = isFrench and "Désactive ce dont tu ne te sers pas dans ses options." or "Turn off what you don't use in its options.",
			text = isFrench and "Il fait saccader le jeu : 14 images lentes par minute." or "It makes the game stutter: 14 slow frames per minute." },
	}
	for i = 1, 60 do
		verdicts[#verdicts + 1] = { name = "Good" .. i, title = ("Good Addon %02d"):format(i), version = "1." .. i, state = "fine", errors = {}, count = 0,
			text = isFrench and "Rien à signaler." or "Nothing seen." }
	end
	for i = 1, 6 do
		verdicts[#verdicts + 1] = { name = "Off" .. i, title = "Sleeping Addon " .. i, state = "off", errors = {}, count = 0, text = isFrench and "Désactivé." or "Turned off." }
	end
	table.insert(verdicts, 3, { name = "MapPins", title = "Map Pins", version = "3.2", state = "suspect", errors = { Entry(2, "broken", "MapPins", "Interface/AddOns/MapPins/Pins.lua:88: attempt to call a nil value") }, count = 4,
		text = isFrench and "Sans doute la cause d'une erreur, vue 4 fois, la dernière fois le 2026-12-26." or "Probably the cause of an error, seen 4 times, the last time on 2026-12-26.", advice = advice })
	return { verdicts = verdicts, report = "\n" .. errors[1].msg:gsub("|", "||") .. "\n" .. STACK:rep(6), others = {
		Entry(1, "typed", nil, "[string \"/run foo.bar()\"]:1: attempt to index global 'foo' (a nil value)"),
		Entry(2, "blizzard", nil, "Interface/AddOns/Blizzard_ChatFrameBase/Mainline/ChatFrame.lua:4021: attempt to compare a secret value with a number, in a place that nobody can repair"),
		Entry(3, "typed", nil, "[string \"/dump x\"]:1: unexpected symbol near '='"),
	} }
end

function Sample.LongPrompt(isFrench)
	local names = {}
	for i = 1, 70 do names[i] = "Addon With A Long Name " .. i end
	return {
		title = isFrench and "Le problème est-il toujours là avec cette moitié de tes addons ?" or "Is the problem still there with this half of your addons?",
		text = (isFrench and "Fais ce qui déclenche le problème, puis réponds. Encore environ 5 rechargements.\n\nAddons allumés : " or
			"Do what causes the problem, then answer. About 5 reloads left.\n\nAddons turned on: ") .. table.concat(names, ", ") .. ".",
		buttons = {
			{ text = isFrench and "Oui, le problème est toujours là" or "Yes, the problem is still there", onClick = function() end, main = true },
			{ text = isFrench and "Non, tout va bien maintenant" or "No, everything is fine now", onClick = function() end, main = true },
			{ text = isFrench and "Je ne sais pas, refaire cet essai" or "I'm not sure, try this again", onClick = function() end },
			{ text = isFrench and "Arrêter et remettre tous mes addons comme avant" or "Stop, and put all my addons back as before", onClick = function() end },
		},
	}
end

function Sample.Kept(isFrench)
	return { title = isFrench and "Une ancienne sélection est encore là" or "An older selection is still saved",
		text = isFrench and "Elle date du 20 décembre, avant ta dernière recherche. 12 addons étaient dans un autre état." or "It is from December 20, before your last search. 12 addons were in another state.",
		buttons = {
			{ text = isFrench and "Remettre cette sélection" or "Put this selection back", onClick = function() end },
			{ text = isFrench and "L'oublier et garder mes addons comme maintenant" or "Forget it, and keep my addons as they are now", onClick = function() end },
		} }
end

function Sample.Crash()
	return { lost = 2520, when = 1800000000, suspects = {
		{ name = "QuestHelperDeluxe", title = "|cff33ff99Quest Helper|r Deluxe |cffffffffForever Edition, Unofficial Continuation|r", change = "updated", from = "v12.4.0-release-1", to = "v12.4.1-release-3-g55aa" },
		{ name = "BagSorter", title = "Bag Sorter", change = "new" },
		{ name = "DamageGraphs", title = "Damage Graphs", change = "enabled" },
		{ name = "RaidFramesPlus", title = "RaidFramesPlus", change = "updated" },
	} }
end

return Sample
