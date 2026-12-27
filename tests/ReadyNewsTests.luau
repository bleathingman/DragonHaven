-- Dragon Haven : tests des annonces « c'est prêt ».
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.ReadyNewsTests)()
return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Shared = game:GetService("ReplicatedStorage").DragonHaven
	local Config = require(Shared.Config)
	local ReadyNews = require(Shared.ReadyNews)

	local function job(startedAt, readyAt)
		return { food = "EmberBerries", qty = 50, startedAt = startedAt, readyAt = readyAt }
	end
	local function busy()
		local d = Config.NewData()
		d.eggs = { { id = 1, species = "Emberwing", readyAt = 100 } }
		d.breeding = { species = "Vaporis", startedAt = 0, readyAt = 200 }
		d.buildings["2"].jobs = { ["1"] = job(0, 60) }
		return d
	end

	test("01 rien de prêt : rien", function()
		local m, d = {}, busy()
		eq(ReadyNews.Update(m, d, 10), nil)
		eq(ReadyNews.Update(m, d, 11), nil)
	end)

	test("02 chaque nouveauté une seule fois", function()
		local m, d = {}, busy()
		ReadyNews.Update(m, d, 10)
		local n = ReadyNews.Update(m, d, 60)
		eq(n.summary, false); eq(#n.list, 1); eq(n.list[1].kind, "harvest"); eq(n.list[1].go.building, "2")
		n = ReadyNews.Update(m, d, 300)
		eq(#n.list, 2); eq(n.list[1].kind, "egg"); eq(n.list[2].kind, "breeding")
		eq(ReadyNews.Update(m, d, 400), nil)
	end)

	test("03 connexion : un seul résumé, regroupé", function()
		local m, d = {}, busy()
		d.eggs[2] = { id = 2, species = "Emberwing", readyAt = 100 }
		local n = ReadyNews.Update(m, d, 1000)
		eq(n.summary, true); eq(#n.list, 3); eq(n.list[1].count, 2); eq(n.list[1].text, "2 eggs are ready to hatch!")
		eq(n.text, "2 eggs are ready to hatch! · Your breeding is finished! · A crop is ready to harvest!")
		eq(ReadyNews.Update(m, d, 1001), nil)
	end)

	test("04 croisement fini en gemmes, nouvelle culture au même emplacement", function()
		local m, d = {}, busy()
		ReadyNews.Update(m, d, 1000)
		d.breeding.readyAt = 900
		eq(ReadyNews.Update(m, d, 1001), nil, "même croisement")
		d.buildings["2"].jobs = { ["1"] = job(1002, 1062) }
		eq(ReadyNews.Update(m, d, 1002), nil)
		eq(ReadyNews.Update(m, d, 1062).list[1].kind, "harvest")
	end)

	test("05 la mémoire oublie ce qui n'existe plus", function()
		local m, d = {}, busy()
		ReadyNews.Update(m, d, 1000)
		d.eggs, d.breeding, d.buildings["2"].jobs = {}, nil, {}
		ReadyNews.Update(m, d, 1001)
		eq(next(m.seen), nil)
	end)

	return kit.done()
end
