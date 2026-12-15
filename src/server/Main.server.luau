-- Dragon Haven : point d'entrée serveur.
-- Relie les remotes aux services, gère l'arrivée et le départ des joueurs, la boucle de mise à jour
-- et la sauvegarde automatique. La logique de jeu est dans les services (BuildingService, DragonService…).
local Players = game:GetService("Players")

local Net = require(script.Parent:WaitForChild("Net"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local Progression = require(script.Parent:WaitForChild("Progression"))
local BuildingService = require(script.Parent:WaitForChild("BuildingService"))
local DragonService = require(script.Parent:WaitForChild("DragonService"))

local AUTOSAVE_INTERVAL = 120

local profiles = {} -- player -> { data, ready, canSave, lastAction }

local function now()
	return workspace:GetServerTimeNow()
end

-- Toutes les actions que le client peut demander
local Actions = {}
for _, service in ipairs({ BuildingService, DragonService }) do
	for name, fn in pairs(service.Actions) do
		assert(Actions[name] == nil, "Action en double : " .. name)
		Actions[name] = fn
	end
end

local function pushState(player)
	local prof = profiles[player]
	if prof and prof.ready then
		Net.State:FireClient(player, prof.data)
	end
end

local activeSaves = 0

local function save(player, release)
	local prof = profiles[player]
	-- released : la sauvegarde finale (qui libère le verrou) est déjà partie, on n'écrit plus
	if not prof or not prof.ready or not prof.canSave or prof.released then
		return
	end
	if release then
		prof.released = true
	end
	activeSaves += 1
	local _, lost = DataService.Save(player.UserId, prof.data, release)
	activeSaves -= 1
	if lost then
		-- Un autre serveur a repris la sauvegarde : on arrête d'écrire pour ne rien écraser
		prof.canSave = false
		warn("[DragonHaven] Sauvegarde reprise par un autre serveur pour", player.Name)
		if player.Parent then
			player:Kick("Your game was opened on another server.")
		end
	end
end

-- Départ du joueur (ou fermeture du serveur) : sauvegarde finale, ou au moins libération du verrou
-- quand il n'y a rien à enregistrer (chargement pas fini, jeu sans sauvegarde), pour que le serveur
-- suivant n'attende pas ~12 s.
local function finish(player, prof)
	if not prof or prof.released then
		return
	end
	if prof.ready and prof.canSave then
		save(player, true) -- appelé avant que le profil ne soit retiré de profiles
	elseif prof.hasLock then
		prof.released = true
		activeSaves += 1
		DataService.ReleaseLock(player.UserId)
		activeSaves -= 1
	end
end

Net.Action.OnServerInvoke = function(player, name, ...)
	local prof = profiles[player]
	if not prof or not prof.ready then
		return { ok = false }
	end
	if name == "sync" then
		return { ok = true, data = prof.data }
	end
	local fn = type(name) == "string" and Actions[name]
	if not fn then
		return { ok = false }
	end
	local clock = os.clock()
	if prof.lastAction and clock - prof.lastAction < 0.1 then
		return { ok = false }
	end
	prof.lastAction = clock

	local success, ok, msg = pcall(fn, player, prof, now(), ...)
	if not success then
		warn("[DragonHaven] Erreur action", name, ok)
		return { ok = false, message = "Oops, something went wrong." }
	end
	Progression.UpdateLeaderstats(player, prof.data)
	pushState(player)
	return { ok = ok == true, message = msg }
end

-- Studio uniquement : outil de test appelé depuis la barre de commande (ServerStorage.DH_Debug).
-- N'existe pas en jeu publié, et aucun remote n'y donne accès.
-- Invoke(userId, "get") renvoie une copie des données ; Invoke(userId, "grant", or, xp, nourriture) en ajoute.
if game:GetService("RunService"):IsStudio() then
	local debugFn = Instance.new("BindableFunction")
	debugFn.Name = "DH_Debug"
	debugFn.OnInvoke = function(userId, op, gold, xp, food)
		for player, prof in pairs(profiles) do
			if player.UserId == userId and prof.ready then
				if op == "grant" then
					prof.data.gold += tonumber(gold) or 0
					prof.data.xp += tonumber(xp) or 0
					prof.data.food += tonumber(food) or 0
					Progression.UpdateLeaderstats(player, prof.data)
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

local function onPlayerAdded(player)
	local prof = { ready = false, canSave = false }
	profiles[player] = prof
	Progression.MakeLeaderstats(player)

	local plot = PlotService.Assign(player)
	if not plot then
		profiles[player] = nil
		player:Kick("This server is full, please join another one!")
		return
	end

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

	local data, canSave, hasLock = DataService.Load(player)
	prof.hasLock = hasLock
	if not player.Parent or not data then
		-- Parti pendant le chargement : PlayerRemoving n'a rien pu faire, le verrou est libéré ici
		finish(player, prof)
		return
	end

	prof.data = data
	prof.canSave = canSave
	-- Surnoms visibles par tous : filtrés à nouveau à chaque arrivée (règle Roblox)
	DragonService.RefilterNicknames(player, data)
	if not player.Parent then
		finish(player, prof)
		return
	end
	local t = now()
	for _, b in pairs(data.buildings) do
		if b.kind == "habitat" and (not b.since or b.since == 0) then
			b.since = t
		end
	end
	prof.ready = true
	PlotService.RenderAll(player, data, t)
	Progression.UpdateLeaderstats(player, data)
	pushState(player)
	if not canSave then
		Net.Notify(player, "⚠️ Saving is unavailable: your progress will not be saved.", "warn")
	end
end

local function onPlayerRemoving(player)
	finish(player, profiles[player])
	PlotService.Release(player)
	profiles[player] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(function()
	local pending = 0
	for player, prof in pairs(profiles) do
		pending += 1
		task.spawn(function()
			finish(player, prof)
			pending -= 1
		end)
	end
	-- On attend aussi les sauvegardes lancées par PlayerRemoving
	local start = os.clock()
	while (pending > 0 or activeSaves > 0) and os.clock() - start < 25 do
		task.wait(0.1)
	end
end)

-- Boucle : textes des îles chaque seconde, sauvegarde auto (qui rafraîchit aussi le verrou)
task.spawn(function()
	local lastSave = os.clock()
	while true do
		task.wait(1)
		local t = now()
		for player, prof in pairs(profiles) do
			if prof.ready then
				local ok, err = pcall(PlotService.UpdateAll, player, prof.data, t)
				if not ok then
					warn("[DragonHaven] Mise à jour :", err)
				end
			end
		end
		if os.clock() - lastSave > AUTOSAVE_INTERVAL then
			lastSave = os.clock()
			for player in pairs(profiles) do
				task.spawn(save, player, false)
			end
		end
	end
end)

-- Îles dans les airs : un joueur qui tombe dans le vide est ramené sur son île (ou au hub),
-- sans attendre de mourir tout en bas.
local FALL_LIMIT = -60
task.spawn(function()
	while true do
		task.wait(0.25)
		for _, player in ipairs(Players:GetPlayers()) do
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
	end
end)
