-- sim/game.lua: a fake WoW with a memory, a disk and a server, to test the addon outside the game.
--
--   local G = NewGame({ addons = {...}, locale = "frFR", saved = {...} })     nothing is loaded yet
--   G.Start()          opens the game and logs in      G.Reload()     /reload
--   G.Logout()         to the characters (clean)       G.Quit()       closes the game (clean)
--   G.Kill()           the game dies: nothing is written. Then G.Start() again.
--   G.ns, G.db         the addon's private table and saved data, of the current session
--   G.Error(msg, stack)      a Lua error happens       G.Fire(event, ...)     G.Wait(seconds)
--   G.Click(widget)    runs OnClick, then does the reload it asked for
--   G.On()             { [addon] = true } for the addons enabled for this character, as the game will load them
--
-- options.addons = { { name=, title=, version=, interface=16001, needs={...}, optional={...}, onDemand=, enabled=true, elsewhere=,
--                      reason=, time={ [metric name]=n } }, ... } in loading order. The addon itself is added at the front.
-- options.saveNow = false: SaveAddOns() writes only at a clean end. The real answer is not known: test both.
local ROOT = ...
local ADDON = "!WhoBrokeIt"
local GUID = "Player-1-TESTER"
local METRICS = { "SessionAverageTime", "RecentAverageTime", "EncounterAverageTime", "LastTime", "PeakTime", "CountTimeOver1Ms",
	"CountTimeOver5Ms", "CountTimeOver10Ms", "CountTimeOver50Ms", "CountTimeOver100Ms", "CountTimeOver500Ms", "CountTimeOver1000Ms" }

local function Copy(v, seen)			-- what the game keeps in a SavedVariables file
	local kind = type(v)
	if kind ~= "table" then
		if kind == "function" or kind == "userdata" or kind == "thread" then error("SavedVariables can't keep a " .. kind, 0) end
		return v
	end
	if issecretvalue and issecretvalue(v) then error("a secret value was saved", 0) end
	seen = seen or {}
	if seen[v] then error("a table is saved inside itself", 0) end
	seen[v] = true
	local t = {}
	for k, x in pairs(v) do t[Copy(k, seen)] = Copy(x, seen) end
	seen[v] = nil
	return t
end

