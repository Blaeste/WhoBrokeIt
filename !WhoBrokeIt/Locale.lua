-- Locale.lua: the texts. ns.L["English text"] gives the text in the game's language,
-- or the English one when it isn't translated. The French texts are in Locales/.

local addonName, ns = ...

ns.L = setmetatable({}, { __index = function(_, text) return text end })
