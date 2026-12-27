-- Dragon Haven : tests des chances de victoire et du conseil.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.BattleOddsTests)()
return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Shared = game:GetService("ReplicatedStorage").DragonHaven
	local Config = require(Shared.Config)
	local BattleOdds = require(Shared.BattleOdds)

	local function solve(d, stage, seed, slice)
		local job = BattleOdds.New(d, stage, seed)
		local steps = 0
		while not BattleOdds.Step(job, slice or 50) do
			steps += 1
			assert(steps < 2000, "le calcul ne finit pas")
			task.wait()
		end
		return job.result, job
	end

	test("01 niveau 1 au combat 1 : jouable", function()
		local r = solve(Config.NewData(), "1")
		assert(r.odds ~= "Hard", r.wins .. " victoires"); eq(r.advice, nil); eq(r.fights, BattleOdds.Fights)
	end)

	test("02 même graine, même résultat, quelle que soit la tranche", function()
		local a = solve(Config.NewData(), "1", 7, 1)
		local b = solve(Config.NewData(), "1", 7, 100)
		eq(a.wins, b.wins); eq(a.odds, b.odds)
	end)

	test("03 trop faible : le niveau conseillé est vérifié", function()
		local d = Config.NewData()
		local r = solve(d, "2")
		eq(r.odds, "Hard"); eq(r.advice.kind, "level"); eq(r.advice.level, 4); eq(r.advice.text, "Level your team to 4")
		eq(d.dragons["1"].level, 1, "données non modifiées")
		d.dragons["1"].level = r.advice.level
		assert(solve(d, "2").rate >= BattleOdds.Fair, "conseil faux")
	end)

	test("04 combat impossible : aucun conseil inventé", function()
		local r, job = solve(Config.NewData(), "20")
		eq(r.odds, "Hard"); eq(r.wins, 0); eq(r.advice.kind, "none"); eq(r.advice.text, "Try other dragons")
		assert(job.played <= 27 * BattleOdds.Fights, "combats joués : " .. job.played)
	end)

	test("05 équipe imbattable", function()
		local d = Config.NewData()
		for i = 1, 3 do
			d.dragons[tostring(i)] = { species = "Prismora", level = 10 }
		end
		local r = solve(d, "1")
		eq(r.odds, "Easy"); eq(r.rate, 1); eq(r.advice, nil)
	end)

	test("06 conseil d'espèce : un dragon possédé hors de l'équipe", function()
		local d = Config.NewData()
		d.dragons["1"].level = 10
		d.dragons["2"] = { species = "Aquafin", level = 10 }
		d.team = { "1" }
		local r = solve(d, "8")
		eq(r.odds, "Hard"); eq(r.advice.kind, "species"); eq(r.advice.species, "Aquafin")
		eq(r.advice.owned, true); eq(r.advice.slot, 2); eq(r.advice.text, "Try your Aquafin in slot 2")
		d.team = { "1", "2" }
		assert(solve(d, "8").rate >= BattleOdds.Fair, "conseil faux")
	end)

	test("07 signature et demandes invalides", function()
		local d = Config.NewData()
		local key = BattleOdds.Key(d, "1")
		d.gold += 100
		eq(BattleOdds.Key(d, "1"), key)
		d.dragons["1"].level = 2
		assert(BattleOdds.Key(d, "1") ~= key, "signature inchangée")
		eq(BattleOdds.New(d, "99"), nil)
		d.dragons = {}
		eq(BattleOdds.New(d, "1"), nil)
	end)

	test("08 hybride : l'espèce essayée est nommée", function()
		local d = Config.NewData()
		d.dragons["1"].level = 10
		d.dragons["2"] = { species = "Vaporis", level = 10 }
		d.team = { "1" }
		local r = solve(d, "8")
		eq(r.advice.species, "Vaporis"); eq(r.advice.text, "Try your Vaporis in slot 2")
	end)

	test("09 équipe automatique : seul un dragon que le jeu alignerait est essayé", function()
		local d = Config.NewData()
		for i = 2, 3 do
			d.dragons[tostring(i)] = { species = "Emberwing", level = 1 }
		end
		eq(BattleOdds.TeamWith(d, { species = "Aquafin", level = 1 }), nil, "à égalité, le plus récent reste dehors")
		local team, slot = BattleOdds.TeamWith(d, { species = "Voltwing", level = 1 })
		eq(slot, 1, "plus rare : il passe devant"); eq(team[1].species, "Voltwing"); eq(#team, 3)
		local key = BattleOdds.Key(d, "1")
		d.team = { "1", "2", "3" }
		assert(BattleOdds.Key(d, "1") ~= key, "mode absent de la signature")
		team, slot = BattleOdds.TeamWith(d, { species = "Aquafin", level = 1 })
		eq(slot, 3); eq(team[3].species, "Aquafin")
	end)

	return kit.done()
end
