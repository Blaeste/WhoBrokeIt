-- Report.lua: a text to paste for the author of an addon. In English, whatever the language of the game: it is for him.
--
-- ns.Report(name)	one addon, installed or not		ns.Report()	the whole interface
--
-- Nothing about the player: no character, realm or GUID, even when an error message holds them.
-- "|" is written "||": the box of the game shows it as one, and doesn't take it for a color.

local addonName, ns = ...

local MAX_ERRORS, MAX_ERRORS_ALL = 10, 15	-- in the report of an addon, of the interface
local MAX_LINES, MAX_LINES_ALL = 25, 6		-- of a call stack
local MAX_PAST, MAX_PAST_ALL, MAX_NOBODY = 5, 10, 5	-- the history, and what belongs to no installed addon
local MAX_SHORT = 120						-- letters of a message in the history of the interface

local SORTS = { broken = "Lua error", library = "Missing library", blocked = "Blocked by Blizzard",
	blizzard = "Blizzard's code only", typed = "Typed by the player (/run, macro)" }
local STATES = { broken = "has errors", blocked = "had actions blocked", suspect = "may have errors, not certain", noload = "enabled but does not load", heavy = "slow",
	fine = "nothing wrong seen", off = "off" }
local PAST = { old = "version not known, noted before Who Broke It? was installed", update = "before an update", days = "more than 7 days ago",
	quiet = "did not come back in the last sessions" }


----------------------------------------------------------------
-- Privacy
----------------------------------------------------------------
-- Is the text from here to there a part of the path of a file? "Core/pet" and "Realm_Core" are not one: only
-- "Interface/AddOns/Core" and "Core/Frames.lua" are.
local function InPath(text, from, to)
	local before, after = text:sub(1, from - 1), text:sub(to + 1)
	if not (before:find("[/\\_]$") or after:find("^[/\\_]") or after:find("^%.%w")) then return false end
	local word = before:match("%S*$") .. text:sub(from, to) .. after:match("^%S*")
	return word:find("AddOns", 1, true) or word:find("%.lua%f[%W]") or word:find("%.xml%f[%W]") or word:find("%.toc%f[%W]")
end


-- Whole words only: a character named "Core" must not eat "CoreFrames.lua". The game's %w knows no accents.
-- Any case, for the usual accents too. second: the surname, that may follow
local function AnyCase(text)
	return (text:gsub("[^%w%s\128-\255]", "%%%0"):gsub("[A-Za-z]", function(c) return "[" .. c:lower() .. c:upper() .. "]" end)
		:gsub("\195([\128-\190])", function(c)
			local byte = c:byte()
			return "\195[" .. c .. string.char(byte < 160 and byte + 32 or byte - 32) .. "]"
		end))
end

local function Pattern(secret, second)
	secret = ns.Readable(secret)
	if type(secret) ~= "string" or #secret < 2 then return end
	local pattern = AnyCase(secret) .. (second and "[ _%-]?" .. AnyCase(second) or "")
	if secret:find("^%w") then pattern = "%f[%w]" .. pattern end
	if (second or secret):find("%w$") then pattern = pattern .. "%f[%W]" end
	return pattern
end


-- First name and surname, or nil. The game gives them as two values or as one text: both are accepted.
local function PlayerNames()
	local first, second = ns.Game("UnitName", "player")
	first, second = ns.Readable(first), ns.Readable(second)
	if type(first) ~= "string" then return end
	if type(second) ~= "string" or second == "" then
		local a, b = first:match("^([^ ]+) +(.+)$")
		first, second = a or first, b
	end
	return first, second
end


-- isRealm: it may follow a dash, "Name-Realm"
local function Hide(text, secret, word, isRealm)
	local pattern = Pattern(secret)
	if not pattern then return text end
	return (text:gsub("()(" .. pattern .. ")()", function(from, found, after)
		local isPart = InPath(text, from, after - 1) or not isRealm and text:sub(from - 1, from - 1) == "-"		-- "DBM-Core"
		return isPart and found or word
	end))
end


-- The name next to the realm, in any order: never the name of a file, even in a path
local function HidePair(text, name, realm)
	name, realm = Pattern(name), Pattern(realm)
	if not (name and realm) then return text end
	return (text:gsub(realm .. "( ?[%-/\\_.|:] ?)" .. name, "<realm>%1<character>"):gsub(name .. "( ?[%-/\\_.|:] ?)" .. realm, "<character>%1<realm>"))
end


