-- Crash.lua: did the last session of this character end badly, and what changed since the last healthy one?
--
-- Saved data are written only at a clean end, so they can't say it alone. Two means can, each with the same three functions:
--   Judge(me)      at the login: did the last session end badly? true, false, or nil = can't tell (yet). Then the seconds lost.
--   Remember(me)   after it: leave a mark, or ask what is needed, for this session
--   Close(me)      at a clean end
-- `me` is ns.db.chars[guid]. Which one is believed is decided by Crash.TRUST only.
-- What changed is a list of suspects, no more: a driver or a power cut looks the same.

local addonName, ns = ...

local Crash = {}
ns.Crash = Crash

-- The flag passed its test in game. The played time would only write in the chat at each login, for a weaker answer.
Crash.TRUST = { flag = true, played = false }		-- the flag decides when it can tell, else the played time

local FLAG, CHECK = addonName .. "_Flag", addonName .. "_Check"		-- two empty addons, shipped with this one
local CVAR = "WhoBrokeItSession"			-- lasts until the game closes; only recorded, to learn
local SMALL_GAP = 300					-- seconds. Seen in game: up to 28 after a clean end outside an inn
local MOST_SIGNALS = 20

-- ns.db.chars[guid] = {
--   healthy = { [name] = { on = true or false, version = text or nil } }		at the start of the last session that ended well
--   healthyAt = date	flagUsed = true: the flag was turned off at a clean end once
--   played = the server's total at the last clean end, or nil if it was not known
--   signals = { { time, flag, gap, cvar, open, search }, ... }		what each login saw
--   crash = { suspects, lost, when, unknown }		until Dismiss, or a login after a clean end
-- }
-- ns.db.lastOut = guid of the character of the last clean end
local me				-- nil until the login
local signal				-- what this login saw
local list				-- the addons of this session, like `healthy`
local wasTest				-- the session before this one was a test of the finder
local isHeld				-- the addons of this session are not the player's choice: a test, or not all back after it
local judged				-- a trusted means has spoken
local isRead = false			-- the flag was looked at


----------------------------------------------------------------
-- The two means
----------------------------------------------------------------
local Means = {}
Crash.Means = Means

-- An empty addon that is on during a session, off after a clean end. Still on at the login = bad end.
-- Seen in game on 2026-12-26: off after /reload, the characters, Exit Game and Alt+F4; on after Wow.exe was ended.
-- A second empty addon must always be off. If it is on, "Enable all" was used, and the flag proves nothing.
Means.flag = {}

local function IsOn(name)			-- true, false, or nil when it can't be read
	local guid = ns.Me()
	if not guid or not ns.Readable(ns.Game("C_AddOns.DoesAddOnExist", name)) then return end
	local state = ns.Readable(ns.Game("C_AddOns.GetAddOnEnableState", name, guid))
	if type(state) == "number" then return state > 0 end
end

local function TurnFlag(on)
	local guid = ns.Me()
	if IsOn(FLAG) == nil or IsOn(CHECK) == nil then return end
	ns.Game(on and "C_AddOns.EnableAddOn" or "C_AddOns.DisableAddOn", FLAG, guid)
	ns.Game("C_AddOns.DisableAddOn", CHECK, guid)
	ns.Game("C_AddOns.SaveAddOns")
end

function Means.flag.Judge(me)
	local flag, check = IsOn(FLAG), IsOn(CHECK)
	if flag == nil or check == nil or check or not me.flagUsed then return end		-- not used yet: how it is says nothing
	return flag
end

function Means.flag.Remember()
	TurnFlag(true)
end

function Means.flag.Close(me)
	TurnFlag(false)
	me.flagUsed = IsOn(FLAG) == false and IsOn(CHECK) == false or nil
end


-- The time counted by the server, against the one saved at the last clean end.
-- Asking for it writes two lines in the chat, so it is asked only when this means is trusted.
-- If the player types /played, it is recorded anyway.
Means.played = {}
local total, totalAt			-- what the server said, and when
local startedAt, before			-- when this session began, and the total saved by the one before

function Means.played.Judge(me)
	if not startedAt then startedAt, before = GetTime(), me.played end
	if not total or not before then return end
	local gap = total - (totalAt - startedAt) - before
	return gap > SMALL_GAP, math.max(0, math.floor(gap))
end

function Means.played.Remember()
	if Crash.TRUST.played then ns.Game("RequestTimePlayed") end
end

function Means.played.Close(me)
	me.played = total and math.floor(total + GetTime() - totalAt) or nil
end


