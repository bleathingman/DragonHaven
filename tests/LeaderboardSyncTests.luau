-- Dragon Haven : tests de l'écriture des classements.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.LeaderboardSyncTests)()
-- Vrais modules clonés, faux magasins, horloge simulée. Aucun DataStore touché.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

return function()
	local env = Instance.new("Folder")
	env.Name = "DH_TestEnv"
	for _, name in { "LeaderboardScores", "LeaderboardSync", "LeaderboardReads", "LeaderboardNames", "LeaderboardTimeout", "LeaderboardPreview", "LeaderboardService" } do
		ServerScriptService.DragonHaven[name]:Clone().Parent = env
	end
	env.Parent = ServerStorage

	local Config = require(ReplicatedStorage.DragonHaven.Config)
	local Service = require(env.LeaderboardService)
	local newStore = require(script.Parent.StubOrderedStore)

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

	-- Serveur simulé : le fil d'écriture ne tourne que pendant run(), et les attentes avancent l'horloge.
	-- Les fils qu'il lance lui-même (appels avec limite de durée) partent tout de suite, comme task.spawn ;
	-- s.spawned ne les compte pas.
	local function newServer(stores, isStudio)
		local s = { clock = 0, budget = true, spawned = 0, opened = 0 }
		s.stores = stores or { level = newStore(), collection = newStore(), victories = newStore() }
		local byName = {}
		for id, board in Config.LeaderboardById do
			byName[board.store] = s.stores[id]
		end
		local threads = {} -- { co, wake }
		local ours = {} -- coroutine -> true
		local function resume(co)
			local ok, delay = coroutine.resume(co)
			if not ok then
				error(delay)
			end
			if coroutine.status(co) ~= "dead" then
				table.insert(threads, { co = co, wake = s.clock + math.max(delay or 0, 0.001) })
			end
		end
		s.service = Service.New({
			isStudio = isStudio == true,
			openStore = function(name)
				s.opened += 1
				return byName[name]
			end,
			hasBudget = function()
				return s.budget
			end,
			clock = function()
				return s.clock
			end,
			wait = function(seconds)
				coroutine.yield(seconds)
			end,
			spawn = function(fn)
				local co = coroutine.create(fn)
				local nested = ours[coroutine.running()]
				ours[co] = true
				if nested then
					resume(co)
				else
					s.spawned += 1
					table.insert(threads, { co = co, wake = s.clock })
				end
			end,
		})
		-- Fait tourner les fils jusqu'à la fin, ou jusqu'à l'heure donnée
		function s.run(untilClock)
			local stop = untilClock or 1e5
			while true do
				local first
				for i, thread in threads do
					if thread.wake < stop and (not first or thread.wake < threads[first].wake) then
						first = i
					end
				end
				if not first then
					break
				end
				local thread = table.remove(threads, first)
				s.clock = math.max(s.clock, thread.wake)
				resume(thread.co)
			end
			s.clock = math.max(s.clock, untilClock or 0)
		end
		return s
	end
	local function data(xp, wins)
		local d = Config.NewData()
		d.xp, d.stats.battlesWon = xp or 0, wins
		return d
	end
	-- Ce que fait Main.save
	local function save(s, userId, d, saved)
		local values = s.service:Capture(d)
		s.service:AfterSave(userId, values, saved)
	end
	local function calls(s)
		return #s.stores.level.calls + #s.stores.collection.calls + #s.stores.victories.calls
	end

	test("01 sauvegarde réussie : les trois scores écrits, bonne clé, bonne valeur", function()
		local s = newServer()
		save(s, 42, data(120, 3), true)
		eq(calls(s), 0, "rien d'écrit pendant la sauvegarde"); eq(s.service:Pending(), 3)
		s.run()
		eq(s.stores.level.values.User_42, 120); eq(s.stores.collection.values.User_42, 1003); eq(s.stores.victories.values.User_42, 3003)
		eq(s.service:Pending(), 0); eq(calls(s), 3)
	end)

	test("02 sauvegarde ratée ou verrou perdu : rien n'est soumis", function()
		local s = newServer()
		for _, saved in { false, "ok", 1 } do -- DataService.Save : false si échec comme si verrou perdu
			save(s, 42, data(120, 3), saved)
		end
		save(s, 42, data(120, 3), nil)
		eq(s.service:Pending(), 0); eq(s.spawned, 0)
	end)

	test("03 arrivée : soumis si la sauvegarde est chargée, jamais sinon", function()
		local s = newServer()
		s.service:AfterLoad(42, data(120, 3), false)
		eq(s.service:Pending(), 0, "canSave = false")
		s.service:AfterLoad(42, data(120, 3), true)
		eq(s.service:Pending(), 3)
	end)

	test("04 Studio (sauvegarde de test comprise) : rien, même avec un magasin", function()
		local s = newServer(nil, true)
		s.service:AfterLoad(42, data(120, 3), true)
		save(s, 42, data(120, 3), true)
		s.service:Release(42)
		s.service:Close()
		s.run()
		eq(s.service:Pending(), 0); eq(calls(s), 0); eq(s.opened, 0); eq(s.spawned, 0)
	end)

	test("05 aucune victoire : pas écrit au classement des victoires", function()
		local s = newServer()
		save(s, 42, data(0, nil), true)
		s.run()
		eq(s.stores.level.values.User_42, 0, "0 XP est classé"); eq(#s.stores.victories.calls, 0)
	end)

	test("06 joueurs de test et données abîmées : rien", function()
		local s = newServer()
		save(s, -1, data(120, 3), true)
		save(s, 0, data(120, 3), true)
		save(s, 42, nil, true)
		save(s, 42, "x", true)
		s.service:AfterSave(42, { level = 0 / 0, collection = -5, victories = "9", gold = 12 }, true)
		eq(s.service:Pending(), 0)
	end)

	test("07 fusion : une valeur plus récente remplace celle qui attend, une seule écriture", function()
		local s = newServer()
		for xp = 100, 140, 10 do
			save(s, 42, data(xp, 3), true)
		end
		eq(s.service:Pending(), 3); eq(s.spawned, 1, "un seul fil")
		s.run()
		eq(s.stores.level.values.User_42, 140); eq(#s.stores.level.calls, 1)
	end)

	test("08 rien de nouveau : aucune requête ; seul ce qui a monté est réécrit", function()
		local s = newServer()
		save(s, 42, data(120, 3), true)
		s.run()
		save(s, 42, data(120, 3), true)
		eq(s.service:Pending(), 0)
		save(s, 42, data(120, 4), true)
		s.run()
		eq(calls(s), 4); eq(s.stores.victories.values.User_42, 4003)
	end)

	test("09 rythme : une écriture par seconde au plus, puis le fil s'arrête", function()
		local s = newServer()
		for userId = 1, 6 do
			save(s, userId, data(120, 3), true)
		end
		eq(s.service:Pending(), 18)
		s.run(9.5)
		eq(calls(s) <= 10, true, calls(s) .. " en 9,5 s"); eq(calls(s) >= 9, true)
		s.run()
		eq(calls(s), 18); eq(s.service:Pending(), 0)
		save(s, 1, data(500, 3), true)
		eq(s.spawned, 2, "le fil repart au besoin")
	end)

	test("10 budget épuisé : on attend sans appeler, puis on reprend", function()
		local s = newServer()
		s.budget = false
		save(s, 42, data(120, 3), true)
		s.run(30)
		eq(calls(s), 0); eq(s.service:Pending(), 3, "rien de perdu")
		s.budget = true
		s.run()
		eq(calls(s), 3)
	end)

	test("11 serveur en retard : un score ne baisse jamais", function()
		local s = newServer()
		s.stores.level.values.User_42 = 900
		save(s, 42, data(120, 3), true)
		s.run()
		eq(s.stores.level.values.User_42, 900)
		save(s, 42, data(700, 3), true)
		eq(s.service:Pending(), 2, "espèces et victoires (niveau) ; pas l'XP, plus haute dans le magasin")
		s.run()
		eq(s.stores.level.values.User_42, 900); eq(#s.stores.level.calls, 1)
	end)

	test("12 deux serveurs en même temps : la plus grande valeur reste", function()
		for other, expected in { [500] = 500, [60] = 120 } do
			local s = newServer()
			s.stores.level.during = function(store)
				store.values.User_42 = other
			end
			save(s, 42, data(120, 3), true)
			s.run()
			eq(s.stores.level.values.User_42, expected, "autre serveur à " .. other)
		end
	end)

	test("13 valeur qui monte pendant l'écriture : écrite ensuite", function()
		local s = newServer()
		s.stores.level.during = function()
			save(s, 42, data(300, 3), true)
		end
		save(s, 42, data(120, 3), true)
		s.run()
		eq(s.stores.level.values.User_42, 300); eq(#s.stores.level.calls, 2); eq(s.service:Pending(), 0)
	end)

	test("14 échec : retour en file, les autres joueurs passent", function()
		local s = newServer()
		s.stores.level.failures = { { before = "304: UpdateAsync request dropped" } }
		save(s, 1, data(120, 3), true)
		save(s, 2, data(120, 3), true)
		s.run(1.5)
		eq(s.stores.level.values.User_1, nil); eq(calls(s), 2, "le suivant n'attend pas")
		s.run()
		eq(s.stores.level.values.User_1, 120); eq(s.stores.level.values.User_2, 120); eq(calls(s), 7)
	end)

	test("15 attentes de 2, 4, 8, 16 s, puis abandon au 5e essai ; la sauvegarde suivante reprend", function()
		local s = newServer({ level = newStore(), collection = newStore({ User_42 = 9e9 }), victories = newStore() })
		for i = 1, 5 do
			s.stores.level.failures[i] = { before = "DatastoreThrottled" }
		end
		local times = {}
		local update = s.stores.level.UpdateAsync
		s.stores.level.UpdateAsync = function(...)
			table.insert(times, s.clock)
			return update(...)
		end
		save(s, 42, data(120, nil), true)
		s.run()
		eq(#times, 5)
		for i, wait in { 2, 4, 8, 16 } do
			local gap = times[i + 1] - times[i]
			eq(gap >= wait and gap < wait + 1.1, true, "attente " .. i .. " : " .. gap)
		end
		eq(s.service:Pending(), 0, "abandonné")
		save(s, 42, data(120, nil), true)
		s.run()
		eq(s.stores.level.values.User_42, 120)
	end)

	test("16 nouvelle valeur pendant l'attente : elle remplace, sans raccourcir l'attente", function()
		local s = newServer()
		s.stores.level.failures = { { before = "KeyThrottled" } }
		save(s, 42, data(120, nil), true)
		s.run(1)
		save(s, 42, data(200, nil), true)
		s.run(1.9)
		eq(#s.stores.level.calls, 1, "attente gardée")
		s.run()
		eq(s.stores.level.values.User_42, 200); eq(#s.stores.level.calls, 2)
	end)

	test("17 réponse perdue après une écriture réussie : nouvel essai sans dégât", function()
		local s = newServer()
		s.stores.level.failures = { { after = "502: réponse perdue" } }
		save(s, 42, data(120, 3), true)
		s.run(1.5)
		eq(s.stores.level.values.User_42, 120, "écrit malgré l'erreur")
		s.stores.level.values.User_42 = 150 -- un autre serveur fait mieux entre-temps
		s.run()
		eq(s.stores.level.values.User_42, 150); eq(s.service:Pending(), 0)
	end)

	test("18 magasin impossible à ouvrir : même traitement qu'un échec", function()
		local s = newServer()
		s.service._openStore = function()
			error("panne simulée")
		end
		save(s, 42, data(120, 3), true)
		s.run()
		eq(s.service:Pending(), 0); eq(calls(s), 0)
	end)

	test("19 départ avec des écritures en attente : elles partent, puis le joueur est oublié", function()
		local s = newServer()
		save(s, 42, data(120, 3), true)
		s.service:Release(42)
		eq(s.service:Pending(), 3)
		s.run()
		eq(s.stores.victories.values.User_42, 3003); eq(next(s.service._sync._written), nil, "mémoire vidée"); eq(next(s.service._sync._left), nil)
		-- parti puis revenu avant la fin des écritures
		save(s, 7, data(120, 3), true)
		s.service:Release(7)
		s.service:AfterLoad(7, data(120, 3), true)
		s.run()
		eq(s.service._sync._written[7] ~= nil, true, "toujours suivi")
	end)

	test("20 fermeture : 6 joueurs écrits sans pause, attentes annulées", function()
		local s = newServer()
		s.stores.level.failures = { { before = "x" }, { before = "x" }, { before = "x" } }
		for userId = 1, 6 do
			save(s, userId, data(120, 3), true)
		end
		s.run(7) -- plusieurs échecs, attentes en cours
		s.service:Close()
		local start = s.clock
		s.run()
		eq(s.service:Pending(), 0); eq(s.clock - start < 3, true, "durée " .. s.clock - start)
		for userId = 1, 6 do
			eq(s.stores.level.values["User_" .. userId], 120, "joueur " .. userId)
		end
	end)

	test("21 fermeture : soumission tardive acceptée ; panne totale abandonnée vite", function()
		local s = newServer()
		s.service:Close()
		save(s, 42, data(120, 3), true) -- sauvegarde de départ finie après le début de la fermeture
		s.run()
		eq(calls(s), 3)
		local down = newServer()
		for _, store in down.stores do
			store.UpdateAsync = function()
				error("panne")
			end
		end
		down.service:Close()
		for userId = 1, 6 do
			save(down, userId, data(120, 3), true)
		end
		down.run()
		eq(down.service:Pending(), 0); eq(down.clock < 5, true, "durée " .. down.clock)
	end)

	test("22 une erreur du classement n'atteint jamais la sauvegarde", function()
		local s = newServer()
		s.service._sync.Submit = function()
			error("défaut simulé")
		end
		save(s, 42, data(120, 3), true)
		s.service:AfterLoad(42, data(120, 3), true)
	end)

	test("23 fermeture : une longue attente après échec est annulée", function()
		local s = newServer()
		for i = 1, 4 do
			s.stores.level.failures[i] = { before = "DatastoreThrottled" }
		end
		save(s, 42, data(120, 3), true)
		s.run(18) -- 4 échecs : le prochain essai attend 16 s
		eq(#s.stores.level.calls, 4); eq(s.service:Pending(), 1)
		s.service:Close()
		local start = s.clock
		s.run()
		eq(s.stores.level.values.User_42, 120); eq(s.clock - start < 1.2, true, "durée " .. s.clock - start)
	end)

	test("24 budget illisible une fois : l'écriture reprend toute seule", function()
		local s = newServer()
		local sync, broken = s.service._sync, true
		sync._deps.hasBudget = function()
			if broken then
				broken = false
				error("budget simulé en panne")
			end
			return true
		end
		save(s, 42, data(120, 3), true)
		s.run()
		eq(calls(s), 3); eq(s.service:Pending(), 0)
	end)

	test("25 erreur imprévue dans le fil : il continue, ou repart à la sauvegarde suivante", function()
		local s = newServer()
		local sync = s.service._sync
		local step, wait = sync.Step, sync._deps.wait
		sync.Step = function()
			sync.Step = step
			error("défaut simulé")
		end
		save(s, 42, data(120, 3), true)
		s.run()
		eq(calls(s), 3, "le fil a continué")
		sync._deps.wait = function()
			error("attente simulée en panne")
		end
		save(s, 42, data(500, 9), true)
		s.run()
		eq(s.service:Pending() > 0, true, "fil arrêté")
		sync._deps.wait = wait
		save(s, 42, data(500, 9), true)
		s.run()
		eq(s.service:Pending(), 0, "fil reparti"); eq(s.stores.level.values.User_42, 500)
	end)

	test("26 Release, Close, Return et Pending ne lèvent jamais d'erreur", function()
		local s = newServer()
		for _, name in { "Release", "Close", "Return", "Pending" } do
			s.service._sync[name] = function()
				error("défaut simulé")
			end
		end
		s.service:Release(42)
		s.service:Close()
		s.service:AfterLoad(42, data(120, 3), true)
		eq(s.service:Pending(), 0)
	end)

	-- Le premier appel ne répond qu'après seconds (jamais : 1e9), puis écrit quand même
	local function hangFirst(store, seconds)
		local update, first = store.UpdateAsync, true
		store.UpdateAsync = function(...)
			if first then
				first = false
				coroutine.yield(seconds)
			end
			return update(...)
		end
	end

	test("27 écriture sans réponse : échec après 60 s, les autres passent, puis nouvel essai", function()
		local s = newServer()
		hangFirst(s.stores.level, 1e9)
		save(s, 1, data(120, 3), true)
		save(s, 2, data(120, 3), true)
		s.run(59)
		eq(calls(s), 0); eq(s.service:Pending(), 6)
		s.run(80)
		eq(s.service:Pending(), 0); eq(calls(s), 6)
		eq(s.stores.level.values.User_1, 120); eq(s.stores.level.values.User_2, 120)
	end)

	test("28 écriture qui aboutit après la limite : elle n'abîme rien", function()
		local s = newServer()
		hangFirst(s.stores.level, 90)
		save(s, 1, data(120, 3), true)
		s.run(80)
		eq(s.stores.level.values.User_1, 120, "nouvel essai réussi")
		save(s, 1, data(300, 3), true)
		s.run(200) -- l'ancienne écriture (120) arrive à 90 s
		eq(#s.stores.level.calls, 3, "l'ancienne est bien arrivée"); eq(s.stores.level.values.User_1, 300)
		save(s, 1, data(400, 3), true)
		s.run(210)
		eq(s.stores.level.values.User_1, 400)
	end)

	test("29 fermeture pendant une écriture sans réponse : limite de 3 s, tout le reste part", function()
		local s = newServer()
		hangFirst(s.stores.level, 1e9)
		for userId = 1, 6 do
			save(s, userId, data(120, 3), true)
		end
		s.run(1)
		s.service:Close()
		s.run(6)
		eq(s.service:Pending(), 0); eq(calls(s), 18)
		for userId = 1, 6 do
			eq(s.stores.level.values["User_" .. userId], 120, "joueur " .. userId)
		end
	end)

	env:Destroy()
	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
