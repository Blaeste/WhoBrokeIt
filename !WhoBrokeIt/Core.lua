-- Core.lua: calling the game safely, its events, and the saved data.
-- This addon must never add its own errors to the ones it explains.

local addonName, ns = ...

ns.ADDON = addonName			-- "!WhoBrokeIt": the "!" makes it load before the others
ns.LOGO = "Interface\\AddOns\\" .. addonName .. "\\Media\\Logo"
ns.IsSecret = issecretvalue or function() return false end


----------------------------------------------------------------
-- Calling the game
----------------------------------------------------------------
local function ResultsIfOK(ok, ...)
	if ok then return ... end
end


-- Calls a function of the game by its name: ns.Game("C_AddOns.GetAddOnInfo", 3).
-- Gives nothing, instead of an error, when the function is missing or refuses the call.
function ns.Game(path, ...)
	local fn = _G
	for word in path:gmatch("[^%.]+") do
		fn = type(fn) == "table" and fn[word] or nil
	end
	if type(fn) ~= "function" then return end
	return ResultsIfOK(pcall(fn, ...))
end


-- The value if an addon can read it, else nil
function ns.Readable(value)
	if ns.IsSecret(value) then return nil end
	return value
end


function ns.Print(text)
	print("|cffff9040Who Broke It?|r " .. text)
end


-- The dates of the saved data: a text that people and scripts can read
function ns.Date(when)
	return date("%Y-%m-%d %H:%M:%S", when)
end


-- This character. Its states of addons are asked by GUID: the game ignores a name it doesn't find.
function ns.Me()
	return ns.Readable(ns.Game("UnitGUID", "player"))
end


----------------------------------------------------------------
-- Events: ns.On("PLAYER_LOGIN", function), from any file. They wait for the saved data.
-- The addon's own events start with "WBI_": ns.Send("WBI_ERROR", entry, isNew)
----------------------------------------------------------------
local handlers = {}
local readyList = {}
local frame = CreateFrame("Frame")


function ns.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		if not event:find("^WBI_") then pcall(frame.RegisterEvent, frame, event) end
	end
	table.insert(handlers[event], fn)
end


-- One function that fails doesn't stop the others: the search must always come back after a login.
-- Its error goes to the game's error handler like any other, so it is seen, by us too.
local function Run(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then ns.Game("geterrorhandler")(err) end
	return ok
end


-- For our own events, a function that failed 3 times is left alone: its error is an event too, it would never end
local failures = {}				-- [function] = times

function ns.Send(event, ...)
	local isOurs = event:find("^WBI_")
	for _, fn in ipairs(handlers[event] or {}) do
		if not isOurs or (failures[fn] or 0) < 3 then
			if not Run(fn, ...) and isOurs then failures[fn] = (failures[fn] or 0) + 1 end
		end
	end
end


-- ns.Ready(function): called once, as soon as ns.db can be used (before PLAYER_LOGIN)
function ns.Ready(fn)
	readyList[#readyList + 1] = fn
end


----------------------------------------------------------------
-- The saved data, for the whole account
----------------------------------------------------------------
-- WhoBrokeItDB = {
--   version = 1,
--   errors = { entry, ... }		see Capture.lua
--   imported = { ErrorLog = date }	see Capture.lua
--   chars = { [guid] = { healthy = {...}, played = n, ... } }	see Crash.lua
--   finder = { [guid] = search }	see Finder.lua. Never cleaned by anything else than Finder.lua
--   ui = {}						positions and choices; nothing saved means the default
-- }
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, ...)
	if event == "ADDON_LOADED" and not ns.db then
		if ... ~= addonName then return end
		if type(WhoBrokeItDB) ~= "table" then WhoBrokeItDB = {} end
		ns.db = WhoBrokeItDB
		ns.db.version = ns.db.version or 1
		for _, key in ipairs({ "errors", "imported", "chars", "finder", "ui" }) do
			if type(ns.db[key]) ~= "table" then ns.db[key] = {} end
		end
		for _, fn in ipairs(readyList) do Run(fn) end
	end
	if ns.db then ns.Send(event, ...) end
end)


----------------------------------------------------------------
-- "Something changed": the windows redraw, once, a moment later
----------------------------------------------------------------
local listeners, waiting = {}, false

function ns.OnChange(fn)
	listeners[#listeners + 1] = { fn = fn, failures = 0 }
end

function ns.Changed()
	if waiting then return end
	waiting = true
	C_Timer.After(0.1, function()
		waiting = false
		for _, listener in ipairs(listeners) do
			-- Its error is a new entry, so "something changed" again: without a limit it would never stop
			if listener.failures < 3 and not Run(listener.fn) then listener.failures = listener.failures + 1 end
		end
	end)
end
