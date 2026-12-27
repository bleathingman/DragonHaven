-- Dragon Haven : tests de l'XP des bâtiments (records de construction et d'amélioration).
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.BuildingTests)()
-- Vrais services clonés, Net et PlotService remplacés. Aucune sauvegarde touchée.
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
	local Grid = require(ReplicatedStorage.DragonHaven.Grid)
	local Data = require(env.DataService)
	local act = require(env.BuildingService).Actions

	local T = 1000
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
	-- Début du niveau 25 : tout est débloqué, et le niveau suivant est trop loin pour ces tests
	local function xpFor(level)
		local xp = 0
		while Config.LevelFromXp(xp) < level do
			local _, into, need = Config.LevelFromXp(xp)
			xp += need - into
		end
		return xp
	end
	local XP = xpFor(25)
	local function unlock(d)
		d.xp, d.gold = XP, 1e7
		for _, zone in Config.Zones do
			d.expansions[zone.id] = true
		end
		return { data = d }
	end
	local function newProf()
		return unlock(Data.Sanitize(nil))
	end
	local function reload(d)
		return Data.Sanitize(HttpService:JSONDecode(HttpService:JSONEncode(d)))
	end
	local function build(prof, kind, element)
		for x = -26, 26 do
			for z = -26, 26 do
				if Grid.CanPlace(prof.data, kind, x, z, 0) then
					local id = tostring(prof.data.nextBuildingId)
					eq((act.build(me, prof, T, kind, element, x, z, 0)), true, "construction")
					return id
				end
			end
		end
		error("aucune place libre")
	end
	local function upgrade(prof, id)
		local ok, message = act.upgrade(me, prof, T, id)
		eq(ok, true, "amélioration " .. tostring(message))
	end
	local function sell(prof, id)
		eq((act.sellBuilding(me, prof, T, id)), true, "vente")
	end
	-- XP gagnée par fn
	local function gain(prof, fn)
		local before = prof.data.xp
		fn()
		return prof.data.xp - before
	end
	local function loop(prof, element)
		local id = build(prof, "habitat", element)
		upgrade(prof, id)
		upgrade(prof, id)
		sell(prof, id)
	end

	test("01 construire, améliorer deux fois, vendre, en boucle : l'XP une seule fois, l'or payé à chaque tour", function()
		local prof = newProf()
		eq(gain(prof, function() loop(prof, "Fire") end), 10 + 30 + 45, "premier tour")
		local gold = prof.data.gold
		eq(gain(prof, function()
			for i = 1, 20 do
				loop(prof, i % 2 == 0 and "Fire" or "Water")
			end
		end), 0, "20 tours suivants")
		eq(gold - prof.data.gold, 10 * 850 + 10 * 1275, "or dépensé")
	end)

	test("02 six habitats montés au niveau 3 sans rien vendre : toute l'XP", function()
		local prof = newProf()
		eq(gain(prof, function()
			for _, element in { "Fire", "Water", "Nature", "Earth", "Electric", "Ice" } do
				local id = build(prof, "habitat", element)
				upgrade(prof, id)
				upgrade(prof, id)
			end
		end), 6 * (10 + 30 + 45))
		eq(prof.data.maxUpgrades, 12)
	end)

	test("03 sauvegarde sans le champ : le record part du total actuel, tout vendre et refaire ne donne rien", function()
		local old = newProf().data
		old.dragons, old.maxUpgrades = {}, nil
		old.buildings["1"].level, old.buildings["2"].level = 3, 2
		local d = reload(old)
		eq(d.maxUpgrades, 3); eq(d.version, 6, "version"); eq(Config.DataVersion, 6)
		eq(d.buildings["1"].level, 3); eq(d.buildings["2"].level, 2); eq(d.xp, XP); eq(d.gold, 1e7)
		local prof = { data = d }
		sell(prof, "1"); sell(prof, "2")
		d = reload(d) -- le record est bien enregistré : partir et revenir ne l'efface pas
		prof.data = d
		eq(d.maxUpgrades, 3, "après retour")
		eq(gain(prof, function()
			local habitat, farm = build(prof, "habitat", "Fire"), build(prof, "farm")
			upgrade(prof, habitat); upgrade(prof, habitat); upgrade(prof, farm)
		end), 0, "reconstruit à l'identique")
		eq(gain(prof, function() upgrade(prof, "4") end), 45, "ferme au niveau 3, au-delà du record")
	end)

	test("04 champ abîmé : ramené entre le total actuel et le maximum possible, le jeu continue", function()
		for _, bad in { -5, 0 / 0, math.huge, -math.huge, "abc", "7", {}, true, 0.5 } do
			local d = newProf().data
			d.buildings["1"].level, d.maxUpgrades = 2, bad
			d = Data.Sanitize(d)
			eq(d.maxUpgrades, 1, "valeur " .. tostring(bad))
			local prof = { data = d }
			eq(gain(prof, function() upgrade(prof, "1") end), 45, "amélioration après " .. tostring(bad))
		end
		for _, huge in { 1e308, 5000 } do
			local d = newProf().data
			d.maxUpgrades = huge
			eq(Data.Sanitize(d).maxUpgrades, 4, "2 bâtiments au record, 2 améliorations chacun")
		end
		local d = newProf().data
		d.maxUpgrades = 3
		eq(Data.Sanitize(d).maxUpgrades, 3, "record au-dessus du total actuel : gardé")
		d.maxUpgrades = 2.9
		eq(Data.Sanitize(d).maxUpgrades, 2, "nombre entier")
	end)

	test("05 vendre puis remplacer : rien jusqu'au record, puis l'XP normale", function()
		local prof = newProf()
		local first = build(prof, "habitat", "Fire")
		eq(gain(prof, function() upgrade(prof, first); upgrade(prof, first) end), 75)
		sell(prof, first)
		local second = build(prof, "habitat", "Water")
		eq(gain(prof, function() upgrade(prof, second); upgrade(prof, second) end), 0, "remplaçant")
		eq(gain(prof, function() upgrade(prof, "1") end), 30, "record dépassé")
		eq(gain(prof, function() upgrade(prof, "1") end), 45)
		eq(prof.data.maxUpgrades, 4)
	end)

	test("06 prix, refus, déplacement, revente et ferme gratuite : comme avant", function()
		local prof = newProf()
		local d = prof.data
		local function cost(fn)
			local before = d.gold
			fn()
			return before - d.gold
		end
		eq(cost(function() upgrade(prof, "1") end), 400); eq(cost(function() upgrade(prof, "1") end), 1200)
		eq(select(2, act.upgrade(me, prof, T, "1")), "Max level reached.")
		eq(gain(prof, function() eq(cost(function() upgrade(prof, "2") end), 10000) end), 30, "ferme au niveau 2")
		eq(gain(prof, function() eq(cost(function() upgrade(prof, "2") end), 50000) end), 45, "ferme au niveau 3")
		eq(gain(prof, function() eq((act.move(me, prof, T, "2", 2, 3, 1)), true, "déplacement") end), 0)
		-- reposé au même endroit : accepté sans rien refaire (l'or en cours n'est même pas arrêté)
		local h = d.buildings["1"]
		h.since = T - 100
		eq((act.move(me, prof, T, "1", h.x, h.z, h.rot)), true, "même place"); eq(h.since, T - 100, "rien de refait")
		eq(d.maxUpgrades, 4)
		eq(cost(function() sell(prof, "2") end), -30000, "ferme gratuite : seulement ses améliorations")
		local farm = build(prof, "farm")
		eq(d.buildings[farm].free, true); eq(cost(function() sell(prof, farm) end), 0, "ferme gratuite jamais améliorée")
		d.gold = 399
		local id = build(prof, "habitat", "Fire")
		d.gold = 399
		eq(select(2, act.upgrade(me, prof, T, id)), "Not enough gold."); eq(d.buildings[id].level, 1); eq(d.maxUpgrades, 4)
	end)

	test("07 la boucle ne donne plus ni niveau, ni gemmes, ni avancée de quête ou de succès", function()
		local prof = newProf()
		local d = prof.data
		d.xp = xpFor(6)
		loop(prof, "Fire")
		local function picture()
			local achievements = {}
			for _, a in Config.Achievements do
				table.insert(achievements, Config.AchievementValue(d, a))
			end
			return HttpService:JSONEncode({ d.xp, d.gems, d.stats, d.quests, d.campaign, achievements })
		end
		local before = picture()
		for _ = 1, 40 do
			loop(prof, "Fire")
		end
		eq(picture(), before)
	end)

	env:Destroy()
	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