----------------------------------------------------------------
-- What changed
----------------------------------------------------------------
local function ReadAddons()
	local installed = ns.Finder and ns.Finder.Installed()
	if not installed then return end
	local addons = {}
	for _, one in ipairs(installed) do
		local version = ns.Readable(ns.Game("C_AddOns.GetAddOnMetadata", one.name, "Version"))
		addons[one.name] = { on = one.on, version = version, title = one.title }
	end
	return addons
end


local function Suspects()
	local found = {}
	for name, now in pairs(list or {}) do
		local old = me.healthy and me.healthy[name]
		if now.on and me.healthy then
			local change = not old and "new" or not old.on and "enabled" or old.version ~= now.version and "updated"
			if change then
				found[#found + 1] = { name = name, title = now.title, change = change, from = old and old.version, to = now.version }
			end
		end
	end
	table.sort(found, function(a, b) return a.name < b.name end)
	return found
end


-- Asked at the login, and again when the played time comes
local function Judge()
	local bad, lost
	local flag = Means.flag.Judge(me)
	local played, gap = Means.played.Judge(me)
	if not isRead then isRead, signal.flag = true, flag end		-- only as it was at the login, even "can't tell": we turn it on after
	signal.gap = gap
	if Crash.TRUST.flag then bad = signal.flag end
	-- The game never closed and this character's end was clean: the flag was touched. Another character's end says nothing.
	if bad and signal.cvar == "2" and ns.db.lastOut == ns.Me() then bad = nil end
	if bad == nil and Crash.TRUST.played then bad = played end
	lost = gap
	if not bad or wasTest then return end				-- the finder comes back by itself after a kill
	if judged then								-- already said: only the time lost is new
		me.crash = me.crash and judged
		judged.lost = lost
	else
		judged = { suspects = Suspects(), lost = lost, when = time(), unknown = not me.healthy or nil }
		me.crash = judged
	end
	ns.Send("WBI_CRASH")
	ns.Changed()
end


----------------------------------------------------------------
-- The session
----------------------------------------------------------------
local tries, entered, wasReload = { 1, 4, 15 }, false, false

local function Record()				-- a reload is always a clean end: nothing to learn
	if not entered or wasReload then return end
	if signal.flag == false and not judged then me.crash = nil end		-- the last session went well: the older one is no news
	if type(me.signals) ~= "table" then me.signals = {} end
	table.insert(me.signals, signal)
	while #me.signals > MOST_SIGNALS do table.remove(me.signals, 1) end
end


local function Begin()
	if me then return end
	local guid = ns.Me()
	if type(guid) ~= "string" then				-- the character can't be read yet
		local wait = table.remove(tries, 1)
		if wait then C_Timer.After(wait, Begin) end
		return
	end
	if type(ns.db.chars[guid]) ~= "table" then ns.db.chars[guid] = {} end
	me = ns.db.chars[guid]
	if ns.Finder then wasTest, isHeld = ns.Finder.AtLogin() end
	list = ReadAddons()

	ns.Game("C_CVar.RegisterCVar", CVAR, "0")
	signal = {
		time = ns.Date(),
		cvar = ns.Readable(ns.Game("C_CVar.GetCVar", CVAR)),		-- "0": the game was just opened, "1": bad end, "2": clean end
		open = ns.Readable(ns.Game("GetSessionTime")),
		search = wasTest or nil,
	}
	Judge()
	ns.Game("C_CVar.SetCVar", CVAR, "1")
	for _, means in pairs(Means) do means.Remember(me) end
	Record()
end

ns.On("PLAYER_LOGIN", Begin)

ns.On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
	if entered then return end				-- the others are loading screens
	entered, wasReload = true, isReload
	if me then Record() end
end)


ns.On("TIME_PLAYED_MSG", function(seconds)
	seconds = ns.Readable(seconds)
	if not me or type(seconds) ~= "number" then return end
	local isFirst = not total
	total, totalAt = seconds, GetTime()
	if isFirst then Judge() end
end)


ns.On("PLAYER_LOGOUT", function()
	if not me then return end
	if list and not isHeld then
		me.healthy, me.healthyAt = {}, ns.Date()
		for name, one in pairs(list) do me.healthy[name] = { on = one.on, version = one.version } end
	end
	for _, means in pairs(Means) do means.Close(me) end
	ns.Game("C_CVar.SetCVar", CVAR, "2")
	ns.db.lastOut = ns.Me()
end)


----------------------------------------------------------------
-- What the windows may call
----------------------------------------------------------------
-- nil, or { suspects = { { name, title, change, from, to } }, lost, when, unknown }. No suspect: nothing changed,
-- or, if unknown is true, there is no healthy session to compare with.
function Crash.Last()
	if not Crash.TRUST.flag and not Crash.TRUST.played then return end
	return me and me.crash
end


function Crash.Dismiss()
	if not me then return end
	me.crash = nil
	ns.Changed()
end
