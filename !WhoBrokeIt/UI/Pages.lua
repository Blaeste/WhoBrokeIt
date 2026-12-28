-- Pages.lua: what the window can show. The first page has plain words only; the technical
-- texts (message, call stack) are in the detail of an addon.
--
-- ns.PAGES.name = function(page): fills an empty frame, once, and gives it
--   page:Redraw()		something changed, or the page is shown
--   page:Enter(what)	(does nothing by default) the player comes to this page: ns.OpenPage("detail", what)

local addonName, ns = ...
local L = ns.L

ns.PAGES = {}
ns.PAGE_WIDTH, ns.PAGE_HEIGHT = 700, 430

local WIDTH, HEIGHT = ns.PAGE_WIDTH, ns.PAGE_HEIGHT
local INSIDE = WIDTH - 16					-- the texts, with a margin on both sides
local TALL, SMALL = 36, 21					-- rows

-- What each state is called, and its color
local STATES = {
	broken = { L["Broken"], ns.RED },
	blocked = { L["Blocked"], ns.ORANGE },
	suspect = { L["Suspect"], ns.AMBER },
	noload = { L["Not loaded"], ns.YELLOW },
	heavy = { L["Slow"], ns.YELLOW },
	fine = { L["Fine"], ns.GREEN },
	off = { L["Off"], ns.GREY },
}
local NOT_KNOWN = { L["Not known"], ns.GREY }		-- instead of "Fine", while the errors can't be seen

-- The same in a summary, the worst first
local COUNTS = {
	{ "broken", L["%d broken"] }, { "blocked", L["%d blocked"] }, { "suspect", L["%d suspect"] },
	{ "noload", L["%d not loaded"] },
	{ "heavy", L["%d slow"] }, { "fine", L["%d fine"] }, { "off", L["%d off"] },
}


-- Nil, or why the errors can't be seen: another addon takes them all. Then what to do, and the name of this addon.
-- While it lasts, nothing here may say that all is well.
function ns.Blindness()
	local who = ns.Errors.Blind()
	if not who then return end
	if type(who) ~= "string" then
		return L["Another addon takes all the errors: Who Broke It? can't see them."],
			L["If you have another addon that shows errors, turn it off in the list of addons, then type /reload."]
	end
	local addon = ns.Addons.Get(who)
	local title = addon and addon.plain or who
	return L["%s takes all the errors: Who Broke It? can't see them."]:format(title),
		L["To see them here, turn off %s in the list of addons, then type /reload."]:format(title), who
end


-- The state of an addon as it is shown: { word, color }, sentence, advice
local function Shown(verdict)
	local why, advice = ns.Blindness()
	if why and verdict.state == "fine" then return NOT_KNOWN, why, advice end
	return STATES[verdict.state], verdict.text, verdict.advice
end


