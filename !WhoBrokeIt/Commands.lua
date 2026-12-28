-- Commands.lua: the /wbi command

local addonName, ns = ...
local L = ns.L

local commands = {}			-- commands.word = function to call for "/wbi word"


function commands.find() ns.OpenPage("find") end
-- The folder, the title, or its start: "Fly & Forge" for "Fly & Forge by Blaeste". Else nil, and the titles it could be.
local function FindAddon(text)
	local addon = ns.Addons.Get(text)
	if addon then return addon end
	text = ns.Plain(text):lower()
	local starts, titles, whole = {}, {}, {}
	for _, one in ipairs(ns.Addons.List()) do
		local title = one.plain:lower()
		if title == text then return one end
		if text ~= "" and title:sub(1, #text) == text then
			starts[#starts + 1], titles[#titles + 1] = one, one.plain
			local rest = title:sub(#text + 1)
			if rest:find("^ by ") or rest:find("^ v%d") or rest:find("^ %d+%.%d") then whole[#whole + 1] = one end		-- an author, a version
		end
	end
	if #whole == 1 then return whole[1] end
	if #starts == 1 then return starts[1] end
	return nil, titles
end


function commands.report(name)
	if name == "" then ns.OpenPage("report") return end
	local addon, titles = FindAddon(name)
	if addon then
		ns.OpenPage("report", addon.name)
	elseif #titles > 0 then
		ns.Print(L["several addons start with %s: %s"]:format(ns.Escape(name), table.concat(titles, ", ", 1, math.min(#titles, 5)) .. (#titles > 5 and "..." or "")))
	else
		ns.Print(L["no addon is called %s"]:format(ns.Escape(name)))
	end
end
function commands.options() ns.OpenPage("options") end


function ns.ClearErrors()
	ns.Errors.Clear()
	ns.SetMark(false)
	ns.Print(L["all the errors are forgotten"])
	ns.Changed()
end
commands.clear = ns.ClearErrors


function commands.restore()
	if ns.Finder.Kept() then			-- from an old search: shown first, the player decides
		ns.OpenPage("find")
		return
	end
	local ok, why = ns.Finder.Restore()
	if ok then return end
	if why then
		ns.TellRefusal(ok, why)
	else
		ns.Print(L["no search is going on: your addons are as you left them"])
	end
end


local function PrintHelp()
	ns.Print(L["/wbi: which addon has a problem, and what to do"])
	ns.Print(L["/wbi find: find the culprit, by turning addons off"])
	ns.Print(L["/wbi report: a text to copy, to ask for help"])
	ns.Print(L["/wbi report Name: the same for one addon, to send to its author"])
	ns.Print(L["/wbi options: the options"])
	ns.Print(L["/wbi clear: forget all the errors"])
	ns.Print(L["/wbi restore: stop the search and put your addons back"])
end


SLASH_WHOBROKEIT1 = "/wbi"
SLASH_WHOBROKEIT2 = "/whobrokeit"

SlashCmdList.WHOBROKEIT = function(text)
	local word, rest = (text or ""):match("^ *([^ ]*) *(.-) *$")
	word = word:lower()
	if word == "" then
		ns.ToggleWindow()
	elseif commands[word] then
		commands[word](rest)
	else
		PrintHelp()
	end
end
