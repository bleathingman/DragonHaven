-- Dragon Haven : tests des migrations, du nettoyage des sauvegardes et de l'inventaire du contenu.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.MigrationTests)()
local HttpService = game:GetService("HttpService")

-- Contenu que Sanitize retire ou plafonne quand il ne le connaît pas, pour la version ci-dessous.
-- Un serveur resté ouvert après une mise à jour effacerait donc tout ajout fait sans monter DataVersion.
local INVENTORY_VERSION = 6
local INVENTORY = {
	species = "Aquafin Arcanis Cinderbloom Emberwing Frostbite Lilyfin Magmor Mirescale Mossboulder Nightfang Prismora "
		.. "Skydancer Solarius Stonehorn Thornback Vaporis Voltwing",
	elements = "Arcane Earth Electric Fire Ice Light Nature Shadow Water Wind",
	foods = "AncientTruffles AstralFruits DragonFruits DragonRoots EmberBerries MysticNectar SolarMelons SunApples SweetRoots",
	buildings = "farm=3 habitat=3", -- type = niveau maximum
	habitat = "1=3/1000 2=4/2500 3=5/4000", -- niveau = places/or au plus
	hatchery = "1 à 5", -- nids
	farmSlots = "1=1 2=2 3=3",
	zones = "centre est frozen1 frozen2 frozen3 frozen4 ouest prairie volcanic1 volcanic2 volcanic3 volcanic4",
	campaign = "1 10 11 12 13 14 15 16 17 18 19 2 20 3 4 5 6 7 8 9",
	achievements = "caretaker=3 champion=3 collector=4 conqueror=3 farmer=3 hatcher=3 hoarder=3 keeper=4 level=4 matchmaker=3", -- paliers
	quests = "battle breed buyEgg collect feed harvest hatch plant",
	stats = "battlesWon breeds eggsBought fed goldCollected harvests hatched planted",
	slots = "eggs=4 team=1", -- places achetables
	dragonLevel = "10",
	feedCost = "1=100 2=250 3=500 4=900 5=1500 6=2400 7=3600 8=5200 9=7500", -- la jauge est plafonnée
	limits = "breedHistory=10 dailyQuests=3 nickname=20 team=3",
	sound = "0 0.5 1", -- réglages du son acceptés
	prismora = "4", -- le compteur d'essais est borné
}