-- The state of the interface: one sentence, its color, how many problems, and the numbers in one line
function ns.Headline()
	local summary = ns.Summary()
	local isBlind = ns.Blindness() ~= nil
	local parts = {}
	for _, count in ipairs(COUNTS) do
		local n = summary[count[1]] or 0
		if n > 0 then parts[#parts + 1] = (isBlind and count[1] == "fine" and L["%d not known"] or count[2]):format(n) end
	end
	local numbers = table.concat(parts, ", ")
	local certain = summary.broken + summary.blocked + summary.noload + summary.heavy
	local maybe = summary.suspect or 0
	local problems = certain + maybe
	if isBlind then return L["Errors can't be seen"], ns.ORANGE, problems, numbers end
	if problems == 0 then return L["Nothing wrong seen"], ns.GREEN, 0, numbers end
	local color = summary.broken > 0 and ns.RED or summary.blocked > 0 and ns.ORANGE or maybe > 0 and ns.AMBER or ns.YELLOW
	if certain == 0 then
		return (maybe == 1 and L["%d addon may have a problem"] or L["%d addons may have a problem"]):format(maybe), color, problems, numbers
	end
	local text = (certain == 1 and L["%d addon has a problem"] or L["%d addons have a problem"]):format(certain)
	return text, color, problems, numbers
end


local function Title(page)
	local title = ns.CreateText(page, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 8, -4)
	title:SetPoint("TOPRIGHT", -190, -4)
	return title
end


----------------------------------------------------------------
-- A list of errors, and under it the technical text of the chosen one.
-- view:SetErrors(entries, past); view.height can change before. past: the history, after the others and in grey
----------------------------------------------------------------

local function ErrorText(entry)
	local parts = { ns.Escape(entry.msg) }
	if entry.func and not parts[1]:find(ns.Escape(entry.func), 1, true) then parts[#parts + 1] = ns.Escape(entry.func) end
	if entry.stack and entry.stack ~= "" then parts[#parts + 1] = ns.Escape(entry.stack) end
	return table.concat(parts, "\n\n")
end


local function When(entry)
	local count = entry.count or 1
	local day = tostring(entry.time or ""):sub(1, 16)		-- without the seconds
	return count > 1 and L["%d times, %s"]:format(count, day) or day
end


local function NewestFirst(entries)
	local sorted = {}
	for i, entry in ipairs(entries) do sorted[i] = entry end
	table.sort(sorted, function(a, b) return (a.last or 0) > (b.last or 0) end)
	return sorted
end


-- NameOf(entry): a plain name for the row, or nil for the message alone
local function CreateErrorView(parent, height, rowHeight, NameOf)
	local view = CreateFrame("Frame", nil, parent)
	view:SetSize(WIDTH, height)
	view.list = ns.CreateList(view, WIDTH, 100, rowHeight)
	view.list.panel:SetPoint("TOPLEFT")
	view.box = ns.Kit.TextBox(view, WIDTH, 100)
	view.box:SetPoint("TOPLEFT", view.list.panel, "BOTTOMLEFT", 0, -6)
	view.entries, view.current, view.height = {}, 0, height

	function view:Redraw()
		local rows, isThere = {}, false
		for _, entry in ipairs(self.entries) do isThere = isThere or entry == self.chosen end
		if not isThere then self.chosen = self.entries[1] end
		for i, entry in ipairs(self.entries) do
			local message = ns.Escape(entry.msg):gsub("[ \t\r\n]+", " ")
			local name = NameOf(entry)
			local isPast = i > self.current
			rows[i] = {
				name = name or isPast and L["Before: %s"]:format(message) or message, color = isPast and ns.GREY or nil, sub = name and message, right = When(entry), tip = message,
				chosen = entry == self.chosen,
				onClick = function()
					self.chosen = entry
					self:Redraw()
				end,
			}
		end
		-- The list takes what it needs, but leaves more than half to the text
		local most = math.floor((self.height * 0.45 - 4) / rowHeight)
		local listHeight = math.min(#rows, most) * rowHeight + 4
		self.list:Resize(listHeight)
		self.list:SetRows(rows)
		self.box:Resize(self.height - listHeight - 6)
		if self.chosen then self.box:SetText(ErrorText(self.chosen)) end
		self:SetShown(#rows > 0)
	end

	function view:SetErrors(entries, past)
		self.entries, self.current = NewestFirst(entries), #entries
		for _, entry in ipairs(NewestFirst(past or {})) do table.insert(self.entries, entry) end
		self:Redraw()
	end
	return view
end


----------------------------------------------------------------
-- "Addons": every addon, the worst first
----------------------------------------------------------------

local function AddonRow(verdict)
	local state, text = Shown(verdict)
	local isProblem = verdict.state ~= "fine" and verdict.state ~= "off"
	return {
		name = verdict.title, right = state[1], rightColor = state[2],
		color = verdict.state == "off" and ns.GREY or nil,
		sub = isProblem and text or nil,
		strip = isProblem and state[2] or nil,
		tip = text,
		height = not isProblem and SMALL or nil,
		onClick = function() ns.OpenPage("detail", verdict.name) end,
	}
end


local function AddonRows()
	local rows, fine, off = {}, {}, {}
	local why, advice, who = ns.Blindness()
	if why then
		rows[1] = { name = why, sub = advice, strip = ns.ORANGE, color = ns.ORANGE, tip = why .. "\n" .. advice,
			onClick = who and function() ns.OpenPage("detail", who) end or nil }
	end
	local last = ns.Crash.Last()
	if last then
		rows[#rows + 1] = { right = last.when and ns.Date(last.when):sub(1, 16), name = L["A session of this character did not end normally"], sub = L["Click to see the suspects."],
			strip = ns.RED, onClick = function() ns.OpenPage("crash") end }
	end
	for _, verdict in ipairs(ns.Verdicts()) do
		local group = verdict.state == "fine" and fine or verdict.state == "off" and off or rows
		group[#group + 1] = AddonRow(verdict)
	end
	local function Add(group, header)
		if #group == 0 then return end
		rows[#rows + 1] = { name = header:format(#group), header = true, height = SMALL }
		for _, row in ipairs(group) do rows[#rows + 1] = row end
	end
	Add(fine, why and L["Not known (%d)"] or L["Nothing seen (%d)"])
	Add(off, L["Turned off (%d)"])
	return rows
end


function ns.PAGES.addons(page)
	page.title = Title(page)
	page.numbers = ns.CreateText(page, "GameFontHighlightSmall")
	page.numbers:SetPoint("TOPLEFT", 8, -25)
	page.numbers:SetPoint("TOPRIGHT", -190, -25)
	page.hint = ns.CreateText(page, "GameFontHighlightSmall")
	page.hint:SetPoint("TOPLEFT", 8, -40)
	page.hint:SetPoint("TOPRIGHT", -190, -40)
	ns.Paint(page.hint, ns.GREY)
	page.report = ns.Kit.Button(page, 170, 24, L["Copy a report"], function() ns.OpenPage("report") end)
	page.report:SetPoint("TOPRIGHT", 0, -12)
	page.list = ns.CreateList(page, WIDTH, HEIGHT - 58, TALL)
	page.list.panel:SetPoint("TOPLEFT", 0, -58)

	function page:Redraw()
		local text, color, problems, numbers = ns.Headline()
		self.title:SetText(text)
		ns.Paint(self.title, color)
		self.numbers:SetText(numbers)
		self.hint:SetText(problems > 0 and L["Click on an addon to see what to do."]
			or L["Something looks broken anyway? Try \"Find the culprit\"."])
		self.list:SetRows(AddonRows())
	end
end


----------------------------------------------------------------
-- One addon: what happens, what to do, then the technical part
----------------------------------------------------------------
function ns.PAGES.detail(page)
	page.back = ns.Kit.Button(page, 150, 22, L["< All addons"], function() ns.OpenPage("addons") end)
	page.back:SetPoint("TOPLEFT", 0, -2)
	page.report = ns.Kit.Button(page, 170, 22, L["Copy a report"], function() ns.OpenPage("report", page.addon) end)
	page.report:SetPoint("TOPRIGHT", 0, -2)
	page.version = ns.CreateText(page, "GameFontHighlightSmall", "CENTER")
	page.version:SetPoint("LEFT", page.back, "RIGHT", 8, 0)
	page.version:SetPoint("RIGHT", page.report, "LEFT", -8, 0)
	ns.Paint(page.version, ns.GREY)

	page.state = ns.CreateText(page, "GameFontNormalLarge", "RIGHT")
	page.state:SetPoint("TOPRIGHT", -8, -36)
	page.title = ns.CreateText(page, "GameFontNormalLarge")
	page.title:SetPoint("TOPLEFT", 8, -36)
	page.title:SetPoint("TOPRIGHT", page.state, "TOPLEFT", -10, 0)
	page.body = ns.CreateParagraph(page, "GameFontHighlight", INSIDE)
	page.body:SetPoint("TOPLEFT", 8, -60)

	page.advice = CreateFrame("Frame", nil, page)
	page.advice:SetWidth(WIDTH)
	ns.Kit.Panel(page.advice)
	page.advice.title = ns.CreateText(page.advice, "GameFontNormal")
	page.advice.title:SetPoint("TOPLEFT", 8, -7)
	page.advice.title:SetText(L["What to do"])
	page.advice.body = ns.CreateParagraph(page.advice, "GameFontHighlight", INSIDE)
	page.advice.body:SetPoint("TOPLEFT", 8, -25)

	page.errors = CreateErrorView(page, 200, SMALL, function() end)

	function page:Enter(name)
		self.addon = name
		self.errors.chosen = nil
		self.errors.list:ScrollToTop()
	end

	function page:Redraw()
		local verdict = ns.Verdict(self.addon)
		if not verdict then ns.OpenPage("addons") return end
		local state, text, advice = Shown(verdict)
		local addon = ns.Addons.Get(self.addon)
		self.version:SetText(addon and addon.version and L["Version %s"]:format(ns.Escape(ns.Plain(addon.version))) or "")
		self.title:SetText(verdict.title)
		self.state:SetText(state[1])
		ns.Paint(self.state, state[2])
		self.body:SetText(text or "")

		-- Each part goes under the one before, whatever the length of the texts
		local y = 60 + math.ceil(self.body:GetStringHeight()) + 10
		local hasAdvice = (advice or "") ~= ""
		self.advice:SetShown(hasAdvice)
		if hasAdvice then
			self.advice.body:SetText(advice)
			local height = 25 + math.ceil(self.advice.body:GetStringHeight()) + 9
			self.advice:SetHeight(height)
			self.advice:SetPoint("TOPLEFT", 0, -y)
			y = y + height + 6
		end
		self.errors:SetPoint("TOPLEFT", 0, -y)
		self.errors.height = math.max(120, HEIGHT - y)
		self.errors:SetErrors(verdict.errors or {}, verdict.past)
	end
end


----------------------------------------------------------------
-- "Other errors": the ones that belong to no addon
----------------------------------------------------------------
local ORIGINS = {
	typed = L["Typed by you: /run or a macro"],
	blizzard = L["Probably the game itself"],
}

function ns.PAGES.others(page)
	page.title = Title(page)
	page.body = ns.CreateParagraph(page, "GameFontHighlightSmall", INSIDE)
	page.body:SetPoint("TOPLEFT", 8, -28)
	page.errors = CreateErrorView(page, HEIGHT - 62, TALL, function(entry)
		return ORIGINS[entry.sort] or L["Origin not known"]
	end)
	page.errors:SetPoint("TOPLEFT", 0, -62)
	page.logo = page:CreateTexture(nil, "ARTWORK")		-- alone on the page when there is nothing
	page.logo:SetTexture(ns.LOGO)
	page.logo:SetSize(96, 96)
	page.logo:SetPoint("CENTER")

	function page:Redraw()
		local entries = ns.OtherErrors()
		local why, advice = ns.Blindness()
		self.title:SetText(why and L["Errors can't be seen"] or #entries > 0 and L["Errors not linked to an addon"] or L["No other error"])
		ns.Paint(self.title, why and ns.ORANGE or ns.GOLD)
		self.body:SetText(why and why .. "\n" .. advice
			or #entries > 0 and L["A command or a macro you typed, the game itself, or an origin that can't be told. Nothing to do, unless one of them bothers you."]
			or L["Failed commands and macros, and bugs of the game, will be here."])
		self.logo:SetShown(#entries == 0 and not why)
		self.errors:SetErrors(entries)
	end
end


----------------------------------------------------------------
-- "Find the culprit". The search (Finder.lua) decides everything: this page shows what it says.
----------------------------------------------------------------

-- A button or a command of the search may answer false, and why
function ns.TellRefusal(ok, why)
	if ok ~= false or not why then return end
	local isUnread = why == "unknown" or why == "kept"		-- "kept": only when its page can't be shown now
	ns.Print(isUnread and L["the game doesn't give the list of addons yet: try again in a moment"] or why)
end


-- Nothing is being searched: explains, honestly, what it costs
local function StartPrompt()
	local canStart, reason, reloads = ns.Finder.CanStart()
	local parts = {
		L["Something is broken and you don't know which addon does it? We can find it together."],
		L["Part of your addons is turned off, the game reloads, and you say if the problem is still there. Then again, until the culprit is found."],
		L["Your choice of addons is saved first and put back at the end. You can stop at any time."],
	}
	if reloads then
		table.insert(parts, 3, L["Count about %d reloads. It depends on your answers: sometimes only a few, sometimes twice as many. Do it in a quiet place, out of combat."]:format(reloads))
	end
	local text = table.concat(parts, "\n\n")
	if not canStart then
		return { title = L["Which addon is it?"], buttons = {},
			text = text .. "\n\n|cffff9040" .. (reason or L["Not possible right now."]) .. "|r" }
	end
	return { title = L["Which addon is it?"], text = text,
		buttons = { { text = L["Start the search"], onClick = ns.Finder.Start, main = true } } }
end


function ns.PAGES.find(page)
	local BUTTON, GAP = 28, 6
	page.panel = CreateFrame("Frame", nil, page)
	page.panel:SetSize(WIDTH, HEIGHT)
	page.panel:SetPoint("TOPLEFT")
	ns.Kit.Panel(page.panel)
	page.title = ns.CreateParagraph(page.panel, "GameFontNormalLarge", WIDTH - 80)
	page.title:SetPoint("TOPLEFT", 40, -24)
	page.scroll = ns.Kit.Scroll(page.panel, WIDTH - 60, 100)
	page.body = ns.CreateParagraph(page.scroll.child, "GameFontHighlight", WIDTH - 80)
	page.body:SetPoint("TOPLEFT")
	page.buttons = {}

	local function Button(i)
		page.buttons[i] = page.buttons[i]
			or ns.Kit.Button(page.panel, 440, BUTTON, "", function(self) ns.TellRefusal(self.action.onClick()) end)
		return page.buttons[i]
	end

	function page:Redraw()
		local prompt = ns.Finder.Prompt() or ns.Finder.KeptPrompt() or StartPrompt()
		self.title:SetText(prompt.title or "")
		self.body:SetText(prompt.text or "")

		-- The buttons stay at the bottom; the text scrolls if it's too long for what is left
		local count = #(prompt.buttons or {})
		for i, action in ipairs(prompt.buttons or {}) do
			local button = Button(i)
			button.action = action
			button:SetText(action.text)
			button:GetFontString():SetWidth(424)			-- the name of an addon can be very long
			button:GetFontString():SetWordWrap(false)
			button:SetChosen(action.main == true)
			button:SetPoint("BOTTOM", 0, 20 + (count - i) * (BUTTON + GAP))
			button:Show()
		end
		for i = count + 1, #self.buttons do self.buttons[i]:Hide() end
		local top = 24 + math.ceil(self.title:GetStringHeight()) + 14
		self.scroll:SetPoint("TOPLEFT", 40, -top)
		self.scroll:SetHeight(HEIGHT - top - 20 - count * (BUTTON + GAP) - 10)
		self.scroll.child:SetHeight(math.ceil(self.body:GetStringHeight()) + 2)
		if self.shownText ~= prompt.text then self.scroll.at = 0 end
		self.shownText = prompt.text
		self.scroll:Fit()
	end
end


----------------------------------------------------------------
-- After a session that ended badly: what changed before it. Always "suspects": nothing proves more.
----------------------------------------------------------------
local function ChangeText(suspect)
	if suspect.change == "new" then return L["New"] end
	if suspect.change == "enabled" then return L["Turned on again"] end
	if suspect.from and suspect.to and ns.Plain(suspect.from) ~= ns.Plain(suspect.to) then
		return L["Updated from %s to %s"]:format(ns.Escape(ns.Plain(suspect.from)), ns.Escape(ns.Plain(suspect.to)))
	end
	return L["Updated"]
end


function ns.PAGES.crash(page)
	page.title = ns.CreateText(page, "GameFontNormalLarge")
	page.title:SetPoint("TOPLEFT", 8, -4)
	page.title:SetPoint("TOPRIGHT", -8, -4)
	page.title:SetText(L["A session of this character did not end normally"])
	page.body = ns.CreateParagraph(page, "GameFontHighlight", INSIDE)
	page.body:SetPoint("TOPLEFT", 8, -30)
	page.list = ns.CreateList(page, WIDTH, 200, SMALL)
	page.ok = ns.Kit.Button(page, 200, 26, L["Got it"], function()
		ns.Crash.Dismiss()
		ns.OpenPage("addons")
	end)
	page.ok:SetPoint("BOTTOMRIGHT", 0, 0)
	page.find = ns.Kit.Button(page, 200, 26, L["Find the culprit"], function() ns.OpenPage("find") end)
	page.find:SetPoint("RIGHT", page.ok, "LEFT", -6, 0)

	function page:Redraw()
		local last = ns.Crash.Last()
		if not last then ns.OpenPage("addons") return end
		local rows = {}
		for i, suspect in ipairs(last.suspects or {}) do
			rows[i] = { name = ns.Plain(suspect.title or suspect.name), right = ChangeText(suspect), strip = ns.ORANGE,
				onClick = function() ns.OpenPage("detail", suspect.name) end }
		end
		local text = #rows > 0 and L["The suspects: the addons that changed since the last session that went well. Nothing proves it was one of them: a bug of the game, a driver or a power cut looks the same."]
			or L["No suspect: no addon changed since the last session that went well. The cause is probably elsewhere: the game, a driver, a power cut."]
		if last.unknown then text = L["It is the first session followed here, so there is nothing to compare it with: no suspect to name."] end
		if last.lost and last.lost >= 60 then
			text = L["About %d min of play were not saved."]:format(math.floor(last.lost / 60 + 0.5)) .. "\n" .. text
		end
		self.body:SetText(text)
		local y = 30 + math.ceil(self.body:GetStringHeight()) + 10
		self.list.panel:SetPoint("TOPLEFT", 0, -y)
		self.list:Resize(HEIGHT - y - 34)
		self.list.panel:SetShown(#rows > 0)
		self.list:SetRows(rows)
	end
end


----------------------------------------------------------------
-- A report to copy, for the author of an addon
----------------------------------------------------------------
function ns.PAGES.report(page)
	page.back = ns.Kit.Button(page, 150, 22, L["< Back"], function()
		if page.addon then ns.OpenPage("detail", page.addon) else ns.OpenPage("addons") end
	end)
	page.back:SetPoint("TOPLEFT", 0, -2)
	page.title = ns.CreateText(page, "GameFontNormalLarge")
	page.title:SetPoint("TOPLEFT", 162, -5)
	page.title:SetText(L["Press Ctrl+C to copy"])
	page.body = ns.CreateParagraph(page, "GameFontHighlightSmall", INSIDE)
	page.body:SetPoint("TOPLEFT", 8, -32)
	page.body:SetText(L["Then paste it (Ctrl+V) on the page of the addon, in its comments, or to someone who helps you. Read it before you send it: the name of your character is removed, but an error can hold other texts."])
	page.box = ns.Kit.TextBox(page, WIDTH, HEIGHT - 62)
	page.box:SetPoint("TOPLEFT", 0, -62)

	-- Written once, when the player asks for it: a text that changes can't be selected
	function page:Enter(name)
		self.addon = name
		self.box:SetText(ns.Report(name) or "")
		self.box:SelectAll()
	end
	function page:Redraw() end
end
