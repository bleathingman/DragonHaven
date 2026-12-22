-- Dragon Haven : tests des fiches de joueurs et du dragon favori.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.ProfileTests)()
-- Vrais services clonés, Net et PlotService remplacés, données factices. Aucune sauvegarde touchée.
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
	local Data = require(env.DataService)
	local Plots = require(env.PlotService)
	local Profile = require(env.ProfileService)
	local dragons = require(env.DragonService).Actions
	local view, setFavorite = Profile.Actions.viewProfile, Profile.Actions.setFavorite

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
	local function sample()
		local d = Data.Sanitize(nil)
		d.dragons = {
			["11"] = { species = "Emberwing", level = 3 },
			["12"] = { species = "Aquafin", level = 8, nickname = "Bubbles" },
		}
		d.gold, d.gems = 123456, 789
		d.stats.hatched, d.stats.breeds, d.stats.battlesWon = 26, 1, 4
		d.campaign = { ["1"] = 1, ["2"] = 1 }
		return d
	end

	test("01 fiche : valeurs exactes, dragon le plus fort par défaut", function()
		local d = sample()
		d.book = { Emberwing = {}, Aquafin = {}, Vaporis = {} }
		local s = Profile.Summary(d)
		eq(s.dragons, 2); eq(s.species, 3); eq(s.hatched, 26); eq(s.breeds, 1); eq(s.battlesWon, 4); eq(s.campaign, 2)
		eq(s.level, (Config.LevelFromXp(d.xp)))
		eq(s.favorite.name, "Bubbles"); eq(s.favorite.level, 8); eq(s.favorite.chosen, false)
		eq(s.badges.hatcher, 2, "26 éclosions = palier II"); eq(s.badges.matchmaker, 1); eq(s.badges.champion, 0)
	end)

	test("02 rien de privé dans la fiche", function()
		local allowed = { level = true, dragons = true, species = true, hatched = true, breeds = true, battlesWon = true, campaign = true, favorite = true, badges = true }
		local s = Profile.Summary(sample())
		for key in pairs(s) do
			eq(allowed[key], true, "champ " .. key)
		end
		local text = HttpService:JSONEncode(s)
		eq(text:find("123456"), nil, "or"); eq(text:find("789"), nil, "gemmes")
	end)

	test("03 favori : choisi, changé, retiré", function()
		local d = sample()
		local prof = { data = d }
		eq((setFavorite(me, prof, 0, "11")), true); eq(Profile.Summary(d).favorite.name, "Emberwing"); eq(Profile.Summary(d).favorite.chosen, true)
		eq((setFavorite(me, prof, 0, "12")), true); eq(d.favorite, "12")
		eq((setFavorite(me, prof, 0, "12")), true); eq(d.favorite, nil)
	end)

	test("04 favori invalide refusé, rien ne change", function()
		local prof = { data = sample() }
		prof.data.favorite = "11"
		for _, bad in { "99", 11, {}, true, "" } do
			eq((setFavorite(me, prof, 0, bad)), false, tostring(bad))
		end
		eq((setFavorite(me, prof, 0, nil)), false, "nil"); eq(prof.data.favorite, "11")
	end)

	test("05 dragon favori relâché : retour au plus fort", function()
		local prof = { data = sample() }
		prof.data.favorite = "12"
		eq((dragons.sellDragon(me, prof, 0, "12")), true)
		eq(prof.data.favorite, nil); eq(Profile.Summary(prof.data).favorite.name, "Emberwing")
	end)

	test("06 sauvegarde : favori gardé, valeurs corrompues retirées, anciennes sauvegardes intactes", function()
		local function copy(d)
			return Data.Sanitize(HttpService:JSONDecode(HttpService:JSONEncode(d)))
		end
		local d = sample()
		d.favorite = "11"
		eq(copy(d).favorite, "11")
		for _, bad in { "99", 11, true } do
			d.favorite = bad
			eq(copy(d).favorite, nil, tostring(bad))
		end
		d.favorite = nil
		local old = copy(d)
		eq(old.favorite, nil); eq(old.dragons["12"].nickname, "Bubbles"); eq(old.version, Config.DataVersion)
	end)

	test("07 surnom pas encore filtré : nom de l'espèce", function()
		local d = sample()
		Plots.HiddenNicknames[d.dragons["12"]] = true
		eq(Profile.Summary(d).favorite.name, "Aquafin")
	end)

	test("08 joueur sans dragon : fiche sans favori", function()
		local d = sample()
		d.dragons = {}
		eq(Profile.Summary(d).favorite, nil)
	end)

	test("09 demandes invalides ou joueur absent refusés", function()
		local d = sample()
		Profile.FindData = function(userId)
			return userId == -2 and d or nil
		end
		for _, bad in { "x", 0 / 0, math.huge, 1.5, 999, {} } do
			eq((view(me, {}, 0, bad)), false, tostring(bad))
		end
		local ok, _, s = view(me, {}, 0, -2)
		eq(ok, true); eq(s.dragons, 2)
	end)

	env:Destroy()
	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
