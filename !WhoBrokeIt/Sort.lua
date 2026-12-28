-- Sort.lua: what kind of error is it, and whose? Reads only the texts of the entry.
--
-- ns.Sort(entry) gives sort, addon, sure
--   "broken"	an error in the code of an addon		"library"	an addon misses a library it needs
--   "blocked"	Blizzard refused it to the addon		"blizzard"	only Blizzard's code is in it
--   "typed"	a command or a macro of the player: the addon is then "-"
-- addon is "?" when nothing tells it. sure = named by the game or by the message; else it is only the nearest code.
--
-- The names come in this order: the game's own word, the file named by the message, the first call that is
-- neither Blizzard's nor a shared library's. An addon that carries the copy of LibStub everybody uses is not guilty.

local addonName, ns = ...

local PATH = "[Aa]dd[Oo]ns[/\\]([^/\\%]\"]+)[/\\]([^%]:>\"]+)"
local PLAYER = "*** ForceTaint_Strong ***"		-- the game's name for the code typed by the player

-- Folders of shared libraries, in lower case
local LIBRARIES = { lib = true, libs = true, library = true, libraries = true, libstub = true, ace3 = true, embeds = true,
	external = true, externals = true, externallibs = true, embeddedlibs = true }
-- They catch the errors of the others: their code is first in the stack for no reason
local CATCHERS = { ["!BugGrabber"] = true, ["!Swatter"] = true, Swatter = true, ["!ErrorLog"] = true }


local function IsLibrary(folder)
	folder = folder:lower()
	return LIBRARIES[folder] or folder:find("^ace%a+%-%d") or folder:find("^lib.*%-%d+%.%d") or folder:find("^callbackhandler%-%d")
end

local function InLibrary(file)
	for folder in file:gmatch("([^/]+)/") do
		if IsLibrary(folder) then return true end
	end
	return false
end

local function IsBlizzard(name)
	return name:find("^Blizzard_") ~= nil
end

local function IsCatcher(call)
	return CATCHERS[call.name] or call.file:find("ErrorHandler%.lua$") or (call.name == addonName and call.file == "Capture.lua")
end


-- The addon file of a text: { name = "Questie", file = "Modules/Map.lua" }
local function FileIn(line)
	local name, file = line:match(PATH)
	if name then return { name = name, file = (file:gsub("\\", "/")) } end
end

local function CallsOf(stack)
	local calls = {}
	for line in stack:gmatch("[^\n]+") do
		-- Only a line that starts with the path: a typed command may have one inside, for a picture
		line = line:gsub("^%[string \"@?", ""):gsub("^%[", "")
		if line:find("^%.*%a*[/\\]?[Aa]dd[Oo]ns[/\\]") then calls[#calls + 1] = FileIn(line) end
	end
	return calls
end


-- The file at the start of the message. The game cuts long paths ("...ns/X/Y.lua"): the stack has the whole one.
local function FileOfMessage(msg, calls)
	local line = msg:match("^[^\n]*"):gsub("^%[string \"@?", ""):gsub("^Couldn't open ", "")
	local path = line:match("^%.*[^:%]\"]*")
	if path:find("^[Ii]nterface[/\\]") then return FileIn(path) end
	if not path:find("^%.%.") then return end
	local tail = path:gsub("\\", "/"):gsub("^%.+", "")
	for _, call in ipairs(calls) do
		if tail ~= "" and ("Interface/AddOns/" .. call.name .. "/" .. call.file):sub(-#tail) == tail then return call end
	end
	return FileIn(path)
end


-- A script written in an XML file is only named "*NeedToKnow_Options.xml:178_OnLoad": the installed addon it looks like
local function ByXMLName(text)
	local xml, best = text:match("%[string \"%*([^\"]-)%.xml:"), nil
	if not xml or not ns.Addons then return end
	for _, addon in ipairs(ns.Addons.List()) do
		local name = addon.name
		if xml:sub(1, #name) == name and #name > (best and #best or 2) then best = name end
	end
	return best
end


local function Owner(msg, stack)
	local calls = CallsOf(stack)
	local file = FileOfMessage(msg, calls)
	if file and not IsBlizzard(file.name) and not InLibrary(file.file) then return file.name, true end
	for _, call in ipairs(calls) do
		if not IsBlizzard(call.name) and not IsLibrary(call.name) and not InLibrary(call.file) and not IsCatcher(call) then
			return call.name
		end
	end
	-- Nothing but libraries and Blizzard: the addon that carries the library
	if file and not IsBlizzard(file.name) then return file.name end
	for _, call in ipairs(calls) do
		if not IsBlizzard(call.name) and not IsCatcher(call) then return call.name end
	end
	return ByXMLName(msg .. "\n" .. stack) or (file or calls[1] or {}).name or "?"
end


-- An addon's code is in it: a command may only have called it, the error is the addon's
local function IsAddonCode(msg, stack)
	local calls = CallsOf(stack)
	local file = FileOfMessage(msg, calls)
	if file and not IsBlizzard(file.name) then return true end
	for _, call in ipairs(calls) do
		if not IsBlizzard(call.name) and not IsCatcher(call) then return true end
	end
	return false
end


-- The entries of !ErrorLog and of other catchers only have the name in a sentence
local function NameInSentence(msg)
	return msg:match("AddOn '([^']+)' tried to call") or msg:match("^ADDON_ACTION_%u+: (.-) tried to call")
		or msg:match("^(.-) tried to call") or msg:match("^(.-) a tent")
end


function ns.Sort(entry)
	local msg, stack = entry.msg or "", entry.stack or ""
	if entry.kind == "blocked" or entry.kind == "forbidden" then
		local name = entry.addon
		if not name or name == "?" then name = NameInSentence(msg) or "?" end
		if name == PLAYER or name == "-" then return "typed", "-", true end
		return "blocked", name, name ~= "?"
	end
	-- RunScript is /run, /script and the macros
	local tainted = msg:match("tainted by '([^']+)'")
	local isTyped = (tainted == PLAYER or stack:find("in function [`']RunScript'")) and not IsAddonCode(msg, stack)
	if isTyped then return "typed", "-", true end

	-- "a secret number value (execution tainted by 'X')", "cannot be accessed while tainted (... by 'X')": the game names X
	local isAction = msg:find("Action%[[%w_]+%] failed because") ~= nil
	tainted = tainted or (isAction and msg:match("\nLua Taint: ([^\n]+)"))
	if tainted and tainted ~= PLAYER then return "blocked", tainted, true end

	local name, sure = Owner(msg, stack)
	if tainted == PLAYER then sure = nil end		-- a command of the player called this code: maybe not its fault
	if IsBlizzard(name) or name == "?" and (msg .. stack):find("[Ii]nterface[/\\]%a+XML[/\\]") then return "blizzard", name, sure end
	if isAction then return "blocked", name, sure end
	if msg:find("Cannot find a library instance", 1, true) then return "library", name, sure end
	return "broken", name, sure
end
