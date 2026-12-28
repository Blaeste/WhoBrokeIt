-- render.lua: draws the pages in an HTML file, to see them without the game. Started by sim/render.py.
-- render(ROOT, "enUS" or "frFR", "classic" or "modern", file)
local ROOT, locale, style, path = ...
assert(loadfile(ROOT .. "/sim/game.lua"))(ROOT)
local Sample = dofile(ROOT .. "/sim/sample.lua")
local html = dofile(ROOT .. "/sim/html.lua")
local LOGO = { image = "../../logo-512.png" }

-- The images of the game, as plain colors: enough to see where the metal is
local METAL = "#6e6a60"
local ATLAS = {
	["UI-Frame-PortraitMetal-CornerTopLeft"] = "radial-gradient(circle at 38px 38px, transparent 30px, #8a7a50 31px 35px, transparent 36px), linear-gradient(" .. METAL .. ",#3c3a35) 74px 16px/100% 22px no-repeat, linear-gradient(90deg," .. METAL .. " 5px, transparent 5px) 11px 60px/100% 100% no-repeat",
	["UI-Frame-Metal-CornerTopRight"] = "linear-gradient(" .. METAL .. ",#3c3a35) 0 16px/40px 22px no-repeat, linear-gradient(270deg, transparent 4px, " .. METAL .. " 4px 9px, transparent 9px) 0 16px no-repeat",
	["UI-Frame-Metal-CornerBottomLeft"] = "linear-gradient(90deg, transparent 11px, " .. METAL .. " 11px 16px, transparent 16px), linear-gradient(0deg, transparent 3px, " .. METAL .. " 3px 8px, transparent 8px) 11px 0 no-repeat",
	["UI-Frame-Metal-CornerBottomRight"] = "linear-gradient(270deg, transparent 4px, " .. METAL .. " 4px 9px, transparent 9px), linear-gradient(0deg, transparent 3px, " .. METAL .. " 3px 8px, transparent 8px) -4px 0 no-repeat",
	["!UI-Frame-Metal-EdgeLeft"] = "linear-gradient(90deg, transparent 11px, " .. METAL .. " 11px 16px, transparent 16px)",
	["!UI-Frame-Metal-EdgeRight"] = "linear-gradient(270deg, transparent 4px, " .. METAL .. " 4px 9px, transparent 9px)",
	["_UI-Frame-Metal-EdgeBottom"] = "linear-gradient(0deg, transparent 3px, " .. METAL .. " 3px 8px, transparent 8px)",
	["_UI-Frame-Metal-EdgeTop"] = "linear-gradient(" .. METAL .. ",#3c3a35) 0 16px/100% 22px no-repeat",
	["128-RedButton-Exit"] = "#a02018", ["common-dropdown-c-button"] = "#3b2c20",
	["checkbox-minimal"] = "#4a4238", ["checkmark-minimal"] = "radial-gradient(#ffd100 40%, transparent 45%)",
}
local textures = {
	["Interface\\AddOns\\!WhoBrokeIt\\Media\\Logo"] = LOGO,
	["Interface\\FrameGeneral\\UI-Background-Rock"] = { "", "#2c2a27" },
	["Interface\\Minimap\\MiniMap-TrackingBorder"] = { "", "radial-gradient(circle at 16px 16px, transparent 11px, #8a7a50 12px 15px, transparent 16px)" },
}
for name, color in pairs(ATLAS) do textures[name] = { "", color } end
html.Setup(textures, path)

local isFrench = locale == "frFR"
local data = Sample.Big(isFrench)
local function Open(answers, isReal)
	data = answers
	Sample.Hook(not isReal and data or nil)
	local G = NewGame({ only = not isReal, locale = locale, saved = { ui = { style = style == "modern" and "modern" or nil } }, first = function()
		C_Texture = { GetAtlasInfo = function(name)
			return ATLAS[name] and { file = name, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 }
		end }
	end, addons = isReal })
	G.Start()
	return G
end
local function Shot(G, caption)
	G.Wait(1)
	html.Snapshot(caption, G.ns.window)
end

