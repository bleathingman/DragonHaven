-- Dragon Haven : tests de la visite d'îles (règles serveur).
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.VisitTests)()
-- VisitService cloné avec Net et PlotService remplacés, joueurs et personnages factices. Dure ~5 s
-- (le délai entre deux voyages est réel).
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

return function()
	local env = Instance.new("Folder")
	env.Name = "DH_TestEnv"
	ServerScriptService.DragonHaven.VisitService:Clone().Parent = env
	for stub, name in { StubNet = "Net", StubPlotService = "PlotService" } do
		local c = script.Parent[stub]:Clone()
		c.Name = name
		c.Parent = env
	end
	env.Parent = ServerStorage

	local Net = require(env.Net)
	local Plots = require(env.PlotService)
	local Visit = require(env.VisitService)
	local visit, goHome = Visit.Actions.visit, Visit.Actions.goHome

	local function fakePlayer(userId, name)
		local character = Instance.new("Model")
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Anchored = true
		root.Parent = character
		character.PrimaryPart = root
		Instance.new("Humanoid").Parent = character
		character.Parent = env
		local p = { UserId = userId, DisplayName = name, Character = character, attributes = {}, streamed = 0 }
		function p:RequestStreamAroundAsync()
			self.streamed += 1
			if self.onStream then
				self.onStream()
			end
		end
		function p:GetAttribute(key)
			return self.attributes[key]
		end
		function p:SetAttribute(key, value)
			self.attributes[key] = value
		end
		return p
	end
	local guest, host = fakePlayer(1, "Guest"), fakePlayer(-2, "Host")
	local spawns = { [guest] = CFrame.new(0, 10, 0), [host] = CFrame.new(500, 10, 0) }
	Plots.GetSpawn = function(p)
		return spawns[p]
	end
	Plots.FindOwner = function(userId)
		for p in pairs(spawns) do
			if p.UserId == userId then
				return p
			end
		end
		return nil
	end
	local function at(p)
		return p.Character:GetPivot().Position
	end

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

	test("01 identifiants invalides refusés, personne ne bouge", function()
		local before = at(guest)
		for _, bad in { "x", 0 / 0, math.huge, 1.5, 999, {}, true } do
			eq((visit(guest, {}, 0, bad)), false, tostring(bad))
		end
		eq((visit(guest, {}, 0, nil)), false, "nil")
		eq(at(guest), before, "position")
	end)

	test("02 visite : arrivée chez l'hôte, île chargée avant, hôte prévenu", function()
		local prof = {}
		eq((visit(guest, prof, 100, -2)), true)
		eq(math.abs(at(guest).X - 500) <= 3 and at(guest).Y == 14, true, "arrivée")
		eq(guest.streamed, 1, "chargement"); eq(#Net.sent, 1, "annonce")
	end)

	test("03 délai entre deux voyages, puis retour chez soi", function()
		local prof = {}
		eq((visit(guest, prof, 100, -2)), true)
		eq((goHome(guest, prof)), false, "trop tôt")
		task.wait(2.1)
		eq((goHome(guest, prof)), true)
		eq(at(guest), Vector3.new(0, 14, 0), "maison")
	end)

	test("04 annonce à l'hôte une fois par minute et par visiteur", function()
		local prof = {}
		table.clear(Net.sent)
		for _, t in { 100, 130, 161 } do
			prof.lastTravel = nil
			eq((visit(guest, prof, t, -2)), true)
		end
		eq(#Net.sent, 2)
	end)

	test("05 se visiter soi-même : retour chez soi, sans annonce", function()
		table.clear(Net.sent)
		eq((visit(guest, {}, 0, 1)), true)
		eq(at(guest), Vector3.new(0, 14, 0)); eq(#Net.sent, 0)
	end)

	test("06 l'hôte part pendant le chargement : visite annulée", function()
		guest.onStream = function()
			spawns[host] = nil
		end
		local before, prof = at(guest), {}
		eq((visit(guest, prof, 0, -2)), false); eq(at(guest), before); eq(prof.travelling, nil)
		guest.onStream, spawns[host] = nil, CFrame.new(500, 10, 0)
	end)

	test("07 deux demandes en même temps : un seul voyage", function()
		local prof, second = {}, nil
		guest.onStream = function()
			guest.onStream = nil
			second = visit(guest, prof, 0, -2)
		end
		eq((visit(guest, prof, 0, -2)), true); eq(second, false)
	end)

	test("08 personnage mort ou absent : refusé", function()
		guest.Character.Humanoid.Health = 0
		eq((visit(guest, {}, 0, -2)), false, "mort")
		local character = guest.Character
		guest.Character = nil
		eq((goHome(guest, {})), false, "absent")
		guest.Character = character
	end)

	test("09 position : attribut posé, changé et retiré", function()
		local where = -2
		Plots.OwnerAt = function()
			return where
		end
		Visit.UpdateLocation(guest); eq(guest.attributes.DH_Island, -2)
		where = 0
		Visit.UpdateLocation(guest); eq(guest.attributes.DH_Island, 0)
		where = nil
		Visit.UpdateLocation(guest); eq(guest.attributes.DH_Island, nil)
	end)

	env:Destroy()
	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
