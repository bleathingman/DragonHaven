-- Dragon Haven : tests des objectifs du nouveau joueur.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.GoalsTests)()
return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Shared = game:GetService("ReplicatedStorage").DragonHaven
	local Config = require(Shared.Config)
	local Goals = require(Shared.Goals)
	local Grid = require(Shared.Grid)
	local Data = require(kit.env.DataService)

	local function current(d)
		local goal = Goals.Current(d, 1000)
		return goal and goal.id
	end

	test("01 nouvelle partie : chaque étape l'une après l'autre", function()
		local d = Config.NewData()
		local goal, rank, total = Goals.Current(d, 1000)
		eq(goal.id, "feed"); eq(rank, 1); eq(total, #Goals.List); eq(goal.go.menu, "dragon"); eq(goal.go.dragon, "1")
		d.dragons["1"].level, d.stats.fed = 3, 2
		eq(current(d), "plant")
		d.stats.planted = 1
		eq(current(d), "buyEgg")
		d.stats.eggsBought, d.nextEggId = 1, 2
		d.eggs = { { id = 1, species = "Emberwing", readyAt = 0 } }
		eq(current(d), "hatch"); eq(Goals.Current(d, 1000).go.menu, "hatchery")
		d.stats.hatched, d.nextId, d.eggs = 1, 3, {}
		d.dragons["2"] = { species = "Emberwing", level = 1, habitat = "1" }
		eq(current(d), "harvest")
		d.stats.harvests = 1
		eq(current(d), "collect"); eq(Goals.Current(d, 1000).go.building, "1")
		d.stats.goldCollected = 20
		eq(current(d), "train")
		d.stats.fed = 3
		eq(current(d), "battle")
		d.campaign["1"] = 100
		eq(current(d), "habitat"); eq(Goals.Current(d, 1000).go.element, "Water")
		d.buildings["3"] = { kind = "habitat", element = "Water", x = -2, z = -1, rot = 0, level = 1 }
		d.maxBuildings = 3
		eq(current(d), "species"); eq(Goals.Current(d, 1000).go.menu, "shop")
		d.book.Aquafin = { at = 1, via = "shop", count = 1 }
		d.dragons["3"] = { species = "Aquafin", level = 1, habitat = "3" }
		eq(current(d), "breed")
		d.breeding = { species = "Vaporis", readyAt = 1 }
		eq(Goals.Current(d, 1000), nil)
	end)

	test("02 ancien joueur : plus aucun objectif", function()
		local d = Config.NewData()
		d.xp = 100000
		eq(Goals.Current(d, 1000), nil, "niveau")
		d = Config.NewData()
		for i = 1, Goals.VeteranWins do
			d.campaign[tostring(i)] = 1
		end
		eq(Goals.Current(d, 1000), nil, "campagne")
		d = Config.NewData()
		d.breedHistory = { { a = "Emberwing", b = "Aquafin", result = "Vaporis", at = 1 } }
		eq(Goals.Current(d, 1000), nil, "croisement")
	end)

	test("03 sauvegarde sans compteurs : les traces de jeu comptent", function()
		local raw = Config.NewData()
		raw.stats = nil
		raw.dragons["1"].level = 4
		raw.dragons["2"] = { species = "Aquafin", level = 2, habitat = "3" }
		raw.buildings["3"] = { kind = "habitat", element = "Water", x = -2, z = -1, rot = 0, level = 1, stored = 0, since = 0 }
		raw.campaign = { ["1"] = 1 }
		raw.expansions = { prairie = true }
		local d = Data.Sanitize(raw)
		eq(d.stats.fed, 0, "compteurs absents")
		eq(current(d), "breed")
	end)

	test("04 un objectif fait ne revient pas", function()
		local d = Config.NewData()
		d.stats = { fed = 3, planted = 1, eggsBought = 1, hatched = 1, harvests = 1, goldCollected = 5, battlesWon = 1 }
		d.maxBuildings = 3 -- habitat construit puis revendu : il reste une seule ferme
		d.book.Aquafin = { at = 1, via = "shop", count = 1 }
		-- dragon relâché, habitat vendu, or et nourriture dépensés
		d.gold, d.inventory = 0, {}
		eq(current(d), "breed")
		d.book.Aquafin = nil
		eq(current(d), "species", "l'habitat revendu reste fait")
	end)

	test("05 la destination suit la situation, les textes restent courts", function()
		local d = Config.NewData()
		d.inventory = {}
		eq(Goals.Current(d, 1000).go.menu, "farm", "rien à manger")
		d.stats = { fed = 3, planted = 1, eggsBought = 1, hatched = 1, harvests = 1, goldCollected = 5, battlesWon = 1 }
		d.book.Aquafin = { at = 1, via = "shop", count = 1 }
		d.buildings["3"] = { kind = "habitat", element = "Water", x = -2, z = -1, rot = 0, level = 1 }
		d.dragons["2"] = { species = "Aquafin", level = 1, habitat = "3" }
		d.dragons["1"].level = 3
		d.maxBuildings = 3
		d.inventory = { EmberBerries = 5 }
		local goal = Goals.Current(d, 1000)
		eq(goal.go.dragon, "2"); eq(goal.text, "Get a 2nd dragon to level 3")
		assert(#goal.text <= 40, goal.text)
		for _, g in Goals.List do
			assert(#g.text <= 40, g.text)
		end
	end)

	-- nouvelle partie arrivée à l'achat du premier œuf
	local function started()
		local d = Config.NewData()
		d.dragons["1"].level = 2
		d.stats = { fed = 1, planted = 1 }
		return d
	end

	test("06 le premier œuf a une place et il est nommé", function()
		local goal = Goals.Current(started(), 1000)
		eq(goal.id, "buyEgg"); eq(goal.go.species, "Emberwing"); eq(goal.text, "Buy an Emberwing egg")
	end)

	test("07 œuf sans habitat : construire, ou gagner l'or d'abord", function()
		for _, step in { "hatch", "species" } do
			local d = started()
			if step == "species" then
				d.stats = { fed = 3, planted = 1, eggsBought = 1, hatched = 1, harvests = 1, goldCollected = 5, battlesWon = 1 }
				d.maxBuildings = 3
			end
			d.eggs, d.nextEggId = { { id = 1, species = "Aquafin", readyAt = 0 } }, 2
			local goal = Goals.Current(d, 1000)
			eq(goal.id, step); eq(goal.go.menu, "build"); eq(goal.go.element, "Water"); eq(goal.text, "Build a Water habitat")
			d.gold = 0
			goal = Goals.Current(d, 1000)
			eq(goal.go.menu, "world"); eq(goal.go.building, "1"); eq(goal.text, "Earn 150 gold for a Water habitat")
		end
	end)

	test("08 couveuse pleine : la couveuse ; pour croiser, un dragon suffit", function()
		local d = Config.NewData()
		d.stats = { fed = 3, planted = 1, eggsBought = 1, hatched = 1, harvests = 1, goldCollected = 5, battlesWon = 1 }
		d.maxBuildings = 3
		d.eggs = { { id = 1, species = "Emberwing", readyAt = 0 } }
		eq(Goals.Current(d, 1000).go.menu, "hatchery", "espèce, nid occupé")
		d.book.Aquafin = { at = 1, via = "shop", count = 1 }
		local goal = Goals.Current(d, 1000)
		eq(goal.id, "breed"); eq(goal.go.menu, "hatchery"); eq(goal.go.egg, 1)
		d.eggs = {}
		goal = Goals.Current(d, 1000)
		eq(goal.go.menu, "shop"); eq(goal.go.species, "Emberwing", "le moins cher qui a une place")
	end)

	test("09 habitat vendu puis deuxième ferme : l'objectif reste fait", function()
		local d = Config.NewData()
		d.stats = { fed = 3, planted = 1, eggsBought = 1, hatched = 1, harvests = 1, goldCollected = 5, battlesWon = 1 }
		d.maxBuildings = 3
		d.buildings["4"] = { kind = "farm", x = -2, z = -1, rot = 0, level = 1, jobs = {} }
		eq(current(d), "species")
	end)

	test("10 un panier de baies ne valide pas la culture", function()
		local d = Config.NewData()
		d.stats.fed = 1
		d.inventory = { EmberBerries = 500 }
		eq(current(d), "plant")
		d.inventory = {}
		eq(current(d), "plant")
	end)

	test("11 nouvelle partie jouée d'un bout à l'autre en suivant Go", function()
		local d = Config.NewData()
		local now = 1000
		d.buildings["1"].since = now

		local function level()
			return (Config.LevelFromXp(d.xp))
		end
		local function addXp(n)
			local before = level()
			d.xp += n
			for l = before + 1, level() do
				d.gold += 100 * l
				d.gems += Config.LevelUpGems
			end
		end
		local function pay(cost)
			assert(d.gold >= cost, "or insuffisant : " .. d.gold .. " sur " .. cost)
			d.gold -= cost
		end
		local function count(stat, n)
			d.stats[stat] = (d.stats[stat] or 0) + (n or 1)
		end

		local act = {}
		function act.dragon(go)
			local dragon = d.dragons[go.dragon]
			assert(dragon, "dragon absent")
			local food
			for _, f in Config.Foods do
				if Config.FoodCount(d, f.id) > 0 then
					food = f
					break
				end
			end
			assert(food, "rien à manger")
			local before = dragon.level
			local new, growth, used = Config.FeedResult(before, dragon.growth or 0, food, Config.FoodCount(d, food.id), before + 1)
			assert(used > 0, "dragon au niveau maximum")
			d.inventory[food.id] -= used
			dragon.level, dragon.growth = new, growth
			if new > before then
				addXp(3 * new)
				count("fed", new - before)
			end
		end
		function act.farm(go)
			local farm = d.buildings[go.building]
			assert(farm and farm.kind == "farm", "ferme absente")
			local job = farm.jobs["1"]
			if not job then
				local food = Config.Foods[1]
				pay(food.cost)
				farm.jobs["1"] = { food = food.id, qty = food.qty, startedAt = now, readyAt = now + food.time }
				count("planted")
			elseif job.readyAt > now then
				now = job.readyAt
			else
				farm.jobs["1"] = nil
				d.inventory[job.food] = Config.FoodCount(d, job.food) + job.qty
				addXp(Config.FoodById[job.food].xp)
				count("harvests")
			end
		end
		function act.shop(go)
			local def = Config.Dragons[go.species]
			assert(level() >= Config.SpeciesMinLevel(go.species), "niveau trop bas")
			assert(#d.eggs < Config.HatcheryCapacityFor(d), "couveuse pleine")
			assert(require(Shared.EggHome).For(d, { kind = "gold", species = go.species }).list[1].home, "œuf sans place")
			pay(def.eggCost)
			table.insert(d.eggs, { id = d.nextEggId, species = go.species, readyAt = now + def.hatchTime, source = "shop" })
			d.nextEggId += 1
			count("eggsBought")
		end
		function act.hatchery()
			for i, egg in d.eggs do
				for _, id in Config.SortedBuildingIds(d, "habitat") do
					local b = d.buildings[id]
					if Config.CanLiveIn(egg.species, b.element) and #Config.HabitatDragons(d, id) < Config.HabitatStats(b).capacity then
						now = math.max(now, egg.readyAt)
						d.dragons[tostring(d.nextId)] = { species = egg.species, level = 1, habitat = id, source = "shop", born = now }
						d.nextId += 1
						table.remove(d.eggs, i)
						local xp = Config.Dragons[egg.species].xp
						addXp(d.book[egg.species] and xp // 2 or xp)
						d.book[egg.species] = d.book[egg.species] or { at = now, via = "shop", count = 1 }
						count("hatched")
						return
					end
				end
			end
			error("aucun œuf ne peut éclore")
		end
		function act.build(go)
			assert(go.kind == "habitat" and go.element, "construction imprévue")
			assert(level() >= Config.Elements[go.element].minLevel, "niveau trop bas")
			for x = -10, 5 do
				for z = -6, 3 do
					if Grid.CanPlace(d, "habitat", x, z, 0) then
						pay(Config.Elements[go.element].habitatCost)
						d.buildings[tostring(d.nextBuildingId)] =
							{ kind = "habitat", element = go.element, x = x, z = z, rot = 0, level = 1, stored = 0, since = now }
						d.nextBuildingId += 1
						d.maxBuildings += 1
						addXp(10)
						return
					end
				end
			end
			error("pas de place pour construire")
		end
		function act.world(go)
			local b = d.buildings[go.building]
			assert(b and #Config.HabitatDragons(d, go.building) > 0, "habitat vide")
			local amount = math.floor(Config.HabitatGold(d, go.building, now))
			if amount < 1 then
				now += 600
				return
			end
			b.stored, b.since = 0, now
			d.gold += amount
			local before = d.stats.goldCollected or 0
			addXp((before + amount) // Config.GoldPerXp - before // Config.GoldPerXp)
			count("goldCollected", amount)
		end
		function act.battle(go)
			local stage = Config.CampaignById[go.stage]
			assert(Config.StageUnlocked(d, stage) and #Config.BattleTeam(d) > 0, "combat impossible")
			d.campaign[stage.id] = now
			d.gold += stage.gold
			addXp(stage.xp)
			count("battlesWon")
		end
		function act.sanctuary()
			local ready = 0
			for _, dragon in d.dragons do
				ready += dragon.level >= Config.BreedMinLevel and 1 or 0
			end
			assert(ready >= 2, "pas deux dragons prêts")
			assert(Config.PlanFood(d, Config.BreedFoodCost), "pas assez de nourriture")
			d.breeding = { species = "Vaporis", startedAt = now, readyAt = now + 90 }
			count("breeds")
		end

		local seen = {}
		for _ = 1, 400 do
			local goal = Goals.Current(d, now)
			if not goal then
				assert(seen.species and seen.breed, "parcours écourté")
				return
			end
			seen[goal.id] = true
			assert(#goal.text <= 40, goal.text)
			local ok, err = pcall(act[goal.go.menu], goal.go)
			assert(ok, goal.id .. " (" .. goal.text .. ") : " .. tostring(err))
		end
		error("le parcours n'avance plus : " .. Goals.Current(d, now).id)
	end)

	return kit.done()
end
