-- Dragon Haven : tests du système de fermes, d'inventaire, de nourrissage et de migration.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.FarmTests)()
-- Les vrais services sont clonés dans un dossier temporaire avec Net et PlotService remplacés ; le joueur
-- est factice et l'heure est fournie par le test : ni sauvegarde, ni île, ni attente réelle.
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

	local Config = require(ReplicatedStorage.DragonHaven.Config)
	local Grid = require(ReplicatedStorage.DragonHaven.Grid)
	local Net = require(env.Net)
	local Inventory = require(env.InventoryService)
	local Data = require(env.DataService)
	local farm = require(env.FarmService).Actions
	local build = require(env.BuildingService).Actions
	local dragons = require(env.DragonService).Actions
	local gems = require(env.GemService).Actions

	local player = { UserId = 1, Name = "Test" }
	local T = 1000000
	local results, failed = {}, 0

	local function xpForLevel(level)
		local xp = 0
		while Config.LevelFromXp(xp) < level do
			local _, into, need = Config.LevelFromXp(xp)
			xp += need - into
		end
		return xp
	end
	-- joueur neuf, de ce niveau, avec cet or ; ferme "2" au palier demandé
	local function new(level, gold, tier)
		local prof = { data = Data.Sanitize(nil) }
		prof.data.xp = xpForLevel(level or 1)
		prof.data.gold = gold or prof.data.gold
		prof.data.buildings["2"].level = tier or 1
		return prof, prof.data
	end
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

	test("01 nouveau joueur : palier 1, 1 emplacement, ferme gratuite", function()
		local prof, d = new()
		local b = d.buildings["2"]
		eq(b.kind, "farm"); eq(b.level, 1); eq(Config.FarmTier(b).slots, 1)
		eq(Config.BuildingSellValue(b), 0, "revente de la ferme gratuite")
		eq(farm.startFood(player, prof, T, "2", 1, "EmberBerries"), true)
	end)

	test("02 palier 2 : refusé au niveau 9 et sans or, accepté au niveau 10", function()
		local prof, d = new(9, 99999)
		eq(build.upgrade(player, prof, T, "2"), false, "niveau 9")
		prof, d = new(10, 9999)
		eq(build.upgrade(player, prof, T, "2"), false, "9999 or")
		eq(d.gold, 9999)
		prof, d = new(10, 10000)
		eq(build.upgrade(player, prof, T, "2"), true)
		eq(d.gold, 0); eq(d.buildings["2"].level, 2); eq(Config.FarmTier(d.buildings["2"]).slots, 2)
	end)

	test("03 palier 3 : refusé au niveau 19, accepté au niveau 20, puis maximum", function()
		local prof, d = new(19, 99999, 2)
		eq(build.upgrade(player, prof, T, "2"), false, "niveau 19")
		prof, d = new(20, 50000, 2)
		eq(build.upgrade(player, prof, T, "2"), true)
		eq(d.gold, 0); eq(d.buildings["2"].level, 3)
		d.gold = 1e6
		eq(build.upgrade(player, prof, T, "2"), false, "déjà au maximum")
	end)

	test("04 trois aliments par palier ; aliments d'un palier supérieur refusés", function()
		local count = { 0, 0, 0 }
		for _, food in Config.Foods do
			count[food.tier] += 1
			for tier = 1, 3 do
				local prof, d = new(20, 1e6, tier)
				eq(farm.startFood(player, prof, T, "2", 1, food.id), food.tier <= tier, food.id .. " palier " .. tier)
				eq(d.gold, food.tier <= tier and 1e6 - food.cost or 1e6, "or")
			end
			-- palier obtenu sans le niveau (donnée incohérente) : refusé aussi
			if food.tier > 1 then
				local prof = new(1, 1e6, 3)
				eq(farm.startFood(player, prof, T, "2", 1, food.id), false, "niveau joueur")
			end
		end
		for tier = 1, 3 do eq(count[tier], 3, "aliments du palier " .. tier) end
	end)

	test("05 coût retiré exactement ; refus sans or, rien ne change", function()
		local prof, d = new(1, 49)
		eq(farm.startFood(player, prof, T, "2", 1, "EmberBerries"), false)
		eq(d.gold, 49); eq(next(d.buildings["2"].jobs), nil)
		d.gold = 50
		eq(farm.startFood(player, prof, T, "2", 1, "EmberBerries"), true)
		eq(d.gold, 0)
	end)

	test("06 minuteur : pas de récolte avant l'heure, quantité exacte à l'heure", function()
		for _, food in Config.Foods do
			local prof, d = new(20, 1e6, 3)
			d.inventory = {}
			farm.startFood(player, prof, T, "2", 1, food.id)
			eq(farm.collectFood(player, prof, T + food.time - 0.5, "2", 1), false, "trop tôt")
			eq(Config.FoodCount(d, food.id), 0)
			eq(farm.collectFood(player, prof, T + food.time, "2", 1), true)
			eq(Config.FoodCount(d, food.id), food.qty, food.id)
		end
	end)

	test("07 emplacements indépendants (3 productions en même temps)", function()
		local prof, d = new(20, 1e6, 3)
		d.inventory = {}
		eq(farm.startFood(player, prof, T, "2", 1, "EmberBerries"), true)
		eq(farm.startFood(player, prof, T + 10, "2", 2, "SunApples"), true)
		eq(farm.startFood(player, prof, T + 20, "2", 3, "AncientTruffles"), true)
		eq(farm.startFood(player, prof, T + 20, "2", 2, "EmberBerries"), false, "emplacement occupé")
		eq(farm.collectFood(player, prof, T + 61, "2", 1), true)
		eq(farm.collectFood(player, prof, T + 61, "2", 2), false)
		eq(farm.startFood(player, prof, T + 61, "2", 1, "SweetRoots"), true, "emplacement 1 relancé seul")
		eq(d.buildings["2"].jobs["3"].food, "AncientTruffles")
	end)

	test("08 production hors ligne : aller-retour de sauvegarde (JSON), récolte au retour", function()
		local prof, d = new(1, 500)
		farm.startFood(player, prof, T, "2", 1, "SweetRoots")
		local http = game:GetService("HttpService")
		local back = { data = Data.Sanitize(http:JSONDecode(http:JSONEncode(d))) }
		eq(back.data.buildings["2"].jobs["1"].readyAt, T + 180)
		eq(farm.collectFood(player, back, T + 86400, "2", 1), true)
		eq(back.data.inventory.SweetRoots, 65)
	end)

	test("09 une production n'est récoltée qu'une fois", function()
		local prof, d = new(1, 500)
		d.inventory = {}
		farm.startFood(player, prof, T, "2", 1, "EmberBerries")
		eq(farm.collectFood(player, prof, T + 60, "2", 1), true)
		eq(farm.collectFood(player, prof, T + 60, "2", 1), false)
		eq(farm.harvest(player, prof, T + 60, "2"), false)
		eq(d.inventory.EmberBerries, 50)
	end)

	test("10 inventaire conservé par la sauvegarde ; valeurs corrompues nettoyées", function()
		local http = game:GetService("HttpService")
		local _, d = new()
		d.inventory = { EmberBerries = 12, AstralFruits = 7 }
		local back = Data.Sanitize(http:JSONDecode(http:JSONEncode(d)))
		eq(back.inventory.EmberBerries, 12); eq(back.inventory.AstralFruits, 7)
		_, d = new()
		d.inventory = { EmberBerries = -5, SunApples = 0 / 0, Triche = 999, SweetRoots = 3.7 }
		back = Data.Sanitize(d)
		eq(back.inventory.EmberBerries, nil); eq(back.inventory.SunApples, nil); eq(back.inventory.Triche, nil)
		eq(back.inventory.SweetRoots, 3)
	end)

	test("11 nourrir retire le bon aliment, la bonne quantité ; jamais négatif", function()
		local prof, d = new()
		d.inventory = { EmberBerries = 5, SunApples = 4 }
		eq(dragons.feed(player, prof, T, "1", "SunApples", 3), true)
		eq(d.inventory.SunApples, 1); eq(d.inventory.EmberBerries, 5)
		eq(dragons.feed(player, prof, T, "1", "SunApples", 100), true, "demande plus que possédé")
		eq(d.inventory.SunApples, nil)
		eq(dragons.feed(player, prof, T, "1", "SunApples", 1), false, "plus rien")
		eq(Inventory.Take(d, "EmberBerries", 6), false); eq(d.inventory.EmberBerries, 5)
	end)

	test("12 croissance du dragon : valeur, bonus du stade, niveaux, plafond", function()
		local prof, d = new()
		local g = d.dragons["1"]
		d.inventory = { EmberBerries = 5000, SolarMelons = 5, DragonFruits = 5 }
		dragons.feed(player, prof, T, "1", "EmberBerries", 1)
		eq(g.growth, 12, "bébé + Basic : 10 × 1,2"); eq(g.level, 1)
		dragons.feed(player, prof, T, "1", "SolarMelons", 1)
		eq(g.growth, 42, "bébé + Advanced : pas de bonus")
		dragons.feed(player, prof, T, "1", "EmberBerries", 5)
		eq(g.level, 2, "102 / 100"); eq(g.growth, 2, "le reste est gardé"); eq(d.stats.fed, 1)
		local before = d.inventory.EmberBerries
		eq(dragons.feed(player, prof, T, "1", "EmberBerries", 5000), true)
		eq(g.level, Config.MaxLevel); eq(g.growth, nil)
		assert(d.inventory.EmberBerries > 0 and d.inventory.EmberBerries < before, "il doit rester des baies")
		eq(dragons.feed(player, prof, T, "1", "EmberBerries", 1), false, "niveau maximum")
		-- ancien barème (2195 par dragon) × 10 : même total
		local total = 0
		for _, c in Config.FeedCost do total += c end
		eq(total, 21950)
	end)

	test("13 requêtes invalides refusées, données intactes", function()
		local prof, d = new(20, 1e6, 3)
		local http = game:GetService("HttpService")
		farm.startFood(player, prof, T, "2", 2, "EmberBerries")
		local snapshot = http:JSONEncode(d)
		local bad = {
			{ farm.startFood, "2", 1, "Pizza" }, { farm.startFood, "2", 1, nil }, { farm.startFood, "2", 1, {} },
			{ farm.startFood, "2", 0, "EmberBerries" }, { farm.startFood, "2", 4, "EmberBerries" }, { farm.startFood, "2", -1, "EmberBerries" },
			{ farm.startFood, "2", 1.5, "EmberBerries" }, { farm.startFood, "2", 0 / 0, "EmberBerries" }, { farm.startFood, "2", math.huge, "EmberBerries" },
			{ farm.startFood, "2", "1", "EmberBerries" }, { farm.startFood, "1", 1, "EmberBerries" }, { farm.startFood, "99", 1, "EmberBerries" },
			{ farm.startFood, {}, 1, "EmberBerries" }, { farm.startFood },
			{ farm.collectFood, "2", 1 }, { farm.collectFood, "2", 2, 1e9 }, { farm.collectFood, "2", {} }, { farm.collectFood, "1", 1 },
			{ farm.harvest, "2" }, { farm.harvest, {} }, { farm.harvest },
			{ farm.skipFood, "2", 1 }, { farm.skipFood, "2", 2 },
			{ dragons.feed, "1" }, { dragons.feed, "1", "EmberBerries" }, { dragons.feed, "1", "EmberBerries", -5 }, { dragons.feed, "1", "EmberBerries", 0 / 0 },
			{ dragons.feed, "1", "EmberBerries", 1.5 }, { dragons.feed, "1", "Pizza", 1 }, { dragons.feed, "42", "EmberBerries", 1 },
			{ dragons.feed, "1", "AstralFruits", 1 }, { build.upgrade, "99" }, { build.upgrade, {} },
		}
		for i, call in bad do
			local ok, res = pcall(call[1], player, prof, T + 1, call[2], call[3], call[4])
			assert(ok, "erreur Luau, cas " .. i .. " : " .. tostring(res))
			assert(res == false, "accepté à tort, cas " .. i)
		end
		eq(http:JSONEncode(d), snapshot, "données")
	end)

	test("15 l'amélioration garde les productions, l'inventaire et l'île", function()
		local prof, d = new(10, 20000)
		d.inventory = { EmberBerries = 9 }
		farm.startFood(player, prof, T, "2", 1, "SunApples")
		eq(build.upgrade(player, prof, T + 5, "2"), true)
		local job = d.buildings["2"].jobs["1"]
		eq(job.food, "SunApples"); eq(job.readyAt, T + 120); eq(d.inventory.EmberBerries, 9)
		eq(farm.collectFood(player, prof, T + 120, "2", 1), true)
		eq(d.inventory.SunApples, 60)
	end)

	test("16 migration v4 → v5 : nourriture, améliorations et cultures conservées", function()
		local old = Config.NewData()
		old.version = 4
		old.inventory = nil
		old.food = 1234.6
		old.gold = 100
		old.buildings["2"] = { kind = "farm", x = 2, z = -1, rot = 0, level = 3, crop = "citrouille", readyAt = T + 300 }
		old.buildings["3"] = { kind = "farm", x = -2, z = 4, rot = 1, level = 2 }
		old.buildings["4"] = { kind = "farm", x = 5, z = 4, rot = 0, level = 1, crop = "inconnu", readyAt = 5 }
		local d = Data.Sanitize(old)
		eq(d.version, 6); eq(d.food, nil)
		eq(d.inventory.EmberBerries, 1234); eq(d.gold, 100 + 1300 + 300); eq(d.farmRefund, 1600)
		eq(d.buildings["2"].level, 1); eq(d.buildings["2"].jobs["1"].qty, 900); eq(d.buildings["2"].jobs["1"].readyAt, T + 300)
		eq(d.buildings["3"].level, 1); eq(d.buildings["3"].rot, 1); eq(next(d.buildings["4"].jobs), nil)
		eq(d.dragons["1"].species, "Emberwing")
		local again = Data.Sanitize(d) -- une 2e lecture ne rembourse pas encore
		eq(again.gold, 1700)
	end)

	test("17 croisement et packs de gemmes utilisent l'inventaire", function()
		local prof, d = new()
		d.dragons["2"] = { species = "Aquafin", level = 3, source = "shop", born = 0 }
		d.dragons["1"].level = 3
		d.inventory = { EmberBerries = 10, AstralFruits = 4 } -- 100 + 400
		eq(dragons.breed(player, prof, T, "1", "2"), true)
		eq(next(d.inventory), nil)
		d.breeding = nil
		eq(dragons.breed(player, prof, T, "1", "2"), false, "sans nourriture")
		d.gems = 10
		eq(gems.buyPack(player, prof, T, "food_s"), true)
		eq(d.inventory.EmberBerries, 60 * Config.LevelFromXp(d.xp)); eq(d.gems, 0)
	end)

	test("18 pas de profit à construire puis revendre des fermes", function()
		local prof, d = new(1, 1000)
		eq(build.sellBuilding(player, prof, T, "2"), true)
		eq(d.gold, 1000)
		local function buildFarm()
			for gx = -12, 12 do
				for gz = -12, 12 do
					if Grid.CanPlace(d, "farm", gx, gz, 0) then
						return build.build(player, prof, T, "farm", "", gx, gz, 0)
					end
				end
			end
			error("aucune place libre")
		end
		for _ = 1, 3 do
			eq(buildFarm(), true)
			local id = tostring(d.nextBuildingId - 1)
			build.sellBuilding(player, prof, T, id)
		end
		eq(d.gold, 1000, "première ferme gratuite")
		eq(buildFarm(), true)
		eq(buildFarm(), true)
		eq(d.gold, 940, "deuxième ferme payante")
	end)

	test("19 finir en gemmes : prix du serveur, puis récolte", function()
		local prof, d = new(1, 500)
		farm.startFood(player, prof, T, "2", 1, "SunApples")
		d.gems = 3
		eq(farm.skipFood(player, prof, T, "2", 1), false, "4 gemmes requises")
		d.gems = 4
		eq(farm.skipFood(player, prof, T, "2", 1), true)
		eq(d.gems, 0)
		eq(farm.harvest(player, prof, T, "2"), true)
	end)

	test("20 annonce des fermes aux niveaux 10 et 20 ; équilibre des aliments", function()
		for _, level in { 10, 20 } do
			assert(table.concat(Config.UnlocksAt(level)):find("Food Farm"), "niveau " .. level)
		end
		local prof, d = new(9, 0)
		d.xp = xpForLevel(10) - 1
		require(env.Progression).AddXp(player, d, 5)
		assert(Net.sent[#Net.sent].message:find("Advanced Food Farm"), "notification")
		for tier = 1, 3 do
			local lastEff, lastRate = 0, math.huge
			for _, f in Config.Foods do
				if f.tier == tier then
					local eff, rate = f.value * f.qty / f.cost, f.value * f.qty / f.time
					assert(eff > lastEff and rate < lastRate, "équilibre " .. f.id)
					lastEff, lastRate = eff, rate
				end
			end
		end
	end)

	env:Destroy()
	table.insert(results, string.format("TOTAL %d tests, %d échec(s)", #results, failed))
	return table.concat(results, "\n")
end
