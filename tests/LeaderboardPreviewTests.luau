-- Dragon Haven : tests de l'aperçu des classements dans Studio, et de sa séparation d'avec le vrai jeu.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.LeaderboardPreviewTests)()
-- Vrais modules clonés, horloge simulée. Aucun DataStore ni service de noms touché.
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
	local Preview = require(env.LeaderboardPreview)
	local newStore = require(script.Parent.StubOrderedStore)
	local HttpService = game:GetService("HttpService")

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

	-- Serveur simulé : tout tourne dans le fil du test, et attendre avance l'horloge
	local function newServer(isStudio, stores)
		local s = { clock = 0, opened = 0, asked = 0, scene = nil, sceneRead = 0 }
		local byName = {}
		for id, board in Config.LeaderboardById do
			byName[board.store] = stores and stores[id]
		end
		-- fils lancés par le service : repris à leur heure pendant les attentes
		local threads = {}
		local function resume(co)
			local ok, delay = coroutine.resume(co)
			assert(ok, delay)
			if coroutine.status(co) ~= "dead" then
				table.insert(threads, { co = co, wake = s.clock + delay })
			end
		end
		local main = coroutine.running()
		function s.wait(seconds)
			if coroutine.running() ~= main then
				coroutine.yield(seconds)
				return
			end
			s.clock += seconds
			for i = #threads, 1, -1 do
				if threads[i].wake <= s.clock then
					resume(table.remove(threads, i).co)
				end
			end
		end
		s.service = Service.New({
			isStudio = isStudio,
			openStore = function(name)
				s.opened += 1
				return byName[name] or error("panne simulée")
			end,
			hasBudget = function()
				return true
			end,
			listLimit = function()
				return 1000
			end,
			clock = function()
				return s.clock
			end,
			now = function()
				return 1000000 + s.clock
			end,
			wait = s.wait,
			spawn = function(fn)
				resume(coroutine.create(fn))
			end,
			fetchNames = function()
				s.asked += 1
				return {}
			end,
			scene = function()
				s.sceneRead += 1
				return s.scene
			end,
		})
		function s.ask(who, category, page, ...)
			local ok, message, reply = s.service:View(who, who.prof, category, page or 1, ...)
			assert(ok, message)
			s.clock += 1 -- sous la limite de demandes
			return reply
		end
		return s
	end
	local function player(userId, xp, wins)
		local d = Config.NewData()
		d.xp, d.stats.battlesWon = xp or 0, wins
		return { UserId = userId, prof = { data = d, canSave = true } }
	end
	-- Les 100 lignes d'un classement
	local function all(s, who, category)
		local rows = {}
		for page = 1, 5 do
			local r = s.ask(who, category, page)
			eq(r.mode, "preview"); eq(r.state, "ready"); eq(r.pages, 5); eq(#r.rows, 20, category .. " page " .. page)
			table.move(r.rows, 1, 20, #rows + 1, rows)
		end
		return rows
	end

	test("01 trois classements de 5 pages, triés, valeurs plausibles", function()
		local s, me = newServer(true), player(42)
		for _, board in Config.Leaderboards do
			local rows = all(s, me, board.id)
			for i, row in rows do
				local above = rows[i - 1]
				local value = row.count or row.xp
				eq(value >= 1 and value % 1 == 0, true, "valeur"); eq(row.level >= 1 and row.level <= 99, true)
				eq(not above or (above.count or above.xp) >= value, true, board.id .. " ligne " .. i)
				if board.id == "collection" then
					eq(value <= #Config.DragonOrder, true, "espèces au catalogue")
				end
			end
		end
	end)

	test("02 égalités : même code que les vrais classements (rangs partagés)", function()
		local s, me = newServer(true), player(42)
		local rows = all(s, me, "victories")
		eq(table.concat({ rows[1].rank, rows[2].rank, rows[3].rank, rows[4].rank }, " "), "1 2 2 4")
		eq(rows[2].count, rows[3].count); eq(rows[2].level, rows[3].level)
		rows = all(s, me, "level")
		eq(table.concat({ rows[1].rank, rows[2].rank, rows[3].rank }, " "), "1 2 3", "podium complet")
		local shared = 0
		for i = 2, 100 do
			shared += rows[i].rank == rows[i - 1].rank and 1 or 0
			eq(rows[i].rank == rows[i - 1].rank, rows[i].xp == rows[i - 1].xp, "rang et valeur, ligne " .. i)
		end
		eq(shared >= 1, true, "une égalité hors podium")
	end)

	test("03 aucun compte réel : UserId 0, noms inventés et différents, aucune recherche", function()
		local s, me = newServer(true), player(42)
		for _, board in Config.Leaderboards do
			local seen = {}
			for _, row in all(s, me, board.id) do
				eq(row.userId, 0); eq(row.name:match("^%a+ %a+$") ~= nil, true, row.name)
				eq(seen[row.name], nil, row.name); seen[row.name] = true
			end
		end
		eq(s.asked, 0, "recherches de noms")
	end)

	test("04 ma carte et ma ligne viennent de l'exemple, jamais de mes données", function()
		local a, b = newServer(true), newServer(true)
		local rich, poor = player(42, 999999, 77777), player(7)
		for _, board in Config.Leaderboards do
			eq(HttpService:JSONEncode(a.ask(rich, board.id)), HttpService:JSONEncode(b.ask(poor, board.id)), board.id)
		end
		-- données illisibles : elles ne sont même pas regardées
		local r = a.ask({ UserId = 9, prof = setmetatable({}, { __index = function(_, key)
			assert(key == "leaderboardAsked", "lu : " .. key)
			return nil
		end }) }, "level")
		eq(r.me.state, "ranked")
	end)

	test("05 ma carte : classée au niveau et aux victoires, rang approché aux espèces", function()
		local s, me = newServer(true), player(42)
		for _, id in { "level", "victories" } do
			local card, mine = s.ask(me, id).me, nil
			for _, row in all(s, me, id) do
				if row.you then
					eq(mine, nil, "une seule ligne à moi"); mine = row
				end
			end
			eq(card.state, "ranked"); eq(card.rank, mine.rank); eq(card.level, mine.level); eq(card.count, mine.count); eq(card.xp, mine.xp)
		end
		local card = s.ask(me, "collection").me
		eq(card.state, "approximate"); eq(card.rank > 100 and card.rank <= 130, true, "rang " .. tostring(card.rank))
		for _, row in all(s, me, "collection") do
			eq(row.you, nil)
		end
	end)

	test("06 états au choix, puis retour à la liste", function()
		local s, me = newServer(true), player(42)
		eq(s.ask(me, "level").state, "ready")
		s.scene = "empty"
		for _, board in Config.Leaderboards do
			local r = s.ask(me, board.id)
			eq(r.state, "empty"); eq(#r.rows, 0); eq(r.mode, "preview")
		end
		s.scene = "error"
		local r = s.ask(me, "level")
		eq(r.state, "error"); eq(r.rows, nil); eq(r.me.state, "unknown")
		s.scene = "slow"
		eq(s.ask(me, "level").state, "loading"); s.wait(5); eq(s.ask(me, "level").state, "ready")
		s.scene = "unranked"
		eq(s.ask(me, "victories").me.state, "unscored"); eq(s.ask(me, "level").me.state, "ranked")
		s.scene = "nosave"
		r = s.ask(me, "level")
		eq(r.me.state, "unavailable"); eq(r.me.level, nil); eq(#r.rows, 20)
		s.scene = nil
		eq(s.ask(me, "level").me.state, "ranked")
	end)

	test("07 état lu dans ServerStorage, côté serveur", function()
		local before = ServerStorage:GetAttribute("DH_LeaderboardPreview")
		local preview = Preview.New({ clock = os.clock, now = os.clock, wait = task.wait, spawn = task.spawn })
		ServerStorage:SetAttribute("DH_LeaderboardPreview", "nosave")
		local scene = preview:Source().scene
		ServerStorage:SetAttribute("DH_LeaderboardPreview", before)
		eq(scene, "nosave"); eq(preview:Source().scene, before)
	end)

	test("08 aperçu : aucun magasin ordonné ouvert, rien d'écrit, exemple en lecture seule", function()
		local stores = { level = newStore(), collection = newStore(), victories = newStore() }
		local s, me = newServer(true, stores), player(42, 500, 9)
		s.service:AfterLoad(42, me.prof.data, true)
		for _, board in Config.Leaderboards do
			all(s, me, board.id)
		end
		s.service:AfterSave(42, s.service:Capture(me.prof.data), true)
		s.service:Release(42)
		s.service:Close()
		eq(s.opened, 0); eq(s.service:Pending(), 0)
		for id, store in stores do
			eq(#store.calls, 0, id); eq(store.listed, 0, id); eq(next(store.values), nil, id)
		end
		for _, name in { "UpdateAsync", "SetAsync", "IncrementAsync", "RemoveAsync" } do
			eq(s.service._preview:Source().reads._deps.store("level")[name], nil, name)
		end
	end)

	test("09 en ligne, classement vide : vide, aucun exemple", function()
		local s = newServer(false, { level = newStore(), collection = newStore(), victories = newStore() })
		s.scene = "slow" -- sans effet en ligne
		for _, board in Config.Leaderboards do
			local r = s.ask(player(42), board.id)
			eq(r.mode, "live"); eq(r.state, "empty"); eq(#r.rows, 0)
		end
		eq(s.service._preview, nil, "exemple pas construit"); eq(s.sceneRead, 0, "réglage d'aperçu pas lu")
	end)

	test("10 en ligne, magasins en panne : erreur, aucun exemple, même longtemps après", function()
		local s = newServer(false)
		for _ = 1, 5 do
			for _, board in Config.Leaderboards do
				local r = s.ask(player(42, 120, 3), board.id)
				eq(r.mode, "live"); eq(r.state, "error"); eq(r.rows, nil); eq(r.me.rank, nil)
			end
			s.clock += 700
		end
		eq(s.service._preview, nil); eq(s.sceneRead, 0)
	end)

	test("11 le client ne choisit pas le mode ; validation et limite gardées en aperçu", function()
		local live = newServer(false, { level = newStore({ User_5 = 90 }) })
		eq(live.ask(player(42), "level", 1, "preview", true).mode, "live")
		local s, me = newServer(true), player(42)
		eq(s.ask(me, "level", 1, "live", false).mode, "preview")
		eq((s.service:View(me, me.prof, "gold", 1)), false); eq((s.service:View(me, me.prof, "level", 6)), false)
		local refused = 0
		for _ = 1, 20 do
			refused += (s.service:View(me, me.prof, "level", 1)) and 0 or 1
		end
		eq(refused > 5, true, "limite de demandes")
	end)

	env:Destroy()
	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
