-- frFR_Finder.lua: the French texts of the search (Finder.lua)

local addonName, ns = ...
if GetLocale() ~= "frFR" then return end
local L = ns.L

-- Buttons
L["Close"] = "Fermer"
L["Go on with the search"] = "Continuer la recherche"
L["I'm not sure: load it again"] = "Je ne sais pas : recharger ce test"
L["Keep everything as it was"] = "Tout garder comme avant"
L["Keep my addons as they are now"] = "Garder mes addons comme maintenant"
L["Leave %s off"] = "Laisser %s désactivé"
L["Leave them off"] = "Les laisser désactivés"
L["No, it is gone"] = "Non, il a disparu"
L["No, not now"] = "Non, pas maintenant"
L["Put everything back"] = "Tout remettre comme avant"
L["Reload"] = "Recharger"
L["Stop and put everything back"] = "Arrêter et tout remettre"
L["Yes, it is there"] = "Oui, il est là"
L["Yes, still there"] = "Oui, toujours là"
L["Yes, still there: end the search"] = "Oui, toujours là : finir la recherche"
L["I made a mistake: redo the last test"] = "Je me suis trompé : refaire le dernier test"
L["My last answer was wrong: go back to it"] = "Ma réponse d'avant était fausse : y revenir"

-- Questions
L["\"Yes\" ends the search here: the addons that are off can't be the cause. \"No\" goes on, to find which one it is."] = "« Oui » finit la recherche ici : les addons désactivés ne peuvent pas être en cause. « Non » la continue, pour trouver lequel c'est."
L["The number of tests depends on your answers: the search can end after one or two, or go on until one addon is left."] = "Le nombre de tests dépend de tes réponses : la recherche peut finir après un ou deux, ou continuer jusqu'à ce qu'il ne reste qu'un addon."
L["%s and %d more"] = "%s et %d de plus"
L["All your addons are off, except Who Broke It? itself."] = "Tous tes addons sont désactivés, sauf Who Broke It? lui-même."
L["Do what usually shows the problem, then answer. Take your time: the question waits, even if you leave the game."] = "Fais ce qui montre le problème d'habitude, puis réponds. Prends ton temps : la question t'attend, même si tu quittes le jeu."
L["If it is there, the first test turns off everything except Who Broke It? itself. Your addons come back at the end."] = "S'il est là, le premier test désactive tout sauf Who Broke It? lui-même. Tes addons reviennent à la fin."
L["Is the problem still there?"] = "Le problème est-il toujours là ?"
L["Is the problem there right now?"] = "Le problème est-il là en ce moment ?"
L["Keep Who Broke It? on until the end. If it gets turned off, turn it on again in the list of addons: it will offer to put everything back."] = "Garde Who Broke It? activé jusqu'à la fin. S'il est désactivé, réactive-le dans la liste des addons : il te proposera de tout remettre."
L["On for this test (%d): %s."] = "Activés pour ce test (%d) : %s."
L["Same test again. If you can't tell, play a little longer before you answer."] = "C'est le même test. Si tu hésites, joue un peu plus longtemps avant de répondre."
L["Test %d, about %d more after it."] = "Test %d, encore %d environ après."
L["Test %d, probably the last one."] = "Test %d, sans doute le dernier."
L["To check, everything is on except: %s."] = "Pour vérifier, tout est activé sauf : %s."
L["Your selection is saved, and all your addons are still on. Do what usually shows the problem, then answer."] = "Ta sélection est enregistrée, et tous tes addons sont encore activés. Fais ce qui montre le problème d'habitude, puis réponds."

-- Interrupted
L["Different from the test: %s."] = "Différents du test : %s."
L["Not as they were before the search: %s."] = "Pas comme avant la recherche : %s."
L["Not installed any more: %s. The search starts again without it."] = "Plus installé : %s. La recherche reprend au début, sans lui."
L["One more step"] = "Encore une étape"
L["Some addons are not back yet"] = "Des addons ne sont pas encore revenus"
L["The addons on are not those of the test. They were changed by hand, or Who Broke It? was off for a while."] = "Les addons activés ne sont pas ceux du test. Ils ont été changés à la main, ou Who Broke It? a été désactivé un moment."
L["The interface has to be reloaded to go on."] = "Il faut recharger l'interface pour continuer."
L["The search was interrupted"] = "La recherche a été interrompue"
L["Who Broke It? is back"] = "Who Broke It? est de retour"
L["Who Broke It? was turned off in the middle of a search. Your addons stayed as the test had left them, so some of them may be off."] = "Who Broke It? a été désactivé en pleine recherche. Tes addons sont restés comme le test les avait mis : certains peuvent être désactivés."
L["Your selection from before the search is still saved."] = "Ta sélection d'avant la recherche est toujours enregistrée."

