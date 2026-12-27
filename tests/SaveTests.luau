-- Dragon Haven : tests du chargement, de l'enregistrement et du verrou de session.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.SaveTests)()
-- Vrai DataService avec un faux magasin ; horloge et attente simulées. Aucun DataStore touché.
return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Config = require(game:GetService("ReplicatedStorage").DragonHaven.Config)
	local Data = require(kit.env.DataService)
	local newStore = require(script.Parent.StubDataStore)

	local USER, KEY = 7, "User_7"
	local clock, waits, onWait = 100000, {}, nil

	-- un « serveur » : ses propres session et numéros de connexion, le magasin est partagé
	local function server(store, session, isStudio)
		return Data.New({
			store = store,
			session = session,
			isStudio = isStudio == true,
			time = function()
				return clock
			end,
			wait = function(seconds)
				clock += seconds
				table.insert(waits, seconds)
				assert(#waits < 1000, "attente sans fin") -- une régression figerait Studio
				if onWait then
					onWait(seconds)
				end
			end,
		})
	end
	local function fresh(store)
		waits, onWait = {}, nil
		return store or newStore()
	end
	local function player()
		return { UserId = USER, Name = "Test", Parent = true }
	end
	local function join(s, p)
		p = p or player()
		local connection = s:Connect(USER)
		local data, canSave, refusal = s:Load(p, connection)
		return data, canSave, refusal, connection, p
	end
	-- lance un chargement ou une sauvegarde que le magasin pourra suspendre
	local function start(fn)
		local co = coroutine.create(fn)
		local out = {}
		local function resume()
			local r = table.pack(coroutine.resume(co))
			assert(r[1], r[2])
			if coroutine.status(co) == "dead" then
				out.result = r
			end
		end
		resume()
		return out, resume
	end
	-- suspend le prochain appel au magasin (avant sa lecture)
	local function holdNext(store)
		store.before = function()
			store.before = nil
			coroutine.yield()
		end
	end
	local function sessionOf(store)
		local record = store:Get(KEY)
		return record and record.lock and record.lock.session
	end
	-- sauvegarde existante avec cet or, sans verrou sauf si lock est donné
	local function seeded(gold, lock)
		local store = fresh()
		local d = Config.NewData()
		d.gold = gold
		store:Put(KEY, { data = d, lock = lock })
		return store
	end

	test("01 magasin obligatoire ; indisponible (false) : on joue sans enregistrer", function()
		eq((pcall(Data.New, {})), false, "sans magasin")
		eq((pcall(Data.New)), false, "sans rien")
		local s = server(false, "A")
		local data, canSave = join(s)
		eq(data.gold, Config.StartGold); eq(canSave, false)
		eq((s:Save(USER, data, true, 1)), false)
		s:ReleaseLock(USER, 1)
	end)

	test("02 nouveau joueur : verrou pris, puis données enregistrées et verrou libéré", function()
		local store = fresh()
		local s = server(store, "A")
		local data, canSave, refusal, c = join(s)
		eq(canSave, true); eq(refusal, nil); eq(data.gold, Config.StartGold)
		eq(sessionOf(store), "A"); eq(store:Get(KEY).data, nil)
		data.gold = 1234
		eq((s:Save(USER, data, false, c)), true)
		eq(sessionOf(store), "A", "la sauvegarde auto garde le verrou")
		data.gold = 4321
		eq((s:Save(USER, data, true, c)), true)
		eq(store:Get(KEY).lock, nil); eq(store:Get(KEY).data.gold, 4321)
		eq(join(server(store, "B")).gold, 4321)
	end)

	test("03 magasin en panne puis rétabli : la vraie sauvegarde est chargée", function()
		local store = seeded(777)
		store.fail = 2
		local data, canSave = join(server(store, "A"))
		eq(data.gold, 777); eq(canSave, true); eq(table.concat(waits, ","), "2,5")
	end)

	test("04 toujours en panne : on joue sans enregistrer, rien n'est écrit", function()
		local store = seeded(777)
		local before = store.records[KEY]
		store.fail = math.huge
		local data, canSave, refusal = join(server(store, "A"))
		eq(data.gold, Config.StartGold); eq(canSave, false); eq(refusal, nil)
		eq(store.calls, 6); eq(store.records[KEY], before)
		store = seeded(1)
		store.fail, store.message = math.huge, "403: Studio access to APIs is not allowed"
		join(server(store, "A"))
		eq(store.calls, 1, "réglage désactivé : pas de réessai")
	end)

	test("05 verrou frais d'un autre serveur : 3 essais, puis repris", function()
		local store = seeded(50, { session = "B", time = clock })
		local data, canSave = join(server(store, "A"))
		eq(data.gold, 50); eq(canSave, true); eq(store.calls, 4); eq(table.concat(waits, ","), "2,5,5")
		eq(sessionOf(store), "A")
	end)

	test("06 verrou libéré par l'autre serveur pendant l'attente : pris sans forcer", function()
		local store = seeded(50, { session = "B", time = clock })
		local s = server(store, "A")
		onWait = function()
			local record = store:Get(KEY)
			record.lock, record.data.gold = nil, 60
			store:Put(KEY, record)
		end
		eq(join(s).gold, 60); eq(store.calls, 2)
	end)

	test("07 verrou abandonné : pris au premier essai ; en Studio, repris tout de suite", function()
		local store = seeded(50, { session = "B", time = clock - 330 })
		eq(join(server(store, "A")).gold, 50); eq(store.calls, 1)
		store = seeded(50, { session = "B", time = clock - 329 })
		join(server(store, "A"))
		eq(store.calls > 1, true, "encore actif à 329 s")
		store = seeded(50, { session = "B", time = clock })
		join(server(store, "A", true))
		eq(store.calls, 1, "Studio"); eq(sessionOf(store), "A")
	end)

	test("08 ancien serveur qui écrit après la reprise : refusé, rien ne change", function()
		local store = fresh()
		local old = server(store, "A")
		local oldData, _, _, oldC = join(old)
		local new = server(store, "B")
		local data, _, _, c = join(new) -- reprend après 3 essais
		data.gold = 900
		eq((new:Save(USER, data, false, c)), true)
		local before = store.records[KEY]
		oldData.gold = 5
		for _, release in { false, true } do
			local saved, lost = old:Save(USER, oldData, release, oldC)
			eq(saved, false); eq(lost, true)
		end
		old:ReleaseLock(USER, oldC)
		eq(store.records[KEY], before)
	end)

	test("09 sauvegarde plus récente : joueur refusé, sauvegarde jamais modifiée", function()
		for _, lock in { false, { session = "B", time = clock } } do
			local store = fresh()
			store:Put(KEY, { data = { version = Config.DataVersion + 1, gold = 5, nouveau = { 1, 2 } }, lock = lock or nil })
			local before = store.records[KEY]
			local s = server(store, "A")
			local data, canSave, refusal, c = join(s)
			eq(data, nil); eq(canSave, false); eq(refusal, "newer")
			eq(store.calls, 1, "pas d'attente"); eq(store.records[KEY], before)
			s:ReleaseLock(USER, c)
			eq(store.records[KEY], before)
		end
		assert(Data.Refusals.newer:find("safe"), "message")
	end)

	test("10 sauvegarde illisible : jamais écrasée, verrou libéré au départ", function()
		local store = fresh()
		store:Put(KEY, { data = { version = 0, gold = 5 } }) -- aucune migration depuis 0
		local s = server(store, "A")
		local data, canSave, refusal, c = join(s)
		eq(data.gold, Config.StartGold); eq(canSave, false); eq(refusal, nil); eq(sessionOf(store), "A")
		s:ReleaseLock(USER, c)
		eq(store:Get(KEY).lock, nil); eq(store:Get(KEY).data.gold, 5); eq(store:Get(KEY).data.version, 0)
	end)

	test("11 départ pendant que l'appel attend : le verrou n'est pas pris", function()
		local store = seeded(50)
		local s = server(store, "A")
		local p = player()
		store.before = function()
			p.Parent = nil
		end
		local data, _, refusal = join(s, p)
		eq(data, nil); eq(refusal, "gone"); eq(sessionOf(store), nil)
		eq(store.writes, 0, "aucune écriture, même annulée ensuite")
		-- départ pendant l'attente entre deux essais : pas d'essai de plus
		store = seeded(50)
		store.fail = 1
		p = player()
		onWait = function()
			p.Parent = nil
		end
		eq((select(3, join(server(store, "A"), p))), "gone"); eq(store.calls, 1)
		-- départ juste après la prise du verrou : Load le rend lui-même
		store = fresh(seeded(50))
		p = player()
		store.after = function()
			store.after = nil
			p.Parent = nil
		end
		eq((select(3, join(server(store, "A"), p))), "gone"); eq(sessionOf(store), nil); eq(store:Get(KEY).data.gold, 50)
	end)

	test("12 départ puis retour pendant un ancien chargement : il ne prend ni ne libère rien", function()
		local store = seeded(50)
		local s = server(store, "A")
		local p1 = player()
		holdNext(store)
		local c1 = s:Connect(USER)
		local old, resume = start(function()
			return s:Load(p1, c1)
		end)
		p1.Parent = nil
		local data, canSave, _, c2 = join(s)
		eq(canSave, true)
		local writes = store.writes
		resume() -- l'ancien appel aboutit après le nouveau
		eq(old.result[2], nil); eq(old.result[4], "gone"); eq(sessionOf(store), "A")
		eq(store.writes, writes, "l'ancien appel n'écrit rien")
		local stale, lostStale = s:Save(USER, { gold = 1 }, false, c1)
		eq(stale, false, "sauvegarde de l'ancienne connexion"); eq(lostStale, false); eq(store.writes, writes)
		s:ReleaseLock(USER, c1) -- libération en retard de l'ancienne connexion
		eq(sessionOf(store), "A")
		data.gold = 80
		local saved, lost = s:Save(USER, data, false, c2)
		eq(saved, true); eq(lost, false)
		s:ReleaseLock(USER, c2)
		eq(sessionOf(store), nil, "la dernière connexion libère")
	end)

	test("13 transformation rejouée : seul le contenu du dernier passage compte", function()
		-- chargement : verrouillée au premier passage, libre au second
		local store = seeded(50, { session = "B", time = clock })
		store.conflict = function()
			local record = store:Get(KEY)
			record.lock, record.data.gold = nil, 60
			store:Put(KEY, record)
		end
		local s = server(store, "A")
		local data = join(s)
		eq(data.gold, 60); eq(store.calls, 1)
		-- libre au premier passage, devenue plus récente au second : refusée, rien d'écrit
		store = fresh(seeded(50))
		local newer = { data = { version = Config.DataVersion + 1, gold = 5 } }
		store.conflict = function()
			store:Put(KEY, newer)
		end
		eq((select(3, join(server(store, "A")))), "newer"); eq(store.writes, 0)
		-- sauvegarde : pas de verrou au premier passage, le nôtre au second
		store = fresh()
		s = server(store, "A")
		local d, _, _, c = join(s)
		local record = store:Get(KEY)
		store:Put(KEY, { data = record.data })
		store.conflict = function()
			store:Put(KEY, record)
		end
		local saved, lost = s:Save(USER, d, false, c)
		eq(saved, true); eq(lost, false)
		-- le nôtre au premier passage, celui d'un autre au second
		store.conflict = function()
			store:Put(KEY, { data = { gold = 3 }, lock = { session = "B", time = clock } })
		end
		saved, lost = s:Save(USER, d, false, c)
		eq(saved, false); eq(lost, true); eq(store:Get(KEY).data.gold, 3)
	end)

	test("14 sauvegarde finale : réessais, puis succès ou abandon", function()
		local store = fresh()
		local s = server(store, "A")
		local data, _, _, c = join(s)
		data.gold, store.fail, waits = 10, 2, {}
		eq((s:Save(USER, data, true, c)), true)
		eq(table.concat(waits, ","), "1,2"); eq(store:Get(KEY).data.gold, 10); eq(store:Get(KEY).lock, nil)
		data, _, _, c = join(s)
		store.fail, store.calls, waits = math.huge, 0, {}
		local saved, lost = s:Save(USER, data, true, c)
		eq(saved, false); eq(lost, false); eq(store.calls, 4); eq(table.concat(waits, ","), "1,2,4")
		store.fail = 0
		eq((select(2, join(s))), true, "retour possible après l'abandon")
		store.fail, store.calls = 1, 0
		eq((s:Save(USER, data, false, s:Connect(USER))), false)
		eq(store.calls, 1, "la sauvegarde auto n'insiste pas")
	end)

	test("15 retour pendant la sauvegarde de départ : elle est attendue avant de relire", function()
		local store = fresh()
		local s = server(store, "A")
		local data, _, _, c = join(s)
		data.gold = 555
		holdNext(store)
		local leaving, resume = start(function()
			return s:Save(USER, data, true, c)
		end)
		onWait = function()
			onWait = nil
			resume()
		end
		local back, canSave = join(s)
		eq(leaving.result[2], true); eq(back.gold, 555); eq(canSave, true); eq(sessionOf(store), "A")
	end)

	test("16 toujours en cours après 30 s : retour refusé, et rien ne gêne la sauvegarde", function()
		local store = fresh()
		local s = server(store, "A")
		local data, _, _, c = join(s)
		data.gold = 555
		holdNext(store)
		local leaving, resume = start(function()
			return s:Save(USER, data, true, c)
		end)
		local start_, calls = clock, store.calls
		local back, _, refusal, c2 = join(s)
		eq(back, nil); eq(refusal, "busy"); eq(store.calls, calls)
		assert(clock - start_ >= 30 and clock - start_ < 32, "attente de 30 s")
		s:ReleaseLock(USER, c2) -- ne doit pas retirer le verrou sous les pieds de la sauvegarde
		eq(sessionOf(store), "A")
		resume()
		eq(leaving.result[2], true); eq(leaving.result[3], false)
		eq(store:Get(KEY).data.gold, 555); eq(store:Get(KEY).lock, nil)
	end)

	test("17 sauvegarde auto en retard : elle n'écrit pas par-dessus la nouvelle connexion", function()
		local store = fresh()
		local s = server(store, "A")
		local data, _, _, c1 = join(s)
		data.gold = 1
		holdNext(store)
		local late, resume = start(function()
			return s:Save(USER, data, false, c1)
		end)
		eq((s:Save(USER, data, true, c1)), true)
		local d2, _, _, c2 = join(s)
		d2.gold = 2
		eq((s:Save(USER, d2, false, c2)), true)
		resume()
		eq(late.result[2], false); eq(late.result[3], false, "pas perdue"); eq(store:Get(KEY).data.gold, 2)
	end)

	test("18 libérer : seulement le verrou de ce serveur, données intactes", function()
		local store = seeded(50, { session = "B", time = clock })
		local before = store.records[KEY]
		local s = server(store, "A")
		s:ReleaseLock(USER, s:Connect(USER))
		eq(store.records[KEY], before)
		store = seeded(50, { session = "A", time = clock })
		s = server(store, "A")
		s:ReleaseLock(USER, s:Connect(USER))
		eq(store:Get(KEY).lock, nil); eq(store:Get(KEY).data.gold, 50)
		store.fail = 1
		s:ReleaseLock(USER, s:Connect(USER)) -- panne : pas d'erreur
	end)

	test("19 écriture en échec après la transformation : réessayée, rien n'est tenu pour fait", function()
		local store = seeded(50)
		store.failWrite = 1
		local s = server(store, "A")
		local data, canSave, _, c = join(s)
		eq(data.gold, 50); eq(canSave, true); eq(store.writes, 1)
		data.gold, store.failWrite = 70, 2
		local saved, lost = s:Save(USER, data, true, c)
		eq(saved, true); eq(lost, false); eq(store:Get(KEY).data.gold, 70)
		-- chargement qui échoue toujours à l'écriture : au départ, le retour n'attend personne
		store = fresh(seeded(50))
		store.failWrite = 6
		s = server(store, "A")
		data, canSave, _, c = join(s)
		eq(canSave, false)
		s:ReleaseLock(USER, c)
		eq((join(s)).gold, 50)
	end)

	test("20 ancienne connexion dont le joueur est encore là : gone, et sa sauvegarde refusée", function()
		local store = seeded(50)
		local s = server(store, "A")
		local p1 = player()
		local c1 = s:Connect(USER)
		holdNext(store)
		local old, resume = start(function()
			return s:Load(p1, c1)
		end)
		local data, _, _, c2 = join(s)
		resume()
		eq(old.result[2], nil); eq(old.result[4], "gone")
		data.gold = 90
		eq((s:Save(USER, data, false, c2)), true)
		eq((s:Save(USER, { gold = 1 }, false, c1)), false); eq(store:Get(KEY).data.gold, 90)
	end)

	test("21 retour avant que l'ancien soit retiré : on attend sa sauvegarde de départ", function()
		local store = fresh()
		local s = server(store, "A")
		local old, _, _, c1 = join(s)
		old.gold = 555
		onWait = function()
			onWait = nil
			s:Save(USER, old, true, c1)
		end
		local data, canSave = join(s)
		eq(data.gold, 555); eq(canSave, true)
		-- ancienne connexion sans enregistrement : sa libération suffit
		store = fresh(seeded(50))
		store:Put(KEY, { data = { version = 0 } }) -- illisible
		s = server(store, "A")
		_, _, _, c1 = join(s)
		onWait = function()
			onWait = nil
			s:ReleaseLock(USER, c1)
		end
		eq((select(2, join(s))), false); eq(#waits, 1, "une seule attente")
		-- jamais retiré : refus au bout de 30 s, sans toucher au magasin
		store = fresh()
		s = server(store, "A")
		join(s)
		local calls, before = store.calls, clock
		eq((select(3, join(s))), "busy"); eq(store.calls, calls)
		assert(clock - before >= 30, "30 s")
	end)

	test("22 départ commencé en cours de chargement : attendu avant l'essai suivant", function()
		for _, moment in { "entre deux essais", "pendant l'appel" } do
			local store = seeded(50)
			local s = server(store, "A")
			local c1 = s:Connect(USER)
			local resume, leaving
			local function depart()
				store.before = function()
					store.before = nil
					coroutine.yield()
				end
				-- la sauvegarde de départ écrit 80 sous le verrou du serveur, puis le libère
				store:Put(KEY, { data = { version = Config.DataVersion, gold = 50 }, lock = { session = "A", time = clock } })
				local d = Config.NewData()
				d.gold = 80
				leaving, resume = start(function()
					return s:Save(USER, d, true, c1)
				end)
				onWait = function()
					onWait = nil
					resume()
				end
			end
			if moment == "entre deux essais" then
				store.fail = 1
				onWait = depart
			else
				store.before = function()
					store.before = nil
					depart()
				end
			end
			eq((join(s)).gold, 80, moment); eq(leaving.result[2], true)
		end
	end)

	test("23 libération d'un retour refusé ou parti : le verrou reste à la connexion qui le tient", function()
		for _, variant in { "busy", "gone" } do
			local store = fresh()
			local s = server(store, "A")
			local data, _, _, c1 = join(s)
			local back = player()
			local c2 = s:Connect(USER)
			if variant == "gone" then
				onWait = function()
					onWait = nil
					back.Parent = false
				end
			end
			eq((select(3, s:Load(back, c2))), variant)
			s:ReleaseLock(USER, c2)
			eq(store:Get(KEY).lock.session, "A", variant)
			data.gold = 91
			eq((s:Save(USER, data, false, c1)), true, variant); eq(store:Get(KEY).data.gold, 91)
			data.gold = 92
			eq((s:Save(USER, data, true, c1)), true, variant); eq(store:Get(KEY).data.gold, 92); eq(store:Get(KEY).lock, nil)
		end
	end)

	test("24 sauvegarde abîmée (pas une table) : pas prise pour un nouveau joueur, jamais écrasée", function()
		for _, bad in { "texte", 5, { data = "texte" }, { data = 5, lock = { session = "B", time = clock } } } do
			local store = fresh()
			store:Put(KEY, bad)
			local before = store.records[KEY]
			local s = server(store, "A")
			local data, canSave, refusal, c = join(s)
			eq(data.gold, Config.StartGold); eq(canSave, false); eq(refusal, nil); eq(store.calls, 1, "pas d'attente")
			s:ReleaseLock(USER, c)
			eq(store.records[KEY], before); eq(store.writes, 0)
		end
	end)

	test("25 partie non enregistrée libérée pendant qu'un retour attend : le verrou est rendu", function()
		local store = fresh()
		store:Put(KEY, { data = { version = 0 } }) -- illisible : jouée sans enregistrement, verrou pris
		local s = server(store, "A")
		local _, canSave, _, c1 = join(s)
		eq(canSave, false); eq(sessionOf(store), "A")
		s:Connect(USER) -- le joueur revient, pas encore chargé
		s:ReleaseLock(USER, c1)
		eq(sessionOf(store), nil); eq(store:Get(KEY).data.version, 0)
	end)

	return kit.done()
end
