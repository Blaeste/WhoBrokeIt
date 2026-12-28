Test("the core loads, saves and survives a kill", function()
	local G = NewGame({ only = true, addons = { { name = "A" } } })
	G.Start()
	eq(type(G.db.errors), "table", "saved data")
	eq(G.ns.ADDON, "!WhoBrokeIt", "name")
	G.db.ui.x = 1
	G.Reload()
	eq(G.db.ui.x, 1, "kept by a reload")
	G.db.ui.x = 2
	G.Kill()
	G.Start()
	eq(G.db.ui.x, 1, "a kill writes nothing")
	eq(G.On().A, true, "enabled")
end)

Test("a function that fails doesn't stop the others, and its error is not hidden", function()
	local G = NewGame({ only = true })
	G.Start()
	local ran, seen = 0, G.gameSaw or 0
	G.ns.On("PLAYER_REGEN_ENABLED", function() error("oops") end)
	G.ns.On("PLAYER_REGEN_ENABLED", function() ran = ran + 1 end)
	G.Fire("PLAYER_REGEN_ENABLED")
	eq(ran, 1, "the next one runs")
	eq((G.gameSaw or 0) - seen, 1, "the game sees the error")
	local failed = 0
	G.ns.OnChange(function() failed = failed + 1 error("oops again") end)
	G.ns.OnChange(function() ran = ran + 1 end)
	G.ns.Changed()
	G.Wait(0.2)
	eq(ran > 1, true, "a window that fails doesn't stop the others")
	for _ = 1, 60 do G.ns.Changed() G.Wait(1) end
	eq(failed, 3, "it isn't called for ever")
end)

Test("a function of ours that fails on our own event is left alone, not one on an event of the game", function()
	local G = NewGame({ only = true })
	G.Start()
	local ours, game, others = 0, 0, 0
	G.ns.On("WBI_TEST", function() ours = ours + 1 error("oops") end)
	G.ns.On("WBI_TEST", function() others = others + 1 end)
	G.ns.On("PLAYER_REGEN_ENABLED", function() game = game + 1 error("oops") end)
	for _ = 1, 10 do G.ns.Send("WBI_TEST") G.Fire("PLAYER_REGEN_ENABLED") end
	eq(ours, 3) eq(others, 10) eq(game, 10)
end)
