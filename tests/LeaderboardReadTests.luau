-- Dragon Haven : tests de la lecture des classements (top 100, pages, rang du joueur, noms).
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.LeaderboardReadTests)()
-- Vrais modules clonés, faux magasins, horloge simulée. Aucun DataStore ni service de noms touché.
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
		table.insert(results, (ok and "OK    " or "ECHEC ") .. name .. (err and " | " .. tostring(err) or "")) -- un test peut renvoyer ses mesures
	end

	-- Serveur simulé : plusieurs fils, qui avancent selon l'horloge pendant run()
	local EPOCH = 1000000 -- date au départ : now() = EPOCH + clock
	local function newServer(isStudio)
		local s = { clock = 0, limit = 1000, opened = 0, asked = {}, threads = {} }
		s.stores = { level = newStore(), collection = newStore(), victories = newStore() }
		local byName = {}
		for id, board in Config.LeaderboardById do
			byName[board.store] = s.stores[id]
		end
		local function resume(co)
			local ok, delay = coroutine.resume(co)
			assert(ok, delay)
			if coroutine.status(co) ~= "dead" then
				table.insert(s.threads, { co = co, wake = s.clock + math.max(delay, 0.001) })
			end
		end
		function s.spawn(fn)
			resume(coroutine.create(fn))
		end
		function s.wait(seconds)
			coroutine.yield(seconds)
		end
		-- Avance de seconds
		function s.run(seconds)
			local stop = s.clock + seconds
			while true do
				local first
				for i, thread in s.threads do
					if thread.wake <= stop and (not first or thread.wake < s.threads[first].wake) then
						first = i
					end
				end
				if not first then
					break
				end
				local thread = table.remove(s.threads, first)
				s.clock = math.max(s.clock, thread.wake)
				resume(thread.co)
			end
			s.clock = stop
		end
		s.service = Service.New({
			isStudio = isStudio == true,
			openStore = function(name)
				s.opened += 1
				return byName[name]
			end,
			hasBudget = function()
				return true
			end,
			listLimit = function()
				return s.limit
			end,
			clock = function()
				return s.clock
			end,
			now = function()
				return EPOCH + s.clock
			end,
			wait = s.wait,
			spawn = s.spawn,
			scene = function() -- sans dépendre du réglage de la partie en cours
				return nil
			end,
			fetchNames = function(userIds)
				table.insert(s.asked, userIds)
				if s.names then
					return s.names(userIds)
				end
				local infos = {}
				for _, userId in userIds do
					table.insert(infos, 1, { Id = userId, DisplayName = "Name" .. userId }) -- ordre inversé
				end
				return infos
			end,
		})
		-- Demande d'un joueur ; la réponse arrive pendant run()
		function s.send(who, category, page)
			local r = { done = false }
			s.spawn(function()
				r.ok, r.message, r.reply = s.service:View(who, who.prof, category, page)
				r.done, r.at = true, s.clock
			end)
			return r
		end
		-- Demande et attend la réponse
		function s.ask(who, category, page)
			local r = s.send(who, category, page or 1)
			while not r.done do
				s.run(0.1)
			end
			assert(r.ok, r.message)
			return r.reply
		end
		return s
	end
	local function player(userId, xp, wins, canSave)
		local d = Config.NewData()
		d.xp, d.stats.battlesWon = xp or 0, wins
		return { UserId = userId, prof = { data = d, canSave = canSave ~= false } }
	end
	-- n joueurs : User_1 premier avec n × 10 XP, User_2 (n - 1) × 10…
	local function fill(store, n)
		for i = 1, n do
			store.values["User_" .. i] = (n - i + 1) * 10
		end
	end

	test("01 niveau : décroissant, niveau et XP décodés, noms et dates", function()
		local s = newServer()
		s.stores.level.values = { User_7 = 120, User_8 = 41693, User_9 = 0 }
		local r = s.ask(player(7, 120), "level")
		eq(r.mode, "live"); eq(r.state, "ready"); eq(#r.rows, 3); eq(r.pages, 1); eq(r.stale, false); eq(r.updatedAt, EPOCH)
		eq(r.rows[1].userId, 8); eq(r.rows[1].level, 20); eq(r.rows[1].rank, 1); eq(r.rows[1].name, "Name8")
		eq(r.rows[2].userId, 7); eq(r.rows[2].xp, 120); eq(r.rows[3].userId, 9); eq(r.rows[3].level, 1)
	end)

	test("02 espèces : le nombre d'espèces, puis le niveau", function()
		local s = newServer()
		s.stores.collection.values = { User_1 = 5012, User_2 = 6001, User_3 = 5013 }
		local r = s.ask(player(1), "collection")
		eq(r.rows[1].userId, 2); eq(r.rows[1].count, 6); eq(r.rows[2].userId, 3); eq(r.rows[2].level, 13); eq(r.rows[3].userId, 1)
	end)

	test("03 victoires : le nombre de victoires, puis le niveau", function()
		local s = newServer()
		s.stores.victories.values = { User_1 = 9099, User_2 = 10001, User_3 = 9100 }
		local r = s.ask(player(1, 0, 2), "victories")
		eq(r.rows[1].count, 10); eq(r.rows[2].userId, 3); eq(r.rows[3].count, 9); eq(r.rows[3].level, 99)
	end)

	test("04 égalités : rang partagé (1, 2, 2, 4), puis UserId croissant", function()
		local s = newServer()
		s.stores.victories.values = { User_5 = 9010, User_30 = 4002, User_4 = 4002, User_1 = 1001 }
		local r = s.ask(player(30, 50, 4), "victories")
		local got = {}
		for _, row in r.rows do
			table.insert(got, row.rank .. ":" .. row.userId)
		end
		eq(table.concat(got, " "), "1:5 2:4 2:30 4:1"); eq(r.me.rank, 2, "même rang que dans la liste")
	end)

	test("05 top 100 sur 250 joueurs : 5 pages pour une seule lecture", function()
		local s = newServer()
		fill(s.stores.level, 250)
		local me, seen = player(1, 2500), 0
		for page = 1, 5 do
			local r = s.ask(me, "level", page)
			eq(r.pages, 5); eq(#r.rows, 20); eq(r.page, page)
			for i, row in r.rows do
				seen += 1
				eq(row.rank, (page - 1) * 20 + i); eq(row.userId, row.rank)
			end
		end
		eq(seen, 100); eq(s.stores.level.listed, 1)
	end)

	test("06 dernière page incomplète, page au-delà : vide sans erreur", function()
		local s = newServer()
		fill(s.stores.level, 45)
		local r = s.ask(player(1, 450), "level", 3)
		eq(r.pages, 3); eq(#r.rows, 5); eq(r.rows[5].rank, 45)
		r = s.ask(player(1, 450), "level", 5)
		eq(#r.rows, 0); eq(r.state, "ready"); eq(r.pages, 3)
	end)

	test("07 lignes invalides sautées", function()
		local s = newServer()
		s.stores.victories.values = { User_1 = 3005, hacker = 9e9, User_007 = 8001, ["User_-4"] = 7001, User_2 = 5000, User_3 = 30, User_4 = 2001 }
		local r = s.ask(player(4, 0, 2), "victories")
		eq(#r.rows, 2); eq(r.rows[1].userId, 1); eq(r.rows[2].userId, 4); eq(r.me.rank, 2)
		s.stores.level.values = { x = 5 }
		eq(s.ask(player(4), "level").state, "empty", "tout lu, rien de valable")
	end)

	test("08 classement vide", function()
		local s = newServer()
		local r = s.ask(player(4), "victories")
		eq(r.state, "empty"); eq(#r.rows, 0); eq(r.pages, 1); eq(r.me.state, "unscored"); eq(r.me.rank, nil)
	end)

	test("09 six demandes en même temps : une seule lecture", function()
		local s = newServer()
		fill(s.stores.level, 30)
		s.stores.level.onList = function()
			s.wait(2)
		end
		local all = {}
		for i = 1, 6 do
			all[i] = s.send(player(i, 10), "level", 1)
		end
		s.run(3)
		for i = 1, 6 do
			eq(all[i].done, true); eq(#all[i].reply.rows, 20)
		end
		eq(s.stores.level.listed, 1); eq(#s.asked, 1, "noms demandés une fois")
	end)

	test("10 photo valable 120 s ; périmée, servie tout de suite et relue derrière", function()
		local s = newServer()
		fill(s.stores.level, 3)
		local me = player(1, 30)
		s.ask(me, "level")
		s.run(100)
		s.ask(me, "level")
		eq(s.stores.level.listed, 1, "encore valable")
		s.stores.level.values.User_9 = 999
		s.stores.level.onList = function()
			s.wait(3)
		end
		s.run(30)
		local before = s.clock
		local r = s.ask(me, "level")
		eq(s.clock - before < 0.2, true, "sans attendre"); eq(r.stale, true); eq(r.updatedAt, EPOCH, "vraie date"); eq(#r.rows, 3)
		eq(r.failing, nil, "périmée n'est pas en panne")
		s.run(5)
		r = s.ask(me, "level")
		eq(s.stores.level.listed, 2); eq(r.stale, false); eq(r.rows[1].userId, 9); eq(r.updatedAt > EPOCH + 120, true)
	end)

	test("11 lecture refusée : ancienne photo gardée, attentes de 30, 60, 120 s", function()
		local s = newServer()
		fill(s.stores.level, 3)
		local times = {}
		s.stores.level.onList = function()
			table.insert(times, s.clock)
		end
		s.stores.level.listFailures = { [2] = "OrderedListGameServerThrottled", [3] = "OrderedListExperienceThrottled", [4] = "502" }
		s.ask(player(1, 30), "level")
		s.run(120)
		for ask = 1, 130 do
			local r = s.ask(player(1, 30), "level")
			if ask > 1 then -- la première relecture vient de partir ; ensuite, elle a échoué jusqu'au 5e essai
				eq(r.failing, #times < 5 or nil, "panne signalée")
			end
			if #times < 5 then
				eq(#r.rows, 3); eq(r.stale, true); eq(r.updatedAt, EPOCH); eq(r.me.asOf, EPOCH)
			end
			s.run(2)
		end
		for i, wait in { 30, 60, 120 } do
			local gap = times[i + 2] - times[i + 1]
			eq(gap >= wait and gap < wait + 3, true, "attente " .. i .. " : " .. gap)
		end
	end)

	test("12 attente plafonnée à 10 min", function()
		local s = newServer()
		for i = 1, 50 do
			s.stores.level.listFailures[i] = "panne"
		end
		for _ = 1, 400 do -- 20 000 s
			s.ask(player(1, 30), "level")
			s.run(50)
		end
		local n = s.stores.level.listed
		eq(n >= 30 and n <= 38, true, n .. " essais")
	end)

	test("13 aucune photo et panne : erreur, aucune ligne, score gardé sans rang", function()
		local s = newServer()
		s.stores.level.listFailures = { "panne" }
		for _ = 1, 3 do
			local r = s.ask(player(1, 120), "level")
			eq(r.state, "error"); eq(r.rows, nil); eq(r.updatedAt, nil)
			eq(r.me.state, "unknown"); eq(r.me.xp, 120); eq(r.me.rank, nil)
		end
		eq(s.stores.level.listed, 1, "pas de nouvel essai pendant l'attente")
		fill(s.stores.level, 3)
		s.run(31)
		eq(s.ask(player(1, 120), "level").state, "ready")
	end)

	test("14 magasin impossible à ouvrir : erreur, puis reprise", function()
		local s = newServer()
		local open = s.service._openStore
		s.service._openStore = function()
			error("panne simulée")
		end
		eq(s.ask(player(1), "level").state, "error")
		s.service._openStore = open
		s.run(31)
		eq(s.ask(player(1), "level").state, "empty")
	end)

	test("15 lecture trop longue : « loading » au bout de 8 s, puis la photo", function()
		local s = newServer()
		fill(s.stores.level, 3)
		s.stores.level.onList = function()
			s.wait(20)
		end
		local r = s.send(player(1, 30), "level", 1)
		s.run(9)
		eq(r.done, true); eq(r.at >= 8 and r.at < 8.3, true, "à " .. tostring(r.at)); eq(r.reply.state, "loading"); eq(r.reply.rows, nil)
		eq(r.reply.me.state, "unknown")
		s.run(12)
		eq(s.ask(player(1, 30), "level").state, "ready"); eq(s.stores.level.listed, 1)
	end)

	test("16 limite de lectures : jamais dépassée, l'extension en laisse 3 aux photos", function()
		local s = newServer()
		s.limit = 7 -- un seul joueur
		fill(s.stores.level, 1500)
		local times = {}
		for _, store in s.stores do
			store.onList = function()
				table.insert(times, s.clock)
			end
		end
		s.ask(player(9999, 5010), "level")
		s.run(2)
		eq(#times, 4, "4 lectures, 3 gardées")
		eq(s.ask(player(9999, 5010), "collection").state, "empty", "les autres photos passent")
		eq(s.ask(player(9999, 5010, 1), "victories").state, "empty")
		for _ = 1, 100 do
			s.run(5)
			s.ask(player(9999, 5010), "level")
		end
		for i = 8, #times do
			eq(times[i] - times[i - 7] >= 60, true, "8 lectures en moins de 60 s")
		end
		eq(s.ask(player(9999, 5010), "level").me.state, "approximate")
	end)

	test("17 mon rang dans le top 100 : score en direct, sans me compter", function()
		local s = newServer()
		fill(s.stores.level, 250)
		local r = s.ask(player(50, 2010), "level") -- la valeur classée de User_50
		eq(r.me.state, "ranked"); eq(r.me.rank, 50); eq(r.me.asOf, EPOCH)
		eq(s.ask(player(50, 2400), "level").me.rank, 11, "score monté depuis : 10 joueurs devant")
		eq(s.ask(player(50, 99999), "level").me.rank, 1)
		eq(s.ask(player(9999, 1510), "level").me.rank, 100, "à égalité avec le dernier de la photo")
	end)

	test("18 classement entier dans la photo : rang exact même tout en bas", function()
		local s = newServer()
		fill(s.stores.level, 60)
		local me = s.ask(player(9999, 0), "level").me
		eq(me.state, "ranked"); eq(me.rank, 61); eq(s.stores.level.listed, 1, "pas d'extension")
	end)

	test("19 hors du top 100 : recherche, puis rang approché daté du début de la lecture", function()
		local s = newServer()
		fill(s.stores.level, 1500)
		s.stores.level.onList = function(n)
			s.wait(n == 1 and 0.05 or 10)
		end
		local me = player(152, (1500 - 151) * 10)
		eq(s.ask(me, "level").me.state, "finding")
		local started = s.clock
		s.run(50)
		local card = s.ask(me, "level").me
		eq(card.state, "finding", "lecture en cours : rien d'utilisé"); eq(card.rank, nil); eq(card.level ~= nil, true, "score affiché")
		s.run(60)
		card = s.ask(me, "level").me
		eq(card.state, "approximate"); eq(card.rank, 152); eq(math.abs(card.asOf - EPOCH - started) < 0.3, true, "daté du début")
		eq(s.stores.level.listed, 11, "une photo et 10 pages")
	end)

	test("20 places 101, 1000 et au-delà", function()
		local s = newServer()
		fill(s.stores.level, 1500)
		s.ask(player(101, 14000), "level")
		s.run(1)
		for rank, state in { [101] = "approximate", [1000] = "approximate", [1001] = "below", [1500] = "below" } do
			local card = s.ask(player(rank, (1500 - rank + 1) * 10), "level").me
			eq(card.state, state, "place " .. rank); eq(card.rank, state == "approximate" and rank or nil)
			eq(card.limit, state == "below" and 1000 or nil); eq(card.xp, (1500 - rank + 1) * 10)
		end
	end)

	test("21 extension de tout le classement : le dernier a un rang ; la fin vient de IsFinished", function()
		local s = newServer()
		fill(s.stores.level, 1000)
		s.ask(player(9999, 0), "level")
		s.run(1)
		local card = s.ask(player(9999, 5), "level").me
		eq(s.stores.level.listed, 11)
		eq(card.state, "below", "1001e : au-delà de la limite")
		-- 350 lignes dont 100 invalides : tout est lu en 4 pages, le bas reste situé
		s = newServer()
		fill(s.stores.level, 250)
		for i = 1, 100 do
			s.stores.level.values["bad" .. i] = i * 25
		end
		s.ask(player(9999, 0), "level")
		s.run(1)
		card = s.ask(player(9999, 0), "level").me
		eq(card.state, "approximate"); eq(card.rank, 251); eq(s.stores.level.listed, 5)
		-- une page pleine de lignes invalides n'est pas « tout le classement »
		s = newServer()
		fill(s.stores.level, 1200)
		for i = 1, 10 do
			s.stores.level.values["bad" .. i] = 1e6
		end
		s.ask(player(9999, 0), "level")
		s.run(1)
		eq(s.ask(player(9999, 0), "level").me.state, "below")
	end)

	test("22 extension interrompue : jamais utilisée, nouvel essai après l'attente", function()
		local s = newServer()
		fill(s.stores.level, 1500)
		s.stores.level.listFailures = { [6] = "OrderedListExperienceThrottled" }
		local me = player(152, 13490)
		s.ask(me, "level")
		s.run(1)
		local r = s.ask(me, "level")
		eq(r.me.state, "unknown"); eq(r.me.rank, nil); eq(r.state, "ready", "le top 100 reste affiché"); eq(s.stores.level.listed, 6)
		s.run(31)
		s.ask(me, "level")
		s.run(1)
		eq(s.ask(me, "level").me.rank, 152)
	end)

	test("23 extension gardée 15 min ; relue ensuite, l'ancienne sert avec sa date", function()
		local s = newServer()
		fill(s.stores.level, 300)
		local me = player(152, 1490)
		s.ask(me, "level")
		s.run(1)
		local first = s.ask(me, "level").me.asOf
		s.run(800)
		eq(s.ask(me, "level").me.asOf, first)
		s.run(100)
		local card = s.ask(me, "level").me
		eq(card.state, "approximate"); s.run(1)
		eq(s.ask(me, "level").me.asOf > first + 890, true, "relue")
	end)

	test("24 photo et extension réunies : personne compté deux fois ni oublié", function()
		local s = newServer()
		fill(s.stores.level, 300)
		local me = player(200, 1010)
		s.ask(me, "level")
		s.run(1)
		eq(s.ask(me, "level").me.rank, 200)
		-- User_250 et un nouveau venu passent devant tout le monde : User_99 et User_100 sortent du top 100
		s.stores.level.values.User_250 = 50000
		s.stores.level.values.User_7777 = 60000
		s.run(125)
		s.ask(me, "level")
		s.run(1)
		local r = s.ask(me, "level")
		eq(r.rows[1].userId, 7777); eq(r.rows[2].userId, 250)
		eq(r.me.rank, 202, "les deux nouveaux comptés une fois, les deux sortis toujours comptés")
	end)

	test("25 une seule extension à la fois, l'autre classement passe ensuite", function()
		local s = newServer()
		fill(s.stores.level, 300)
		for i = 1, 300 do
			s.stores.victories.values["User_" .. i] = (301 - i) * 1000 + 5
		end
		local running, most = 0, 0
		for _, store in s.stores do
			store.onList = function(n)
				if n > 1 then
					running += 1
					most = math.max(most, running)
					s.wait(2)
					running -= 1
				end
			end
		end
		local me = player(9999, 50, 60)
		s.ask(me, "level")
		eq(s.ask(me, "victories").me.state, "finding")
		s.run(20)
		eq(s.ask(me, "level").me.state, "approximate"); eq(s.ask(me, "victories").me.rank, 242, "241 joueurs ont 60 victoires ou plus et un meilleur niveau"); eq(most, 1)
	end)

	test("26 sauvegarde non chargée : ni score ni rang, mais la liste", function()
		local s = newServer()
		fill(s.stores.level, 3)
		local r = s.ask(player(1, 120, 5, false), "level")
		eq(r.state, "ready"); eq(r.me.state, "unavailable")
		for field in r.me do
			eq(field, "state")
		end
	end)

	test("27 aucune victoire : pas de rang ; données abîmées : indisponible", function()
		local s = newServer()
		s.stores.victories.values = { User_1 = 1001 }
		local me = s.ask(player(4, 500, 0), "victories").me
		eq(me.state, "unscored"); eq(me.rank, nil)
		eq(s.ask(player(4, 0 / 0), "level").me.state, "unavailable")
	end)

	test("28 score écrit par ce serveur : visible tout de suite dans la photo", function()
		local s = newServer()
		fill(s.stores.level, 150)
		local me = player(9999, 1200)
		s.ask(me, "level")
		s.service:AfterSave(9999, s.service:Capture(me.prof.data), true)
		s.run(5)
		local r = s.ask(me, "level", 2)
		eq(r.rows[12].userId, 9999, "32e"); eq(r.me.rank, 31, "à égalité avec User_31"); eq(s.stores.level.listed, 1)
		eq(#s.ask(me, "level", 5).rows, 20, "toujours 100 lignes")
		s.service:AfterSave(8888, { level = 20 }, true)
		s.run(5)
		eq(s.service._reads._boards.level.snapshot.data.values[8888], nil, "trop bas pour la photo")
	end)

	test("29 score écrit pendant une lecture : pas perdu", function()
		local s = newServer()
		fill(s.stores.level, 3)
		s.stores.level.onList = function()
			s.wait(3)
		end
		local store, values = s.stores.level, s.stores.level.values
		local r = s.send(player(1, 30), "level", 1)
		s.service._reads:Record("level", 77, 500) -- écrit après que Roblox a préparé sa réponse
		s.run(4)
		eq(values.User_77, nil); eq(store.listed, 1); eq(r.reply.rows[1].userId, 77)
	end)

	test("30 noms : page demandée seulement, chacun une fois, 200 par minute au plus", function()
		local s = newServer()
		fill(s.stores.level, 100)
		for i = 1, 100 do
			s.stores.collection.values["User_" .. 1000 + i] = 1001 + i
			s.stores.victories.values["User_" .. 2000 + i] = 1001 + i
		end
		s.ask(player(1), "level", 2)
		eq(#s.asked, 1); eq(#s.asked[1], 20); eq(s.asked[1][1], 21)
		s.ask(player(1), "level", 2)
		eq(#s.asked, 1, "gardés")
		local last
		for _, category in { "level", "collection", "victories" } do
			for page = 1, 5 do
				last = s.ask(player(1), category, page)
			end
		end
		local count = 0
		for _, ids in s.asked do
			count += #ids
		end
		eq(count, 200); eq(last.namesPending, true, "reportés"); eq(last.rows[1].name, "Unknown player"); eq(last.rows[1].userId > 2000, true, "la ligne reste")
		s.run(61)
		eq(s.ask(player(1), "victories", 5).rows[1].name:sub(1, 6), "Name20")
	end)

	test("31 noms introuvables, panne ou lenteur : « Unknown player », puis nouvel essai", function()
		local s = newServer()
		fill(s.stores.level, 2)
		s.names = function()
			return { { Id = 1, DisplayName = "Ana" }, { Id = 2, DisplayName = "" } }
		end
		local r = s.ask(player(1), "level")
		eq(r.rows[1].name, "Ana"); eq(r.rows[2].name, "Unknown player")
		s.stores.collection.values = { User_5 = 2001 }
		s.names = function()
			error("HTTP 429")
		end
		eq(s.ask(player(1), "collection").rows[1].name, "Unknown player")
		s.ask(player(1), "collection")
		eq(#s.asked, 2, "pas de nouvel essai avant 30 s")
		s.names = nil
		s.run(31)
		eq(s.ask(player(1), "collection").rows[1].name, "Name5")
		s.stores.victories.values = { User_6 = 2001 }
		s.names = function()
			s.wait(30)
			return {}
		end
		local before = s.clock
		eq(s.ask(player(1), "victories").rows[1].name, "Unknown player"); eq(s.clock - before < 8.5, true, "8 s au plus")
	end)

	test("32 catégories et pages invalides refusées, sans aucune lecture", function()
		local s = newServer()
		local function refused(category, page)
			local r = s.send(player(1), category, page)
			eq(r.done, true); eq(r.ok, false); eq(r.reply, nil)
		end
		for _, bad in { "gold", "", "Level", "DragonHaven_v1", "__index", 1, true, {} } do
			refused(bad, 1)
		end
		refused(nil, 1)
		for _, bad in { 0, 6, -1, 1.5, 0 / 0, math.huge, "1", {} } do
			refused("level", bad)
		end
		refused("level", nil)
		eq(s.opened, 0)
	end)

	test("33 spam : 12 demandes par 10 s et par joueur, refusées comprises", function()
		local s = newServer()
		local me, other = player(1), player(2)
		for i = 1, 40 do
			local r = s.send(me, i % 2 == 0 and "gold" or "level", 1)
			eq(r.done, true); eq(r.ok, i <= 12 and i % 2 == 1, "demande " .. i)
		end
		eq(s.send(other, "level", 1).ok, true, "un autre joueur n'est pas gêné")
		s.run(10)
		eq(s.send(me, "level", 1).ok, true); eq(s.stores.level.listed, 1)
	end)

	test("34 l'action du remote : discrète, ne modifie pas les données, ignore le reste", function()
		eq(Service.Quiet.leaderboard, true)
		local s = newServer()
		fill(s.stores.level, 3)
		local current = Service.Current
		Service.Current = s.service
		local me = player(1, 30)
		local before = game:GetService("HttpService"):JSONEncode(me.prof.data)
		local r = {}
		s.spawn(function()
			r.ok, r.message, r.reply = Service.Actions.leaderboard(me, me.prof, 0, "level", 1, 999999, { xp = 1e9 })
		end)
		s.run(1)
		Service.Current = current
		eq(r.ok, true); eq(r.reply.me.xp, 30); eq(r.reply.me.rank, 1); eq(r.reply.dirty, nil)
		eq(game:GetService("HttpService"):JSONEncode(me.prof.data), before); eq(#s.stores.level.calls, 0, "aucune écriture")
	end)

	test("35 Studio : exemple (voir LeaderboardPreviewTests), sans magasin ni recherche de nom", function()
		local s = newServer(true)
		fill(s.stores.level, 3)
		for _, board in Config.Leaderboards do
			local r = s.ask(player(1, 30, 3), board.id)
			eq(r.mode, "preview"); eq(r.state, "ready"); eq(#r.rows, 20)
		end
		eq(s.opened, 0); eq(#s.asked, 0); eq(s.stores.level.listed, 0)
		eq(s.send(player(1), "gold", 1).ok, false, "validation gardée")
	end)

	test("36 fermeture : plus de nouvelle lecture, extension arrêtée", function()
		local s = newServer()
		fill(s.stores.level, 1500)
		s.stores.level.onList = function(n)
			s.wait(n == 1 and 0.05 or 5)
		end
		local me = player(152, 13490)
		s.ask(me, "level")
		s.run(12)
		s.service:Close()
		s.run(100)
		local n = s.stores.level.listed
		eq(n <= 4, true, n .. " lectures")
		s.run(200)
		s.ask(me, "level")
		eq(s.stores.level.listed, n); eq(#s.threads, 0, "aucun fil en attente")
	end)

	-- 1500 joueurs, dont une ligne invalide parmi les 100 premières
	local function withInvalidRow()
		local s = newServer()
		fill(s.stores.level, 1500)
		s.stores.level.values.bad = 14500
		return s
	end

	-- Photo en cours de lecture pendant qu'un score arrive
	local function recordDuringRead(userId, xp)
		local s = withInvalidRow()
		s.stores.level.onList = function(n)
			if n == 1 then
				s.wait(1)
			end
		end
		local first = s.send(player(userId, xp), "level", 1)
		s.service._reads:Record("level", userId, xp)
		s.run(2)
		return s, first.reply
	end

	-- Le score trop bas est seul : un autre score prendrait la place libre et cacherait un faux rang
	test("37 ligne invalide dans la photo : un score trop bas n'y entre pas pendant la lecture", function()
		local s, reply = recordDuringRead(8888, 5)
		eq(#s.service._reads._boards.level.snapshot.data.rows, 99, "place libre")
		eq(s.service._reads._boards.level.snapshot.data.values[8888], nil)
		eq(reply.me.rank, nil); eq(reply.me.state, "below")
		s.run(5)
		eq(s.ask(player(8888, 5), "level", 5).me.state, "below")
		eq(s.ask(player(9999, 300), "level").me.state, "below", "les autres non plus")
	end)

	test("37b ligne invalide dans la photo : un score assez haut y entre pendant la lecture", function()
		local s, reply = recordDuringRead(7777, 20000)
		eq(reply.rows[1].userId, 7777); eq(reply.me.state, "ranked"); eq(reply.me.rank, 1)
		eq(#s.service._reads._boards.level.snapshot.data.rows, 100)
	end)

	test("38 ligne invalide dans la photo : un score trop bas n'y entre pas après la lecture", function()
		local s = withInvalidRow()
		s.ask(player(8888, 5), "level")
		s.service._reads:Record("level", 8888, 5)
		s.run(5)
		eq(s.ask(player(8888, 5), "level").me.state, "below")
		eq(s.service._reads._boards.level.snapshot.data.values[8888], nil)
	end)

	test("39 mon score en direct sous mon score classé : je ne suis pas devant moi-même", function()
		local s = newServer()
		fill(s.stores.level, 250)
		eq(s.ask(player(5, 2000), "level").me.rank, 50, "50 joueurs au-dessus de 2000, moi compris")
	end)

	test("40 photo de 100 lignes tout juste entière : au 101e joueur, elle ne l'est plus", function()
		local s = newServer()
		fill(s.stores.level, 100)
		eq(s.ask(player(9999, 5), "level").me.rank, 101, "entière")
		s.stores.level.values.User_7777 = 5000
		s.service._reads:Record("level", 7777, 5000)
		local r = s.ask(player(9999, 5), "level", 5)
		eq(#r.rows, 20); eq(r.me.state, "approximate", "User_100 est sorti de la photo : plus de rang exact")
		eq(r.me.rank, 102)
	end)

	test("41 lecture sans réponse : abandonnée après 60 s, réponse tardive ignorée", function()
		local s = newServer()
		fill(s.stores.level, 3)
		s.stores.level.onList = function(n)
			if n == 1 then
				s.wait(100)
				s.stores.level.values.User_1 = 777 -- vu seulement par la réponse tardive
			end
		end
		local me = player(1, 30)
		eq(s.ask(me, "level").state, "loading")
		s.run(55)
		eq(s.ask(me, "level").state, "error", "abandonnée")
		s.run(25) -- 30 s d'attente après l'échec : pas encore
		s.run(6)
		local r = s.ask(me, "level")
		eq(r.state, "ready"); eq(r.rows[1].xp, 30); eq(s.stores.level.listed, 2)
		s.run(20) -- la première lecture finit enfin
		eq(s.stores.level.values.User_1, 777); eq(s.ask(me, "level").rows[1].xp, 30, "réponse tardive ignorée")
	end)

	test("42 page d'extension sans réponse : abandonnée, les autres classements repartent", function()
		local s = newServer()
		fill(s.stores.level, 300)
		for i = 1, 300 do
			s.stores.victories.values["User_" .. i] = (301 - i) * 1000 + 5
		end
		s.stores.level.onList = function(n)
			if n == 3 then
				s.wait(1e6)
			end
		end
		local me = player(9999, 50, 60)
		s.ask(me, "level")
		s.ask(me, "victories")
		s.run(50)
		eq(s.ask(me, "victories").me.state, "finding")
		s.run(15)
		eq(s.ask(me, "victories").me.state, "approximate"); eq(s.ask(me, "level").me.state, "unknown")
		s.run(31)
		s.ask(me, "level")
		s.run(5)
		eq(s.ask(me, "level").me.state, "approximate")
	end)

	test("43 noms sans réponse : abandonnés après 60 s ; namesPending dit s'il faut redemander", function()
		local s = newServer()
		s.stores.level.values = { User_1 = 10 }
		s.names = function()
			s.wait(1e6)
		end
		local me = player(1, 10)
		local r = s.ask(me, "level")
		eq(r.rows[1].name, "Unknown player"); eq(r.namesPending, true, "en cours")
		s.run(60)
		local before = s.clock
		r = s.ask(me, "level")
		eq(s.clock - before < 0.2, true, "n'attend plus"); eq(r.namesPending, true, "en panne")
		s.names = nil
		s.run(31)
		r = s.ask(me, "level")
		eq(r.rows[1].name, "Name1"); eq(r.namesPending, nil)
		s.stores.collection.values = { User_5 = 2001 }
		s.names = function()
			return {}
		end
		r = s.ask(me, "collection")
		eq(r.rows[1].name, "Unknown player"); eq(r.namesPending, nil, "compte introuvable : inutile de redemander")
	end)

	-- Plus grand total sur 60 s. events : { heure, quantité }, dans l'ordre
	local function peakPerMinute(events)
		local peak, sum, first = 0, 0, 1
		for _, event in events do
			sum += event[2]
			while event[1] - events[first][1] >= 60 do
				sum -= events[first][2]
				first += 1
			end
			peak = math.max(peak, sum)
		end
		return peak
	end
	-- Note l'heure de chaque lecture triée et de chaque recherche de noms, qui prennent delay secondes
	local function watch(s, delay)
		local lists, names = {}, {}
		for _, store in s.stores do
			store.onList = function()
				table.insert(lists, { s.clock, 1 })
				s.wait(delay)
			end
		end
		s.names = function(userIds)
			table.insert(names, { s.clock, #userIds })
			s.wait(delay)
			local infos = {}
			for _, userId in userIds do
				table.insert(infos, { Id = userId, DisplayName = "Name" .. userId })
			end
			return infos
		end
		return lists, names
	end

	test("44 six joueurs actifs pendant 20 min : lectures, noms et écritures sous les limites", function()
		local s = newServer()
		s.limit = 5 + 2 * 6
		for _, store in s.stores do
			fill(store, 1200)
		end
		local lists, names = watch(s, 1)
		local writes = {}
		for _, store in s.stores do
			local update = store.UpdateAsync
			store.UpdateAsync = function(...)
				table.insert(writes, { s.clock, 1 })
				return update(...)
			end
		end
		local players, replies, slowest = {}, {}, 0
		for i = 1, 6 do
			players[i] = player(5000 + i, 100 * i, i)
			s.service:AfterLoad(players[i].UserId, players[i].prof.data, true)
		end
		local first = {}
		for second = 0, 1199 do
			for i, who in players do
				-- les six ouvrent le même classement ensemble, puis chacun change de page chaque seconde
				local board = second == 0 and 1 or (second + i) % 3 + 1
				local r = s.send(who, Config.Leaderboards[board].id, second == 0 and 1 or second % 5 + 1)
				r.sent = s.clock
				table.insert(replies, r)
				first[i] = first[i] or r
				who.prof.data.xp += 1
				if second % 120 == 119 then
					s.service:AfterSave(who.UserId, s.service:Capture(who.prof.data), true)
				end
			end
			s.run(1)
			if second == 0 then
				eq(s.stores.level.listed <= 2, true, "une photo, puis une page d'extension au plus, pour six")
			elseif second == 3 then
				for i = 2, 6 do
					eq(first[i].reply.updatedAt, first[1].reply.updatedAt, "même liste pour tous")
				end
			end
		end
		s.run(30)
		for _, r in replies do
			eq(r.ok, true, r.message or "réponse")
			slowest = math.max(slowest, r.at - r.sent)
		end
		local list, name, write = peakPerMinute(lists), peakPerMinute(names), peakPerMinute(writes)
		eq(list <= s.limit, true, list .. " lectures par minute"); eq(name <= 200, true, name .. " noms par minute")
		eq(write <= 60, true, write .. " écritures par minute"); eq(slowest <= 8.5, true, "réponse en " .. slowest .. " s")
		for _, who in players do
			eq(s.stores.level.values["User_" .. who.UserId], who.prof.data.xp, "dernier score écrit")
		end
		return string.format("%d demandes, au pire %.1f s ; par minute au plus : %d lectures sur %d, %d noms sur 200, %d écritures ; en tout %d, %d et %d",
			#replies, slowest, list, s.limit, name, write, #lists, #names, #writes)
	end)

	test("45 un client qui insiste ne coûte pas plus de lectures et ne gêne personne", function()
		local s = newServer()
		s.limit = 7 -- un seul joueur
		for _, store in s.stores do
			fill(store, 100)
		end
		local lists = watch(s, 1)
		local bad, other = player(5001), player(1, 1000)
		local served = 0
		for step = 0, 1199 do -- 2 min, 10 demandes par seconde
			local r = s.send(bad, ({ "level", "collection", "victories", "gold" })[step % 4 + 1], step % 7)
			s.run(0.1)
			served += r.message ~= "Slow down a little!" and 1 or 0
			if step % 100 == 99 then
				local mine = s.send(other, "level", 1)
				s.run(0)
				eq(mine.done and mine.reply.state, "ready", "l'autre joueur est servi tout de suite")
			end
		end
		eq(served, 144, "12 par 10 s"); eq(#lists <= 6, true, #lists .. " lectures")
	end)

	test("46 aucune valeur envoyée par un client n'est écrite, ni pour lui ni pour un autre", function()
		eq(next(Service.Actions), "leaderboard"); eq(next(Service.Actions, "leaderboard"), nil, "aucune autre action")
		local s = newServer()
		for _, store in s.stores do
			fill(store, 5)
		end
		local HttpService = game:GetService("HttpService")
		local function stored()
			local out = {}
			for id, store in s.stores do
				for i = 1, 10 do
					table.insert(out, id .. i .. "=" .. tostring(store.values["User_" .. i]))
				end
			end
			table.sort(out)
			return table.concat(out, " ")
		end
		local bad, victim = player(9, 7), player(2, 40)
		local before, data = stored(), HttpService:JSONEncode({ bad.prof.data, victim.prof.data })
		local current = Service.Current
		Service.Current = s.service
		for _, args in {
			{ "level", 1, 1e15 }, { "level", 1, 2, 0 }, { "level", 1, { userId = 2, value = 0, xp = 1e12 } }, { "victories", 1, "User_2", 1e9 },
			{ { id = "level", userId = 2, value = 1 }, 1 }, { "User_2", 1 }, { "level", { value = 1e9 } }, { 2, 1e9 }, { 0 / 0, 0 / 0 },
		} do
			s.spawn(function()
				Service.Actions.leaderboard(bad, bad.prof, 0, table.unpack(args))
			end)
		end
		s.run(5)
		Service.Current = current
		eq(stored(), before); eq(HttpService:JSONEncode({ bad.prof.data, victim.prof.data }), data)
		-- la seule écriture : ses propres données, après sa sauvegarde
		s.service:AfterSave(bad.UserId, s.service:Capture(bad.prof.data), true)
		s.run(10)
		eq(s.stores.level.values.User_9, 7); eq(#s.stores.level.calls, 1); eq(#s.stores.victories.calls, 0)
		s.stores.level.values.User_9, s.stores.collection.values.User_9 = nil, nil
		eq(stored(), before, "les autres joueurs")
	end)

	test("47 la limite baisse d'un coup : la lecture attend une place, ce n'est pas une panne", function()
		local s = newServer()
		fill(s.stores.level, 1500)
		for i = 1, 30 do
			s.stores.victories.values["User_" .. i] = i * 1000 + 1 -- i victoires, niveau 1
		end
		local times = {}
		for _, store in s.stores do
			store.onList = function()
				table.insert(times, s.clock)
			end
		end
		s.limit = 17
		s.ask(player(9999, 5010), "level") -- une photo et les 10 pages de l'extension
		s.run(1)
		eq(#times, 11)
		s.run(20)
		s.limit = 7 -- cinq joueurs partent ; ce classement n'a jamais été lu
		local r = s.ask(player(1, 30), "victories")
		eq(r.state, "loading", "en attente, pas en panne"); eq(#times, 11)
		s.run(60 - s.clock)
		r = s.ask(player(1, 30), "victories")
		eq(r.state, "ready"); eq(#r.rows, 20); eq(s.clock < 61, true, "dès qu'une place se libère")
		eq(times[12] - times[5] >= 60, true, "8 lectures en moins de 60 s")
		-- liste déjà lue : l'ancienne reste, sans avertissement de panne, et n'est lue qu'une fois
		s.run(121)
		s.limit = 0
		r = s.ask(player(1, 30), "victories")
		eq(r.state, "ready"); eq(r.stale, true); eq(r.failing, nil)
		s.limit = 7
		s.run(61)
		eq(s.stores.victories.listed, 2); eq(s.ask(player(1, 30), "victories").stale, false)
	end)

	test("48 fermeture pendant l'attente d'une place : plus aucune lecture", function()
		local s = newServer()
		s.limit = 0
		s.send(player(1, 30), "level", 1)
		s.service:Close()
		s.limit = 7
		s.run(200)
		eq(s.stores.level.listed, 0)
	end)

	env:Destroy()
	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