-- Result
L["Your selection from before the search is still saved. If you keep your addons as they are now, it is forgotten."] = "Ta sélection d'avant la recherche est toujours enregistrée. Si tu gardes tes addons comme maintenant, elle est oubliée."
L["If your last answer was a mistake, you can redo that test alone: the search goes on from there."] = "Si ta dernière réponse était une erreur, tu peux refaire seulement ce test : la recherche continue à partir de là."
L["All your addons are back as they were."] = "Tous tes addons sont revenus comme avant."
L["No clear suspect"] = "Pas de suspect clair"
L["One suspect"] = "Un suspect"
L["Several suspects"] = "Plusieurs suspects"
L["The answers don't lead to one addon: the problem may come and go, or have several causes."] = "Tes réponses ne mènent pas à un addon précis : le problème va et vient peut-être, ou il a plusieurs causes."
L["The problem comes when these are on together: %s."] = "Le problème vient quand ils sont activés ensemble : %s."
L["The problem comes with: %s."] = "Le problème vient avec : %s."
L["The problem was still there with all your addons off. It comes from the game, its settings, or Who Broke It? itself, the only one left on."] = "Le problème était toujours là avec tous tes addons désactivés. Il vient du jeu, de ses réglages, ou de Who Broke It? lui-même, le seul resté activé."
L["To watch first: %s."] = "À surveiller d'abord : %s."
L["With the rest on, the problem was gone. That makes a suspect, not a proof: look for an update, or tell the author."] = "Avec tout le reste activé, le problème avait disparu. C'est un suspect, pas une preuve : cherche une mise à jour, ou préviens l'auteur."
L["Your addons don't seem to be the cause"] = "Tes addons ne semblent pas en cause"

-- Chat, and why a search can't start
L["A search is already going on."] = "Une recherche est déjà en cours."
L["No other addon is on."] = "Aucun autre addon n'est activé."
L["Not during a fight."] = "Pas pendant un combat."
L["Not installed any more, so not put back: %s."] = "Plus installé, donc pas remis : %s."
L["The game doesn't give the list of addons."] = "Le jeu ne donne pas la liste des addons."
L["The problem is not there with all your addons on: a reload may have been enough. Start again when it comes back."] = "Le problème n'est pas là avec tous tes addons activés : un rechargement a peut-être suffi. Recommence quand il reviendra."
L["Your addons are back as they were before the search."] = "Tes addons sont revenus comme avant la recherche."
L["Search closed. The selection from before is still saved: /wbi restore shows it."] = "Recherche fermée. La sélection d'avant est toujours enregistrée : /wbi restore la montre."

-- Installed during the search
L["All the addons of your selection are off. Still on: Who Broke It? itself, and what was installed during the search: %s."] = "Tous les addons de ta sélection sont désactivés. Restent activés : Who Broke It? lui-même, et ce qui a été installé pendant la recherche : %s."
L["If it is not that, it comes from the game, its settings, or Who Broke It? itself."] = "Si ce n'est pas ça, il vient du jeu, de ses réglages, ou de Who Broke It? lui-même."
L["Installed during the search, so on in every test: %s."] = "Installé pendant la recherche, donc activé dans tous les tests : %s."
L["The problem was still there with all the addons of your selection off. Look first at what was installed during the search, and stayed on: %s."] = "Le problème était toujours là avec tous les addons de ta sélection désactivés. Regarde d'abord ce qui a été installé pendant la recherche, et qui est resté activé : %s."

-- The older selection
L["An older selection is still saved"] = "Une ancienne sélection est encore enregistrée"
L["An older selection is still saved. Put it back or forget it first."] = "Une ancienne sélection est encore enregistrée. Remets-la ou oublie-la d'abord."
L["Forget the older selection"] = "Oublier l'ancienne sélection"
L["It was saved before a search that you closed with other addons on."] = "Elle date d'avant une recherche que tu as fermée avec d'autres addons activés."
L["It was saved on %s, before a search that you closed with other addons on."] = "Elle date du %s, avant une recherche que tu as fermée avec d'autres addons activés."
L["Off in it, on now: %s."] = "Désactivés dans cette sélection, activés maintenant : %s."
L["On in it, off now: %s."] = "Activés dans cette sélection, désactivés maintenant : %s."
L["Put the older selection back"] = "Remettre l'ancienne sélection"
L["The game stopped before everything was saved. The test has to be loaded again."] = "Le jeu s'est arrêté avant d'avoir tout enregistré. Il faut recharger ce test."
L["Your addons are the same now."] = "Tes addons sont pareils maintenant."
L["Your addons stay as they are now. The selection from before the search is still saved."] = "Tes addons restent comme maintenant. La sélection d'avant la recherche est toujours enregistrée."
