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

-- À part : si le monument ne peut pas être construit, le jeu tourne sans lui
task.spawn(function()
	local ok, err = pcall(LeaderboardMonument.Place)
	if not ok then
		warn("[DragonHaven] Monument des classements :", err)
	end
end)

local profiles = {} -- player -> { data, ready, canSave, lastAction, battle }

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

-- Toutes les actions que le client peut demander. Une action renvoie ok, message, et parfois des
-- données pour le client (payload).
local Actions = {}
-- Actions « discrètes » : elles ne touchent pas à la sauvegarde, sauf si leur payload le signale
-- (payload.dirty) ; sans ça, chaque tour de combat renverrait toutes les données du joueur.
local Quiet = {}
for _, service in ipairs({ BuildingService, FarmService, DragonService, BattleService, QuestService, GemService, VisitService, ProfileService, LeaderboardService }) do
	for name, fn in pairs(service.Actions) do
		assert(Actions[name] == nil, "Action en double : " .. name)
		Actions[name] = fn
	end
	for name in pairs(service.Quiet or {}) do
		Quiet[name] = true
	end
end

-- Achats : deux demandes trop rapprochées (double clic, bouton martelé) n'en font qu'une
local PURCHASES = { buyEgg = true, buyGemEgg = true, buyPack = true, buySlot = true, expand = true }
local PURCHASE_INTERVAL = 0.4 -- s

-- Données envoyées au client : tout, sauf l'espèce du croisement en cours (surprise gardée jusqu'à
-- la récolte, qui la révèle). Copie de surface : le reste est partagé, rien n'est modifié.
local function clientView(data)
	if not data.breeding then
		return data
	end
	local view = table.clone(data)
	view.breeding = table.clone(data.breeding)
	view.breeding.species = nil
	return view
end

local function pushState(player)
	local prof = profiles[player]
	if prof and prof.ready then
		Net.State:FireClient(player, clientView(prof.data))
	end
end

local activeSaves = 0
local savingUsers = {} -- userId -> sauvegarde de départ en cours sur ce serveur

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
	local scores = Leaderboards:Capture(prof.data)
	local saved, lost = DataService.Save(player.UserId, prof.data, release)
	-- avant activeSaves : à la fermeture, l'attente ne doit pas se terminer entre les deux
	Leaderboards:AfterSave(player.UserId, scores, saved)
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
	local userId = player.UserId
	savingUsers[userId] = (savingUsers[userId] or 0) + 1
	if prof.ready and prof.canSave then
		save(player, true) -- appelé avant que le profil ne soit retiré de profiles
	elseif prof.hasLock then
		prof.released = true
		activeSaves += 1
		DataService.ReleaseLock(userId)
		activeSaves -= 1
	end
	Leaderboards:Release(userId)
	savingUsers[userId] -= 1
	if savingUsers[userId] <= 0 then
		savingUsers[userId] = nil
	end
end

Net.Action.OnServerInvoke = function(player, name, ...)
	local prof = profiles[player]
	if not prof or not prof.ready then
		return { ok = false }
	end
	local fn = type(name) == "string" and Actions[name]
	if name ~= "sync" and not fn then
		return { ok = false }
	end
	-- anti-spam, aussi pour sync (qui renvoie toutes les données)
	local clock = os.clock()
	if prof.lastAction and clock - prof.lastAction < 0.1 then
		return { ok = false }
	end
	prof.lastAction = clock
	if PURCHASES[name] and prof.lastPurchase and clock - prof.lastPurchase < PURCHASE_INTERVAL then
		return { ok = false }
	end
	if name == "sync" then
		return { ok = true, data = clientView(prof.data) }
	end

	local success, ok, msg, payload = pcall(fn, player, prof, now(), ...)
	if not success then
		warn("[DragonHaven] Erreur action", name, ok)
		-- l'action a pu changer une partie des données avant l'erreur : le client se resynchronise
		pushState(player)
		return { ok = false, message = "Oops, something went wrong." }
	end
	local accepted = ok == true
	if accepted and PURCHASES[name] then
		prof.lastPurchase = clock
	end
	local dirty = type(payload) == "table" and payload.dirty
	if dirty then
		payload.dirty = nil
	end
	-- un refus ne change rien : pas besoin de renvoyer l'état (ni de reconstruire le menu ouvert)
	if accepted and (dirty or not Quiet[name]) then
		Progression.UpdateLeaderstats(player, prof.data)
		pushState(player)
	end
	return { ok = accepted, message = msg, data = payload }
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

	-- Retour rapide sur ce même serveur : la sauvegarde de départ doit être écrite avant de relire
	-- (le verrou est à ce serveur, Load l'accepterait tout de suite et lirait des données périmées)
	local waitStart = os.clock()
	while savingUsers[player.UserId] and os.clock() - waitStart < 30 do
		task.wait(0.2)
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
	QuestService.Refresh(data, t) -- quêtes du jour (nouveau tirage si on a changé de jour)
	prof.ready = true
	PlotService.RenderAll(player, data, t)
	Progression.UpdateLeaderstats(player, data)
	pushState(player)
	Leaderboards:AfterLoad(player.UserId, data, canSave)
	if not canSave then
		Net.Notify(player, "⚠️ Saving is unavailable: your progress will not be saved.", "warn")
	elseif data.farmRefund then
		Net.Notify(player, "🌾 Farms are new! Your old upgrades were refunded: +" .. data.farmRefund .. " 💰", "level")
	else
		local ready = FarmService.ReadyCount(data, t)
		if ready > 0 then
			Net.Notify(player, "🌾 " .. ready .. (ready > 1 and " harvests are" or " harvest is") .. " ready at your farm!", "ok")
		end
	end
	data.farmRefund = nil
end

local function onPlayerRemoving(player)
	local prof = profiles[player]
	-- l'île est libérée tout de suite (un joueur qui revient la retrouve libre, même serveur plein) ;
	-- la sauvegarde n'a besoin que des données
	PlotService.Release(player)
	finish(player, prof)
	if profiles[player] == prof then
		profiles[player] = nil
	end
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
	Leaderboards:Close() -- après le lancement des sauvegardes, qui passent avant tout
	-- On attend aussi les sauvegardes lancées par PlayerRemoving, puis les classements s'il reste du temps
	-- (une écriture perdue est rattrapée à la prochaine arrivée du joueur)
	local start = os.clock()
	while (pending > 0 or activeSaves > 0 or Leaderboards:Pending() > 0) and os.clock() - start < 25 do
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
				-- minuit UTC passé pendant la partie : nouvelles quêtes du jour
				if QuestService.Refresh(prof.data, t) then
					pushState(player)
					Net.Notify(player, "📜 New daily quests are here!", "level")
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
-- sans attendre de mourir tout en bas. Un visiteur rentre donc chez lui. La même boucle note l'île où
-- se trouve chaque joueur (attribut DH_Island).
local FALL_LIMIT = -60
task.spawn(function()
	while true do
		task.wait(0.25)
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			VisitService.UpdateLocation(player)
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
