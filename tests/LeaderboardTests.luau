-- Dragon Haven : tests des classements.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.LeaderboardTests)()
-- Vrais services clonés, Net et PlotService remplacés, faux magasins en mémoire. Aucun DataStore touché.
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
	local Scores = require(env.LeaderboardScores)
	local Service = require(env.LeaderboardService)

	local Data = require(env.DataService)
	local BIG = 2 ^ 53 - 1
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
	-- Faux fournisseur : retient les noms demandés
	local function fakeOpener()
		local opened = {}
		return function(name)
			table.insert(opened, name)
			return { name = name }
		end, opened
	end

	test("01 configuration : trois classements, magasins distincts et valables", function()
		eq(#Config.Leaderboards, 3)
		local seen = { DragonHaven_v1 = true } -- magasin des sauvegardes : jamais réutilisé
		for _, board in Config.Leaderboards do
			eq(seen[board.store], nil, board.store); seen[board.store] = true
			eq(#board.store <= 50, true, "longueur"); eq(board.store:match("_v%d+$") ~= nil, true, "version")
			eq(Config.LeaderboardById[board.id], board)
		end
		eq(Config.LeaderboardSize % Config.LeaderboardPageSize, 0, "pages entières")
		eq(Config.LeaderboardSize <= 100, true, "une seule requête Roblox")
	end)

	test("02 catégories inconnues refusées", function()
		for _, id in { "level", "collection", "victories" } do
			eq(Scores.IsCategory(id), true, id)
		end
		for _, bad in { "", "Level", "gold", "DragonHaven_v1", "__index", 1, true, {} } do
			eq(Scores.IsCategory(bad), false, tostring(bad))
			eq(Scores.Encode(bad, { xp = 1, count = 1, level = 1 }), nil); eq(Scores.Decode(bad, 1001), nil)
		end
		eq(Scores.IsCategory(nil), false)
	end)

	test("03 pages invalides refusées", function()
		eq(Scores.IsPage(1), true); eq(Scores.IsPage(5), true)
		for _, bad in { 0, 6, -1, 1.5, 0 / 0, math.huge, "1", {}, true } do
			eq(Scores.IsPage(bad), false, tostring(bad))
		end
		eq(Scores.IsPage(nil), false)
	end)

	test("04 niveau : trié par niveau puis par XP, niveau retrouvé", function()
		eq(Scores.Encode("level", { xp = 0 }), 0, "nouveau joueur classé")
		eq(Scores.Encode("level", { xp = 12.9 }), 12, "XP décimale arrondie en dessous")
		local previous = -1
		for _, xp in { 0, 49, 50, 116, 117, 41692, 41693, 827267958451822 } do
			local value = Scores.Encode("level", { xp = xp })
			local d = Scores.Decode("level", value)
			eq(d.xp, xp); eq(d.level, (Config.LevelFromXp(xp)), "niveau à " .. xp)
			eq(value > previous, true, "ordre à " .. xp)
			previous = value
		end
		eq(Scores.Decode("level", 49).level, 1); eq(Scores.Decode("level", 50).level, 2)
		eq(Scores.Decode("level", 41693).level, 20); eq(Scores.Decode("level", 827267958451822).level, 99)
	end)

	test("05 espèces et victoires : le compte d'abord, le niveau départage", function()
		for _, id in { "collection", "victories" } do
			local function v(count, level)
				return Scores.Encode(id, { count = count, level = level })
			end
			eq(v(5, 12), 5012, id)
			eq(v(6, 1) > v(5, 99), true, "le compte passe avant le niveau"); eq(v(5, 13) > v(5, 12), true, "départage")
			local d = Scores.Decode(id, v(17, 99))
			eq(d.count, 17); eq(d.level, 99)
		end
	end)

	test("06 aucune victoire : pas classé", function()
		eq(Scores.Encode("victories", { count = 0, level = 30 }), nil)
		eq(Scores.Decode("victories", 30), nil, "valeur sans victoire")
		eq(Scores.Encode("victories", { count = 1, level = 1 }), 1001)
	end)

	test("07 scores invalides : rien à enregistrer", function()
		for _, bad in { -1, 0 / 0, "5", {}, true } do
			eq(Scores.Encode("level", { xp = bad }), nil, "xp " .. tostring(bad))
			eq(Scores.Encode("collection", { count = bad, level = 5 }), nil, "compte " .. tostring(bad))
			eq(Scores.Encode("collection", { count = 5, level = bad }), nil, "niveau " .. tostring(bad))
		end
		for _, bad in { 1.5, math.huge, 0 } do
			eq(Scores.Encode("victories", { count = bad, level = 5 }), nil, "compte " .. tostring(bad))
			eq(Scores.Encode("victories", { count = 5, level = bad }), nil, "niveau " .. tostring(bad))
		end
		eq(Scores.Encode("collection", { count = 5, level = 1000 }), nil, "niveau qui déborderait sur le compte")
		for _, id in { "level", "collection", "victories" } do
			eq(Scores.Encode(id, {}), nil); eq(Scores.Encode(id, nil), nil); eq(Scores.Encode(id, 50), nil)
		end
	end)

	test("08 très grandes valeurs : plafonnées, entières et exactes", function()
		eq(Scores.Encode("level", { xp = 1e300 }), BIG)
		eq(Scores.Encode("level", { xp = math.huge }), nil, "infini : donnée corrompue, pas un record")
		local value = Scores.Encode("victories", { count = 1e15, level = 99 })
		eq(value, 1e12 + 99)
		local d = Scores.Decode("victories", value)
		eq(d.count, 1e9); eq(d.level, 99)
	end)

	test("09 valeurs lues invalides ignorées", function()
		for _, id in { "level", "collection", "victories" } do
			for _, bad in { -1, 1.5, 0 / 0, math.huge, 2 ^ 53, "1001", {}, true } do
				eq(Scores.Decode(id, bad), nil, id .. " " .. tostring(bad))
			end
			eq(Scores.Decode(id, nil), nil)
		end
		for _, id in { "collection", "victories" } do
			for _, bad in { 0, 999, 1000, 5000, (1e9 + 1) * 1000 + 5 } do
				eq(Scores.Decode(id, bad), nil, id .. " " .. tostring(bad))
			end
			eq(Scores.Decode(id, 1001).count, 1); eq(Scores.Decode(id, 1e9 * 1000 + 5).count, 1e9, "limite permise")
		end
	end)

	test("10 clés : aller-retour, formes étrangères refusées", function()
		for _, userId in { 1, 156, 9876543210, BIG } do
			eq(Scores.UserIdFromKey(Scores.KeyFor(userId)), userId)
		end
		eq(Scores.KeyFor(9876543210), "User_9876543210", "même clé que la sauvegarde")
		for _, bad in { 0, -1, 1.5, 0 / 0, math.huge, "12", {} } do
			eq(Scores.KeyFor(bad), nil, tostring(bad))
		end
		for _, bad in { "", "User_", "User_0", "User_-1", "User_007", "User_1.5", "User_12 ", "xUser_12", "user_12", "User_99999999999999999999", 12, true } do
			eq(Scores.UserIdFromKey(bad), nil, tostring(bad))
		end
	end)

	test("11 Studio : aperçu, aucun magasin ouvert", function()
		local open, opened = fakeOpener()
		local service = Service.New({ isStudio = true, openStore = open })
		eq(service.mode, "preview")
		for _, board in Config.Leaderboards do
			eq(service:Store(board.id), nil)
		end
		eq(#opened, 0, "ouvertures")
	end)

	test("12 mode par défaut : décidé par RunService, ici Studio", function()
		eq(Service.New().mode, "preview")
	end)

	test("13 en ligne : un magasin par classement, ouvert une seule fois", function()
		local open, opened = fakeOpener()
		local service = Service.New({ isStudio = false, openStore = open })
		eq(service.mode, "live"); eq(#opened, 0, "rien avant le premier besoin")
		for _ = 1, 2 do
			for _, board in Config.Leaderboards do
				eq(service:Store(board.id).name, board.store)
			end
		end
		eq(#opened, 3, "ouvertures")
		eq(service:Store("gold"), nil); eq(service:Store(nil), nil); eq(#opened, 3, "catégorie inconnue")
	end)

	test("14 en ligne, service en panne : nil, puis nouvel essai possible", function()
		local down = true
		local service = Service.New({ isStudio = false, openStore = function(name)
			if down then
				error("panne simulée")
			end
			return { name = name }
		end })
		eq(service:Store("level"), nil); eq(service.mode, "live", "jamais de retour à l'aperçu")
		down = false
		eq(service:Store("level").name, "DragonHaven_PlayerLevel_v1")
	end)

	test("15 Studio : mode en ligne sans faux magasin, le vrai est refusé", function()
		local service = Service.New({ isStudio = false })
		eq(service.mode, "live")
		for _, board in Config.Leaderboards do
			eq(service:Store(board.id), nil, board.id)
		end
	end)

	test("16 scores lus dans les données du joueur", function()
		local d = Data.Sanitize(nil)
		local s = Scores.FromData(d)
		eq(s.level, 0); eq(s.collection, 1001, "Emberwing de départ"); eq(s.victories, nil, "aucune victoire")
		d.xp = 41693 -- niveau 20
		d.stats.battlesWon = 7
		d.book.Aquafin, d.book.Vaporis = { at = 1, via = "shop", count = 1 }, { at = 1, via = "breeding", count = 3 }
		s = Scores.FromData(d)
		eq(s.level, 41693); eq(Scores.Decode("level", s.level).level, 20)
		eq(s.collection, 3020); eq(s.victories, 7020)
	end)

	test("17 éclore deux fois la même espèce ne compte qu'une fois", function()
		local dragons = require(env.DragonService).Actions
		local me = { UserId = 1, Name = "Me" }
		local prof = { data = Data.Sanitize(nil) }
		local d = prof.data
		for i, species in { "Emberwing", "Emberwing", "Magmor" } do
			d.eggs = { { id = i, species = species, readyAt = 0, source = "shop" } }
			d.buildings["1"].level = 3
			eq((dragons.placeEgg(me, prof, 10, i, "1")), true, "éclosion " .. i)
			eq(Scores.Decode("collection", Scores.FromData(d).collection).count, i < 3 and 1 or 2, "espèces après " .. i)
		end
		eq(d.book.Emberwing.count, 3, "le doublon reste compté dans le livre")
	end)

	test("18 espèces inconnues ou entrées abîmées non comptées", function()
		local d = Data.Sanitize(nil)
		d.book.Dragonzilla = { at = 0, via = "shop", count = 1 }
		d.book.Aquafin = true
		d.book[1] = { at = 0 }
		eq(Scores.FromData(d).collection, 1001)
	end)

	test("19 données invalides : rien à classer, jamais d'erreur ni de valeur négative", function()
		for _, bad in { "x", 5, true } do
			eq(next(Scores.FromData(bad)), nil, tostring(bad))
		end
		eq(next(Scores.FromData(nil)), nil); eq(next(Scores.FromData({})), nil)
		for _, xp in { -1, 0 / 0, math.huge, -math.huge, "12" } do
			eq(next(Scores.FromData({ xp = xp, book = { Emberwing = {} }, stats = { battlesWon = 5 } })), nil, "xp " .. tostring(xp))
		end
		for _, wins in { -3, 1.5, 0 / 0, math.huge, "4", {} } do
			local s = Scores.FromData({ xp = 60, book = { Emberwing = {} }, stats = { battlesWon = wins } })
			eq(s.victories, nil, "victoires " .. tostring(wins)); eq(s.collection, 1002, "les autres restent lus")
		end
		local s = Scores.FromData({ xp = 60, book = "x", stats = 3 })
		eq(s.level, 60); eq(s.collection, nil); eq(s.victories, nil)
	end)

	test("20 mêmes chiffres que la fiche du joueur", function()
		local d = Data.Sanitize(nil)
		d.xp, d.stats.battlesWon = 2500, 12
		d.book.Aquafin = { at = 1, via = "shop", count = 2 }
		local sheet, s = require(env.ProfileService).Summary(d), Scores.FromData(d)
		eq(Scores.Decode("level", s.level).level, sheet.level)
		eq(Scores.Decode("collection", s.collection).count, sheet.species)
		eq(Scores.Decode("victories", s.victories).count, sheet.battlesWon)
	end)

	test("21 sauvegarde complète d'avant les classements : relue à l'identique, le classement n'y ajoute rien", function()
		local HttpService = game:GetService("HttpService")
		local d = Config.NewData()
		d.gold, d.xp, d.gems, d.nextId, d.nextBuildingId, d.nextEggId, d.maxBuildings = 1234.5, 2500, 40, 4, 5, 9, 4
		d.inventory = { EmberBerries = 12, SunApples = 3 }
		d.buildings["1"].level, d.buildings["1"].stored, d.buildings["1"].since = 2, 33.25, 1000
		d.buildings["2"].jobs = { ["1"] = { food = "EmberBerries", qty = 50, startedAt = 1000, readyAt = 1060 } }
		d.buildings["3"] = { kind = "habitat", element = "Water", x = 0, z = 3, rot = 1, level = 1, stored = 0, since = 1000 }
		d.dragons["1"].level, d.dragons["1"].growth, d.dragons["1"].nickname = 5, 12, "Rex"
		d.dragons["3"] = { species = "Aquafin", level = 4, habitat = "3", source = "shop", born = 900 }
		d.eggs = { { id = 8, species = "Vaporis", readyAt = 2000, source = "breeding" } }
		d.breeding = { species = "Vaporis", startedAt = 1000, readyAt = 1090, a = "Emberwing", b = "Aquafin", idA = "1", idB = "3", levelA = 5, levelB = 4 }
		d.breedHistory = { { a = "Emberwing", b = "Aquafin", result = "Vaporis", at = 950, new = true } }
		d.team, d.favorite, d.expansions = { "3", "1" }, "3", { prairie = true }
		d.campaign = { [Config.Campaign[1].id] = 800 }
		d.book.Aquafin, d.book.Vaporis = { at = 900, via = "shop", count = 2 }, { at = 950, via = "breeding", count = 1 }
		for i, name in Config.StatNames do
			d.stats[name] = i
		end
		d.quests = { day = 11, list = { { id = Config.QuestPool[1].id, base = 2, target = 5, claimed = true } }, bonus = false }
		d.achievements = { [Config.Achievements[1].id] = 1 }
		d.slots = { eggs = 1, team = 1 }
		d.maxUpgrades = nil -- record ajouté depuis : seul champ nouveau, il part des améliorations déjà faites

		local before = HttpService:JSONDecode(HttpService:JSONEncode(d))
		before.maxUpgrades = 1
		local function same(a, b, path)
			if type(a) == "table" and type(b) == "table" then
				for k in a do
					same(a[k], b[k], path .. "." .. tostring(k))
				end
				for k in b do
					eq(a[k] ~= nil, true, path .. "." .. tostring(k) .. " présent avant")
				end
			else
				eq(b, a, path)
			end
		end
		local loaded = Data.Sanitize(HttpService:JSONDecode(HttpService:JSONEncode(d)))
		same(before, loaded, "sauvegarde")
		local live = Service.New({ isStudio = false, openStore = function()
			error("panne") -- aucun magasin : ici, seules les données du joueur comptent
		end })
		eq(live:Capture(loaded).victories ~= nil, true)
		same(before, loaded, "après Capture")
	end)

	env:Destroy()
	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