-- "Otherguy-Silvermoon": the shape of a player of another realm. Also the one of "Auto-Seller": the addons are left alone.
local function HidePlayers(text)
	local addons = {}
	for _, addon in ipairs(ns.Addons.List()) do addons[#addons + 1] = addon.name .. "\n" .. addon.plain end
	for _, entry in ipairs(ns.Errors.List()) do addons[#addons + 1] = entry.addon end
	addons = table.concat(addons, "\n")
	return (text:gsub("()([A-Z\195-\210][a-z\128-\255]+%-[A-Z\195-\210][%a'\128-\255]+)()", function(from, found, after)
		local before = from == 1 or text:sub(from - 1, from - 1):find("^[%s\"'%(%[<:,;=]")
		if before and not text:find("^[%w/\\_%-]", after) and not InPath(text, from, after - 1) and not addons:find(found, 1, true) then return "<player>" end
	end))
end


local WORD = "%f[%w\128-\255][%a\128-\255][%w\128-\255]*"

local function Private(text)
	text = Hide(text, ns.Me(), "<player>")
	text = text:gsub("Player%-%d+%-%x+", "<player>")
	text = text:gsub(WORD .. "#%d%d%d%d%d?%d?%f[%D]", "<battletag>")
	-- "WTF/Account/123/Realm/Name/SavedVariables/x.lua": the file of a damaged save
	text = text:gsub("(WTF[/\\]+Account[/\\]+)[^\n]-([/\\]+SavedVariables)", "%1<private>%2")
	text = text:gsub("%.%.%.[^\n:\"]-([/\\]+SavedVariables[/\\])", "...<private>%1")		-- the same, its start cut by the game
	local name, surname = PlayerNames()
	if surname and Pattern(name, surname) then text = text:gsub(Pattern(name, surname), "<character>") end
	local realms = { (ns.Game("GetRealmName")) or "", (ns.Game("GetNormalizedRealmName")) or "" }
	for _, realm in ipairs(realms) do text = HidePair(HidePair(text, name, realm), surname, realm) end
	text = Hide(Hide(text, name, "<character>"), surname, "<character>")
	for _, realm in ipairs(realms) do text = Hide(text, realm, "<realm>", true) end
	text = text:gsub(WORD .. "( ?%- ?<realm>)", "<character>%1")		-- the other characters: "Name - Realm" is a profile
	return HidePlayers(text)
end


----------------------------------------------------------------
-- Parts
----------------------------------------------------------------
-- The titles and the folders of the installed addons are public: "by Blaeste" stays, even for the character Blaeste.
-- They go in the report as marks, that Private() can't read, and come back at the very end.
local public = {}

local function Public(text)
	public[#public + 1] = (text:gsub("%c", ""))
	return "\1" .. tostring(#public):gsub("%d", function(c) return string.char(c + 14) end) .. "\1"
end

-- What others wrote: no control character, that could pass for a mark
local function Clean(text)
	return (text:gsub("[%z\1-\8\11-\31\127]", ""))
end

local function Folder(name)
	local addon = name and ns.Addons.Get(name)
	return addon and addon.name == name and Public(name) or name and Clean(name)
end


local function NameAndVersion(addon)
	return Public(addon.name) .. (addon.version and " " .. ns.Plain(addon.version) or "")
end


local function Game()
	local version, build, _, interface = ns.Game("GetBuildInfo")
	local blind = ns.Errors.Blind()
	return ("Game: %s, build %s, interface %s, %s"):format(tostring(version), tostring(build), tostring(interface), tostring(ns.Game("GetLocale")))
		.. (blind and "\nWarning: " .. (blind == true and "another addon" or Folder(blind)) .. " keeps the Lua errors for itself, they are not in this report" or "")
end


local function Cut(stack, most)
	local lines = {}
	for line in stack:gmatch("[^\n]+") do
		if #lines == most then lines[#lines + 1] = "..." break end
		lines[#lines + 1] = line
	end
	return table.concat(lines, "\n")
end


local function AddError(out, entry, lines, showAddon)
	local why = ns.WhyPast(entry)
	out[#out + 1] = ""
	out[#out + 1] = ("[%s]%s seen %d time(s), last on %s%s%s%s"):format(SORTS[entry.sort] or entry.kind,
		showAddon and (entry.addon or "-") ~= "-" and " " .. Folder(entry.addon) .. "," or "", entry.count or 1, tostring(entry.time),
		entry.version and ", version " .. ns.Plain(tostring(entry.version)) or "",
		entry.sort == "broken" and not entry.sure and " (owner: most likely, not certain)" or "",
		why and " (" .. PAST[why] .. ")" or "")
	out[#out + 1] = Clean(entry.msg)
	if entry.stack and entry.stack ~= "" then out[#out + 1] = Cut(Clean(entry.stack), lines) end
end


local function AddErrors(out, title, entries, most, lines, showAddon)
	if #entries == 0 then return end
	out[#out + 1] = ""
	out[#out + 1] = ("%s (%d):"):format(title, #entries)
	for i, entry in ipairs(entries) do
		if i > most then
			out[#out + 1] = ""
			out[#out + 1] = ("... and %d more"):format(#entries - most)
			break
		end
		AddError(out, entry, lines, showAddon)
	end
end


-- One line each. The names are hidden before the cut: the half of one would not be recognised after.
local function AddHistory(out, entries)
	if #entries == 0 then return end
	out[#out + 1] = ""
	out[#out + 1] = ("History, not a problem of now (%d):"):format(#entries)
	for i, entry in ipairs(entries) do
		if i > MAX_PAST_ALL then
			out[#out + 1] = ("... and %d more"):format(#entries - MAX_PAST_ALL)
			break
		end
		local msg = Private(Clean(entry.msg)):gsub("[ \t\r\n]+", " ")
		if #msg > MAX_SHORT then msg = msg:sub(1, MAX_SHORT):gsub("[\192-\255][\128-\191]*$", "") .. "..." end
		out[#out + 1] = ("- %s, %s, %s: %s"):format(tostring(entry.time):sub(1, 10), Folder(entry.addon) or "?", SORTS[entry.sort] or entry.kind, msg)
	end
end


local function AddLoaded(out, except)
	local names = {}
	for _, addon in ipairs(ns.Addons.List()) do
		if addon.loaded and addon.name ~= except then names[#names + 1] = NameAndVersion(addon) end
	end
	out[#out + 1] = ""
	out[#out + 1] = ("%s loaded (%d): %s"):format(except and "Other addons" or "Addons", #names, table.concat(names, ", "))
end


----------------------------------------------------------------
-- Reports
----------------------------------------------------------------
local function OneAddon(out, name)
	local addon = ns.Addons.Get(name)
	if addon then
		name = addon.name
		out[#out + 1] = ("Addon: %s (folder %s), version %s"):format(Public(addon.plain), Public(name), addon.version and ns.Plain(addon.version) or "not given")
	else
		out[#out + 1] = ("Addon: %s, not installed now"):format(Clean(name))
	end
	out[#out + 1] = Game()
	local current, past = {}, {}
	for _, e in ipairs(ns.Errors.List()) do
		local owner = ns.Addons.Get(e.addon)
		if e.addon == name or addon and owner == addon then table.insert(ns.WhyPast(e) and past or current, e) end
	end
	if addon then
		local state = ns.Verdict(name).state
		out[#out + 1] = "State: " .. (state == "fine" and #past > 0 and "no problem now, see the history" or STATES[state]) .. (state == "noload" and " (" .. (addon.reason or "?") .. ")" or "")
			.. (addon.outOfDate and ", made for an older version of the game" or "")
		local spent = addon.loaded and ns.Addons.Time(name)
		if spent then
			out[#out + 1] = ("Time per frame: average %.2f ms, peak %.0f ms, %.1f frames over 50 ms per minute"):format(spent.average, spent.peak, spent.slow)
		end
	end
	if #current + #past == 0 then out[#out + 1] = "No error recorded." end
	AddErrors(out, "Problems", current, MAX_ERRORS, MAX_LINES)
	AddErrors(out, "History, not a problem of now", past, MAX_PAST, MAX_LINES_ALL)
	AddLoaded(out, name)
end


local function Everything(out)
	out[#out + 1] = Game()
	local summary = ns.Summary()
	out[#out + 1] = ("Addons: %d broken, %d blocked, %d suspect, %d not loading, %d slow, %d fine, %d off")
		:format(summary.broken, summary.blocked, summary.suspect, summary.noload, summary.heavy, summary.fine, summary.off)
	local current, asleep, isCurrent = {}, {}, {}
	for _, v in ipairs(ns.Verdicts()) do
		local isAsleep = v.state == "off" or v.state == "noload"
		for _, e in ipairs(v.errors) do
			table.insert(isAsleep and asleep or current, e)
			isCurrent[e] = true
		end
		if v.state ~= "fine" and v.state ~= "off" then
			local addon = ns.Addons.Get(v.name)
			out[#out + 1] = ("- %s: %s%s"):format(NameAndVersion(addon), STATES[v.state], v.state == "noload" and " (" .. (addon.reason or "?") .. ")" or "")
		end
	end
	local nobody, past, typed = {}, {}, 0
	for _, e in ipairs(ns.Errors.List()) do
		if e.sort == "typed" then
			typed = typed + 1
		elseif not isCurrent[e] then
			local isNobody = not ns.WhyPast(e) and (e.sort == "blizzard" or not ns.Addons.Get(e.addon))
			table.insert(isNobody and nobody or past, e)
		end
	end
	if #current == 0 then out[#out + 1] = "No error of an installed addon now." end
	AddErrors(out, "Problems", current, MAX_ERRORS_ALL, MAX_LINES_ALL, true)
	AddErrors(out, "Of addons that are off or don't load now", asleep, MAX_NOBODY, MAX_LINES_ALL, true)
	AddErrors(out, "Not from an installed addon", nobody, MAX_NOBODY, MAX_LINES_ALL, true)
	AddHistory(out, past)
	if typed > 0 then
		out[#out + 1] = ""
		out[#out + 1] = ("Left out: %d error(s) of commands typed by the player (/run, macros)."):format(typed)
	end
	AddLoaded(out)
end


function ns.Report(name)
	public = {}
	local us = ns.Addons.Get(addonName)
	local out = { "Report by Who Broke It? " .. (us and us.version or "") }
	if name then OneAddon(out, name) else Everything(out) end
	local text = Private(table.concat(out, "\n")):gsub("\1([\14-\23]+)\1", function(mark)
		return public[tonumber((mark:gsub(".", function(c) return c:byte() - 14 end)))]
	end)
	return (text:gsub("|", "||"))
end
