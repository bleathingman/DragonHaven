-- Dragon Haven : tests du répartiteur d'actions (cadence, achats, envois au client) et des boucles.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.DispatcherTests)()
return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Dispatcher = require(kit.env.Dispatcher)
	local Data = require(kit.env.DataService)

	local clock = 100
	local calls = {}
	local function reply(name, ...)
		local result = table.pack(...)
		return function(_, _, t, ...)
			table.insert(calls, { name = name, t = t, args = table.pack(...) })
			return table.unpack(result, 1, result.n)
		end
	end
	local fake = {
		Actions = {
			yes = reply("yes", true, "done", { n = 1 }),
			no = reply("no", false, "nope"),
			noDirty = reply("noDirty", false, "nope", { dirty = true }),
			quiet = reply("quiet", true),
			quietDirty = reply("quietDirty", true, nil, { dirty = true, gold = 3 }),
			boom = function()
				error("boum")
			end,
			buyEgg = reply("buyEgg", true),
			expand = reply("expand", false, "nope"),
			move = reply("move", true),
		},
		Quiet = { quiet = true, quietDirty = true },
	}

	-- un répartiteur avec un joueur prêt ; renvoie aussi la liste des envois
	local function new(services)
		calls = {}
		local player = { UserId = 1, Name = "Test" }
		local prof = { ready = true, canSave = true, data = Data.Sanitize(nil) }
		local sent, accepted = {}, { n = 0 }
		local d = Dispatcher.New({
			services = services or { fake },
			profiles = { [player] = prof },
			send = function(_, view)
				table.insert(sent, view)
			end,
			accepted = function()
				accepted.n += 1
			end,
			now = function()
				return 5000
			end,
			clock = function()
				return clock
			end,
		})
		local function call(...)
			clock += 1
			return d:Handle(player, ...)
		end
		return call, sent, prof, d, player, accepted
	end

	test("01 deux actions de même nom : refusé au démarrage", function()
		eq((pcall(new, { fake, { Actions = { yes = fake.Actions.yes } } })), false)
	end)

	test("02 action inconnue, mauvais nom ou joueur pas prêt : rien n'est appelé", function()
		local call, sent, prof, d = new()
		for _, name in { "nope", 5, {}, "" } do
			eq(call(name).ok, false, tostring(name))
		end
		eq(call(nil).ok, false); eq(d:Handle({ UserId = 2 }, "yes").ok, false, "joueur inconnu")
		prof.ready = false
		eq(call("yes").ok, false); eq(call("sync").ok, false); eq(call("sync").data, nil)
		d:Push({ UserId = 2 })
		prof.ready, prof.released = true, true
		eq(call("yes").ok, false, "sauvegarde finale déjà partie")
		eq(#calls, 0); eq(#sent, 0)
	end)

	test("03 cadence : 0,1 s entre deux demandes, sync compris", function()
		local call, _, _, d, player = new()
		eq(call("yes").ok, true)
		clock += 0.05
		eq(d:Handle(player, "yes").ok, false); eq(d:Handle(player, "sync").data, nil)
		clock += 0.06
		eq(d:Handle(player, "sync").ok, true); eq(#calls, 1)
	end)

	test("04 achats trop rapprochés : un seul ; un refus n'impose pas d'attente", function()
		local call, _, _, d, player = new()
		eq(call("buyEgg").ok, true)
		clock += 0.2
		eq(d:Handle(player, "buyEgg").ok, false); eq(#calls, 1, "pas appelé")
		clock += 0.15
		eq(d:Handle(player, "yes").ok, true, "les autres actions passent")
		clock += 0.15
		eq(d:Handle(player, "buyEgg").ok, true)
		call, _, _, d, player = new()
		call("expand")
		clock += 0.2
		d:Handle(player, "expand")
		eq(#calls, 2, "achat refusé : on peut recommencer")
		-- déplacement : espacé aussi, mais il ne bloque pas un achat, ni l'inverse
		call, _, _, d, player = new()
		eq(call("move").ok, true)
		clock += 0.2
		eq(d:Handle(player, "move").ok, false); eq(#calls, 1, "pas appelé")
		clock += 0.11
		eq(d:Handle(player, "buyEgg").ok, true, "un achat passe")
		clock += 0.11
		eq(d:Handle(player, "move").ok, true)
	end)

	test("05 acceptée : arguments et heure transmis, état envoyé, réponse complète", function()
		local call, sent, _, _, _, accepted = new()
		local res = call("yes", "a", nil, 3)
		eq(res.ok, true); eq(res.message, "done"); eq(res.data.n, 1)
		eq(calls[1].t, 5000); eq(calls[1].args.n, 3); eq(calls[1].args[3], 3)
		eq(#sent, 1); eq(accepted.n, 1)
	end)

	test("06 refus sans envoi, refus avec envoi (dirty retiré)", function()
		local call, sent = new()
		local res = call("no")
		eq(res.ok, false); eq(res.message, "nope"); eq(#sent, 0)
		res = call("noDirty")
		eq(res.ok, false); eq(res.data, nil); eq(#sent, 1)
	end)

	test("07 action discrète : envoi seulement si son payload le demande", function()
		local call, sent = new()
		eq(call("quiet").ok, true); eq(#sent, 0)
		local res = call("quietDirty")
		eq(res.data.gold, 3); eq(res.data.dirty, nil); eq(#sent, 1)
	end)

	test("08 erreur dans une action : message neutre et resynchronisation", function()
		local call, sent = new()
		local res = call("boom")
		eq(res.ok, false); eq(res.message, "Oops, something went wrong."); eq(#sent, 1)
		eq(call("yes").ok, true, "le répartiteur continue")
	end)

	test("09 l'espèce du croisement en cours n'est jamais envoyée", function()
		local call, sent, prof = new({ require(kit.env.DragonService) })
		local data = prof.data
		data.dragons = { ["1"] = { species = "Emberwing", level = 3 }, ["2"] = { species = "Aquafin", level = 3 } }
		data.inventory = { EmberBerries = 1000 }
		local res = call("breed", "1", "2")
		eq(res.ok, true); eq(res.data, nil)
		eq(sent[1].breeding.species, nil); eq(sent[1].breeding.a, "Emberwing")
		eq(call("sync").data.breeding.species, nil)
		assert(data.breeding.species, "gardée dans les données")
	end)

	test("10 saveOk : dans la vue seulement, faux sans enregistrement", function()
		local call, sent, prof, d, player = new()
		eq(call("sync").data.saveOk, true)
		prof.saveFailed = true
		d:Push(player)
		eq(sent[1].saveOk, false)
		prof.saveFailed, prof.canSave = false, false
		eq(call("sync").data.saveOk, false)
		eq(prof.data.saveOk, nil)
	end)

	test("11 boucles : une erreur pour un joueur n'arrête pas les autres", function()
		local seen = {}
		Dispatcher.Each("Test (erreur voulue)", { "a", "b", "c" }, function(_, v)
			if v == "b" then
				error("boum")
			end
			seen[v] = true
		end)
		eq(seen.a and seen.c, true)
	end)

	test("12 tous les services réels ensemble, et chaque achat limité existe", function()
		local services = {}
		for _, name in { "BuildingService", "FarmService", "DragonService", "BattleService", "QuestService", "GemService",
			"VisitService", "ProfileService", "LeaderboardService" } do
			table.insert(services, require(kit.env[name]))
		end
		local names = {}
		for _, service in services do
			for action in service.Actions do
				names[action] = true
			end
		end
		new(services)
		for _, action in { "buyEgg", "buyGemEgg", "buyPack", "buySlot", "expand" } do
			eq(names[action], true, action)
		end
	end)

	test("13 minuit : une réclamation refusée renvoie les nouvelles quêtes", function()
		for _, action in { "claimQuest", "claimDailyBonus" } do
			local call, sent, prof = new({ require(kit.env.QuestService) })
			prof.data.quests = { day = -1, bonus = false, list = { { id = "feed", base = 0, target = 1, claimed = false } } }
			local res = call(action, 1) -- now() = 5000 s : jour 0
			eq(res.ok, false, action); eq(res.data, nil)
			eq(#sent, 1, "envoi"); eq(sent[1].quests.day, 0); eq(#sent[1].quests.list, 3)
			res = call(action, 1) -- même jour : refus ordinaire
			eq(res.ok, false); eq(#sent, 1, "pas de second envoi")
		end
	end)

	return kit.done()
end
