-- Dragon Haven : point d'entrée serveur.
-- Relie les remotes aux services, gère l'arrivée et le départ des joueurs, la boucle de mise à jour
-- et la sauvegarde automatique. La logique de jeu est dans les services (BuildingService, DragonService…).
local Players = game:GetService("Players")

local Net = require(script.Parent:WaitForChild("Net"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Dispatcher = require(script.Parent:WaitForChild("Dispatcher"))
local PlayerSessions = require(script.Parent:WaitForChild("PlayerSessions"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local Progression = require(script.Parent:WaitForChild("Progression"))
local BuildingService = require(script.Parent:WaitForChild("BuildingService"))
local DragonService = require(script.Parent:WaitForChild("DragonService"))
local BattleService = require(script.Parent:WaitForChild("BattleService"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))
local GemService = require(script.Parent:WaitForChild("GemService"))
local FarmService = require(script.Parent:WaitForChild("FarmService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local VisitService = require(script.Parent:WaitForChild("VisitService"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local LeaderboardService = require(script.Parent:WaitForChild("LeaderboardService"))
local Leaderboards = LeaderboardService.Current
local LeaderboardMonument = require(script.Parent:WaitForChild("LeaderboardMonument"))

local AUTOSAVE_INTERVAL = 120

-- Seul endroit qui ouvre le magasin des sauvegardes
local Data = DataService.New({ store = DataService.OpenStore() })

-- À part : si le monument ne peut pas être construit, le jeu tourne sans lui
task.spawn(function()
	local ok, err = pcall(LeaderboardMonument.Place)
	if not ok then
		warn("[DragonHaven] Monument des classements :", err)
	end
end)

local profiles = {} -- player -> { data, ready, canSave, saveFailed, connection, lastAction, battle }

local function now()
	return workspace:GetServerTimeNow()
end

-- Fiches publiques : données d'un joueur présent et chargé
ProfileService.FindData = function(userId)
	for player, prof in pairs(profiles) do
		if player.UserId == userId and prof.ready then
			return prof.data
		end
	end
	return nil
end

-- Toutes les actions que le client peut demander (voir Dispatcher)
local dispatcher = Dispatcher.New({
	services = { BuildingService, FarmService, DragonService, BattleService, QuestService, GemService, VisitService, ProfileService, LeaderboardService },
	profiles = profiles,
	send = function(player, view)
		Net.State:FireClient(player, view)
	end,
	accepted = Progression.UpdateLeaderstats,
	now = now,
	clock = os.clock,
})

local function pushState(player)
	dispatcher:Push(player)
end

local function setupCharacter(player)
	local function teleport(character)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		local spawnCf = PlotService.GetSpawn(player)
		if root and spawnCf then
			task.wait()
			character:PivotTo(spawnCf * CFrame.new(0, 4, 0))
		end
	end
	player.CharacterAdded:Connect(teleport)
	if player.Character then
		task.spawn(teleport, player.Character)
	end
end

-- Arrivée, départ, sauvegarde et fermeture (voir PlayerSessions)
local sessions = PlayerSessions.New({
	data = Data,
	profiles = profiles,
	plots = PlotService,
	leaderboards = Leaderboards,
	progression = Progression,
	setupCharacter = setupCharacter,
	refilter = DragonService.RefilterNicknames,
	refreshQuests = QuestService.Refresh,
	readyCount = FarmService.ReadyCount,
	notify = Net.Notify,
	push = pushState,
	now = now,
	clock = os.clock,
	wait = task.wait,
	spawn = task.spawn,
})

Net.Action.OnServerInvoke = function(player, name, ...)
	return dispatcher:Handle(player, name, ...)
end

-- Studio uniquement : outil de test appelé depuis la barre de commande (ServerStorage.DH_Debug).
-- N'existe pas en jeu publié, et aucun remote n'y donne accès.
-- Invoke(userId, "get") renvoie une copie des données ; Invoke(userId, "grant", or, xp, baies, gemmes) en ajoute ;
-- Invoke(userId, "advanceFarms", secondes) avance les productions des fermes.
if game:GetService("RunService"):IsStudio() then
	local debugFn = Instance.new("BindableFunction")
	debugFn.Name = "DH_Debug"
	debugFn.OnInvoke = function(userId, op, gold, xp, food, gems)
		for player, prof in pairs(profiles) do
			if player.UserId == userId and prof.ready then
				if op == "grant" then
					prof.data.gold += tonumber(gold) or 0
					prof.data.xp += tonumber(xp) or 0
					InventoryService.Add(prof.data, "EmberBerries", tonumber(food) or 0)
					prof.data.gems = math.max(0, prof.data.gems + (tonumber(gems) or 0))
					Progression.UpdateLeaderstats(player, prof.data)
					pushState(player)
				elseif op == "advanceFarms" then
					for _, b in pairs(prof.data.buildings) do
						for _, job in pairs(b.jobs or {}) do
							job.startedAt -= gold
							job.readyAt -= gold
						end
					end
					pushState(player)
				end
				return prof.data
			end
		end
		return nil
	end
	debugFn.Parent = game:GetService("ServerStorage")
end

----------------------------------------------------------------------
-- Arrivée / départ des joueurs
----------------------------------------------------------------------

local function join(player)
	sessions:Join(player)
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player)
	sessions:Leave(player)
end)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(join, player)
end

game:BindToClose(function()
	sessions:Close()
end)

-- Boucle : textes des îles chaque seconde, sauvegarde auto (qui rafraîchit aussi le verrou)
-- Chaque joueur est traité à part (Dispatcher.Each) : une erreur pour l'un n'arrête rien.
task.spawn(function()
	local lastSave = os.clock()
	while true do
		task.wait(1)
		local t = now()
		Dispatcher.Each("Mise à jour", profiles, function(player, prof)
			if prof.ready then
				PlotService.UpdateAll(player, prof.data, t)
			end
		end)
		-- minuit UTC passé pendant la partie : nouvelles quêtes du jour
		Dispatcher.Each("Quêtes du jour", profiles, function(player, prof)
			if prof.ready and QuestService.Refresh(prof.data, t) then
				pushState(player)
				Net.Notify(player, "📜 New daily quests are here!", "level")
			end
		end)
		if os.clock() - lastSave > AUTOSAVE_INTERVAL then
			lastSave = os.clock()
			for player in pairs(profiles) do
				task.spawn(sessions.Save, sessions, player, false)
			end
		end
	end
end)

-- Îles dans les airs : un joueur qui tombe dans le vide est ramené sur son île (ou au hub),
-- sans attendre de mourir tout en bas. Un visiteur rentre donc chez lui. La même boucle note l'île où
-- se trouve chaque joueur (attribut DH_Island).
local FALL_LIMIT = -60

local function rescueFallen(_, player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root.Position.Y < FALL_LIMIT then
		local spawnCf = PlotService.GetSpawn(player)
		if not spawnCf then
			local hub = workspace:FindFirstChild("SpawnLocation", true)
			spawnCf = hub and hub.CFrame
		end
		if spawnCf then
			root.AssemblyLinearVelocity = Vector3.zero
			character:PivotTo(spawnCf * CFrame.new(0, 4, 0))
		end
	end
end

task.spawn(function()
	while true do
		task.wait(0.25)
		local players = Players:GetPlayers()
		Dispatcher.Each("Île du joueur", players, function(_, player)
			VisitService.UpdateLocation(player)
		end)
		Dispatcher.Each("Retour sur l'île", players, rescueFallen)
	end
end)
