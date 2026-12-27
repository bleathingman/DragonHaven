-- Dragon Haven : tests du logement d'un œuf avant l'achat.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.EggHomeTests)()
return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Shared = game:GetService("ReplicatedStorage").DragonHaven
	local Config = require(Shared.Config)
	local EggHome = require(Shared.EggHome)

	local function gold(d, species)
		local info = EggHome.For(d, { kind = "gold", species = species })
		return info.list[1], info
	end
	local function near(a, b, what)
		assert(math.abs(a - b) < 1e-9, what .. " : " .. a)
	end

	test("01 nouvelle partie : Emberwing a sa place, Aquafin non", function()
		local d = Config.NewData()
		local e = gold(d, "Emberwing")
		eq(e.home, true); eq(e.freeNow, true); eq(e.habitats[1], "1"); eq(e.buy, nil)
		local a, info = gold(d, "Aquafin")
		eq(a.home, false); eq(#a.habitats, 0); eq(info.homeless, 1); eq(info.hatcheryFull, false)
		eq(a.buy.element, "Water"); eq(a.buy.name, "Water Habitat"); eq(a.buy.cost, 150); eq(a.buy.minLevel, 1)
		eq(a.buy.goldLeft, 100); eq(a.buy.missingGold, 50); eq(a.buy.missingLevel, nil); eq(a.buy.space, true)
	end)

	test("02 habitat plein", function()
		local d = Config.NewData()
		d.dragons["2"] = { species = "Emberwing", level = 1, habitat = "1" }
		d.dragons["3"] = { species = "Emberwing", level = 1, habitat = "1" }
		local e = gold(d, "Emberwing")
		eq(e.home, false); eq(e.freeNow, false); eq(e.habitats[1], "1"); eq(e.buy.element, "Fire")
	end)

	test("03 la dernière place est promise à un œuf en couveuse", function()
		local d = Config.NewData()
		d.dragons["2"] = { species = "Emberwing", level = 1, habitat = "1" }
		d.eggs = { { id = 1, species = "Emberwing", readyAt = 0 } }
		local e, info = gold(d, "Emberwing")
		eq(e.home, false); eq(e.freeNow, true, "le serveur ne réserve pas"); eq(info.hatcheryFull, true)
		local mine = EggHome.For(d, { kind = "hatchery", id = 1 })
		eq(mine.list[1].home, true, "l'œuf déjà là garde sa place"); eq(mine.hatcheryFull, false)
		eq(EggHome.For(d, { kind = "hatchery", id = 9 }), nil)
	end)

	test("04 un hybride en couveuse va ailleurs pour laisser la place", function()
		local d = Config.NewData()
		d.dragons["2"] = { species = "Emberwing", level = 1, habitat = "1" }
		d.buildings["3"] = { kind = "habitat", element = "Water", x = -2, z = -1, rot = 0, level = 1 }
		d.eggs = { { id = 1, species = "Vaporis", readyAt = 0 } }
		eq(gold(d, "Emberwing").home, true)
	end)

	test("05 trop cher, niveau trop bas", function()
		local d = Config.NewData()
		d.gold = 0
		local a = gold(d, "Aquafin")
		eq(a.buy.goldLeft, 0); eq(a.buy.missingGold, 350)
		local v = gold(d, "Voltwing")
		eq(v.buy.missingLevel, Config.Elements.Electric.minLevel)
	end)

	test("06 œuf en gemmes et croisement", function()
		local d = Config.NewData()
		local gem = EggHome.For(d, { kind = "gem" })
		eq(#gem.list, #Config.GemEgg.odds); eq(gem.eggCost, 0)
		near(gem.homeless, 0.47, "chance sans place") -- hybrides sans élément Feu
		local br = EggHome.For(d, { kind = "breeding", a = "Emberwing", b = "Aquafin" })
		eq(br.list[1].species, "Vaporis"); eq(br.list[1].home, true)
		eq(EggHome.For(d, { kind = "breeding" }), nil, "aucun croisement")
		d.breeding = { species = "Vaporis", a = "Emberwing", b = "Aquafin", readyAt = 1 }
		eq(EggHome.For(d, { kind = "breeding" }).homeless, 0)
		eq(EggHome.For(d, { kind = "gold", species = "Vaporis" }), nil, "pas vendu en or")
	end)

	test("07 mémo : même réponse avec et sans, île libre puis pleine", function()
		local function check(d, space)
			local memo = {}
			for _, species in { "Aquafin", "Thornback", "Stonehorn" } do
				local egg = { kind = "gold", species = species }
				local with = EggHome.For(d, egg, memo).list[1]
				local without = EggHome.For(d, egg).list[1]
				eq(with.home, false, species); eq(without.home, false, species)
				eq(with.buy.space, space, species); eq(without.buy.space, space, species)
				eq(with.buy.element, without.buy.element); eq(with.buy.cost, without.buy.cost)
			end
			eq(memo.space, space, "mémo rempli")
		end
		local d = Config.NewData()
		check(d, true)
		-- 8 habitats : il ne reste que 4 rangées libres au centre, pas assez pour un 5 × 5
		d.buildings = {}
		local n = 0
		for _, z in { -6, -1 } do
			for _, x in { -10, -5, 0, 5 } do
				n += 1
				d.buildings[tostring(n)] = { kind = "habitat", element = "Fire", x = x, z = z, rot = 0, level = 1 }
			end
		end
		check(d, false)
	end)

	return kit.done()
end