function NewGame(options)
	options = options or {}
	local G = { clock = 1000, played = 50000, printed = {}, disk = { saved = Copy(options.saved), states = {} }, guid = GUID,
		otherStates = {}, luaErrors = {}, reloads = 0 }
	local addons = { { name = ADDON, title = "|cffFF6FA3Who Broke It?|r |cffCAA76Aby Blaeste|r", version = "0.1.3", enabled = true } }
	for _, a in ipairs(options.addons or {}) do addons[#addons + 1] = a end
	G.addons = addons
	for _, a in ipairs(addons) do G.disk.states[a.name] = a.enabled ~= false end

	local states, timers, running, opened, loaded, loadedAt

	local function Find(id)
		if type(id) == "number" then return addons[id] end
		for _, a in ipairs(addons) do if a.name:lower() == tostring(id):lower() then return a end end
	end
	local function WhyNot(a, from, isNeeded)
		if a.reason then return a.reason end
		if not from[a.name] then return "DISABLED" end
		if (a.interface or 16001) ~= 16001 then return "INTERFACE_VERSION" end
		for _, need in ipairs(a.needs or {}) do
			local other = Find(need)
			if not other then return "DEP_MISSING" end
			local why = WhyNot(other, from, true)
			if why then return why:find("^DEP_") and why or "DEP_" .. why end
		end
		if a.onDemand and not isNeeded then return "DEMAND_LOADED" end
	end

	local function Globals(widgets)
		G.widgets = widgets
		G.Secret = widgets.MakeSecret
		function print(...) local t = { ... } for i = 1, #t do t[i] = tostring(t[i]) end G.printed[#G.printed + 1] = table.concat(t, " ") end
		function GetTime() return G.clock end
		function time(t)		-- time({ year=... }) reads a date back, in the same (UTC) clock as date()
			if not t then return 1800000000 + math.floor(G.clock) end
			local noon = os.time({ year = 2026, month = 1, day = 1, hour = 12 })
			return os.time({ year = t.year, month = t.month, day = t.day, hour = t.hour, min = t.min, sec = t.sec, isdst = false })
				+ os.time(os.date("*t", noon)) - os.time(os.date("!*t", noon))
		end
		function date(f, when) return os.date("!" .. (f or "%c"), when or time()) end
		function GetSessionTime() return G.clock - opened end
		function debugprofilestop() return G.clock * 1000 end
		function GetLocale() return options.locale or "enUS" end
		function GetBuildInfo() return "1.60.1", "70000", "Dec 1 2026", 16001 end
		function GetFramerate() return 60 end
		function UnitGUID() return G.guid end
		function UnitName() return "Tester", "Secretname" end
		function InCombatLockdown() return G.combat == true end
		function IsShiftKeyDown() return G.shift == true end
		function GetCursorPosition() return 500, 400 end
		function ReloadUI() G.wantsReload = true end
		C_UI = { Reload = ReloadUI }
		function RequestTimePlayed() G.askedPlayed = true end
		function StaticPopup_Show(name) G.popup = name end
		StaticPopupDialogs, SlashCmdList, UISpecialFrames = {}, {}, {}
		tinsert = table.insert
		strtrim = function(s) return (s:match("^%s*(.-)%s*$")) end
		C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = G.clock + delay, fn = fn } end }
		C_CVar = {
			GetCVar = function(n) return running.cvars[n] end,
			RegisterCVar = function(n, v) running.cvars[n] = running.cvars[n] or v or "0" end,
			SetCVar = function(n, v) if not running.cvars[n] then error("no CVar " .. n) end running.cvars[n] = tostring(v) return true end,
		}
		-- The error handlers, like the game: one at a time, each may call the one before
		local handler = function(msg) G.gameSaw = (G.gameSaw or 0) + 1 end
		function geterrorhandler() return handler end
		function seterrorhandler(fn) handler = fn end
		function debugstack() return G.stack or "" end
		function debuglocals() return "" end

		Enum = { AddOnEnableState = { None = 0, Some = 1, All = 2 }, AddOnProfilerMetric = {} }
		for i, m in ipairs(METRICS) do Enum.AddOnProfilerMetric[m] = i - 1 end
		local function Metric(name, id)
			local a = Find(name)
			return a and a.time and a.time[METRICS[id + 1]] or 0
		end
		C_AddOnProfiler = {
			IsEnabled = function() return options.noProfiler ~= true end,
			GetAddOnMetric = Metric,
			GetOverallMetric = function() return 1 end,
			GetApplicationMetric = function() return 16 end,
		}
		local function Turn(id, who, on)
			local a = Find(id)
			if not a then return end
			if who == nil then G.otherStates[a.name] = on			-- every character: the addon must never do that
			elseif who ~= G.guid then return end				-- an unknown name is ignored
			states[a.name] = on
		end
		C_AddOns = {
			GetNumAddOns = function() return #addons end,
			DoesAddOnExist = function(id) return Find(id) ~= nil end,
			GetAddOnInfo = function(id)
				local a = Find(id)
				if not a then return tostring(id), nil, nil, false, "MISSING", "INSECURE" end
				local why = WhyNot(a, states)
				-- As seen in game (2026-12-26): "" when nothing is wrong, never nil; on demand is said before disabled;
				-- off for this character but on for another one (elsewhere = true) = loadable, no reason
				if a.onDemand and why == "DISABLED" then why = "DEMAND_LOADED" end
				if a.elsewhere and why == "DISABLED" then why = nil end
				return a.name, a.title or a.name, "", why == nil, why or "", "INSECURE"
			end,
			GetAddOnMetadata = function(id, field)
				local a = Find(id)
				if field == "Version" then return a and a.version end
				if field == "Title" then return a and (a.title or a.name) end
				return a and a.meta and a.meta[field]
			end,
			GetAddOnInterfaceVersion = function(id) return Find(id) and Find(id).interface or 16001 end,
			GetAddOnDependencies = function(id) return unpack(Find(id) and Find(id).needs or {}) end,
			GetAddOnOptionalDependencies = function(id) return unpack(Find(id) and Find(id).optional or {}) end,
			IsAddOnLoaded = function(id) local a = Find(id) return a ~= nil and loaded[a.name] == true, a ~= nil and loaded[a.name] == true end,
			IsAddOnLoadOnDemand = function(id) return Find(id) and Find(id).onDemand == true end,
			IsAddonVersionCheckEnabled = function() return true end,
			GetAddOnEnableState = function(id, who)
				local a = Find(id)
				return a and states[a.name] and 2 or 0
			end,
			EnableAddOn = function(id, who) Turn(id, who, true) end,
			DisableAddOn = function(id, who) Turn(id, who, false) end,
			SaveAddOns = function() if options.saveNow ~= false then G.disk.states = Copy(states) end end,
		}
	end

	local function Load(isLogin)
		running = running or { cvars = {} }
		if not running.opened then running.opened = G.clock end
		opened, loadedAt = running.opened, G.clock
		for _, a in ipairs(addons) do if G.disk.states[a.name] == nil then G.disk.states[a.name] = true end end	-- just installed
		states, timers, loaded = Copy(G.disk.states), {}, {}
		G.wantsReload, G.askedPlayed, G.popup, G.inWorld = nil, nil, nil, true
		Globals(assert(loadfile(ROOT .. "/sim/widgets.lua"))())
		WhoBrokeItDB, WhoBrokeIt_OnCompartmentClick = nil, nil
		ErrorLogDB = nil
		G.ns = nil
		local list = {}
		for _, a in ipairs(addons) do if not WhyNot(a, states) then list[#list + 1] = a end end
		if options.first then			-- another addon that loads before ours, like !ErrorLog
			options.first(G)
		end
		if states[ADDON] then
			G.ns = {}
			for line in io.lines(ROOT .. "/" .. ADDON .. "/" .. ADDON .. ".toc") do
				line = line:gsub("[\r\n]", "")
				if line ~= "" and not line:find("^#") then
					local file = ROOT .. "/" .. ADDON .. "/" .. line:gsub("\\", "/")
					local fn, err = loadfile(file)
					if fn then fn(ADDON, G.ns)
					elseif options.only and err:find("cannot open") then		-- a file not written yet, in the test of one module
					else error(err, 0) end
				end
			end
			WhoBrokeItDB = Copy(G.disk.saved)
			loaded[ADDON] = true
			widgets = nil
			G.Fire("ADDON_LOADED", ADDON)
			G.db = WhoBrokeItDB
		end
		for _, a in ipairs(list) do
			if a.name ~= ADDON then
				loaded[a.name] = true
				if a.onLoad then a.onLoad(G) end
				G.Fire("ADDON_LOADED", a.name)
			end
		end
		G.Fire("PLAYER_LOGIN")
		G.Fire("PLAYER_ENTERING_WORLD", isLogin, not isLogin)
		G.Wait(3)
		if G.askedPlayed then G.Fire("TIME_PLAYED_MSG", math.floor(G.played), 10) end
		G.Wait(3)
	end

	local function CleanEnd(closing)
		G.Fire("PLAYER_LEAVING_WORLD")
		G.Fire("ADDONS_UNLOADING", closing == true)			-- before PLAYER_LOGOUT, as seen in game
		G.Fire("PLAYER_LOGOUT")
		G.disk.states = Copy(states)
		if G.ns then G.disk.saved = Copy(WhoBrokeItDB) end
		G.inWorld = false
	end

	function G.Start() if G.inWorld then error("the game is already open", 2) end Load(true) end
	function G.Reload() G.reloads = G.reloads + 1 CleanEnd() G.clock = G.clock + 5 G.played = G.played + 5 Load(false) end
	function G.Logout() CleanEnd() end
	-- late: seconds the server keeps the character in the world (28 in game, outside an inn)
	function G.Quit(late) CleanEnd(true) running = nil G.played = G.played + (late or 0) end
	function G.Kill() running, G.inWorld = nil, false end
	function G.Fire(event, ...) G.widgets.FireEvent(event, ...) end

	function G.Wait(seconds)
		local stop = G.clock + seconds
		G.played = G.played + (G.inWorld and seconds or 0)
		while true do
			local best
			for i, t in ipairs(timers or {}) do
				if t.at <= stop and (not best or t.at < timers[best].at) then best = i end
			end
			if not best then break end
			local t = table.remove(timers, best)
			G.clock = math.max(G.clock, t.at)
			t.fn()
		end
		G.clock = stop
	end

	function G.Error(msg, stack)
		G.stack = stack
		geterrorhandler()(msg)
		G.stack = nil
	end

	-- After a click or a command: the reload it asked for happens
	function G.Settle()
		if G.wantsReload then G.Reload() return true end
		return false
	end
	function G.Click(widget, button)
		if not widget:IsVisible() then error("a hidden button can't be clicked", 2) end
		widget:GetScript("OnClick")(widget, button or "LeftButton")
		return G.Settle()
	end
	function G.Type(text)			-- "/wbi something"
		SlashCmdList.WHOBROKEIT(text or "")
		return G.Settle()
	end
	function G.On()
		local t = {}
		for name, on in pairs(states) do if on then t[name] = true end end
		return t
	end
	-- Every text shown by a widget and what is inside it
	function G.Texts(widget)
		local found = {}
		local function Walk(one)
			if not one.shown then return end
			if one.text and one.text ~= "" then found[#found + 1] = one.text end
			if one.fontString then Walk(one.fontString) end
			for _, r in ipairs(one.regions) do Walk(r) end
			for _, c in ipairs(one.children) do Walk(c) end
		end
		Walk(widget)
		return table.concat(found, "\n")
	end
	-- The first visible button with this text
	function G.Button(widget, text)
		if not widget.shown then return end
		if widget.kind == "Button" and widget:GetText() == text then return widget end
		for _, c in ipairs(widget.children) do
			local b = G.Button(c, text)
			if b then return b end
		end
	end
	return G
end
return NewGame
