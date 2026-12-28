-- widgets.lua: the fake frames, textures, texts and secret values of the simulator,
-- taken from MiniMeter (https://github.com/Blaeste/MiniMeter, MIT licence).
-- Each dofile() starts a new game: nothing is left of the one before.

local ADDON = "!WhoBrokeIt"

----------------------------------------------------------------
-- Secret values: in combat, the game gives the addon numbers and names it
-- can display but not read. Here a secret is a table that raises an error
-- on arithmetic, comparison, indexing or call, like in game.
-- Differences with the game: type() says "table", and string.format()
-- refuses it (the widgets accept it, and that's what the addon uses).
----------------------------------------------------------------
local Secret = {}   -- metatable of every fake secret, and the key of its real value

local function Forbidden()
    error("attempt to use a secret value (arithmetic, comparison, index or call)", 2)
end

Secret.__add, Secret.__sub, Secret.__mul, Secret.__div = Forbidden, Forbidden, Forbidden, Forbidden
Secret.__mod, Secret.__pow, Secret.__unm = Forbidden, Forbidden, Forbidden
Secret.__lt, Secret.__le, Secret.__index, Secret.__call = Forbidden, Forbidden, Forbidden, Forbidden

local function MakeSecret(value)
    return setmetatable({ [Secret] = value }, Secret)
end

-- The real value behind a secret (in game, only the widgets can do that)
local function Reveal(value)
    if getmetatable(value) == Secret then return rawget(value, Secret) end
    return value
end

-- Reveal() on every value of a list
local function RevealAll(...)
    if select("#", ...) == 0 then return end
    return Reveal((...)), RevealAll(select(2, ...))
end

-- Concatenation is allowed: it gives a secret string
function Secret.__concat(a, b)
    return MakeSecret(Reveal(a) .. Reveal(b))
end

function issecretvalue(value)
    return getmetatable(value) == Secret
end

-- The first line of the addon in the call stack, "file:line: ". A function that
-- ends with "return F(...)" is no longer in the stack (tail call): then it's the
-- line that called that function.
local function AddonLine()
    for level = 2, 30 do
        local info = debug.getinfo(level, "Sl")
        if not info then break end
        if info.short_src:sub(1, #ADDON + 1) == ADDON .. "/" then
            return info.short_src .. ":" .. info.currentline .. ": "
        end
    end
    return ""
end

-- Empties a table and keeps it (WoW's table.wipe)
function wipe(t)
    for key in pairs(t) do t[key] = nil end
    return t
end

-- Who listens to what: listeners["PLAYER_LOGIN"] = { frame1, frame2, ... }
local listeners = {}

-- Like the game, a wrong argument is an error, at the addon's line
local function ArgError(n, fname, message)
    error(AddonLine() .. string.format("bad argument #%d to '%s' (%s)", n, fname, message), 0)
end

local function CheckNumber(value, n, fname)
    if type(value) ~= "number" then
        ArgError(n, fname, "number expected, got " .. type(value))
    end
end

-- A secret passed to the game's functions: the simulator refuses it. In game, the
-- documentation says these functions take secrets only from Blizzard's own code.
local function CheckNotSecret(value, n, fname)
    if issecretvalue(value) then
        ArgError(n, fname, "secret value: test it with issecretvalue first")
    end
end

-- Colors go from 0 to 1 in WoW, not from 0 to 255. The alpha is optional.
local function CheckColor(fname, r, g, b, a)
    local values = { r, g, b, a }
    for n = 1, 4 do
        local value = values[n]
        if n < 4 or value ~= nil then
            CheckNumber(value, n, fname)
            if value < 0 or value > 1 then
                ArgError(n, fname, "colors go from 0 to 1, got " .. value)
            end
        end
    end
end

-- Fake widgets (frames, textures, texts, fonts): they remember what the addon
-- sets, for the checks of the scenario and for the drawing of sim/html.lua
local Widget = {}   -- the methods every fake widget shares

local function noop() end

-- Real WoW methods that change nothing we check or draw: they do nothing here
local IGNORED = {
    "SetClampedToScreen", "SetOrientation", "SetMovable", "EnableMouse", "EnableMouseWheel",
    "RegisterForDrag", "StartMoving", "StopMovingOrSizing", "SetHighlightFontObject",
    "SetFrameStrata", "SetFrameLevel", "RegisterForClicks",
    "SetAutoFocus", "ClearFocus", "SetValueStep", "SetFocus", "HighlightText",
    "SetMaxLetters", "SetCursorPosition", "SetScrollChild", "SetJustifyV", "SetSpacing", "Raise", "SetToplevel",
    "SetTextInsets", "SetVerticalScroll", "UnregisterAllEvents",
}
for i = 1, #IGNORED do
    Widget[IGNORED[i]] = noop
end

-- Any other name with a capital letter is a typo, or a method the simulator
-- does not know yet: stop at the addon's line that uses it
local WidgetMeta = {
    __index = function(self, key)
        local method = Widget[key]
        if method then return method end
        if key == "Instructions" then return nil end        -- a field of the game's search box
        if key:match("^%u") then
            error("unknown widget method '" .. key .. "' (typo, or add it to the simulator)", 2)
        end
    end,
}

-- kind: "Frame", "StatusBar", "Button", "Texture", "FontString" or "Font"
local function NewWidget(kind, parent)
    return setmetatable({ kind = kind, parent = parent, scripts = {}, shown = true,
        points = {}, regions = {}, children = {} }, WidgetMeta)
end

local function IsWidget(value)
    return getmetatable(value) == WidgetMeta
end

-- The events of the game. Like the game, registering another name is an error
local EVENTS = {}
for name in ([[
    ADDON_LOADED PLAYER_LOGIN PLAYER_ENTERING_WORLD PLAYER_REGEN_DISABLED PLAYER_REGEN_ENABLED
    PLAYER_LEAVING_WORLD PLAYER_LOGOUT ADDONS_UNLOADING PLAYER_CAMPING TIME_PLAYED_MSG
    ADDON_ACTION_BLOCKED ADDON_ACTION_FORBIDDEN MACRO_ACTION_BLOCKED MACRO_ACTION_FORBIDDEN LUA_WARNING
]]):gmatch("%S+") do
    EVENTS[name] = true
end

function Widget:RegisterEvent(event)
    if not EVENTS[event] then
        error(AddonLine() .. "RegisterEvent: unknown event " .. tostring(event), 0)
    end
    listeners[event] = listeners[event] or {}
    table.insert(listeners[event], self)
end

-- Script names WoW knows: any other name is an error, like in game
local SCRIPTS = {
    OnEvent = true, OnUpdate = true, OnClick = true, OnEnter = true, OnLeave = true,
    OnDragStart = true, OnDragStop = true, OnMouseDown = true, OnMouseUp = true,
    OnShow = true, OnHide = true, OnMouseWheel = true,
    OnTextChanged = true, OnEnterPressed = true, OnValueChanged = true, OnEscapePressed = true,
    OnEditFocusGained = true, OnVerticalScroll = true, OnScrollRangeChanged = true, OnChar = true,
}

function Widget:SetScript(name, fn)
    if not SCRIPTS[name] then
        error("unknown script '" .. tostring(name) .. "' (WoW script names look like OnClick)", 2)
    end
    self.scripts[name] = fn
end

-- Runs after the script that is already there
function Widget:HookScript(name, fn)
    local before = self.scripts[name]
    self:SetScript(name, before and function(...) before(...) fn(...) end or fn)
end

-- The font of a text: its own, or the one of its font object
local function FontOf(widget)
    if widget.fontPath then return widget end
    return widget.fontObject
end

-- A text without a font can't be drawn: the game refuses it
local function CheckFont(widget, fname)
    if widget.kind == "FontString" and not (FontOf(widget) and FontOf(widget).fontPath) then
        error(AddonLine() .. fname .. "(): Font not set (give the FontString a font object, or call SetFont)", 0)
    end
end

-- Widgets accept secrets: they reveal them to display them.
-- The text of a button is in its font string, created by its first SetText
function Widget:SetText(text)
    if self.kind == "Button" then
        if not self.fontString then
            self.fontString = NewWidget("FontString", self)
            self.fontString.layer = "ARTWORK"
        end
        self.fontString.fontObject = self.fontObject
        self.fontString:SetText(text)
        return
    elseif self.kind == "EditBox" then
        self.text = text
        if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
        return
    end
    CheckFont(self, "SetText")
    self.text = Reveal(text)
end
function Widget:SetMultiLine(isMulti) self.multiLine = isMulti end
function Widget:GetFontString() return self.fontString end
function Widget:GetText()
    if self.kind == "Button" then return self.fontString and self.fontString.text end
    return self.text
end
function Widget:SetFormattedText(fmt, ...)
    CheckFont(self, "SetFormattedText")
    local ok, text = pcall(string.format, fmt, RevealAll(...))
    if not ok then
        -- A % sign alone: in a format, it is written %%
        local plain = type(fmt) == "string" and fmt:gsub("%%%%", "") or ""   -- without the %% signs
        if plain:find("%%[^%-%d%.cdiouxXeEfgGqs]") or plain:find("%%$") then
            text = text .. " (to show a % sign, write %% in the format)"
        end
        error(AddonLine() .. "SetFormattedText: " .. text, 0)
    end
    self.text = text
end
function Widget:SetMinMaxValues(min, max) self.min, self.max = Reveal(min), Reveal(max) end
function Widget:SetValue(value)
    self.value = Reveal(value)
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, self.value) end
end
function Widget:UnregisterEvent(event)
    for i, frame in ipairs(listeners[event] or {}) do
        if frame == self then table.remove(listeners[event], i) return end
    end
end
-- A rough height: enough to stack texts
function Widget:GetStringHeight()
    local size = (FontOf(self) or {}).fontSize or 12
    local lines = 0
    for line in ((self.text or "") .. "\n"):gmatch("(.-)\n") do
        lines = lines + math.max(1, math.ceil(#line * size * 0.5 / math.max(1, self.width or 1000)))
    end
    return lines * size * 1.2
end
function Widget:GetStringWidth() return #(self.text or "") * ((FontOf(self) or {}).fontSize or 12) * 0.5 end
function Widget:GetFrameLevel() return 1 end
function Widget:SetHighlightTexture(file)
    self.highlight = NewWidget("Texture", self)
    self.highlight.file = file
end
function Widget:GetHighlightTexture() return self.highlight end
function Widget:SetThumbTexture(file)
    self.thumb = NewWidget("Texture", self)
    self.thumb.file = file
end
function Widget:GetThumbTexture() return self.thumb end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:SetShown(shown) self.shown = shown and true or false end
function Widget:IsShown() return self.shown end
-- Shown, and every parent shown too
function Widget:IsVisible()
    if not self.shown then return false end
    if self.parent then return self.parent:IsVisible() end
    return true
end
function Widget:IsMouseOver() return self.mouseOver == true end   -- set by the scenario

-- Position: each point is { point, relativeTo, relativePoint, x, y }
local POINTS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

-- SetPoint(point [, relativeTo [, relativePoint]] [, x, y]), like the game.
-- Setting a point the widget already has moves it.
function Widget:SetPoint(point, ...)
    if not POINTS[point] then ArgError(1, "SetPoint", "unknown point " .. tostring(point)) end
    local relativeTo, relativePoint, x, y
    if type((...)) == "number" then
        x, y = ...
    else
        relativeTo, relativePoint, x, y = ...
        if type(relativePoint) == "number" then
            relativePoint, x, y = nil, relativePoint, x
        end
    end
    if type(relativeTo) == "string" then relativeTo = _G[relativeTo] end
    if relativeTo ~= nil and not IsWidget(relativeTo) then
        ArgError(2, "SetPoint", "a frame or a region expected")
    end
    if relativePoint ~= nil and not POINTS[relativePoint] then
        ArgError(3, "SetPoint", "unknown point " .. tostring(relativePoint))
    end
    if x ~= nil then CheckNumber(x, 4, "SetPoint") end
    if y ~= nil then CheckNumber(y, 5, "SetPoint") end
    local anchor = { point, relativeTo or self.parent, relativePoint or point, x or 0, y or 0 }
    for i = 1, #self.points do
        if self.points[i][1] == point then
            self.points[i] = anchor
            return
        end
    end
    self.points[#self.points + 1] = anchor
end
function Widget:GetPoint(i)
    local anchor = self.points[i or 1]
    if anchor then return unpack(anchor) end
end
function Widget:GetNumPoints() return #self.points end
function Widget:ClearAllPoints() self.points = {} end
function Widget:SetAllPoints(relativeTo)
    self.points = {}
    self:SetPoint("TOPLEFT", relativeTo or self.parent, "TOPLEFT")
    self:SetPoint("BOTTOMRIGHT", relativeTo or self.parent, "BOTTOMRIGHT")
end

function Widget:SetSize(width, height)
    CheckNumber(width, 1, "SetSize")
    CheckNumber(height, 2, "SetSize")
    self.width, self.height = width, height
end
function Widget:GetWidth() return self.width or 0 end
function Widget:GetHeight() return self.height or 0 end
function Widget:GetScript(name) return self.scripts[name] end

-- The scale of a frame: the points and the sizes are counted in it. The size on the
-- screen is the product of the frame's scale and of its parents'
function Widget:SetScale(scale)
    CheckNumber(scale, 1, "SetScale")
    if not (scale > 0) then ArgError(1, "SetScale", "a scale is above 0, got " .. scale) end
    self.scale = scale
end
function Widget:GetScale() return self.scale or 1 end
function Widget:GetEffectiveScale()
    return self:GetScale() * (self.parent and self.parent:GetEffectiveScale() or 1)
end
function Widget:SetWidth(width) CheckNumber(width, 1, "SetWidth") self.width = width end
function Widget:SetHeight(height) CheckNumber(height, 1, "SetHeight") self.height = height end

-- Textures and texts, in a draw layer of their frame
local LAYERS = { BACKGROUND = true, BORDER = true, ARTWORK = true, OVERLAY = true, HIGHLIGHT = true }

local function CheckLayer(layer, fname)
    if layer ~= nil and not LAYERS[layer] then
        ArgError(2, fname, "unknown draw layer " .. tostring(layer) .. " (BACKGROUND, BORDER, ARTWORK, OVERLAY, HIGHLIGHT)")
    end
end

-- A font object, given by its name or as it is
local function ToFont(font, n, fname)
    local value = font
    if type(font) == "string" then value = _G[font] end
    if not (IsWidget(value) and value.kind == "Font") then
        ArgError(n, fname, "unknown font object " .. tostring(font))
    end
    return value
end

function Widget:CreateTexture(name, layer)
    CheckLayer(layer, "CreateTexture")
    local texture = NewWidget("Texture", self)
    texture.layer = layer or "ARTWORK"
    self.regions[#self.regions + 1] = texture
    return texture
end

function Widget:CreateFontString(name, layer, template)
    CheckLayer(layer, "CreateFontString")
    local text = NewWidget("FontString", self)
    text.layer = layer or "ARTWORK"
    if template ~= nil then text.fontObject = ToFont(template, 3, "CreateFontString") end
    self.regions[#self.regions + 1] = text
    return text
end

function Widget:SetColorTexture(r, g, b, a)
    CheckColor("SetColorTexture", r, g, b, a)
    self.file, self.color, self.texCoord = nil, { r, g, b, a or 1 }, nil
end

-- SetTexture(file [, wrapH, wrapV]): a file path or a fileID
function Widget:SetTexture(file, wrapH)
    if file ~= nil and type(file) ~= "string" and type(file) ~= "number" then
        ArgError(1, "SetTexture", "file path or fileID expected, got " .. type(file))
    end
    if wrapH ~= nil and type(wrapH) ~= "string" and type(wrapH) ~= "boolean" then
        ArgError(2, "SetTexture", "wrap mode expected, got " .. type(wrapH))
    end
    self.file, self.color, self.texCoord = file, nil, nil
end

function Widget:SetVertexColor(r, g, b, a)
    CheckColor("SetVertexColor", r, g, b, a)
    self.vertexColor = { r, g, b, a or 1 }
end

function Widget:SetDesaturated(isGrey)
    self.desaturated = isGrey and true or false
end

-- SetTexCoord(left, right, top, bottom): the part of the image to show, from 0 to 1
function Widget:SetTexCoord(...)
    local count = select("#", ...)
    if count ~= 4 and count ~= 8 then ArgError(1, "SetTexCoord", "4 or 8 numbers expected, got " .. count) end
    for i = 1, count do CheckNumber((select(i, ...)), i, "SetTexCoord") end
    self.texCoord = { ... }
end

function Widget:SetStatusBarTexture(file)
    if type(file) ~= "string" and type(file) ~= "number" then
        ArgError(1, "SetStatusBarTexture", "file path or fileID expected, got " .. type(file))
    end
    self.barFile = file
end
function Widget:SetStatusBarColor(r, g, b, a)
    CheckColor("SetStatusBarColor", r, g, b, a)
    self.barColor = { r, g, b, a or 1 }
end

-- Fonts: font objects and texts share these methods
function Widget:SetFont(path, size, flags)
    if type(path) ~= "string" then ArgError(1, "SetFont", "font file expected, got " .. type(path)) end
    CheckNumber(size, 2, "SetFont")
    if type(flags) ~= "string" then ArgError(3, "SetFont", "flags expected: \"\" for none, or \"OUTLINE\"...") end
    self.fontPath, self.fontSize, self.fontFlags = path, size, flags
    return true
end
function Widget:SetFontObject(font) self.fontObject = ToFont(font, 1, "SetFontObject") end
function Widget:SetNormalFontObject(font)
    self.fontObject = ToFont(font, 1, "SetNormalFontObject")
    if self.fontString then self.fontString.fontObject = self.fontObject end
end
function Widget:SetTextColor(r, g, b, a)
    CheckColor("SetTextColor", r, g, b, a)
    self.textColor = { r, g, b, a or 1 }
end
function Widget:SetShadowColor(r, g, b, a)
    CheckColor("SetShadowColor", r, g, b, a)
    self.shadowColor = { r, g, b, a or 1 }
end
function Widget:SetShadowOffset(x, y)
    CheckNumber(x, 1, "SetShadowOffset")
    CheckNumber(y, 2, "SetShadowOffset")
    self.shadowOffset = { x, y }
end
function Widget:SetJustifyH(justify)
    if justify ~= "LEFT" and justify ~= "CENTER" and justify ~= "RIGHT" then
        ArgError(1, "SetJustifyH", "LEFT, CENTER or RIGHT expected, got " .. tostring(justify))
    end
    self.justifyH = justify
end
function Widget:SetWordWrap(wrap) self.wordWrap = wrap and true or false end

function CreateFrame(frameType, name, parent, template)
    local frame = NewWidget(frameType, parent)
    if parent then parent.children[#parent.children + 1] = frame end
    if name then _G[name] = frame end   -- a named frame is also a global, like in WoW
    return frame
end

-- CreateFont("Name"): a font object, also a global
function CreateFont(name)
    local font = NewWidget("Font")
    if name then _G[name] = font end
    return font
end

-- A few of the game's font objects
local function GameFont(name, size, r, g, b)
    local font = CreateFont(name)
    font:SetFont("Fonts\\FRIZQT__.TTF", size, "")
    font:SetTextColor(r, g, b)
    font:SetShadowOffset(1, -1)
    font:SetShadowColor(0, 0, 0, 1)
end
GameFont("GameFontNormal", 12, 1, 0.82, 0)
GameFont("GameFontNormalSmall", 10, 1, 0.82, 0)
GameFont("GameFontNormalLarge", 16, 1, 0.82, 0)
GameFont("GameFontHighlight", 12, 1, 1, 1)
GameFont("GameFontHighlightSmall", 10, 1, 1, 1)

-- The screen
UIParent = NewWidget("Frame")
UIParent.width, UIParent.height = 1024, 768

-- The minimap, in the top right corner of the screen
Minimap = NewWidget("Frame", UIParent)
Minimap.width, Minimap.height = 140, 140
function Minimap:GetCenter() return 934, 678 end

-- The game's tooltip: it keeps its owner and its lines
GameTooltip = NewWidget("GameTooltip", UIParent)
GameTooltip.shown = false
GameTooltip.lines = {}
function GameTooltip:SetOwner(owner, anchor)
    if not IsWidget(owner) then ArgError(1, "SetOwner", "a frame expected") end
    if type(anchor) ~= "string" or not anchor:match("^ANCHOR_") then ArgError(2, "SetOwner", "unknown anchor " .. tostring(anchor)) end
    self.owner, self.lines, self.shown = owner, {}, false
end
function GameTooltip:IsOwned(frame) return self.owner == frame end
function GameTooltip:SetText(text) self.lines = { text } end
function GameTooltip:AddLine(text, r, g, b)
    if type(text) ~= "string" then ArgError(1, "AddLine", "string expected, got " .. type(text)) end
    if r ~= nil then CheckColor("AddLine", r, g, b) end
    self.lines[#self.lines + 1] = text
end
function GameTooltip:Hide() self.shown, self.owner = false, nil end
function GameTooltip_Hide() GameTooltip:Hide() end


-- Sends an event to every frame that listens to it
local function FireEvent(event, ...)
    if not EVENTS[event] then error("FireEvent: unknown event " .. tostring(event)) end
    for _, frame in ipairs(listeners[event] or {}) do
        if frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
    end
end

return { MakeSecret = MakeSecret, FireEvent = FireEvent, IsWidget = IsWidget, ArgError = ArgError }
