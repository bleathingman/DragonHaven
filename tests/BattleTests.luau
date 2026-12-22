-- Dragon Haven : tests du rythme des combats et du compte des victoires.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.BattleTests)()
-- Vrais services clonés, Net et PlotService remplacés, horloge simulée. Aucune sauvegarde touchée.
local HttpService = game:GetService("HttpService")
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
	local Battle = require(ReplicatedStorage.DragonHaven.Battle)
	local Data = require(env.DataService)
	local Scores = require(env.LeaderboardScores)
	local Service = require(env.BattleService)
	local act = Service.Actions

	local clock = 1000
	Service.Clock = function()
		return clock
	end

	local EPS = 1e-6
	local MIN_WIN_GAP = 1.84 -- séquence la plus courte du vrai client (1,94 s) moins la tolérance
	local me = { UserId = 1, Name = "Me" }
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
	local function newProf(species, level)
		local d = Data.Sanitize(nil)
		d.dragons = { ["1"] = { species = species or "Prismora", level = level or 10, habitat = nil } }
		return { data = d }
	end
	local function start(prof, stage)
		eq((act.startBattle(me, prof, 0, stage or "1")), true, "combat lancé")
	end
	local function best(prof)
		local s = prof.battle.state
		return Battle.BestMove(Battle.Active(s, "player"), Battle.Active(s, "enemy")).id
	end
	-- Combat gagné par une seule attaque de base : le plus court possible
	local function oneHit(prof)
		start(prof)
		local s = prof.battle.state
		Battle.Active(s, "enemy").hp = 1
		Battle.Active(s, "player").speed = 1e6
	end
	local function wins(prof)
		return prof.data.stats.battlesWon or 0
	end

	test("01 durées : les plus courtes du client, 1,94 s entre deux victoires", function()
		local strike, skill = { type = "attack" }, { type = "attack", element = "Fire" }
		eq(math.abs(Battle.PlayTime({ strike }) - 0.82) < EPS, true); eq(math.abs(Battle.PlayTime({ skill }) - 0.95) < EPS, true)
		eq(math.abs(Battle.PlayTime({ strike, { type = "faint" }, { type = "end" } }) - 1.94) < EPS, true)
		eq(math.abs(Battle.PlayTime({ skill, { type = "faint" }, { type = "enter" } }) - 2.4) < EPS, true)
	end)

	test("02 script en boucle : jamais plus d'une victoire par 1,84 s", function()
		local prof = newProf()
		local last, gap, first = nil, math.huge, clock
		for _ = 1, 3000 do -- 60 s, une demande toutes les 0,02 s
			clock += 0.02
			if not prof.battle then
				oneHit(prof)
			end
			local before = wins(prof)
			act.battleMove(me, prof, clock, "strike")
			if wins(prof) > before then
				gap = last and math.min(gap, clock - last) or gap
				last = clock
			end
		end
		eq(gap >= MIN_WIN_GAP - EPS, true, "écart " .. gap)
		eq(wins(prof) <= (clock - first) / MIN_WIN_GAP + 1, true, "total " .. wins(prof)); eq(wins(prof) > 25, true, "gagne bien")
	end)

	test("03 recommencer ou abandonner n'efface pas l'attente", function()
		local prof = newProf()
		clock += 100
		oneHit(prof)
		eq((act.battleMove(me, prof, clock, "strike")), true)
		clock += 0.5
		oneHit(prof)
		eq((act.battleMove(me, prof, clock, "strike")), false, "après une victoire")
		act.forfeitBattle(me, prof, clock)
		oneHit(prof)
		eq((act.battleMove(me, prof, clock, "strike")), false, "après un abandon")
		eq(wins(prof), 1)
	end)

	test("04 coup trop tôt : refusé avec un message, rien ne change, accepté à l'heure", function()
		local prof = newProf()
		clock += 100
		start(prof, "1")
		local s = prof.battle.state
		Battle.Active(s, "enemy").maxHp, Battle.Active(s, "enemy").hp = 1e6, 1e6
		eq((act.battleMove(me, prof, clock, "strike")), true)
		local before = HttpService:JSONEncode(Battle.Snapshot(s))
		clock += 0.3
		local ok, message, payload = act.battleMove(me, prof, clock, "strike")
		eq(ok, false); eq(type(message) == "string" and #message > 0, true, "message"); eq(payload.wait > 0, true, "attente annoncée")
		eq(payload.gone, nil, "le combat continue"); eq(HttpService:JSONEncode(Battle.Snapshot(s)), before, "état")
		clock += payload.wait + EPS
		eq((act.battleMove(me, prof, clock, "strike")), true, "à l'heure annoncée")
	end)

	test("05 client le plus rapide et Auto : jamais refusés", function()
		for _, auto in { 0, 0.25 } do
			local prof = newProf("Magmor", 6)
			clock += 100
			local turns = 0
			for _ = 1, 60 do
				start(prof, "1")
				while prof.battle do
					local ok, message, payload = act.battleMove(me, prof, clock, best(prof))
					eq(ok, true, message)
					turns += 1
					clock += Battle.PlayTime(payload.events) + auto
				end
			end
			eq(turns >= 60, true)
		end
		-- victoire en un coup de base, rejouée sans aucune pause
		local prof = newProf()
		for i = 1, 50 do
			oneHit(prof)
			eq((act.battleMove(me, prof, clock, "strike")), true, "combat " .. i)
			clock += 1.94
		end
		eq(wins(prof), 50, "aucune victoire perdue")
	end)

	test("05b tolérance : 0,05 s d'avance acceptée, 0,15 s refusée", function()
		for ahead, accepted in { [0.05] = true, [0.15] = false } do
			local prof = newProf()
			clock += 100
			oneHit(prof)
			act.battleMove(me, prof, clock, "strike")
			oneHit(prof)
			clock += 1.94 - ahead
			eq((act.battleMove(me, prof, clock, "strike")), accepted, "avance " .. ahead)
		end
	end)

	test("06 seules les victoires comptent, une fois chacune", function()
		local prof = newProf()
		clock += 100
		oneHit(prof)
		eq((act.battleMove(me, prof, clock, "strike")), true); eq(wins(prof), 1)
		eq((act.battleMove(me, prof, clock + 5, "strike")), false, "combat fini"); eq(wins(prof), 1)
		-- rejoué sans récompense : compte quand même
		clock += 10
		oneHit(prof)
		local _, _, payload = act.battleMove(me, prof, clock, "strike")
		eq(payload.reward.gold, 0); eq(wins(prof), 2)
		-- abandon
		clock += 10
		start(prof)
		act.forfeitBattle(me, prof, clock)
		eq(wins(prof), 2, "abandon")
		-- défaite
		start(prof)
		local s = prof.battle.state
		Battle.Active(s, "player").hp, Battle.Active(s, "enemy").speed = 1, 1e6
		_, _, payload = act.battleMove(me, prof, clock, "strike")
		eq(payload.battle.winner, "enemy"); eq(wins(prof), 2, "défaite")
		-- combat jamais terminé
		start(prof)
		eq(wins(prof), 2, "combat en cours"); eq(Scores.FromData(prof.data).victories // 1000, 2, "valeur classée")
	end)

	test("07 le client ne peut pas envoyer de score", function()
		local prof = newProf()
		clock += 100
		start(prof)
		for _, bad in { 99, true, {}, { battlesWon = 99 }, "win", "" } do
			eq((act.battleMove(me, prof, clock, bad)), false, tostring(bad))
		end
		eq((act.battleMove(me, prof, clock, nil)), false); eq(wins(prof), 0); eq(prof.nextMoveAt, nil, "un coup invalide ne fait pas attendre")
	end)

	env:Destroy()
	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
