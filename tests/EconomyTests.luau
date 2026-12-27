-- Dragon Haven : tests des réglages d'économie (version 6) et des réglages du son enregistrés.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.EconomyTests)()
local HttpService = game:GetService("HttpService")

return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Config = require(game:GetService("ReplicatedStorage").DragonHaven.Config)
	local Data = require(kit.env.DataService)
	local Dragons = require(kit.env.DragonService)
	local Buildings = require(kit.env.BuildingService).Actions
	local Quests = require(kit.env.QuestService)
	local Profile = require(kit.env.ProfileService)
	local Battles = require(kit.env.BattleService)
	local Battle = require(game:GetService("ReplicatedStorage").DragonHaven.Battle)
	local Dispatcher = require(kit.env.Dispatcher)
	local act = Dragons.Actions

	local player = { UserId = 1, Name = "Test" }
	local DAY = 86400
	local T = 20000 * DAY + 100

	local function new()
		local prof = { data = Data.Sanitize(nil) }
		return prof, prof.data
	end
	local function reload(d)
		return Data.Sanitize(HttpService:JSONDecode(HttpService:JSONEncode(d)))
	end

	test("01 XP d'or : 1 pour 25 au total, le reste n'est pas perdu", function()
		local prof, d = new()
		local gold = d.gold
		for i = 1, 10 do
			d.buildings["1"].stored, d.buildings["1"].since = 10.5, T
			eq((Buildings.collect(player, prof, T, "1")), true, "récolte " .. i)
		end
		eq(d.gold, gold + 100); eq(d.stats.goldCollected, 100, "or réellement récolté"); eq(d.xp, 4)
		d.stats.goldCollected, d.xp = 24, 0
		d.buildings["1"].stored = 1
		Buildings.collect(player, prof, T, "1")
		eq(d.xp, 1, "25e pièce")
		d.buildings["1"].stored = 1
		Buildings.collect(player, prof, T, "1")
		eq(d.xp, 1, "26e pièce : rien")
	end)

	test("02 plafonds d'habitat", function()
		local _, d = new()
		d.dragons["1"].level = 10
		for level, cap in { 1000, 2500, 4000 } do
			d.buildings["1"].level, d.buildings["1"].since = level, 1
			eq(Config.HabitatGold(d, "1", T), cap, "niveau " .. level)
		end
	end)

	test("03 courbe d'XP : 555 189 au niveau 30, aucun niveau ne baisse", function()
		eq((Config.LevelFromXp(555189)), 30); eq((Config.LevelFromXp(555188)), 29)
		local function oldLevel(xp)
			local level, need = 1, 50
			while xp >= need and level < 99 do
				xp -= need
				level += 1
				need = math.floor(need * 1.35)
			end
			return level
		end
		for _, xp in { 0, 49, 50, 1000, 22225, 22226, 41693, 100000, 555189, 840548, 5e6 } do
			assert(Config.LevelFromXp(xp) >= oldLevel(xp), "niveau baissé à " .. xp)
		end
		for xp = 0, 60000, 7 do
			assert(Config.LevelFromXp(xp) >= oldLevel(xp), "niveau baissé à " .. xp)
		end
	end)

	test("04 combat rejoué : récompense toutes les 30 min", function()
		local clock = 1000
		Battles.Clock = function()
			return clock
		end
		local prof, d = new()
		local function win(t)
			clock += 100
			eq((Battles.Actions.startBattle(player, prof, t, "1")), true)
			local s = prof.battle.state
			Battle.Active(s, "enemy").hp, Battle.Active(s, "player").speed = 1, 1e6
			local _, _, payload = Battles.Actions.battleMove(player, prof, t, "strike")
			return payload.reward
		end
		eq(win(T).first, true)
		local gold = d.gold
		eq(win(T + 1799).gold, 0); eq(d.gold, gold)
		eq(win(T + 1800).gold, math.floor(Config.Campaign[1].gold * Config.BattleRepeatReward))
	end)

	test("05 né d'un croisement : 20 or (œuf et dragon), les autres inchangés", function()
		eq(Config.SellValue({ species = "Prismora", level = 10, source = "breeding" }), 20)
		for _, source in { "shop", "mystic", "starter", "legacy" } do
			eq(Config.SellValue({ species = "Prismora", level = 1, source = source }), 800, source)
			eq(Config.EggSellValue("Prismora", source), 800, source)
		end
		local prof, d = new()
		d.gold = 0
		d.eggs = { { id = 1, species = "Prismora", readyAt = T, source = "breeding" } }
		d.dragons["2"] = { species = "Prismora", level = 8, source = "breeding" }
		d = reload(d)
		prof.data = d
		eq((act.sellEgg(player, prof, T, 1)), true); eq(d.gold, 20)
		eq((act.sellDragon(player, prof, T, "2")), true); eq(d.gold, 40)
	end)

	-- joueur prêt à croiser la recette de Prismora
	local function breeder(a, b)
		local prof, d = new()
		d.dragons = {
			["11"] = { species = a or "Magmor", level = 3 },
			["12"] = { species = b or "Lilyfin", level = 3 },
		}
		d.inventory = { EmberBerries = 10000 }
		return prof, d
	end
	local function breedWith(prof, roll)
		Dragons.Roll = function()
			return roll
		end
		eq((act.breed(player, prof, T, "11", "12")), true, "croisement")
		local br = prof.data.breeding
		eq(br.readyAt, T + Config.Dragons.Prismora.breedTime, "durée fixe")
		eq((act.collectBreed(player, prof, br.readyAt)), true, "récolte")
		local egg = prof.data.eggs[1]
		eq(egg.species, br.species)
		eq((act.sellEgg(player, prof, T, egg.id)), true, "vente")
		return br.species
	end

	test("06 Prismora : 25 %, sinon un parent, garantie au 4e essai", function()
		local odds, recipe = Config.BreedOdds("Magmor", "Lilyfin")
		eq(recipe, true); eq(#odds, 3); eq(odds[1].chance, 0.25)
		local prof, d = breeder()
		eq(breedWith(prof, 0.3), "Magmor"); eq(d.prismoraTries, 1)
		eq(breedWith(prof, 0.99), "Lilyfin"); eq(d.prismoraTries, 2)
		prof.data = reload(d) -- déconnexion et retour
		d = prof.data
		eq(d.prismoraTries, 2, "gardé")
		eq(breedWith(prof, 0.99), "Lilyfin"); eq(d.prismoraTries, 3)
		eq(breedWith(prof, 0.99), "Prismora", "4e essai"); eq(d.prismoraTries, 0)
		eq(breedWith(prof, 0.1), "Prismora", "chance"); eq(d.prismoraTries, 0)
		eq(breedWith(prof, 0.25), "Prismora", "borne")
		prof, d = breeder("Prismora", "Emberwing")
		eq(breedWith(prof, 0.9), "Emberwing", "jamais le parent Prismora"); eq(d.prismoraTries, 1)
		local _, twins = Config.BreedOdds("Prismora", "Prismora")
		eq(twins, nil, "deux Prismora : pas d'autre espèce possible")
		-- Prismora possible hors recette : même durée pour tous les résultats
		eq(Config.BreedFixedTime((Config.BreedOdds("Emberwing", "Aquafin"))), nil)
		eq(Config.BreedFixedTime((Config.BreedOdds("Prismora", "Voltwing"))), Config.Dragons.Prismora.breedTime, "la plus longue")
		for _, roll in { 0, 0.5, 0.999 } do
			local other = breeder("Prismora", "Voltwing")
			Dragons.Roll = function()
				return roll
			end
			eq((act.breed(player, other, T, "11", "12")), true)
			eq(other.data.breeding.readyAt, T + Config.BreedFixedTime((Config.BreedOdds("Prismora", "Voltwing"))), "durée unique")
		end
		d.prismoraTries = 99
		eq(reload(d).prismoraTries, 3)
		d.prismoraTries = -5
		eq(reload(d).prismoraTries, 0)
	end)

	test("06b Prismora : ni le résultat ni le compteur ne sont envoyés", function()
		local prof, d = breeder()
		Dragons.Roll = function()
			return 0.9
		end
		act.breed(player, prof, T, "11", "12")
		local view = Dispatcher.ClientView(prof)
		eq(view.prismoraTries, nil); eq(view.breeding.species, nil); eq(d.prismoraTries, 1)
	end)

	test("07 deux derniers combats", function()
		local function enemies(i)
			local out = {}
			for _, e in Config.Campaign[i].enemies do
				table.insert(out, e[1] .. e[2])
			end
			return table.concat(out, " ")
		end
		eq(enemies(19), "Lilyfin9 Mossboulder9 Arcanis6"); eq(enemies(20), "Solarius10 Nightfang10 Prismora6")
	end)

	test("08 éclosion d'une espèce connue : moitié de l'XP, arrondie en dessous", function()
		for _, case in { { species = "Emberwing", known = true, xp = 5 }, { species = "Emberwing", known = false, xp = 10 },
			{ species = "Stonehorn", known = true, xp = 7 } } do
			local prof, d = new()
			d.buildings["1"].element = Config.Dragons[case.species].elements[1]
			d.dragons = {}
			d.book = case.known and { [case.species] = { at = 1, via = "shop", count = 1 } } or {}
			d.eggs = { { id = 1, species = case.species, readyAt = T, source = "shop" } }
			eq((act.placeEgg(player, prof, T, 1, "1")), true)
			eq(d.xp, case.xp, case.species .. " " .. tostring(case.known))
		end
	end)

	test("09 aliments du palier 3", function()
		eq(Config.FoodById.DragonFruits.qty, 400); eq(Config.FoodById.AstralFruits.qty, 560)
		eq(Config.FoodById.AncientTruffles.qty, 880)
	end)

	-- tirages nombreux à graine fixe : renvoie les quêtes vues, après contrôle de chaque liste
	local function draws(d)
		local random = Random.new(11)
		Quests.Pick = function(n)
			return random:NextInteger(1, n)
		end
		local seen = {}
		for day = 1, 200 do
			Quests.Refresh(d, T + day * DAY)
			local today = {}
			for _, q in d.quests.list do
				today[q.id], seen[q.id] = true, true
			end
			eq(#d.quests.list, 3, "trois quêtes")
			assert(not (today.plant and today.harvest), "planter et récolter")
			assert(not (today.buyEgg and today.hatch), "acheter et éclore")
		end
		return seen
	end

	test("10 quêtes : seulement les faisables", function()
		local _, d = new()
		local seen = draws(d)
		eq(seen.breed, nil); eq(seen.battle, nil); eq(seen.hatch, true); eq(seen.buyEgg, true)
		d.dragons["1"].level = 3
		seen = draws(d)
		eq(seen.battle, true, "dragon de niveau 3"); eq(seen.breed, nil)
		d.dragons["2"] = { species = "Emberwing", level = 3, habitat = "1" }
		seen = draws(d)
		eq(seen.breed, true); eq(seen.hatch, nil, "une seule place libre"); eq(seen.buyEgg, nil)
		d.dragons["1"].level, d.dragons["2"].level = Config.MaxLevel, Config.MaxLevel
		d.dragons["3"] = { species = "Emberwing", level = Config.MaxLevel, habitat = "1" }
		seen = draws(d)
		eq(seen.feed, nil, "tout est au maximum")
		local _, fresh = new()
		fresh.campaign["1"] = 1
		eq(draws(fresh).battle, true, "premier combat gagné")
	end)

	test("11 objectif d'or : 30 min de production, entre 100 et l'ancien objectif", function()
		local target = Config.QuestById.collect.target
		local _, d = new()
		eq(target(1, d), 120)
		d.dragons["1"].level = 10
		eq(target(1, d), 400)
		d.dragons["1"].habitat = nil
		eq(target(1, d), 100)
	end)

	test("12 quêtes tirées avant la mise à jour : gardées", function()
		local d = Config.NewData()
		d.version, d.settings, d.prismoraTries = 5, nil, nil
		d.quests = { day = 20000, bonus = false, list = { { id = "breed", base = 0, target = 1, claimed = false },
			{ id = "collect", base = 10, target = 400, claimed = true } } }
		d = reload(d)
		eq(Quests.Refresh(d, T), false); eq(#d.quests.list, 2); eq(d.quests.list[2].target, 400)
		local prof = { data = Data.Sanitize(nil) }
		prof.data.quests = { day = 20000, bonus = false, list = {} }
		eq((Quests.Actions.claimDailyBonus(player, prof, T)), false, "pas de bonus sans quête")
	end)

	test("13 sauvegardes v1 à v5 vers v6 : rien de perdu", function()
		for version = 1, 5 do
			local raw = { version = version, gold = 500, xp = 41693, buildings = {}, dragons = {}, eggs = {} }
			if version == 5 then
				raw = Config.NewData()
				raw.version, raw.gold, raw.xp, raw.settings, raw.prismoraTries = 5, 500, 41693, nil, nil
			end
			local d = reload(raw)
			eq(d.version, 6, "v" .. version); eq(d.gold, 500); eq(d.xp, 41693); eq(d.prismoraTries, 0)
			eq(d.settings.music, 1); eq(d.settings.sounds, 1)
		end
	end)

	test("14 réglages du son : valeurs prévues seulement, nettoyées au chargement", function()
		local prof, d = new()
		eq((Profile.Actions.setSettings(player, prof, T, 0, 0.5)), true)
		for _, bad in { 0.3, "1", -1, 2, 0 / 0, math.huge, true, {} } do
			eq((Profile.Actions.setSettings(player, prof, T, bad, 1)), false, "musique " .. tostring(bad))
			eq((Profile.Actions.setSettings(player, prof, T, 1, bad)), false, "sons " .. tostring(bad))
		end
		eq((Profile.Actions.setSettings(player, prof, T)), false, "rien")
		eq(d.settings.music, 0); eq(d.settings.sounds, 0.5)
		d = reload(d)
		eq(d.settings.music, 0, "gardé"); eq(d.settings.sounds, 0.5)
		d.settings = { music = 7, sounds = "0", extra = 1 }
		d = reload(d)
		eq(d.settings.music, 1); eq(d.settings.sounds, 1); eq(d.settings.extra, nil)
	end)

	test("15 réglages du son : cadence limitée, rien n'est renvoyé", function()
		local prof = new()
		local clock, sent = 100, 0
		prof.ready = true
		local dispatcher = Dispatcher.New({
			services = { Profile },
			profiles = { [player] = prof },
			send = function()
				sent += 1
			end,
			accepted = function() end,
			now = function()
				return T
			end,
			clock = function()
				return clock
			end,
		})
		eq(dispatcher:Handle(player, "setSettings", 0, 0).ok, true)
		clock += 0.2
		eq(dispatcher:Handle(player, "setSettings", 1, 1).ok, false, "trop tôt")
		eq(prof.data.settings.music, 0)
		clock += 0.3
		eq(dispatcher:Handle(player, "setSettings", 1, 1).ok, true)
		eq(prof.data.settings.music, 1); eq(sent, 0)
	end)

	return kit.done()
end
