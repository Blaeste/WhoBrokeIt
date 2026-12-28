-- frFR_Errors.lua: the French texts of Verdict.lua

local addonName, ns = ...
if GetLocale() ~= "frFR" then return end
local L = ns.L

L["once"] = "une fois"
L["%d times"] = "%d fois"

-- Errors
L["It made an error, seen %s, the last time on %s."] = "Il a fait une erreur, vue %s, la dernière fois le %s."
L["It made %d errors, seen %s in all, the last time on %s."] = "Il a fait %d erreurs, vues %s en tout, la dernière fois le %s."
L["Probably the cause of an error, seen %s, the last time on %s."] = "Sans doute la cause d'une erreur, vue %s, la dernière fois le %s."
L["Probably the cause of %d errors, seen %s in all, the last time on %s."] = "Sans doute la cause de %d erreurs, vues %s en tout, la dernière fois le %s."
L["It needs the library %s and doesn't find it. Install the addon again, with all its files. If that is not enough, tell its author."] = "Il a besoin de la bibliothèque %s et ne la trouve pas. Réinstalle l'addon, avec tous ses fichiers. Si ça ne suffit pas, préviens son auteur."
L["It was made for an older version of the game: look for an update. If there is none, copy the report and send it to its author."] = "Il a été fait pour une version plus ancienne du jeu : cherche une mise à jour. S'il n'y en a pas, copie le rapport et envoie-le à son auteur."
L["Look for an update. If you already have the last version, copy the report and send it to its author."] = "Cherche une mise à jour. Si tu as déjà la dernière version, copie le rapport et envoie-le à son auteur."
L["Not certain: it may only be close to the error. Look for an update. If it comes back, try a while without this addon, or send the report to its author."] = "Pas certain : il est peut-être seulement proche de l'erreur. Cherche une mise à jour. Si ça revient, essaie un moment sans cet addon, ou envoie le rapport à son auteur."

-- Blocked
L["Blizzard refused something it tried to do, %s, the last time on %s."] = "Blizzard lui a refusé une action, %s, la dernière fois le %s."
L["Often harmless. If a button or a window doesn't react, type /reload out of combat. If it comes back, update the addon or send the report to its author."] = "Souvent sans gravité. Si un bouton ou une fenêtre ne réagit pas, tape /reload hors combat. Si ça revient, mets l'addon à jour ou envoie le rapport à son auteur."

-- Does not load
L["It doesn't load: it needs %s, which is not installed."] = "Il ne se charge pas : il a besoin de %s, qui n'est pas installé."
L["Install %s, or turn this addon off."] = "Installe %s, ou désactive cet addon."
L["It doesn't load: it needs %s, which is turned off."] = "Il ne se charge pas : il a besoin de %s, qui est désactivé."
L["Turn on %s in the list of addons, then reload."] = "Active %s dans la liste des addons, puis recharge l'interface."
L["It doesn't load: it needs %s, which is made for an older version of the game."] = "Il ne se charge pas : il a besoin de %s, qui est fait pour une version plus ancienne du jeu."
L["Update %s. If there is no update, tick \"Load out of date AddOns\" in the list of addons."] = "Mets %s à jour. S'il n'y a pas de mise à jour, coche « Charger les addons obsolètes » dans la liste des addons."
L["It doesn't load: an addon it needs doesn't load."] = "Il ne se charge pas : un addon dont il a besoin ne se charge pas."
L["Look at the addons it needs: update them, or install them again."] = "Regarde les addons dont il a besoin : mets-les à jour, ou réinstalle-les."
L["It doesn't load: it is made for an older version of the game."] = "Il ne se charge pas : il est fait pour une version plus ancienne du jeu."
L["Update it. If there is no update, tick \"Load out of date AddOns\" in the list of addons: it may work, or make errors."] = "Mets-le à jour. S'il n'y a pas de mise à jour, coche « Charger les addons obsolètes » dans la liste des addons : il marchera peut-être, ou fera des erreurs."
L["It doesn't load: its files are missing or damaged."] = "Il ne se charge pas : ses fichiers manquent ou sont abîmés."
L["Install it again."] = "Réinstalle-le."
L["It doesn't load: the game refuses it."] = "Il ne se charge pas : le jeu le refuse."
L["Look for another version of it, or remove it."] = "Cherche une autre version, ou supprime-le."
L["It is turned on, but it didn't load. The game says: %s."] = "Il est activé, mais il ne s'est pas chargé. Le jeu dit : %s."
L["Install it again. If that is not enough, tell its author."] = "Réinstalle-le. Si ça ne suffit pas, préviens son auteur."

-- Slow
L["It may slow the game down: about %d slow frames per minute."] = "Il ralentit peut-être le jeu : environ %d images lentes par minute."
L["Turn off what you don't use in its options. If the game still stutters, try a while without it."] = "Désactive ce que tu n'utilises pas dans ses options. Si le jeu saccade encore, essaie un moment sans lui."

-- Another addon keeps the errors
L["Can't tell: %s keeps the errors for itself, so they are not seen here."] = "Impossible à dire : %s garde les erreurs pour lui, on ne les voit donc pas ici."
L["Turn off %s, then reload."] = "Désactive %s, puis recharge l'interface."
L["Can't tell: another addon keeps the errors for itself, so they are not seen here."] = "Impossible à dire : un autre addon garde les erreurs pour lui, on ne les voit donc pas ici."
L["Look for an addon that shows or hides errors, turn it off, then reload."] = "Cherche un addon qui affiche ou cache les erreurs, désactive-le, puis recharge l'interface."

-- Fine, off
L["It loads only when it is needed. Nothing wrong seen."] = "Il ne se charge que quand on en a besoin. Rien d'anormal vu."
L["It had problems before its update. None seen since."] = "Il avait des problèmes avant sa mise à jour. Aucun vu depuis."
L["A problem was noted on %s. It did not come back in the last %d long sessions of the character that had it."] = "Un problème a été noté le %s. Il n'est pas revenu pendant les %d dernières longues sessions du personnage concerné."
L["A problem was noted on %s, before Who Broke It? was installed: the version of this addon at that time is not known. Not seen since."] = "Un problème a été noté le %s, avant l'installation de Who Broke It? : on ne sait pas quelle version de cet addon l'a fait. Pas revu depuis."
L["Nothing wrong seen in the last %d days."] = "Rien d'anormal vu ces %d derniers jours."
L["Nothing wrong seen since %s."] = "Rien d'anormal vu depuis le %s."
L["Nothing to do."] = "Rien à faire."
L["Turned off for this character."] = "Désactivé pour ce personnage."
L["Nothing to do. If you miss it, turn it on in the list of addons."] = "Rien à faire. S'il te manque, active-le dans la liste des addons."
L["Turned on, but it will load only after a reload."] = "Activé, mais il ne se chargera qu'après un rechargement."
L["Type /reload when you want it."] = "Tape /reload quand tu le veux."
