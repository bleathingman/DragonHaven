-- Dragon Haven : tests du sanctuaire de croisement et de la boutique (règles serveur, sauvegarde, modèles).
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.SanctuaryShopTests)()
-- Même principe que FarmTests : vrais services clonés, Net et PlotService remplacés, joueur factice,
-- heure fournie par le test. Aucune sauvegarde, aucune île touchée.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

return function()
	local env = Instance.new("Folder")
	env.Name = "DH_TestEnv"
	for _, m in ServerScriptService.DragonHaven:GetChildren() do
		if m:IsA("ModuleScript") and m.Name ~= "Net" and m.Name ~= "PlotService" then
			m:Clone().Parent = env
		end
	end
	for stub, name in { StubNet = "Net", StubPlotService = "PlotService" } do
		local c = script.Parent[stub]:Clone()
		c.Name = name
		c.Parent = env
	end
	env.Parent = ServerStorage

	local Shared = ReplicatedStorage.DragonHaven
	local Config = require(Shared.Config)
	local BuildingBuilder = require(Shared.BuildingBuilder)
	local SanctuaryBuilder = require(Shared.SanctuaryBuilder)
	local Data = require(env.DataService)
	local dragons = require(env.DragonService).Actions
	local gems = require(env.GemService).Actions
	local build = require(env.BuildingService).Actions

	local player = { UserId = 1, Name = "Test" }
	local T = 1000000
	local results, failed = {}, 0
	local function eq(a, b, what)
		if a ~= b then
			error(string.format("%s : attendu %s, obtenu %s", what or "valeur", tostring(b), tostring(a)), 2)
		end
	end
	local function test(name, fn)
		local ok, err = pcall(fn)
		failed += ok and 0 or 1
		table.insert(results, (ok and "OK    " or "ECHEC ") .. name .. (ok and "" or " | " .. tostring(err)))
	end
	-- joueur avec deux dragons (niveaux donnés) et assez de nourriture
	local function pair(levelA, levelB)
		local prof = { data = Data.Sanitize(nil) }
		local d = prof.data
		d.dragons = {
			["11"] = { species = "Emberwing", level = levelA or 3, growth = 0 },
			["12"] = { species = "Aquafin", level = levelB or 5, growth = 0 },
		}
		d.inventory = { EmberBerries = 1000 }
		return prof, d
	end
	local function copy(d)
		return Data.Sanitize(HttpService:JSONDecode(HttpService:JSONEncode(d)))
	end

	test("01 croisement : début, fin, parents et niveaux enregistrés, nourriture payée", function()
		local prof, d = pair()
		local before = Config.InventoryValue(d)
		eq(dragons.breed(player, prof, T, "11", "12"), true)
		local br = d.breeding
		eq(br.startedAt, T); eq(br.readyAt, T + Config.Dragons[br.species].breedTime)
		eq(br.idA, "11"); eq(br.idB, "12"); eq(br.a, "Emberwing"); eq(br.b, "Aquafin"); eq(br.levelA, 3); eq(br.levelB, 5)
		eq(before - Config.InventoryValue(d) >= Config.BreedFoodCost, true, "coût")
		local busy = Config.BreedingParents(d)
		eq(busy["11"] and busy["12"], true); eq(busy["13"], nil)
	end)

	test("02 parents refusés : même dragon, inconnu, mauvais type, niveau trop bas, déjà en cours", function()
		local prof, d = pair(2, 5)
		local food = Config.InventoryValue(d)
		eq(dragons.breed(player, prof, T, "11", "12"), false, "niveau 2")
		d.dragons["11"].level = 3
		for _, ids in { { "11", "11" }, { "11", "99" }, { "99", "98" }, { {}, "12" }, { "11", 0 / 0 } } do
			eq(dragons.breed(player, prof, T, ids[1], ids[2]), false, "ids")
		end
		eq(dragons.breed(player, prof, T, nil, nil), false, "nil")
		eq(Config.InventoryValue(d), food, "rien payé"); eq(d.breeding, nil)
		eq(dragons.breed(player, prof, T, "11", "12"), true)
		food = Config.InventoryValue(d)
		eq(dragons.breed(player, prof, T, "11", "12"), false, "déjà en cours"); eq(Config.InventoryValue(d), food)
	end)

	test("03 sans nourriture : refusé, rien ne change", function()
		local prof, d = pair()
		d.inventory = {}
		eq(dragons.breed(player, prof, T, "11", "12"), false); eq(d.breeding, nil)
	end)

	test("04 récolte : pas avant l'heure, un seul œuf, parents libérés, historique", function()
		local prof, d = pair()
		dragons.breed(player, prof, T, "11", "12")
		local br = d.breeding
		eq(dragons.collectBreed(player, prof, br.readyAt - 0.5), false, "trop tôt"); eq(#d.eggs, 0)
		local ok, _, info = dragons.collectBreed(player, prof, br.readyAt)
		eq(ok, true); eq(info.species, br.species); eq(info.new, true)
		eq(#d.eggs, 1); eq(d.eggs[1].species, br.species); eq(d.breeding, nil)
		eq(next(Config.BreedingParents(d)), nil, "parents libérés")
		eq(#d.breedHistory, 1)
		eq(dragons.collectBreed(player, prof, br.readyAt + 1), false, "deuxième récolte"); eq(#d.eggs, 1)
	end)

	test("05 couveuse pleine : l'œuf attend au sanctuaire", function()
		local prof, d = pair()
		dragons.breed(player, prof, T, "11", "12")
		d.eggs = { { id = 1, species = "Emberwing", readyAt = T } }
		eq(dragons.collectBreed(player, prof, T + 1e5), false); eq(d.breeding ~= nil, true)
		d.eggs = {}
		eq(dragons.collectBreed(player, prof, T + 1e5), true)
	end)

	test("06 hors ligne : le croisement survit à une sauvegarde", function()
		local prof, d = pair()
		dragons.breed(player, prof, T, "11", "12")
		local br, back = d.breeding, copy(d)
		for _, k in { "species", "startedAt", "readyAt", "a", "b", "idA", "idB", "levelA", "levelB" } do
			eq(back.breeding[k], br[k], k)
		end
		eq(dragons.collectBreed(player, { data = back }, br.readyAt), true)
	end)

	test("07 anciens croisements (sans début ni parents) : gardés et récoltables", function()
		for _, old in { { species = "Vaporis", readyAt = T }, { species = "Vaporis", readyAt = T, a = "Emberwing", b = "Aquafin" } } do
			local _, d = pair()
			d.breeding = old
			local back = copy(d)
			eq(back.breeding.species, "Vaporis"); eq(back.breeding.readyAt, T); eq(back.breeding.startedAt, nil); eq(back.breeding.idA, nil)
			eq(next(Config.BreedingParents(back)), nil)
			eq(dragons.collectBreed(player, { data = back }, T), true)
			eq(back.eggs[1].species, "Vaporis")
		end
	end)

	test("08 croisement abîmé : champs invalides retirés, l'œuf reste", function()
		local _, d = pair()
		d.breeding = { species = "Vaporis", readyAt = T, a = "Emberwing", b = "Aquafin", startedAt = "x", idA = "999", idB = 4, levelA = 1e9, levelB = "a" }
		local br = copy(d).breeding
		eq(br.species, "Vaporis"); eq(br.startedAt, nil); eq(br.idA, nil); eq(br.idB, nil); eq(br.levelA, Config.MaxLevel); eq(br.levelB, nil)
	end)

	test("09 finir avec des gemmes : prix exact, refusé sans gemmes", function()
		local prof, d = pair()
		dragons.breed(player, prof, T, "11", "12")
		local cost = Config.SkipCost(d.breeding.readyAt - T)
		d.gems = cost - 1
		eq(gems.skipBreed(player, prof, T), false); eq(d.gems, cost - 1)
		d.gems = cost
		eq(gems.skipBreed(player, prof, T), true); eq(d.gems, 0)
		eq(gems.skipBreed(player, prof, T), false, "déjà fini")
		eq(copy(d).breeding.startedAt, T, "début gardé")
	end)

	test("10 résultats possibles inchangés : total 100 %, résultat toujours dans la liste", function()
		for _ = 1, 40 do
			local prof, d = pair()
			local total, allowed = 0, {}
			for _, o in Config.BreedOdds("Emberwing", "Aquafin") do
				total += o.chance
				allowed[o.species] = true
			end
			eq(math.abs(total - 1) < 1e-6, true, "total")
			dragons.breed(player, prof, T, "11", "12")
			eq(allowed[d.breeding.species], true, d.breeding.species)
		end
	end)

	test("11 œufs : prix exact en or, refus sans or ou couveuse pleine", function()
		local prof, d = pair()
		local cost = Config.Dragons.Emberwing.eggCost
		d.gold = cost - 1
		eq(dragons.buyEgg(player, prof, T, "Emberwing"), false); eq(d.gold, cost - 1); eq(#d.eggs, 0)
		d.gold = cost * 2
		eq(dragons.buyEgg(player, prof, T, "Emberwing"), true); eq(d.gold, cost); eq(#d.eggs, 1)
		eq(dragons.buyEgg(player, prof, T, "Emberwing"), false, "couveuse pleine"); eq(d.gold, cost)
	end)

	test("12 articles et prix inventés refusés, rien n'est retiré", function()
		local prof, d = pair()
		d.gold, d.gems = 1e6, 1e6
		for _, id in { "Dragon", "", "Vaporis", 5, true, {}, 0 / 0 } do
			eq(dragons.buyEgg(player, prof, T, id, 0), false, "œuf")
			eq(gems.buyPack(player, prof, T, id, -50), false, "échange")
			eq(gems.buySlot(player, prof, T, id), false, "place")
			eq(build.expand(player, prof, T, id), false, "terrain")
		end
		eq(gems.buyPack(player, prof, T, nil), false); eq(build.expand(player, prof, T, "centre"), false)
		eq(d.gold, 1e6); eq(d.gems, 1e6); eq(#d.eggs, 0)
	end)

	test("13 échanges, nid et œuf mystique : gemmes et livraison exactes", function()
		for _, pack in Config.GemPacks do
			local prof, d = pair()
			d.gold, d.gems, d.inventory = 0, pack.gems, {}
			local amount = Config.PackAmount(pack, 1)
			eq(gems.buyPack(player, prof, T, pack.id), true, pack.id); eq(d.gems, 0)
			eq(pack.gold and d.gold or Config.FoodCount(d, pack.foodId), amount, pack.id)
			eq(gems.buyPack(player, prof, T, pack.id), false, "sans gemmes")
		end
		local prof, d = pair()
		d.gems = Config.SlotUpgrades.eggs.costs[1] + Config.GemEgg.cost
		eq(gems.buySlot(player, prof, T, "eggs"), true); eq(Config.HatcheryCapacityFor(d), 2); eq(d.gems, Config.GemEgg.cost)
		eq(gems.buyGemEgg(player, prof, T), true); eq(d.gems, 0); eq(#d.eggs, 1)
		eq(gems.buyGemEgg(player, prof, T), false)
	end)

	test("14 modèles : bâtiments complets, pivot au sol, socles et œuf sur la plateforme", function()
		local limits = { BuildSanctuary = { 24.5, 27 }, BuildShop = { 22, 18 } }
		for name, max in limits do
			local m = BuildingBuilder[name]()
			local cf, size = m:GetBoundingBox()
			local count = 0
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					count += 1
					eq(p.Anchored, true, p.Name .. " ancrée")
				end
			end
			eq(m:GetPivot().Position.Magnitude < 0.01, true, name .. " pivot")
			eq(math.abs(cf.Y - size.Y / 2) < 0.6, true, name .. " au sol")
			eq(size.X <= max[1] and size.Z <= max[2], true, name .. " emprise " .. tostring(size))
			eq(count < 420, true, name .. " pièces : " .. count)
			m:Destroy()
		end
		eq(#SanctuaryBuilder.Pads, 2)
	end)

	env:Destroy()
	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