return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Config = require(game:GetService("ReplicatedStorage").DragonHaven.Config)
	local Data = require(kit.env.DataService)
	local newStore = require(script.Parent.StubDataStore)
	local T = workspace:GetServerTimeNow()

	local function currentInventory()
		local function join(t, fn)
			local out = {}
			for k, v in pairs(t) do
				table.insert(out, fn(k, v))
			end
			table.sort(out)
			return table.concat(out, " ")
		end
		local function key(k)
			return tostring(k)
		end
		local function id(_, v)
			return v.id
		end
		local buildings = {}
		for kind in pairs(Config.Buildings) do
			buildings[kind] = Config.MaxBuildingLevel(kind)
		end
		local function pair(k, v)
			return k .. "=" .. tostring(v)
		end
		local stats = {}
		for _, name in Config.StatNames do
			stats[name] = true
		end
		return {
			species = join(Config.Dragons, key),
			elements = join(Config.Elements, key),
			foods = join(Config.Foods, id),
			buildings = join(buildings, pair),
			habitat = join(Config.HabitatLevels, function(i, row)
				return i .. "=" .. row.capacity .. "/" .. row.goldCap
			end),
			hatchery = Config.HatcheryCapacity .. " à " .. Config.HatcheryMaxLevel,
			farmSlots = join(Config.FarmTiers, function(i, row)
				return i .. "=" .. row.slots
			end),
			zones = join(Config.Zones, id),
			campaign = join(Config.Campaign, id),
			achievements = join(Config.Achievements, function(_, a)
				return a.id .. "=" .. #a.tiers
			end),
			quests = join(Config.QuestPool, id),
			stats = join(stats, key),
			slots = join(Config.SlotUpgrades, function(k, v)
				return k .. "=" .. #v.costs
			end),
			dragonLevel = tostring(Config.MaxLevel),
			feedCost = join(Config.FeedCost, pair),
			limits = join({ breedHistory = Config.BreedHistoryMax, dailyQuests = Config.DailyQuestCount,
				nickname = Config.NicknameMaxLength, team = Config.TeamSize }, pair),
			sound = join(Config.SoundLevels, function(_, v)
				return tostring(v)
			end),
			prismora = tostring(Config.PrismoraGuarantee),
		}
	end

	local function same(a, b, path)
		if type(a) ~= "table" or type(b) ~= "table" then
			if a ~= b then
				error(path .. " : " .. tostring(a) .. " ~= " .. tostring(b), 0)
			end
			return
		end
		for k, v in pairs(a) do
			same(v, b[k], path .. "." .. tostring(k))
		end
		for k in pairs(b) do
			if a[k] == nil then
				error(path .. "." .. tostring(k) .. " est apparu", 0)
			end
		end
	end
	local function copy(d)
		return HttpService:JSONDecode(HttpService:JSONEncode(d))
	end
	local function twice(d, what)
		local first = copy(d)
		same(first, copy(Data.Sanitize(copy(first))), what)
	end
	-- passe par le vrai chargement : couvre aussi le format v1 (données à la racine) et le verrou
	local function loadRecord(record)
		local store = newStore()
		store:Put("User_1", record)
		local s = Data.New({ store = store, isStudio = false })
		local data, canSave = s:Load({ UserId = 1, Name = "Test", Parent = true }, s:Connect(1))
		eq(canSave, true, "chargée")
		return data
	end

	test("01 tout contenu enregistrable nouveau doit monter DataVersion", function()
		local help = "monter Config.DataVersion, ajouter Migrations[n] dans DataService, puis mettre à jour "
			.. "INVENTORY et INVENTORY_VERSION dans tests/MigrationTests.luau"
		eq(Config.DataVersion, INVENTORY_VERSION, "DataVersion a changé : mettre à jour l'inventaire du test")
		local current = currentInventory()
		for name, list in pairs(current) do
			assert(INVENTORY[name] == list, "contenu enregistrable changé (" .. name .. " : " .. list .. ") : " .. help)
		end
		for name in pairs(INVENTORY) do
			assert(current[name], "catégorie disparue (" .. name .. ") : " .. help)
		end
	end)

	test("02 chaque version a sa migration", function()
		for v = 1, Config.DataVersion - 1 do
			eq(type(Data.Migrations[v]), "function", "Migrations[" .. v .. "]")
		end
	end)

	test("03 v1 (données à la racine, noms français, 8 emplacements)", function()
		local d = loadRecord({
			gold = 850, food = 120, xp = 300, nextId = 4,
			buildings = {
				["1"] = { kind = "habitat", element = "Feu", stored = 40, since = T },
				["2"] = { kind = "farm", crop = "ble", readyAt = T + 500 },
				["6"] = { kind = "habitat", element = "Eau", stored = 0, since = T },
			},
			dragons = {
				["1"] = { species = "Braise", level = 4, habitat = "1" },
				["3"] = { species = "Ondine", level = 2, habitat = "6" },
			},
			eggs = { { species = "Rocaille", readyAt = T + 60 } },
		})
		eq(d.version, Config.DataVersion); eq(d.gold, 850); eq(d.xp, 300)
		eq(d.inventory.EmberBerries, 120)
		eq(d.buildings["1"].element, "Fire"); eq(d.buildings["1"].x, -10); eq(d.buildings["6"].element, "Water")
		eq(d.buildings["6"].x, -5); eq(d.buildings["6"].z, 1); eq(d.buildings["2"].jobs["1"].food, "EmberBerries")
		eq(d.dragons["1"].species, "Emberwing"); eq(d.dragons["1"].level, 4); eq(d.dragons["1"].habitat, "1")
		eq(d.dragons["3"].species, "Aquafin"); eq(d.dragons["3"].habitat, "6")
		eq(#d.eggs, 1); eq(d.eggs[1].species, "Stonehorn"); eq(d.nextId, 4); eq(d.nextBuildingId, 9)
		assert(d.book.Emberwing and d.book.Aquafin, "livre")
		twice(d, "v1")
	end)

	test("04 v2 (grille, noms français, croisement en cours)", function()
		local d = loadRecord({ data = {
			version = 2, gold = 90, food = 30, xp = 80, nextId = 3, nextBuildingId = 4, expansions = { prairie = true },
			buildings = {
				["1"] = { kind = "habitat", element = "Plante", x = -7, z = -1, rot = 1, level = 2, stored = 10, since = T },
				["3"] = { kind = "habitat", element = "Terre", x = -2, z = 9, rot = 0, level = 1, stored = 0, since = T },
			},
			dragons = { ["2"] = { species = "Fougere", level = 6, habitat = "1" } },
			eggs = {},
			breeding = { species = "Mousseroc", readyAt = T + 100 },
		} })
		eq(d.gold, 90); eq(d.expansions.prairie, true); eq(d.buildings["1"].element, "Nature"); eq(d.buildings["1"].level, 2)
		eq(d.buildings["3"].element, "Earth"); eq(d.dragons["2"].species, "Thornback"); eq(d.dragons["2"].level, 6)
		eq(d.breeding.species, "Mossboulder"); eq(d.book.Thornback.count, 1); eq(d.inventory.EmberBerries, 30)
		twice(d, "v2")
	end)

	test("05 v3 (couveuse sans niveaux) : les nids sont gardés", function()
		local d = loadRecord({ data = {
			version = 3, gold = 500, food = 10, xp = 40, nextId = 2, nextBuildingId = 3,
			buildings = { ["1"] = { kind = "habitat", element = "Fire", x = -7, z = -1, rot = 0, level = 1, stored = 5, since = T } },
			dragons = { ["1"] = { species = "Emberwing", level = 3, habitat = "1", source = "starter", born = 5 } },
			eggs = { { species = "Aquafin", readyAt = 1 }, { species = "Thornback", readyAt = 2 }, { species = "Stonehorn", readyAt = 3 } },
			expansions = {}, book = { Emberwing = { at = 5, via = "starter", count = 2 } },
		} })
		eq(d.slots.eggs, 2); eq(#d.eggs, 3); eq(d.book.Emberwing.count, 2); eq(d.dragons["1"].born, 5)
		twice(d, "v3")
	end)

	test("06 v4 (gemmes, quêtes, équipe) : tout est gardé", function()
		local d = loadRecord({ data = {
			version = 4, gold = 5000, food = 0, xp = 2000, gems = 77, nextId = 4, nextBuildingId = 3, nextEggId = 9,
			maxBuildings = 3, buildings = {
				["1"] = { kind = "habitat", element = "Fire", x = -7, z = -1, rot = 0, level = 3, stored = 0, since = T },
				["2"] = { kind = "farm", x = 2, z = -1, rot = 0, level = 3 },
			},
			dragons = {
				["1"] = { species = "Emberwing", level = 10, habitat = "1", nickname = "Pip", source = "starter", born = 0 },
				["3"] = { species = "Vaporis", level = 5, habitat = "1", source = "breeding", born = 9 },
			},
			eggs = { { id = 8, species = "Voltwing", readyAt = 4, source = "shop" } },
			team = { "3", "1" }, favorite = "3", campaign = { ["1"] = 12, ["2"] = 13 },
			stats = { fed = 4, battlesWon = 6 }, achievements = { champion = 1 },
			quests = { day = 100, bonus = false, list = { { id = "feed", base = 2, target = 5, claimed = false } } },
			slots = { eggs = 1, team = 1 }, expansions = { prairie = true },
			breedHistory = { { a = "Emberwing", b = "Aquafin", result = "Vaporis", at = 3, new = true } },
			book = { Emberwing = { at = 0, via = "starter", count = 1 }, Vaporis = { at = 9, via = "breeding", count = 1 } },
		} })
		eq(d.gold, 5000 + 1300); eq(d.gems, 77); eq(d.xp, 2000); eq(d.slots.eggs, 1); eq(d.slots.team, 1)
		eq(d.dragons["1"].nickname, "Pip"); eq(d.dragons["3"].habitat, "1"); eq(table.concat(d.team, ","), "3,1")
		eq(d.favorite, "3"); eq(d.campaign["2"], 13); eq(d.stats.battlesWon, 6); eq(d.achievements.champion, 1)
		eq(d.quests.list[1].base, 2); eq(d.expansions.prairie, true); eq(#d.breedHistory, 1); eq(d.eggs[1].id, 8)
		twice(d, "v4")
	end)

	test("07 un dragon sorti d'un habitat : l'or produit avec lui est d'abord figé", function()
		for _, case in { { element = "Water", species = "Emberwing" }, { element = "Fire", species = "Emberwing", count = 4 } } do
			local d = Config.NewData()
			d.buildings["1"] = { kind = "habitat", element = case.element, x = -7, z = -1, rot = 0, level = 1, stored = 0, since = T - 600 }
			d.dragons = {}
			for i = 1, case.count or 1 do
				d.dragons[tostring(i)] = { species = case.species, level = 1, habitat = "1" }
			end
			local produced = math.min(500, Config.HabitatGold(d, "1", T))
			Data.Sanitize(d)
			eq(#Config.HabitatDragons(d, "1"), case.count and 3 or 0)
			assert(d.buildings["1"].stored >= produced - 1e-6, "or perdu : " .. d.buildings["1"].stored .. " < " .. produced)
			assert(d.buildings["1"].since >= T, "heure figée")
			twice(d, case.element)
		end
	end)

	-- Une sauvegarde bien remplie, puis abîmée au hasard
	local function rich()
		local d = Config.NewData()
		d.gold, d.xp, d.gems, d.nextId, d.nextBuildingId, d.nextEggId = 900, 5000, 40, 5, 6, 4
		d.buildings["3"] = { kind = "habitat", element = "Water", x = -2, z = 9, rot = 0, level = 2, stored = 12, since = T - 50 }
		d.buildings["2"].jobs = { ["1"] = { food = "SunApples", qty = 60, startedAt = T - 10, readyAt = T + 100 } }
		d.dragons["2"] = { species = "Aquafin", level = 4, habitat = "3", nickname = "Bubbles", source = "shop", born = 3, growth = 20 }
		d.dragons["4"] = { species = "Emberwing", level = 7, habitat = "1", source = "shop", born = 4 }
		d.eggs = { { id = 1, species = "Stonehorn", readyAt = 9, source = "shop" }, { id = 3, species = "Aquafin", readyAt = 9 } }
		d.slots = { eggs = 2, team = 1 }
		d.team, d.favorite = { "2", "4" }, "2"
		d.campaign = { ["1"] = 5 }
		d.stats = { fed = 3, goldCollected = 900 }
		d.achievements = { keeper = 1 }
		d.quests = { day = 100, bonus = false, list = { { id = "feed", base = 0, target = 5, claimed = false } } }
		d.expansions = { prairie = true }
		d.breeding = { species = "Vaporis", a = "Emberwing", b = "Aquafin", idA = "4", idB = "2", levelA = 7, levelB = 4,
			startedAt = T - 5, readyAt = T + 50 }
		d.breedHistory = { { a = "Emberwing", b = "Aquafin", result = "Vaporis", at = 3, new = true } }
		return d
	end

	local function validate(d)
		assert(d.version == Config.DataVersion, "version")
		assert(d.gold >= 0 and d.gold < math.huge, "or")
		assert(d.xp >= 0 and d.gems >= 0, "xp, gemmes")
		for id, n in pairs(d.inventory) do
			assert(Config.FoodById[id] and n >= 1 and n % 1 == 0, "inventaire")
		end
		for id, b in pairs(d.buildings) do
			assert(id:match("^[1-9]%d*$") and tonumber(id) < 2 ^ 50 and Config.Buildings[b.kind], "bâtiment " .. tostring(id))
			assert(b.level >= 1 and b.level <= Config.MaxBuildingLevel(b.kind), "niveau de bâtiment")
			assert(d.nextBuildingId > tonumber(id), "nextBuildingId")
			if b.kind == "habitat" then
				assert(#Config.HabitatDragons(d, id) <= Config.HabitatStats(b).capacity, "capacité")
				assert(Config.HabitatGold(d, id, T + 10) >= 0, "or d'habitat")
			end
		end
		for id, dragon in pairs(d.dragons) do
			assert(id:match("^[1-9]%d*$") and tonumber(id) < 2 ^ 50, "identifiant de dragon " .. tostring(id))
			assert(Config.Dragons[dragon.species] and dragon.level >= 1 and dragon.level <= Config.MaxLevel, "dragon")
			assert(d.nextId > tonumber(id), "nextId")
			assert(d.book[dragon.species].count >= 1, "livre")
			local home = dragon.habitat and d.buildings[dragon.habitat]
			assert(dragon.habitat == nil or (home and home.kind == "habitat" and Config.CanLiveIn(dragon.species, home.element)), "habitat")
			Config.DragonDisplayName(dragon)
		end
		local seen = {}
		for _, egg in ipairs(d.eggs) do
			assert(Config.Dragons[egg.species] and not seen[egg.id] and d.nextEggId > egg.id, "œuf")
			seen[egg.id] = true
		end
		for _, id in ipairs(d.team) do
			assert(d.dragons[id], "équipe")
		end
		for _, q in ipairs(d.quests.list) do
			assert(Config.QuestProgress(d, q) >= 0, "quête")
		end
		for _, a in Config.Achievements do
			Config.AchievementValue(d, a)
		end
	end

	test("08 données abîmées au hasard (graine fixe) : jamais d'erreur, toujours valides", function()
		local rng = Random.new(20261223)
		local values = {
			nil, true, false, 0, -1, 1, 2.5, 99, 1e18, -1e18, "", "x", "1", "99", "Fire", "Emberwing", "habitat", "farm",
		}
		local function junk()
			local pick = rng:NextInteger(1, 21)
			if pick == 19 then
				return {}
			elseif pick == 20 then
				return { 1, "x", {} }
			elseif pick == 21 then
				return { kind = "habitat", species = "Emberwing", id = 1 }
			end
			return values[pick]
		end
		local function tables(t, out)
			table.insert(out, t)
			local keys = {}
			for k, v in pairs(t) do
				if type(v) == "table" then
					table.insert(keys, k)
				end
			end
			table.sort(keys, function(a, b)
				return tostring(a) < tostring(b)
			end)
			for _, k in keys do
				tables(t[k], out)
			end
			return out
		end
		for run = 1, 600 do
			local d = copy(rich())
			for _ = 1, rng:NextInteger(1, 8) do
				local all = tables(d, {})
				local t = all[rng:NextInteger(1, #all)]
				local keys = {}
				for k in pairs(t) do
					table.insert(keys, k)
				end
				table.sort(keys, function(a, b)
					return tostring(a) < tostring(b)
				end)
				if #keys == 0 or rng:NextNumber() < 0.15 then
					t["extra" .. rng:NextInteger(1, 9)] = junk()
				else
					local k = keys[rng:NextInteger(1, #keys)]
					-- une version impossible rend la sauvegarde illisible exprès (voir SaveTests)
					if not (t == d and k == "version") then
						t[k] = junk()
					end
				end
			end
			local ok, result = pcall(function()
				local clean = Data.Sanitize(d)
				validate(clean)
				twice(clean, "2e passage")
			end)
			assert(ok, "tirage " .. run .. " : " .. tostring(result))
		end
		-- version absente ou non numérique : traitée comme une v1
		for _, version in { false, "x", {} } do
			local d = copy(rich())
			d.version = version or nil
			validate(Data.Sanitize(d))
		end
		validate(Data.Sanitize(nil))
		validate(Data.Sanitize("abc"))
	end)

	test("09 un dragon relogé ne produit pas pour la période passée", function()
		local d = Config.NewData()
		d.buildings["1"].since = T - 600
		d.dragons["2"] = { species = "Emberwing", level = 5 } -- sans habitat
		local resident = Config.HabitatGold(d, "1", T)
		Data.Sanitize(d)
		eq(d.dragons["2"].habitat, "1")
		assert(d.buildings["1"].since >= T, "heure figée")
		local stored = d.buildings["1"].stored
		assert(stored >= resident and stored < resident + 1, "or : " .. stored .. " pour " .. resident)
	end)

	test("10 identifiants absurdes renumérotés : rien de perdu ni d'écrasé", function()
		local d = Config.NewData()
		local function home(element, x)
			return { kind = "habitat", element = element, x = x, z = 9, rot = 0, level = 1, stored = 7, since = T }
		end
		d.buildings = { ["1"] = home("Fire", -7), ["1e18"] = home("Water", -2), ["-3"] = home("Earth", 3), ["2.5"] = home("Nature", 8) }
		local function dragon(species, habitat, name)
			return { species = species, level = 3, habitat = habitat, nickname = name }
		end
		d.dragons = {
			["1"] = dragon("Emberwing", "1", "a"), ["1e18"] = dragon("Aquafin", "1e18", "b"), ["-4"] = dragon("Stonehorn", "-3", "c"),
			["1.5"] = dragon("Thornback", "2.5", "d"), ["01"] = dragon("Emberwing", "1", "e"), ["abc"] = dragon("Aquafin", "1e18", "f"),
		}
		d.team, d.favorite = { "1e18", "-4", "1" }, "1.5"
		d.breeding = { species = "Vaporis", a = "Emberwing", b = "Aquafin", idA = "01", idB = "abc", readyAt = T + 9 }
		d.nextId, d.nextBuildingId = 8, 4
		Data.Sanitize(d)
		validate(d)
		local byName, count = {}, 0
		for id, entry in d.dragons do
			byName[entry.nickname] = id
			count += 1
		end
		eq(count, 6, "dragons")
		eq(byName.a, "1", "identifiant sain gardé")
		for name, element in { a = "Fire", b = "Water", c = "Earth", d = "Nature", e = "Fire", f = "Water" } do
			local habitat = d.dragons[byName[name]].habitat
			eq(d.buildings[habitat].element, element, "habitat de " .. name); eq(d.buildings[habitat].stored, 7)
		end
		for name, id in byName do
			assert(name == "a" or tonumber(id) >= 8, "au-dessus du compteur : " .. id)
		end
		eq(table.concat(d.team, ","), byName.b .. "," .. byName.c .. "," .. byName.a); eq(d.favorite, byName.d)
		eq(d.breeding.idA, byName.e); eq(d.breeding.idB, byName.f)
		twice(d, "identifiants")
		-- clés numériques (tableau) : même numéro, en texte
		d = Config.NewData()
		d.buildings = { d.buildings["1"], d.buildings["2"] }
		Data.Sanitize(d)
		eq(d.buildings["1"].kind, "habitat"); eq(d.buildings["2"].kind, "farm"); eq(d.dragons["1"].habitat, "1")
	end)

	return kit.done()
end
