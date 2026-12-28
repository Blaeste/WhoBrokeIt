-- Capture.lua: keeps the Lua errors and the blocked actions, from the moment this file is read.
-- Replaces !ErrorLog, and takes its entries once.
--
-- ns.Errors.List()		the entries, the last seen first (a new list; the entries are the saved ones: don't change them)
-- ns.Errors.Clear()
-- ns.Errors.Blind()	nil, or the name of the addon that keeps the errors for itself (true: unknown): none is seen here then
-- event WBI_ERROR(entry, isNew)	a moment after the error, never from inside it, at most once per second for an entry
--
-- entry = { kind = "error"|"blocked"|"forbidden", msg, stack, addon, time = "YYYY-MM-DD HH:MM:SS" (last), session (same format),
--	count, first (date), last (time as a number), version (of the addon, the last time; the count starts again when it changes), func (blocked action),
--	sort, sure = true|nil, old = true if it comes from !ErrorLog and was not seen since: then its version is not known,
--	who = guid of the last character that saw it, quiet = its sessions of 10 minutes or more since, with the addon loaded }		addon and sort: see Sort.lua
--
-- An error may come back at every frame: it is looked up by its message before anything is built.

local addonName, ns = ...

-- Ours, before another addon makes the global ones do nothing
local geterrorhandler, seterrorhandler = geterrorhandler, seterrorhandler

local MAX = 300					-- entries kept
local MAX_MSG, MAX_STACK = 2000, 6000	-- letters kept
local MAX_INSTALLS = 5			-- tries. another addon may take our place forever: don't fight
local LONG_SESSION = 600		-- seconds. A shorter one doesn't say that an error is gone
local HIDDEN = "(the game keeps this message secret)"

ns.Errors = {}

local entries = {}				-- before the saved data is there: what we already caught
local byKey = {}				-- [key] = entry
local session = ns.Date()
local sessionCount = {}			-- [entry] = times seen since the start of this session
-- Messages that name no file, in this second: [message] = { entry, n = times }. The stack is read once in 10 for them, not
-- each time: two addons may say the same thing
local vague, vagueAt = {}, 0
local sent = {}					-- [entry] = { at = when, waiting = bool, isNew = bool }


----------------------------------------------------------------
-- Finding an entry
----------------------------------------------------------------
-- The same error with other numbers ("item 1234 not found") is the same error; the line in the file still counts
local function WithoutNumbers(msg)
	local place, rest = msg:match("^([^\n]-:%d+: )(.*)$")
	return (place or "") .. (rest or msg):gsub("0x%x+", "#"):gsub("%d+", "#")
end

-- A message without a file ("division by zero") may come from anywhere: the addon is a part of the key
local function NamesPlace(msg)
	return msg:find("%.%a+[^\n]?[^\n]?:%d+: ") ~= nil or msg:find("tainted by '", 1, true) ~= nil
end

local function LongKey(kind, msg, addon)
	return kind .. "\n" .. WithoutNumbers(msg) .. (NamesPlace(msg) and "" or "\n" .. addon)
end

local function AddKeys(entry)
	byKey[LongKey(entry.kind, entry.msg, entry.addon or "?")] = entry
	if NamesPlace(entry.msg) then byKey[entry.msg] = entry end
end


----------------------------------------------------------------
-- Telling the others: later, because an error of theirs inside the error handler would be lost
----------------------------------------------------------------
local function Tell(entry, isNew)
	local s = sent[entry]
	if not s then s = {} sent[entry] = s end
	s.isNew = s.isNew or isNew
	if s.waiting or not ns.db then return end
	s.waiting = true
	C_Timer.After(s.at and math.max(0, s.at + 1 - GetTime()) or 0, function()
		s.waiting, s.at = false, GetTime()
		if sent[entry] ~= s then return end			-- cleared meanwhile
		local new = s.isNew or false
		s.isNew = nil
		ns.Send("WBI_ERROR", entry, new)
		ns.Changed()
	end)
end


----------------------------------------------------------------
-- Recording
----------------------------------------------------------------
local function VersionOf(addon)
	return ns.Readable(ns.Game("C_AddOns.GetAddOnMetadata", addon, "Version"))
end


local function Forget(entry)
	sent[entry], sessionCount[entry] = nil, nil
	for key, e in pairs(byKey) do if e == entry then byKey[key] = nil end end
	for msg, one in pairs(vague) do if one.entry == entry then vague[msg] = nil end end
end

-- The oldest of the addon that has the most: one that makes a new message each time can't erase the others
local function DropOldest()
	while #entries > MAX do
		local counts, most, oldest = {}, 0, nil
		for _, e in ipairs(entries) do
			local n = (counts[e.addon or "?"] or 0) + 1
			counts[e.addon or "?"], most = n, math.max(most, n)
		end
		for i, e in ipairs(entries) do
			if counts[e.addon or "?"] == most and (not oldest or (e.last or 0) < (entries[oldest].last or 0)) then oldest = i end
		end
		Forget(table.remove(entries, oldest))
	end
end


-- It was history, so nobody expects it any more: it is told like a new one. Asked once per session, an error may be at each frame.
local function WasPast(entry)
	return entry.old == true or entry.session ~= session and ns.WhyPast ~= nil and ns.WhyPast(entry) ~= nil
end


local function SeenAgain(entry)
	local now = time()
	local wasPast = WasPast(entry)
	entry.quiet = nil
	if entry.old then			-- it was history. Now it is a problem of this version, counted from here
		entry.old, entry.count, entry.first, entry.session = nil, 0, ns.Date(now), nil
	end
	if entry.session ~= session then
		local version = VersionOf(entry.addon)
		-- What the old version did says nothing about the new one
		if entry.version and version and entry.version ~= version then entry.count, entry.first = 0, ns.Date(now) end
		entry.session, entry.version = session, version
	end
	entry.count = (entry.count or 0) + 1
	sessionCount[entry] = (sessionCount[entry] or 0) + 1
	if entry.last ~= now then entry.last, entry.time = now, ns.Date(now) end
	Tell(entry, wasPast)
end


-- The stack without what is only there because of us
local function Stack()
	local stack = debugstack and ns.Readable(debugstack(1, 30, 12))
	if type(stack) ~= "string" then return end
	while true do
		local line, rest = stack:match("^([^\n]*)\n(.*)$")
		if not line or not (line:find("!WhoBrokeIt/Capture.lua", 1, true) or line == "[C]: in function 'pcall'") then break end
		stack = rest
	end
	return stack:sub(1, MAX_STACK)
end


-- stack: only when somebody else has read it
local function Record(kind, msg, addon, func, stack)
	local known = byKey[msg]			-- only the messages that name their place are there as they are
	if known and known.kind == kind then return SeenAgain(known) end

	local key = (addon or NamesPlace(msg)) and LongKey(kind, msg, addon)
	known = key and byKey[key]
	if known then return SeenAgain(known) end

	local one
	if not key then
		local now = time()
		if vagueAt ~= now then vague, vagueAt = {}, now end
		one = vague[msg] or { n = 0 }
		vague[msg], one.n = one, one.n + 1
		if one.entry and one.n % 10 ~= 0 then return SeenAgain(one.entry) end
	end

	local new = { kind = kind, msg = msg, addon = addon, func = func, stack = stack or Stack() }
	local sure
	new.sort, new.addon, sure = ns.Sort(new)
	new.sure = sure or nil
	if not key then
		known = byKey[LongKey(kind, msg, new.addon)]
		one.entry = known or new
		if known then return SeenAgain(known) end
	end

	entries[#entries + 1] = new
	AddKeys(new)
	new.count, new.first = 0, ns.Date()
	new.session, new.version = session, VersionOf(new.addon)
	SeenAgain(new)
	Tell(new, true)
	DropOldest()
end


local function RecordError(msg, stack)
	if ns.IsSecret(msg) then msg = HIDDEN end
	if type(msg) ~= "string" then msg = tostring(msg) end
	if ns.IsSecret(msg) or type(msg) ~= "string" then msg = HIDDEN end
	if #msg > MAX_MSG then msg = msg:sub(1, MAX_MSG) end
	Record("error", msg, nil, nil, stack and stack:sub(1, MAX_STACK))
end


----------------------------------------------------------------
-- The error handler. The one that was there is always called: the game's window, or another addon.
----------------------------------------------------------------
local installed, tries = nil, 0
local inside = false			-- our second handler is already dealing with this error
local blind = nil				-- see ns.Errors.Blind
local viaGrabber = false		-- BugGrabber tells us its errors

local function Install()
	if type(geterrorhandler) ~= "function" or type(seterrorhandler) ~= "function" or tries >= MAX_INSTALLS then return false end
	local before = geterrorhandler()
	local running = false
	local handler
	if tries == 0 then
		-- "return before()" leaves no line of ours in the stack that the game's window or BugGrabber shows
		handler = function(msg, ...)
			blind, viaGrabber = nil, false
			if not inside then pcall(RecordError, msg) end
			if before then return before(msg, ...) end
		end
	else
		handler = function(msg, ...)
			if running then return end		-- the one before calls us back: a loop
			running = true
			blind, viaGrabber = nil, false
			local first = not inside
			if first then
				inside = true
				pcall(RecordError, msg)
			end
			if before then pcall(before, msg, ...) end
			running = false
			if first then inside = false end
		end
	end
	tries = tries + 1
	pcall(seterrorhandler, handler)
	if geterrorhandler() ~= handler then return false end
	installed = handler
	return true
end


-- BugGrabber, loaded before us, keeps the errors for itself: it calls no other handler and makes seterrorhandler
-- do nothing. But it announces each error it stores, and gives it by its id. Not all: it drops the secret ones,
-- and the ones above 10 per second.
local function AskGrabber()
	if viaGrabber then return true end
	local grabber = BugGrabber
	if type(grabber) ~= "table" or type(grabber.GetErrorByID) ~= "function" or type(EventRegistry) ~= "table" then return false end
	local ok = pcall(EventRegistry.RegisterCallback, EventRegistry, "BugGrabber.BugGrabbed", function(_, id)
		if not viaGrabber then return end
		pcall(function()
			local e = grabber:GetErrorByID(id)
			local msg = e and ns.Readable(e.message)
			-- The blocked actions: we have them ourselves. The warnings are not errors.
			if type(msg) ~= "string" or msg:find("^%[ADDON_ACTION_") or msg:find("^LUA_WARNING") then return end
			RecordError(msg, ns.Readable(e.stack) or "")
		end)
	end, ns.Errors)
	viaGrabber = ok
	return ok
end


-- Another addon took the place, maybe without calling us: go in front again. It is called by us then, and an
-- error it passes back to our first handler is not counted twice.
local function StayInFront()
	if type(geterrorhandler) == "function" and installed and geterrorhandler() == installed or Install() or AskGrabber() then
		blind = nil
	else
		-- Ours was accepted once: the one in front calls the one before, like nearly all of them
		blind = type(BugGrabber) == "table" and "BugGrabber" or not installed or nil
	end
end

StayInFront()
ns.On("PLAYER_LOGIN", StayInFront)
ns.On("PLAYER_ENTERING_WORLD", StayInFront)


-- nil, or the addon that keeps the errors for itself (true when we don't know its name): then none is seen here,
-- and "no error" means nothing
function ns.Errors.Blind() return blind end


----------------------------------------------------------------
-- Blocked actions. Own frame: ns.On waits for the saved data
----------------------------------------------------------------
local BLOCKED = { ADDON_ACTION_BLOCKED = "blocked", ADDON_ACTION_FORBIDDEN = "forbidden",
	MACRO_ACTION_BLOCKED = "blocked", MACRO_ACTION_FORBIDDEN = "forbidden" }

-- The code typed by the player (/run, macro) has a name of its own, which is not an addon
local function BlockedText(addon, func)
	if addon == "*** ForceTaint_Strong ***" then addon = "-" end
	return (addon == "-" and "A macro or a command" or addon) .. " tried to call " .. func, addon, func
end

local function RecordBlocked(event, addon, func)
	if event:find("^MACRO") then addon, func = "-", addon end		-- no addon here: the action comes first
	addon, func = ns.Readable(addon), ns.Readable(func)
	Record(BLOCKED[event], BlockedText(type(addon) == "string" and addon or "?", type(func) == "string" and func or "UNKNOWN()"))
end

local frame = CreateFrame("Frame")
for event in pairs(BLOCKED) do pcall(frame.RegisterEvent, frame, event) end
frame:SetScript("OnEvent", function(_, event, ...) pcall(RecordBlocked, event, ...) end)


----------------------------------------------------------------
-- The saved data
----------------------------------------------------------------
-- What we caught before the saved data came joins it
local function Load()
	local early = entries
	entries, byKey, vague = ns.db.errors, {}, {}
	for i = #entries, 1, -1 do
		local e = entries[i]
		if type(e) == "table" and type(e.msg) == "string" and type(e.kind) == "string" then AddKeys(e) else table.remove(entries, i) end
	end
	for _, e in ipairs(early) do
		local known = byKey[LongKey(e.kind, e.msg, e.addon)]
		if known then
			local wasPast = WasPast(known)
			if known.old or known.version and e.version and known.version ~= e.version then known.count, known.first = 0, e.first end
			known.old, known.quiet = nil, nil
			known.count = (known.count or 0) + e.count
			known.last, known.time, known.session, known.version = e.last, e.time, e.session, e.version
			sessionCount[known], sessionCount[e], sent[e] = sessionCount[e], nil, nil
			Tell(known, wasPast)
		else
			entries[#entries + 1] = e
			AddKeys(e)
			Tell(e, true)
		end
	end
	DropOldest()
end


local function ToTime(text)
	local y, mo, d, h, mi, s = tostring(text):match("^(%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)$")
	return y and time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi), sec = tonumber(s) })
end


-- The entries of !ErrorLog, once. It loads before us: its data is there, with the errors of this session already in it.
local function Import()
	if ns.db.imported.ErrorLog or type(ErrorLogDB) ~= "table" or type(ErrorLogDB.errors) ~= "table" then return end
	local counted = {}
	for _, old in ipairs(ErrorLogDB.errors) do
		local msg = type(old) == "table" and ns.Readable(old.msg)
		local last = msg and ToTime(old.time)
		if type(msg) == "string" and type(old.kind) == "string" and last then
			local e = { kind = old.kind, msg = msg:sub(1, MAX_MSG), stack = ns.Readable(old.stack), time = old.time, first = old.time,
				session = old.session, count = tonumber(old.count) or 1, last = last, old = true }
			if type(e.stack) == "string" then e.stack = e.stack:sub(1, MAX_STACK) else e.stack = nil end
			local name, func = msg:match("^(.-) a tent.- d'appeler (.*)$")
			if e.kind ~= "error" and name then e.msg, e.addon, e.func = BlockedText(name, func) end		-- our words
			local sure
			e.sort, e.addon, sure = ns.Sort(e)
			e.sure = sure or nil

			local known = byKey[LongKey(e.kind, e.msg, e.addon)]
			if known then
				-- Both of us counted this session's errors: once is enough
				local both = 0
				if sessionCount[known] and not counted[known] and e.time >= session then
					counted[known], both = true, sessionCount[known]
				end
				known.count = math.max(known.count, known.count - both + e.count)
				if e.first < (known.first or e.first) then known.first = e.first end
				if last > (known.last or 0) then known.last, known.time, known.session = last, e.time, e.session end
			else
				entries[#entries + 1] = e
				AddKeys(e)
			end
		end
	end
	DropOldest()
	ns.db.imported.ErrorLog = ns.Date()
	ns.Changed()
end


ns.Ready(function()
	ns.db.since = ns.db.since or ns.Date()		-- "nothing seen since": not before that
	Load()
	pcall(Import)
end)


-- The errors that did not come back in this session: see StillCounts in Verdict.lua
local startedAt = GetTime()

ns.On("PLAYER_LOGOUT", function()
	local me = ns.Me()
	for _, e in ipairs(entries) do
		if e.session == session then e.who = me end
	end
	if not me or GetTime() - startedAt < LONG_SESSION or blind or ns.Finder and ns.Finder.Active() then return end
	for _, e in ipairs(entries) do
		local addon = ns.Addons.Get(e.addon)
		if e.session ~= session and not e.old and (e.who == nil or e.who == me) and (not addon or addon.loaded) then e.quiet = (tonumber(e.quiet) or 0) + 1 end
	end
end)


----------------------------------------------------------------
-- For the others
----------------------------------------------------------------
function ns.Errors.List()
	local list = {}
	for i, e in ipairs(entries) do list[i] = e end
	table.sort(list, function(a, b)
		if (a.last or 0) ~= (b.last or 0) then return (a.last or 0) > (b.last or 0) end
		return a.msg < b.msg
	end)
	return list
end


function ns.Errors.Clear()
	wipe(entries)
	byKey, sent, sessionCount, vague = {}, {}, {}, {}
	if ns.db then ns.db.since = ns.Date() end
	ns.Changed()
end
