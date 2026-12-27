-- Dragon Haven : tests de l'arrivée, du départ, de la sauvegarde et de la fermeture (PlayerSessions).
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.SessionTests)()
-- Vrais PlayerSessions et DataService ; joueur, îles, classements, magasin et horloge factices.
return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Config = require(game:GetService("ReplicatedStorage").DragonHaven.Config)
	local Data = require(kit.env.DataService)
	local Sessions = require(kit.env.PlayerSessions)
	local newStore = require(script.Parent.StubDataStore)

	local USER, KEY = 7, "User_7"

	local function player()
		return { UserId = USER, Name = "Test", Parent = true, Kick = function(self, message)
			self.kicked = message
		end }
	end

	local function harness(store)
		local h = { store = if store == nil then newStore() else store, profiles = {}, pushes = {}, released = {}, notes = {}, rank = {}, spawned = {} }
		local clock, waits = 1000, 0
		local function wait(seconds)
			clock += seconds
			waits += 1
			assert(waits < 1000, "attente sans fin") -- une régression figerait Studio
			if h.onWait then
				h.onWait()
			end
		end
		local function time()
			return clock
		end
		h.waited = function()
			return waits
		end
		h.data = Data.New({ store = h.store, session = "A", isStudio = false, time = time, wait = wait })
		local boards = {}
		for _, name in { "Capture", "AfterSave", "Release", "AfterLoad", "Close", "Pending" } do
			boards[name] = function()
				table.insert(h.rank, name)
				if h.boardError then
					error("classements en panne (erreur voulue)")
				end
				return if name == "Pending" then 0 else {}
			end
		end
		local function nothing() end
		h.sessions = Sessions.New({
			data = h.data,
			profiles = h.profiles,
			plots = {
				Assign = function()
					return not h.full or nil
				end,
				Release = function(p)
					table.insert(h.released, p)
				end,
				RenderAll = nothing,
			},
			leaderboards = boards,
			progression = { MakeLeaderstats = nothing, UpdateLeaderstats = nothing },
			setupCharacter = nothing,
			refilter = function()
				if h.filtering then
					h.filtering()
				end
			end,
			refreshQuests = nothing,
			readyCount = function()
				return 0
			end,
			notify = function(_, message)
				table.insert(h.notes, message)
			end,
			push = function(p)
				local prof = h.profiles[p]
				table.insert(h.pushes, prof.canSave and not prof.saveFailed)
			end,
			now = time,
			clock = time,
			wait = wait,
			spawn = function(fn)
				local co = coroutine.create(fn)
				table.insert(h.spawned, co)
				assert(coroutine.resume(co))
			end,
		})
		function h.join(p)
			p = p or player()
			h.sessions:Join(p)
			return p, h.profiles[p]
		end
		-- comme Roblox : le joueur n'a plus de Parent quand PlayerRemoving arrive
		function h.leave(p)
			p.Parent = nil
			h.sessions:Leave(p)
		end
		function h.lock()
			local record = h.store:Get(KEY)
			return record and record.lock and record.lock.session
		end
		function h.saved()
			local record = h.store:Get(KEY)
			return record and record.data
		end
		-- suspend le prochain appel au magasin
		function h.hold()
			h.store.before = function()
				h.store.before = nil
				coroutine.yield()
			end
		end
		-- départ dont la sauvegarde reste en cours jusqu'à l'appel de la fonction renvoyée
		function h.leaveHeld(p)
			h.hold()
			local co = coroutine.create(h.leave)
			assert(coroutine.resume(co, p))
			return function()
				assert(coroutine.resume(co))
			end
		end
		-- appelle fn une fois, avant le prochain appel au magasin
		function h.during(fn)
			h.store.before = function()
				h.store.before = nil
				fn()
			end
		end
		return h
	end

	test("01 arrivée normale : profil prêt, état envoyé une fois", function()
		local h = harness()
		local p, prof = h.join()
		eq(prof.ready, true); eq(prof.canSave, true); eq(prof.data.gold, Config.StartGold); eq(h.lock(), "A")
		assert(prof.data.buildings["1"].since > 0, "habitat daté")
		eq(#h.pushes, 1); eq(h.pushes[1], true); eq(#h.notes, 0); eq(p.kicked, nil)
		prof.data.gold = 111
		h.leave(p)
		eq(h.saved().gold, 111); eq(h.lock(), nil); eq(h.profiles[p], nil); eq(h.released[1], p); eq(h.sessions.activeSaves, 0)
	end)

	test("02 départ pendant le chargement : ni verrou, ni profil", function()
		for _, moment in { "before", "after" } do
			local h = harness()
			local p = player()
			h.store[moment] = function()
				h.store[moment] = nil
				h.leave(p)
			end
			h.join(p)
			eq(h.lock(), nil, moment); eq(h.saved(), nil); eq(next(h.profiles), nil); eq(#h.pushes, 0); eq(h.released[1], p)
			eq(select(2, h.join()).ready, true, "retour")
		end
	end)

	test("03 départ pendant le filtrage des surnoms", function()
		local h = harness()
		local p = player()
		h.filtering = function()
			h.filtering = nil
			h.leave(p)
		end
		h.join(p)
		eq(h.lock(), nil); eq(next(h.profiles), nil); eq(#h.pushes, 0)
	end)

	test("04 refus newer et busy : exclusion avec message, île libérée au départ", function()
		local store = newStore()
		store:Put(KEY, { data = { version = Config.DataVersion + 1, gold = 5 } })
		local h = harness(store)
		local before = store.records[KEY]
		local p = h.join()
		eq(p.kicked, Data.Refusals.newer); eq(#h.pushes, 0)
		h.leave(p)
		eq(h.released[1], p); eq(next(h.profiles), nil); eq(store.records[KEY], before)

		h = harness()
		local first, prof = h.join()
		prof.data.gold = 222
		local resume = h.leaveHeld(first)
		local second = h.join()
		eq(second.kicked, Data.Refusals.busy)
		h.leave(second)
		eq(h.released[2], second)
		resume()
		eq(h.saved().gold, 222); eq(h.lock(), nil); eq(next(h.profiles), nil)
	end)

	test("05 serveur plein : exclusion, magasin jamais appelé", function()
		local h = harness()
		h.full = true
		local p = h.join()
		eq(p.kicked, "This server is full, please join another one!"); eq(next(h.profiles), nil); eq(h.store.calls, 0)
		h.leave(p)
		eq(h.store.calls, 0)
	end)

	test("06 verrou perdu : exclusion et plus aucune écriture", function()
		local h = harness()
		local p, prof = h.join()
		h.store:Put(KEY, { data = { gold = 3 }, lock = { session = "B", time = 1000 } })
		local before = h.store.records[KEY]
		h.sessions:Save(p, false)
		eq(p.kicked, "Your game was opened on another server."); eq(prof.canSave, false); eq(h.pushes[#h.pushes], false)
		local calls = h.store.calls
		h.sessions:Save(p, false)
		eq(h.store.calls, calls)
		h.leave(p)
		eq(h.store.records[KEY], before)
	end)

	test("07 sauvegarde auto en échec puis réussie : saveOk envoyé à chaque changement seulement", function()
		local h = harness()
		local p = h.join()
		for _, step in { { fail = true, pushes = 2 }, { fail = true, pushes = 2 }, { pushes = 3 }, { pushes = 3 } } do
			h.store.fail = step.fail and 1 or 0
			h.sessions:Save(p, false)
			eq(#h.pushes, step.pushes); eq(h.pushes[#h.pushes], step.pushes == 3)
		end
	end)

	test("08 départ puis retour rapide : les données du départ sont relues", function()
		local h = harness()
		local first, prof = h.join()
		prof.data.gold = 333
		local resume = h.leaveHeld(first)
		h.onWait = function()
			h.onWait = nil
			resume()
		end
		local _, back = h.join()
		eq(back.data.gold, 333); eq(back.canSave, true); eq(h.lock(), "A")
	end)

	test("09 retour avant que l'ancien joueur soit retiré : sa sauvegarde passe d'abord", function()
		local h = harness()
		local first, prof = h.join()
		prof.data.gold = 444
		h.onWait = function()
			h.onWait = nil
			h.leave(first)
		end
		local second, back = h.join()
		eq(back.data.gold, 444); eq(back.ready, true); eq(second.kicked, nil); eq(h.saved().gold, 444); eq(h.lock(), "A")
	end)

	test("10 départ signalé pendant un chargement, joueur pas encore retiré : verrou rendu, libération comptée", function()
		local h = harness()
		local p = player()
		local during
		h.during(function()
			h.sessions:Leave(p) -- PlayerRemoving arrive alors que Parent est encore là
			-- après le chargement vient la libération : la fermeture doit pouvoir la compter
			h.store.before = function(call)
				if call == 3 then
					during = h.sessions.activeSaves
				end
			end
		end)
		h.join(p)
		eq(h.profiles[p], nil); eq(h.lock(), nil); eq(h.saved(), nil); eq(#h.pushes, 0)
		eq(during, 1); eq(h.sessions.activeSaves, 0)
	end)

	test("11 fermeture pendant le filtrage : le joueur ne joue pas sans enregistrement", function()
		local h = harness()
		h.filtering = function()
			h.sessions:Close()
		end
		local _, prof = h.join()
		eq(prof.ready, false); eq(h.lock(), nil); eq(#h.pushes, 0)
	end)

	test("12 fermeture en jeu : la sauvegarde est attendue", function()
		local h = harness()
		local p, prof = h.join()
		prof.data.gold = 555
		h.hold()
		h.onWait = function()
			h.onWait = nil
			assert(coroutine.resume(h.spawned[1]))
		end
		h.sessions:Close()
		eq(h.saved().gold, 555); eq(h.lock(), nil); assert(h.waited() >= 1, "a attendu")
		local calls = h.store.calls
		h.leave(p)
		eq(h.store.calls, calls, "pas de seconde écriture")
	end)

	test("13 double départ : une seule écriture", function()
		local h = harness()
		local p = h.join()
		local calls = h.store.calls
		local resume = h.leaveHeld(p)
		h.leave(p)
		resume()
		eq(h.store.calls, calls + 1); eq(h.lock(), nil); eq(next(h.profiles), nil); eq(h.sessions.activeSaves, 0)
	end)

	test("14 erreur dans les classements : rien n'empêche la sauvegarde", function()
		local h = harness()
		h.boardError = true
		local p, prof = h.join()
		eq(prof.ready, true)
		prof.data.gold = 666
		h.sessions:Save(p, false)
		eq(h.saved().gold, 666)
		prof.data.gold = 667
		h.leave(p)
		eq(h.saved().gold, 667); eq(h.lock(), nil); eq(h.sessions.activeSaves, 0)
		h.join()
		h.sessions:Close()
		eq(h.lock(), nil)
	end)

	test("15 sans enregistrement : joueur prévenu ; départ sans écriture de données", function()
		local h = harness(false)
		local p, prof = h.join()
		eq(prof.ready, true); eq(prof.canSave, false); eq(h.pushes[1], false)
		assert(h.notes[1]:find("Saving is unavailable"), "message")
		h.leave(p)
		local store = newStore()
		store:Put(KEY, { data = { version = 0, gold = 5 } }) -- illisible
		h = harness(store)
		p = h.join()
		h.sessions:Save(p, false)
		h.leave(p)
		eq(h.lock(), nil); eq(h.saved().gold, 5)
	end)

	-- arrivée suspendue au point choisi par arm(suspendre) ; la fermeture la laisse reprendre en attendant
	local function closeWhileLoading(h, p, arm)
		arm(coroutine.yield)
		local co = coroutine.create(h.join)
		assert(coroutine.resume(co, p))
		h.onWait = function()
			if coroutine.status(co) == "suspended" then
				assert(coroutine.resume(co))
			end
		end
		h.sessions:Close()
		h.onWait = nil
	end

	test("16 fermeture pendant un chargement : plus de verrou quand Close rend la main", function()
		for _, moment in { "before", "after" } do -- appel pas encore parti, ou verrou écrit et réponse tardive
			local h = harness()
			local p = player()
			closeWhileLoading(h, p, function(suspend)
				h.store[moment] = function()
					h.store[moment] = nil
					suspend()
				end
			end)
			eq(h.lock(), nil, moment); eq(h.sessions.loading, 0); eq(h.sessions.activeSaves, 0)
			eq(p.kicked, Data.Refusals.closing); eq(#h.pushes, 0)
		end
	end)

	test("17 fermeture pendant l'attente d'un verrou étranger : jamais forcé ensuite", function()
		local h = harness()
		h.store:Put(KEY, { data = { gold = 3 }, lock = { session = "B", time = 1000 } })
		local before = h.store.records[KEY]
		local p = player()
		closeWhileLoading(h, p, function(suspend)
			h.onWait = function()
				h.onWait = nil
				suspend()
			end
		end)
		eq(h.store.records[KEY], before); eq(h.sessions.loading, 0); eq(p.kicked, Data.Refusals.closing)
	end)

	test("18 arrivée après le début de la fermeture : aucun verrou pris", function()
		local h = harness()
		h.sessions:Close()
		local p = h.join()
		eq(h.lock(), nil); eq(h.store.writes, 0); eq(p.kicked, Data.Refusals.closing); eq(#h.pushes, 0)
	end)

	test("19 erreur dans Load : joueur prévenu, fermeture sans attente", function()
		local h = harness()
		h.data.Load = function()
			error("erreur voulue")
		end
		local p, prof = h.join()
		eq(p.kicked, Data.Refusals.failed); eq(prof.ready, false); eq(h.sessions.loading, 0)
		h.sessions:Close()
		eq(h.waited(), 0)
	end)

	test("20 retour refusé ou parti pendant l'attente : le verrou et la progression du premier restent", function()
		for _, variant in { "busy", "gone" } do
			local h = harness()
			local first, prof = h.join()
			local second = player()
			if variant == "gone" then
				h.onWait = function()
					h.onWait = nil
					h.leave(second)
				end
			end
			h.join(second)
			eq(second.kicked, if variant == "busy" then Data.Refusals.busy else nil, variant)
			if variant == "busy" then
				h.leave(second)
			end
			eq(h.lock(), "A", variant)
			prof.data.gold = 91
			h.sessions:Save(first, false)
			eq(h.saved().gold, 91, variant)
			prof.data.gold = 92
			h.leave(first)
			eq(h.saved().gold, 92, variant); eq(h.lock(), nil)
		end
	end)

	return kit.done()
end
