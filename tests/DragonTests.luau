-- Dragon Haven : tests des œufs (achat, vente, placement), du relâcher et des surnoms (filtre injecté).
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.DragonTests)()
return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Config = require(game:GetService("ReplicatedStorage").DragonHaven.Config)
	local Data = require(kit.env.DataService)
	local Plots = require(kit.env.PlotService)
	local Service = require(kit.env.DragonService)
	local act = Service.Actions

	local player = { UserId = 1, Name = "Test" }
	local T = 1000000

	-- filtre et horloge factices : le vrai TextService n'est jamais appelé
	local clock, filter, steps = 0, nil, 0
	Service.FilterDeps = {
		clock = function()
			return clock
		end,
		wait = function(s)
			clock += s
			steps += 1
			assert(steps < 1000, "attente sans fin") -- une régression figerait Studio
		end,
		spawn = task.spawn,
		filter = function(text, userId)
			return filter(text, userId)
		end,
	}
	local function clean(text)
		return "~" .. text
	end

	local function new(gold)
		filter, steps = clean, 0
		local prof = { data = Data.Sanitize(nil) }
		prof.data.gold = gold or prof.data.gold
		return prof, prof.data
	end

	test("01 achat d'œuf : prix retiré ; refus sans rien changer", function()
		local prof, d = new(99)
		for _, bad in { "Nope", "Vaporis", 1, {} } do
			eq((act.buyEgg(player, prof, T, bad)), false, tostring(bad))
		end
		eq((act.buyEgg(player, prof, T, "Emberwing")), false, "pas assez d'or")
		d.gold = 10000
		eq((act.buyEgg(player, prof, T, "Voltwing")), false, "niveau")
		eq(d.gold, 10000); eq(#d.eggs, 0)
		eq((act.buyEgg(player, prof, T, "Emberwing")), true)
		eq(d.gold, 9900); eq(d.eggs[1].species, "Emberwing"); eq(d.eggs[1].readyAt, T + 15); eq(d.stats.eggsBought, 1)
		eq((act.buyEgg(player, prof, T, "Emberwing")), false, "couveuse pleine"); eq(d.gold, 9900)
	end)

	test("02 vente d'œuf : moitié du prix, une seule fois", function()
		local prof, d = new(300)
		act.buyEgg(player, prof, T, "Aquafin")
		local id = d.eggs[1].id
		for _, bad in { "1", id + 1, {} } do
			eq((act.sellEgg(player, prof, T, bad)), false)
		end
		eq((act.sellEgg(player, prof, T, id)), true); eq(d.gold, 100 + Config.EggSellValue("Aquafin")); eq(#d.eggs, 0)
		eq((act.sellEgg(player, prof, T, id)), false); eq(d.gold, 200)
	end)

	test("03 placement : œuf prêt, bon élément, place libre ; l'or est figé avant", function()
		local prof, d = new(300)
		d.buildings["1"].since = T
		act.buyEgg(player, prof, T, "Emberwing")
		local id = d.eggs[1].id
		eq((act.placeEgg(player, prof, T, id, "1")), false, "pas prêt")
		eq((act.placeEgg(player, prof, T + 60, id, "2")), false, "pas un habitat")
		eq((act.placeEgg(player, prof, T + 60, id, "9")), false, "inconnu")
		d.buildings["1"].element = "Water"
		eq((act.placeEgg(player, prof, T + 60, id, "1")), false, "élément")
		d.buildings["1"].element = "Fire"
		for i = 2, 3 do
			d.dragons["1" .. i] = { species = "Emberwing", level = 1, habitat = "1" }
		end
		eq((act.placeEgg(player, prof, T + 60, id, "1")), false, "plein")
		d.dragons["12"], d.dragons["13"] = nil, nil
		local before = Config.HabitatGold(d, "1", T + 60)
		eq((act.placeEgg(player, prof, T + 60, id, "1")), true)
		eq(d.dragons["2"].habitat, "1"); eq(#d.eggs, 0); eq(d.book.Emberwing.count, 2); eq(d.stats.hatched, 1)
		eq(d.buildings["1"].stored, before, "or figé"); eq(d.buildings["1"].since, T + 60)
		eq((act.placeEgg(player, prof, T + 60, id, "1")), false, "déjà éclos")
	end)

	test("04 le dernier dragon ne peut pas être relâché", function()
		local prof, d = new(0)
		local ok, message = act.sellDragon(player, prof, T, "1")
		eq(ok, false); eq(message, "You can't release your last dragon."); eq(d.gold, 0); assert(d.dragons["1"])
		d.dragons["2"] = { species = "Aquafin", level = 1 }
		eq((act.sellDragon(player, prof, T, "9")), false)
		eq((act.sellDragon(player, prof, T, "2")), true); eq(d.gold, Config.SellValue({ species = "Aquafin", level = 1 }))
		eq((act.sellDragon(player, prof, T, "2")), false, "déjà relâché")
		eq((act.sellDragon(player, prof, T, "1")), false, "de nouveau le dernier")
	end)

	test("05 un parent ne peut pas être relâché avant la récolte du croisement", function()
		local prof, d = new(0)
		d.dragons["1"].level = 3
		d.dragons["2"] = { species = "Aquafin", level = 3 }
		d.dragons["3"] = { species = "Aquafin", level = 1 }
		d.inventory = { EmberBerries = 1000 }
		eq((act.breed(player, prof, T, "1", "2")), true)
		for _, id in { "1", "2" } do
			local ok, message = act.sellDragon(player, prof, T, id)
			eq(ok, false); eq(message, "This dragon is breeding. You can release it after collecting the egg.")
		end
		eq((act.sellDragon(player, prof, T + 9999, "1")), false, "prêt mais pas récolté")
		eq((act.sellDragon(player, prof, T, "3")), true, "un autre dragon")
		eq((act.collectBreed(player, prof, T + 9999)), true)
		eq((act.sellDragon(player, prof, T + 9999, "1")), true)
	end)

	test("06 surnom : filtré, un par minute, texte vide, longueurs", function()
		local prof, d = new()
		local g = d.dragons["1"]
		eq((act.renameDragon(player, prof, T, "1", "  Pip\n ")), true); eq(g.nickname, "~Pip")
		eq((act.renameDragon(player, prof, T, "1", "Bob")), false, "trop tôt"); eq(g.nickname, "~Pip")
		prof.lastRename = nil
		for _, bad in { string.rep("a", Config.NicknameMaxLength + 1), string.rep("a", 201), "\xff", 5 } do
			eq((act.renameDragon(player, prof, T, "1", bad)), false)
		end
		eq((act.renameDragon(player, prof, T, "9", "Bob")), false)
		eq(g.nickname, "~Pip")
		eq((act.renameDragon(player, prof, T, "1", "")), true); eq(g.nickname, nil)
	end)

	test("07 filtre en panne : rien n'est affiché et l'attente n'est pas comptée", function()
		local prof, d = new()
		for _, broken in { function()
			error("panne")
		end, function()
			return nil
		end } do
			filter = broken
			local ok, message = act.renameDragon(player, prof, T, "1", "Bob")
			eq(ok, false); eq(message, "Names can't be checked right now. Try again later.")
			eq(d.dragons["1"].nickname, nil); eq(prof.lastRename, nil)
		end
	end)

	test("08 filtre sans réponse : abandon après 10 s, au renommage et à l'arrivée", function()
		local prof, d = new()
		-- répond bien trop tard pour l'horloge factice ; sans limite, le test échoue au lieu de rester bloqué
		filter = function(text)
			task.wait(1)
			return text
		end
		local start = clock
		eq((act.renameDragon(player, prof, T, "1", "Bob")), false)
		assert(clock - start >= 10 and clock - start < 11, "attente : " .. (clock - start))
		eq(prof.lastRename, nil)
		local g = d.dragons["1"]
		g.nickname = "Old"
		start = clock
		Service.RefilterNicknames(player, d)
		assert(clock - start >= 10 and clock - start < 11)
		eq(g.nickname, "Old", "gardé"); eq(Plots.HiddenNicknames[g], true, "caché")
		filter = clean
		Service.RefilterNicknames(player, d)
		eq(g.nickname, "~Old"); eq(Plots.HiddenNicknames[g], nil)
	end)

	test("09 relâcher fige d'abord l'or produit avec le dragon", function()
		local prof, d = new()
		d.buildings["1"].since = T
		d.dragons["2"] = { species = "Emberwing", level = 5, habitat = "1" }
		local produced = Config.HabitatGold(d, "1", T + 60)
		eq((act.sellDragon(player, prof, T + 60, "2")), true)
		eq(d.buildings["1"].stored, produced); eq(d.buildings["1"].since, T + 60)
	end)

	return kit.done()
end