local G = Open(data)
G.Type("")
Shot(G, "1 Addons")
G.ns.OpenPage("detail", "QuestHelperDeluxe")
Shot(G, "2 Detail, eight errors")
G.ns.OpenPage("detail", "RaidFramesPlus")
Shot(G, "3 Detail, one error")
G.ns.OpenPage("detail", "BagSorter")
Shot(G, "4 Detail, does not load")
G.ns.OpenPage("report", "QuestHelperDeluxe")
Shot(G, "5 Report")
G.ns.OpenPage("find")
Shot(G, "6 Find, start")
data.prompt = Sample.LongPrompt(isFrench)
G.ns.OpenPage("find")
Shot(G, "7 Find, a very long question")
data.prompt = nil
G.ns.OpenPage("others")
Shot(G, "8 Other errors")
G.ns.OpenPage("options")
Shot(G, "9 Options")
data.crash = Sample.Crash()
G.ns.OpenPage("crash")
Shot(G, "10 After a bad end")
G.ns.OpenPage("addons")
Shot(G, "11 Addons, after a bad end")
G.ns.SetMark(true)
html.Snapshot("12 Minimap button", WhoBrokeItMinimapButton)

local calm = Sample.Big(isFrench)
for _, v in ipairs(calm.verdicts) do if v.state ~= "off" then v.state = "fine" end end
calm.others = {}
G = Open(calm)
G.Type("")
Shot(G, "13 Nothing wrong")
G.ns.OpenPage("others")
Shot(G, "14 No other error")

local odd = Sample.Big(isFrench)
odd.blind, odd.trust = "QuestHelperDeluxe", { flag = false, played = false }
G = Open(odd)
G.Type("")
Shot(G, "Blind: addons")
G.ns.OpenPage("detail", "Good1")
Shot(G, "Blind: an addon")
G.ns.OpenPage("others")
Shot(G, "Blind: other errors")
odd.blind = true
G.ns.OpenPage("addons")
Shot(G, "Blind, the other addon is not known")
odd.blind = nil
G.ns.OpenPage("detail", "MapPins")
Shot(G, "Suspect")
odd.kept = Sample.Kept(isFrench)
G.ns.OpenPage("find")
Shot(G, "Kept selection")
G.ns.OpenPage("options")
Shot(G, "Options, no trusted signal")
G.ns.OpenPage("report")
Shot(G, "Report")
for _, v in ipairs(odd.verdicts) do if v.state ~= "off" and v.state ~= "suspect" then v.state = "fine" end end
G.ns.OpenPage("addons")
Shot(G, "Only a suspect")

-- With the real answers of the other files
local addons = { { name = "QuestTracker", title = "|cff33ff99Quest|r Tracker", version = "1.0" }, { name = "BagSorter", title = "Bag Sorter", needs = { "LibExtra-2.0" } },
	{ name = "OldThing", title = "Old Thing", interface = 11500 }, { name = "SlowGraphs", title = "Slow Graphs", time = { CountTimeOver50Ms = 900 } } }
for i = 1, 40 do addons[#addons + 1] = { name = "Other" .. i, title = "Other Addon " .. i, version = "1." .. i } end
G = Open(nil, addons)
G.Error("Interface/AddOns/QuestTracker/Main.lua:12: attempt to index a nil value (field 'line')", "[Interface/AddOns/QuestTracker/Main.lua]:12: in function 'Go'")
G.Fire("ADDON_ACTION_BLOCKED", "Other7", "Frame:SetPoint()")
G.Wait(200)
G.Type("")
Shot(G, "15 Real: addons")
for i, name in ipairs({ "QuestTracker", "Other7", "BagSorter", "OldThing" }) do
	G.ns.OpenPage("detail", name)
	Shot(G, 15 + i .. " Real: " .. name)
end
G.ns.OpenPage("report", "QuestTracker")
Shot(G, "20 Real: report")
G.ns.OpenPage("find")
Shot(G, "21 Real: find")
G.Click(G.ns.window.pages.find.buttons[1])
Shot(G, "22 Real: first question")
for i = 1, 40 do
	local prompt = G.ns.Finder.Prompt()
	if #prompt.buttons < 4 then break end
	if i == 3 then Shot(G, "23 Real: a test") end
	G.Click(G.ns.window.pages.find.buttons[G.On().QuestTracker and 1 or 2])
end
Shot(G, "24 Real: the end")
